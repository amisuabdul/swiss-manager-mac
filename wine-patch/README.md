# Patched Wine file for Apple Silicon

`wow64cpu.dll` is one small file from [Wine](https://www.winehq.org) 11.0, rebuilt with `wow64cpu-rosetta2.patch`. It contains nothing from Swiss-Manager. `install.sh` puts it in place of Wine's own copy on Apple Silicon Macs only.

**Why:** Swiss-Manager is a 32-bit program. Under Rosetta 2, the switch from 32-bit to 64-bit code sometimes does not take effect, and the program closes without a message seconds after opening. See WineHQ bugs [60494](https://bugs.winehq.org/show_bug.cgi?id=60494) and [60034](https://bugs.winehq.org/show_bug.cgi?id=60034), and [this report](https://github.com/Gcenx/macOS_Wine_builds/issues/172).

**Credit:** the workaround is by CodeWeavers ("CW HACK 20760" in CrossOver), ported to standard Wine by contributors on WineHQ bug 60034 and by the [TwoFly project](https://github.com/patatties/twofly/pull/9), where this patch file comes from.

**Licence:** GNU LGPL 2.1 or later, like Wine itself (`COPYING.LIB`), not the MIT licence of the rest of this project.

**Rebuild or check it:** `wine-patch/build.sh /tmp/check.dll` builds it again from the official Wine source. The SHA-256 should match the one in `install.sh`.
