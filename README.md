# ESP32 `libnet80211.a` Strong Symbol Patcher (Arduino IDE)

Hassle-free Windows batch scripts to inspect and patch `libnet80211.a` directly inside your Arduino ESP32 core — **no manual toolchain commands, no copying library files around, and no PlatformIO required.**

![ESP32 libnet80211 Patcher Preview](image.png)

---

# ESP32 `libnet80211.a` Strong Symbol Patcher (Arduino IDE)

Hassle-free Windows batch scripts to inspect and patch `libnet80211.a` directly inside your Arduino ESP32 core — **no manual toolchain commands, no copying library files around, and no PlatformIO required.**

Built for people who prefer coding in the **Arduino IDE** and are learning how ESP32 Wi-Fi / IEEE 802.11 raw frames work under the hood.

---

## Why This Exists

When you send or inject raw 802.11 frames on an ESP32 (management, control, or data frames), the Wi-Fi driver passes the frame through an internal function inside Espressif's precompiled `libnet80211.a`:

```c
ieee80211_raw_frame_sanity_check(int32_t, int32_t, int32_t)
```

In modern Arduino ESP32 Core 3.x (ESP-IDF 5.x), this symbol is compiled as **Strong (`T`)**. That means:

- You cannot override it from your `.ino` sketch.
- The driver rejects restricted frame subtypes during normal raw-frame calls.

This repo automates checking and rebuilding `libnet80211.a` in-place so you can:

1. **Force the library symbol to Strong (`T`)** with a clean wrapper that bypasses the check (`return 0;`), **or**
2. Keep a safe backup and switch back to stock behavior anytime with one file copy.

> **Educational Focus:** Learn how static archives (`.a`), ELF symbol binding (`T` vs `W`), `objcopy`, `ar`, and raw 802.11 frame handling interact on ESP32.

---

## What Gets Modified?

The scripts edit your active Arduino core library directly:

```text
%LOCALAPPDATA%\Arduino15\packages\esp32\tools\esp32-arduino-libs\<chip>\lib\libnet80211.a
```

- **No separate `libnet80211.a` needed beside the `.bat` files.**
- The first time a library is patched, the original is backed up automatically as:
  ```text
  libnet80211.a.stock
  ```

---

## Strong (`T`) vs Weak (`W`) — Quick Reference

| Binding | `nm` Letter | Meaning |
|---|---|---|
| **Strong** | `T` | Symbol is locked inside the library; sketch cannot override it. |
| **Weak** | `W` | Sketch (or another object) can provide a strong override. |

### How the script converts `W → T`

Because `objcopy` can weaken a symbol (`--weaken-symbol`) but **cannot** promote a weak symbol back to strong, this script does a proper rebuild:

1. Backs up `libnet80211.a` → `libnet80211.a.stock`
2. Extracts the archive into `%TEMP%` using `ar x`
3. Finds the object file defining `ieee80211_raw_frame_sanity_check` (e.g. `ieee80211_output.o`)
4. Renames the original weak symbol to `ieee80211_raw_frame_sanity_check_orig`
5. Compiles a new **Strong (`T`)** wrapper using the ESP32 GCC toolchain
6. Re-archives everything back into `libnet80211.a` using `ar rcs`
7. Verifies the final binding with `nm`

---

## Included Scripts

| File | Purpose |
|---|---|
| `libnet.bat` | Auto-detects installed ESP32 chips/toolchains, backs up, converts `W → T`, and verifies. |
| `libnet checker.bat` | Checks the active `libnet80211.a` and reports whether the symbol is `T` (Strong) or `W` (Weak). |

---

## Requirements

- **Windows 10 / 11**
- **Arduino IDE** with **ESP32 Arduino Core 3.x** installed via Boards Manager
- No extra tools needed — the script automatically finds `nm`, `objcopy`, `ar`, and `gcc` inside your Arduino15 packages folder.

---

## How to Use

