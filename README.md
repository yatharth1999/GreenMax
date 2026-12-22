<p align="center"><img src="assets/logo.png" width="160" alt="GreenMax logo"></p>

# GreenMax

A small macOS menu bar app that makes the green window button **maximize** a window, as on Windows, instead of sending it to full screen.

<p align="center"><img src="assets/demo.gif" width="800" alt="Animation: without GreenMax the green button takes over the whole screen; with GreenMax the window fills the screen, another app opens on top, and a second click restores it"></p>

## What it does

- **Click the green button:** the window fills the screen. The menu bar and Dock stay visible, and other apps can open on top.
- **Click it again:** the window returns to its previous size.
- **Shift-click it:** normal macOS full screen.
- **Swipe left or right with four fingers (experimental):** switch between maximized windows on the display under the pointer. With fewer than two maximized windows, macOS handles the swipe as usual.

You can turn the green button and swipe features on or off, and start GreenMax at login, from its menu bar icon.

## Install

Requires macOS 13 or later.

1. Download `GreenMax.zip` from [Releases](../../releases/latest), unzip it, and move `GreenMax.app` to your Applications folder.
2. Open it. The app isn't notarized by Apple, so macOS blocks it the first time. Go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. Turn on GreenMax in **System Settings → Privacy & Security → Accessibility**. It needs this to notice clicks on the green button and to resize windows.

After an update, macOS may ignore the old permission. Remove GreenMax from the Accessibility list, then open it again.

## Privacy

GreenMax has no network code and collects nothing. It reads clicks and trackpad gestures only to spot the green button and the four-finger swipe.

## Build it yourself

You need Apple's Command Line Tools (`xcode-select --install`).

```sh
./build.sh       # creates build/GreenMax.app and build/GreenMax.zip
./test.sh        # tests the swipe and window-order logic
```

## Known limits

- Developed on macOS 27 with Apple silicon. The Intel build is untested.
- Some apps limit their window size, so they may not fill the screen completely.
- The swipe relies on undocumented macOS event details and could stop working after a macOS update.

## License

[MIT](LICENSE): anyone can use, change and share it, including commercially.
