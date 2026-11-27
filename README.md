# fix-kbd-backlight

A lightweight, zero-dependency macOS background `LaunchAgent` (written in Swift) that automatically recovers your MacBook keyboard backlight if it gets stuck muted (`KeyboardBacklightMuted = 1` / `KeyboardCurveY1 = 0`) in low light.

## Why this happens

Some third-party utilities that connect to macOS's `CoreBrightness` / `corebrightnessd` (for example, AirBuddy 3.2 beta's `AirBuddyHelper` / `ACCoreBrightnessClient`) read the keyboard backlight level on startup and write it back via `setBrightness:forKeyboard:`.

If that helper starts while the keyboard backlight is off (such as during logout/shutdown `Tear Down` or after idle dimming), it writes `0` back to `corebrightnessd`, which persists:
- `KeyboardBacklightMuted = 1`
- `KeyboardBacklightManualBrightness = 0`
- `KeyboardCurveY1 = 0` (the 0-lux dark-room target on the auto-brightness curve)

On the next boot or wake in a dark room, macOS sees `0 lux -> 0 nits` and leaves the keyboard completely unlit until you manually drag the brightness slider back up.

## How `fix-kbd-backlight` works

`fix-kbd-backlight` runs silently in the background (~0% CPU while idle) and listens for:
- Login (`+5s` and `+15s` checks)
- System wake (`NSWorkspace.didWakeNotification`)
- Display wake (`NSWorkspace.screensDidWakeNotification`)
- Session active (`NSWorkspace.sessionDidBecomeActiveNotification`)
- Screen unlock (`com.apple.screenIsUnlocked`)

When triggered, it queries macOS's `KeyboardBrightnessClient` and **only** restores brightness (default: `50%`) if **all** of the following are true:
1. Auto-brightness in low light is enabled (`isAutoBrightnessEnabledForKeyboard == true`)
2. Ambient light is **not** bright enough to turn off the backlight (`isBacklightSaturatedOnKeyboard == false`)
3. Backlight is not suppressed or idle-dimmed (`isBacklightSuppressedOnKeyboard == false` and `isBacklightDimmedOnKeyboard == false`)
4. Current brightness is `<= 0.001` (muted/zeroed)

Once un-muted, macOS's native ambient light auto-brightness takes over normally.

## Requirements

- macOS on a MacBook with a built-in backlit keyboard
- Xcode Command Line Tools (`swiftc`)

## Install

```bash
chmod +x install.sh uninstall.sh
./install.sh
```

Check the log:
```bash
cat ~/Library/Logs/fix-kbd-backlight.log
```

Run a one-off diagnostic check:
```bash
~/Library/Application\ Support/FixKeyboardBacklight/fix-kbd-backlight --once
```

## Uninstall

```bash
./uninstall.sh
```

## License

MIT