1. Place `libnet.bat` and `libnet checker.bat` anywhere (e.g. inside this repo folder).
2. Close Arduino IDE before patching (so it doesn't lock the library).
3. Double-click **`libnet.bat`**.
4. Wait for:
   ```text
   Current binding: W
   ...
   New binding: T
   [SUCCESS] Converted to STRONG T.
   ```
5. Double-click **`libnet checker.bat`** to verify:
   ```text
   [SUCCESS] Library is STRONG T. Target achieved.
   ```

---

## Important: Remove Sketch Overrides

If your `.ino` sketch previously had a manual bypass like this:

```cpp
extern "C" int ieee80211_raw_frame_sanity_check(int32_t, int32_t, int32_t) {
    return 0;
}
```

**Remove it** after running the patcher.

Because `libnet.bat` installs a **Strong (`T`)** symbol inside the library, keeping a second Strong definition in your sketch will cause a linker error:

```text
multiple definition of `ieee80211_raw_frame_sanity_check'
```

---

## How the Wrapper Behaves

Inside `libnet.bat`, the generated `strong_wrapper.c` does this by default:

```c
#include <stdint.h>
extern int ieee80211_raw_frame_sanity_check_orig(int32_t, int32_t, int32_t);

int ieee80211_raw_frame_sanity_check(int32_t a, int32_t b, int32_t c) {
    return 0; // Bypass active inside library
}
```

If you instead want the **original stock check** to run while keeping the symbol Strong (`T`), edit the wrapper line in the script to:

```c
return ieee80211_raw_frame_sanity_check_orig(a, b, c);
```

---

## Supported Boards (Auto-Detection)

The all-boards version scans `esp32-arduino-libs\*` and maps chip folders to their matching toolchains:

| Chip Folder | Toolchain Folder | Prefix |
|---|---|---|
| `esp32` | `esp-x32` | `xtensa-esp32-elf-*` / `xtensa-esp-elf-*` |
| `esp32s2` | `esp-xs2` | `xtensa-esp-elf-*` |
| `esp32s3` | `esp-xs3` | `xtensa-esp-elf-*` |
| `esp32c3` | `esp-xc3` | `riscv32-esp-elf-*` |
| `esp32c6` | `esp-xc6` | `riscv32-esp-elf-*` |
| `esp32p4` | `esp-xp4` | `riscv32-esp-elf-*` |

> Chips without Wi-Fi (`esp32h2`, etc.) are skipped automatically if no matching symbol/library is present.

---

## Restore Stock Library

Every patched library keeps its original backup:

```text
libnet80211.a.stock
```

To restore stock behavior, run in Command Prompt:

```bat
copy /y "C:\Users\<YourUser>\AppData\Local\Arduino15\packages\esp32\tools\esp32-arduino-libs\esp32\lib\libnet80211.a.stock" "C:\Users\<YourUser>\AppData\Local\Arduino15\packages\esp32\tools\esp32-arduino-libs\esp32\lib\libnet80211.a"
```

Or reinstall the ESP32 board package via Arduino IDE **Boards Manager**.

---

## Troubleshooting

### Double-clicking `.bat` opens Notepad or does nothing
- Make sure the extension is `.bat` and not `.bat.txt`.
- In File Explorer: **View → Show → File name extensions**.
- If downloaded from the internet: right-click the file → **Properties → Unblock**.

### Window flashes and closes
- Open `cmd.exe` manually and run:
  ```bat
  cmd /k "C:\path\to\libnet.bat"
  ```
  That keeps the window open so you can read the error.

### `[SKIP] No matching toolchain found`
- Make sure the ESP32 core is fully installed for that board in Boards Manager.
- Only Arduino ESP32 Core **3.x** (`esp32-arduino-libs`) layout is supported. Core 2.x uses the older `tools\sdk\...` layout.

### Core update reverted the patch
- Updating/reinstalling the ESP32 board package overwrites `libnet80211.a`.
- Simply re-run `libnet.bat`.

---

## Disclaimer

This project is for **educational and research purposes** on networks and hardware you own or have explicit permission to test. You are responsible for complying with local wireless regulations and laws.

---

## Credits

Inspired by community discussions on ESP32 raw frame handling and `libnet80211.a` symbol binding (`ieee80211_raw_frame_sanity_check`).
