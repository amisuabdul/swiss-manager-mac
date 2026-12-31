// A small 32-bit Windows program for GitHub's test Macs. Like Swiss-Manager it
// opens a window, draws text, reads the settings and lists the printers, which is
// where Rosetta's 32-bit fault used to close it. Contains nothing from Swiss-Manager.
#include <windows.h>
#include <winspool.h>
#include <stdio.h>

static int painted;
static LRESULT CALLBACK proc(HWND w, UINT m, WPARAM a, LPARAM b) {
  if (m == WM_PAINT) {
    PAINTSTRUCT p; HDC dc = BeginPaint(w, &p);
    for (int i = 0; i < 40; i++) TextOutA(dc, 10, i * 16, "1  Adeyemi  1 : 0  Okafor", 25);
    EndPaint(w, &p); painted++;
    return 0;
  }
  return DefWindowProcA(w, m, a, b);
}
int main(void) {
  WNDCLASSA c = {0}; c.lpfnWndProc = proc; c.hInstance = GetModuleHandleA(0); c.lpszClassName = "smm";
  if (sizeof(void *) != 4 || !RegisterClassA(&c)) return 2;
  HWND w = CreateWindowA("smm", "Test", WS_OVERLAPPEDWINDOW | WS_VISIBLE, 50, 50, 600, 400, 0, 0, c.hInstance, 0);
  if (!w) return 3;
  DWORD end = GetTickCount() + 700; MSG m; unsigned long calls = 0;
  while (GetTickCount() < end) {
    while (PeekMessageA(&m, 0, 0, 0, PM_REMOVE)) DispatchMessageA(&m);
    HKEY k; if (!RegOpenKeyExA(HKEY_CURRENT_USER, "Software", 0, KEY_READ, &k)) RegCloseKey(k);
    DWORD need = 0, n = 0; EnumPrintersA(PRINTER_ENUM_LOCAL, 0, 2, 0, 0, &need, &n);
    if (!need) return 4;   // no printer: Swiss-Manager would close too
    InvalidateRect(w, 0, TRUE); calls++;
  }
  printf("ok, %lu rounds, %d paints\n", calls, painted);
  return painted ? 0 : 5;
}
