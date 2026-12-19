<div align="center">

<img src="docs/glide.png" width="96" height="96" alt="">

# Glide

<strong>Switch windows on your Mac with ⌥ Tab.</strong><br>
Pick the right window by its preview, even when several belong to the same app.

[**↓ Download for Mac**](https://github.com/VensanDrot/Glide/releases/download/v1.13/Glide-1.13-arm64.dmg) &nbsp; · &nbsp; [Homebrew](#homebrew) &nbsp; · &nbsp; [Build from source](#build-and-run)

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/glide-still.png">
  <img src="docs/glide-demo.gif" width="100%" alt="Glide cycles forward from Messages to Notes with Option-Tab, moves back to Maps with Shift-Option-Tab, then opens Maps on release.">
</picture>

<sub>Illustrated demo with sample windows &nbsp; · &nbsp; <a href="docs/glide-still.png">Still image</a></sub>

</div>

## Install

**Apple silicon &nbsp; · &nbsp; macOS 14 or later &nbsp; · &nbsp; [v1.13 release notes and checksum](https://github.com/VensanDrot/Glide/releases/tag/v1.13)**

[Download the DMG](https://github.com/VensanDrot/Glide/releases/download/v1.13/Glide-1.13-arm64.dmg), drag **Glide** into **Applications**, then eject the disk image. Open Glide and hold <kbd>⌥</kbd> while tapping <kbd>Tab</kbd>. Release <kbd>⌥</kbd> to switch.

> [!IMPORTANT]
> The DMG and Homebrew cask contain the same ad hoc signed app. Apple hasn't notarized this build, so macOS may block it. You can [build it locally](#build-and-run).

### Homebrew

Use Glide’s own [Homebrew tap](https://docs.brew.sh/Taps) as an alternative to the DMG. Review the [cask](Casks/glide-switcher.rb) before [trusting it](https://docs.brew.sh/Tap-Trust). Skip the second command if your version of Homebrew predates `brew trust`.

```sh
brew tap vensandrot/glide https://github.com/VensanDrot/Glide.git
brew trust --cask vensandrot/glide/glide-switcher
brew install --cask vensandrot/glide/glide-switcher
```

## Set up your switcher

Open the **stacked layers** icon in the menu bar to change settings. Glide starts in app mode, which needs no special permissions.

| What you want | Where to find it |
| --- | --- |
| Switch between two windows of the same app | **Privacy → Use individual windows** |
| See window previews | **Appearance → Thumbnails** and **Privacy → Load window snapshots** |
| Take over <kbd>⌘</kbd> <kbd>Tab</kbd> | **Controls → Switch forward → ⌘ Tab** |
| Include minimized windows or other Spaces | Turn off **Windows → Show only visible windows**, then choose what to include |
| Keep selection on the keyboard | Turn off **Actions → Select windows on hover** |

Choose icons, thumbnails or a list. Large groups scroll in one continuous grid. Glide uses native glass on macOS 26 and later and a blurred background on earlier versions. Animations respect Reduce Motion.

## Keyboard shortcuts

| While the switcher is open | Action |
| --- | --- |
| <kbd>Tab</kbd> or <kbd>Shift</kbd> <kbd>Tab</kbd> | Cycle forward or backward |
| <kbd>←</kbd> <kbd>↑</kbd> <kbd>↓</kbd> <kbd>→</kbd> | Move through the grid |
| Release the modifier, press <kbd>Return</kbd> or click | Open the selection |
| <kbd>Esc</kbd> | Cancel |
| <kbd>M</kbd> or <kbd>W</kbd> | Minimize or close the selected window |
| <kbd>H</kbd> or <kbd>Q</kbd> | Hide or quit the selected app |

You can disable individual action keys and toolbar buttons in **Actions**. Glide requests a normal quit so apps can prompt you to save.

## Access and privacy

Glide runs locally. It has no account, analytics, updater or network requests. The build does not enforce network isolation at the OS level.

- **Window control** lets Glide list and focus individual windows. Replacing ⌘ Tab also uses a system-wide keyboard filter. Glide doesn't record keystrokes. Review the scope of macOS’s permission prompt carefully, as it can grant broad control over other apps.
- **Screen Recording** lets Glide capture still previews. It doesn't record audio or continuously capture your desktop. The optional memory cache holds up to 24 thumbnails for 30 seconds. Launch preloading is off by default.
- **App exclusions** skip window queries and preview requests for excluded apps. macOS may still include their metadata when listing available windows.

[How permissions, shortcut recovery and caching work](docs/DETAILS.md#access-and-privacy)

## Build and run

Use Xcode with the macOS 26 SDK or newer on an Apple silicon Mac.

```sh
git clone https://github.com/VensanDrot/Glide.git
cd Glide
./build.sh
./verify.sh
open .build/Glide.app
```

The default build uses an ad hoc signature. If you have an Apple Development identity, use `GLIDE_SIGN_IDENTITY="Apple Development:" ./build.sh` for a consistent signature across rebuilds. Quit Glide before replacing a running build.

[Testing and packaging](docs/DETAILS.md#verify-and-test) · [Report an issue](https://github.com/VensanDrot/Glide/issues)

## Credits and license

Glide uses SwiftUI, AppKit and ScreenCaptureKit, with a small C helper for shortcut recovery. The glass background, switcher motion and shortcut handling were adapted from AltSwitch.

[MIT License](LICENSE) © 2026 VensanDrot
