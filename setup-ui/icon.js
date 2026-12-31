// Draws the pictures for a macOS app icon.
// osascript -l JavaScript icon.js OUTPUT_FOLDER [WINDOWS_PROGRAM]
// With a program, its own icon is read from the user's installed copy. macOS's
// sips misreads the 16-colour icon in Swiss-Manager (it comes out almost white),
// so it is decoded here. Without a program, a plain chessboard is drawn.
ObjC.import('AppKit');

function readBytes(handle, offset, length) {
  handle.seekToFileOffset(offset);
  const text = handle.readDataOfLength(length).base64EncodedStringWithOptions(0).js;
  const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const out = [];
  let bits = 0, count = 0;
  for (const c of text) {
    if (c === '=') break;
    bits = ((bits << 6) | abc.indexOf(c)) & 0xffffff;
    count += 6;
    if (count >= 8) { count -= 8; out.push((bits >> count) & 255); }
  }
  if (out.length < length) throw new Error('unexpected end of file');
  return out;
}
const u16 = (b, i) => b[i] | (b[i + 1] << 8);
const u32 = (b, i) => (u16(b, i) + u16(b, i + 2) * 65536);

// Returns the largest icon in a Windows program as an NSImage.
function programIcon(path) {
  const h = $.NSFileHandle.fileHandleForReadingAtPath(path);
  if (h.isNil()) throw new Error('cannot read the program');
  const pe = u32(readBytes(h, 60, 4), 0);
  const head = readBytes(h, pe, 24 + 240);
  const optional = u16(head, 20), dirs = 24 + (u16(head, 24) === 0x20b ? 112 : 96);
  const rva = u32(head, dirs + 16);   // directory 2: resources
  const sections = u16(head, 6), table = readBytes(h, pe + 24 + optional, sections * 40);
  const fileOffset = (address) => {
    for (let i = 0; i < sections; i++) {
      const start = u32(table, i * 40 + 12), size = u32(table, i * 40 + 16);
      if (address >= start && address < start + size) return address - start + u32(table, i * 40 + 20);
    }
    throw new Error('address outside the file');
  };
  const base = fileOffset(rva);
  const entries = (at) => {
    const d = readBytes(h, base + at, 16), n = u16(d, 12) + u16(d, 14);
    const list = n ? readBytes(h, base + at + 16, n * 8) : [];
    return Array.from({ length: n }, (_, i) => ({ id: u32(list, i * 8), to: u32(list, i * 8 + 4) % 0x80000000 }));
  };
  const load = (node) => {   // first language of a resource
    const d = readBytes(h, base + entries(node.to)[0].to, 8);
    return readBytes(h, fileOffset(u32(d, 0)), u32(d, 4));
  };
  const type = (id) => entries(entries(0).find((e) => e.id === id).to);
  const group = load(type(14)[0]);
  let best = null;
  for (let i = 0; i < u16(group, 4); i++) {
    const e = 6 + i * 14, icon = { width: group[e] || 256, depth: u16(group, e + 6), id: u16(group, e + 12) };
    if (!best || icon.width > best.width || (icon.width === best.width && icon.depth > best.depth)) best = icon;
  }
  return decode(load(type(3).find((e) => e.id === best.id)));
}

function decode(b) {
  if (b[0] === 0x89 && b[1] === 0x50) throw new Error('PNG icons are not supported');
  const start = u32(b, 0), w = u32(b, 4), hgt = u32(b, 8) / 2, depth = u16(b, 14);
  if (![1, 4, 8, 24, 32].includes(depth)) throw new Error('unknown icon format');
  const colours = depth <= 8 ? (u32(b, 32) || 1 << depth) : 0;
  const pixels = start + colours * 4, row = Math.ceil(w * depth / 32) * 4;
  const mask = pixels + row * hgt, maskRow = Math.ceil(w / 32) * 4;
  const rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, w, hgt, 8, 4, true, false, $.NSCalibratedRGBColorSpace, 0, 0);
  for (let y = 0; y < hgt; y++) for (let x = 0; x < w; x++) {
    const line = hgt - 1 - y, p = pixels + line * row;
    let c, a = 255;
    if (depth <= 8) {
      const shift = 8 - depth - (x * depth) % 8;
      c = start + 4 * ((b[p + Math.floor(x * depth / 8)] >> shift) & ((1 << depth) - 1));
    } else c = p + x * depth / 8;
    if (depth === 32) a = b[c + 3];
    else if ((b[mask + line * maskRow + (x >> 3)] >> (7 - x % 8)) & 1) a = 0;
    rep.setColorAtXY($.NSColor.colorWithCalibratedRedGreenBlueAlpha(b[c + 2] / 255, b[c + 1] / 255, b[c] / 255, a / 255), x, y);
  }
  const image = $.NSImage.alloc.initWithSize($.NSMakeSize(w, hgt));
  image.addRepresentation(rep);
  return image;
}

function run(argv) {
  const outDir = argv[0], art = argv[1] ? programIcon(argv[1]) : null;
  const grey = (w) => $.NSColor.colorWithCalibratedWhiteAlpha(w, 1).setFill;
  [[16, 1], [16, 2], [32, 1], [32, 2], [128, 1], [128, 2], [256, 1], [256, 2], [512, 1], [512, 2]].forEach(([pt, scale]) => {
    const n = pt * scale;
    const rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
      null, n, n, 8, 4, true, false, $.NSCalibratedRGBColorSpace, 0, 0);
    $.NSGraphicsContext.saveGraphicsState;
    const ctx = $.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep);
    $.NSGraphicsContext.setCurrentContext(ctx);
    // White rounded tile with the usual macOS margin.
    const m = Math.round(n * 0.1), w = n - 2 * m;
    $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius($.NSMakeRect(m, m, w, w), w * 0.22, w * 0.22).addClip;
    if (art) grey(1); else $.NSColor.colorWithCalibratedRedGreenBlueAlpha(0.93, 0.9, 0.8, 1).setFill;
    $.NSRectFill($.NSMakeRect(m, m, w, w));
    if (art) {
      ctx.setImageInterpolation(n > 32 ? $.NSImageInterpolationNone : $.NSImageInterpolationHigh);
      art.drawInRectFromRectOperationFraction($.NSMakeRect(m, m, w, w), $.NSZeroRect, $.NSCompositingOperationSourceOver, 1);
    } else {
      $.NSColor.colorWithCalibratedRedGreenBlueAlpha(0.18, 0.36, 0.3, 1).setFill;
      const c = w / 4;
      for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++)
        if ((x + y) % 2 === 0) $.NSRectFill($.NSMakeRect(m + x * c, m + y * c, c, c));
    }
    $.NSGraphicsContext.restoreGraphicsState;
    const name = 'icon_' + pt + 'x' + pt + (scale === 2 ? '@2x' : '') + '.png';
    rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $()).writeToFileAtomically(outDir + '/' + name, true);
  });
}
