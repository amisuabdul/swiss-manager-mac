// The small window shown while Setup works.
// osascript -l JavaScript progress.js STATUS_FILE SETUP_PROCESS_ID ICON
// STATUS_FILE has three lines: percent (-1 = unknown), text, and 1 if Cancel is
// possible now. The window closes when the file or the setup process is gone.
ObjC.import('AppKit');
ObjC.import('signal');
function run(argv) {
  const [file, pid, icon] = argv;
  const app = $.NSApplication.sharedApplication;
  app.setActivationPolicy($.NSApplicationActivationPolicyRegular);
  const img = icon ? $.NSImage.alloc.initWithContentsOfFile(icon) : null;
  if (img && !img.isNil()) app.setApplicationIconImage(img);
  const win = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer(
    $.NSMakeRect(0, 0, 460, 130), $.NSWindowStyleMaskTitled, $.NSBackingStoreBuffered, false);
  win.setTitle('Swiss-Manager Setup');
  const text = $.NSTextField.labelWithString('Starting...');
  text.setFrame($.NSMakeRect(20, 84, 420, 22));
  const bar = $.NSProgressIndicator.alloc.initWithFrame($.NSMakeRect(20, 54, 420, 20));
  bar.setUsesThreadedAnimation(true);
  // The button stays pressed once clicked, so its state can simply be read.
  const cancel = $.NSButton.alloc.initWithFrame($.NSMakeRect(345, 12, 100, 32));
  cancel.setTitle('Cancel');
  cancel.setBezelStyle($.NSBezelStyleRounded);
  cancel.setButtonType($.NSButtonTypePushOnPushOff);
  [text, bar, cancel].forEach((v) => win.contentView.addSubview(v));
  win.center;
  win.makeKeyAndOrderFront(null);
  app.finishLaunching;
  app.activateIgnoringOtherApps(true);
  let last = null;
  for (;;) {
    const s = $.NSString.stringWithContentsOfFileEncodingError(file, $.NSUTF8StringEncoding, null);
    if (s.isNil() || $.kill(parseInt(pid, 10), 0) !== 0) return;
    if (s.js !== last) {
      last = s.js;
      const [percent, message, canCancel] = last.split('\n');
      const known = Number(percent) >= 0;
      text.setStringValue(message || '');
      bar.setIndeterminate(!known);
      if (known) bar.setDoubleValue(Number(percent)); else bar.startAnimation(null);
      cancel.setEnabled(canCancel === '1');
    }
    if (Number(cancel.state) === 1) {
      text.setStringValue('Cancelling...');
      cancel.setEnabled(false);
      cancel.setState(0);
      $.kill(parseInt(pid, 10), $.SIGTERM);
    }
    const event = app.nextEventMatchingMaskUntilDateInModeDequeue(
      $.NSEventMaskAny, $.NSDate.dateWithTimeIntervalSinceNow(0.2), $.NSDefaultRunLoopMode, true);
    if (!event.isNil()) app.sendEvent(event);
  }
}
