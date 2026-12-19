# Glide

Glide is a native macOS window switcher for Apple silicon. Press **⌥ Tab** to cycle through apps or individual windows. Choose a thumbnail grid, icons or a list, and optionally let Glide handle **⌘ Tab**.

Built with Swift, SwiftUI, AppKit and ScreenCaptureKit. A small C helper restores system shortcuts when Glide exits. No package manager, account or online service is required.

## Install

**Apple silicon · macOS 14 or later**

[Download Glide 1.13 for Mac](https://github.com/VensanDrot/Glide/releases/download/v1.13/Glide-1.13-arm64.dmg) · [Release notes and SHA-256 checksum](https://github.com/VensanDrot/Glide/releases/tag/v1.13)

Open the DMG, drag **Glide** to **Applications**, then eject the disk image. Open Glide and press **⌥ Tab**. The stacked layers icon in the menu bar opens Settings.

> The DMG and Homebrew cask contain the same ad hoc signed app. It is not notarized by Apple, so macOS may block it. You can [build from source](#build-and-run) instead. Review [access and privacy](#access-and-privacy) before granting optional permissions.

### Homebrew

Use the project’s own [third-party tap](https://docs.brew.sh/Taps). Choose either this method or the DMG to avoid duplicate copies. Review the [cask](Casks/glide-switcher.rb) before [trusting it](https://docs.brew.sh/Tap-Trust). The trust command applies only to Glide. Skip that line on older Homebrew versions without the trust command.

```sh
brew tap vensandrot/glide https://github.com/VensanDrot/Glide.git
brew trust --cask vensandrot/glide/glide-switcher
brew install --cask vensandrot/glide/glide-switcher
```

## Build and run

Use an Apple silicon Mac running macOS 14 or later. Building requires Xcode with the macOS 26 SDK or newer for the native glass APIs. Earlier supported macOS versions use a blurred background.

```sh
git clone https://github.com/VensanDrot/Glide.git
cd Glide
./build.sh
./verify.sh
open .build/Glide.app
```

The default build uses an ad hoc signature. Rebuilding may require granting permissions again. If you have an Apple Development identity, use `GLIDE_SIGN_IDENTITY="Apple Development:" ./build.sh` to keep the signature consistent. Quit Glide before replacing a running build. For regular use, move `.build/Glide.app` to Applications before granting permissions or enabling login startup.

## First switch

Open Glide.app. On first launch, Appearance shows a sample switcher. Use the stacked layers menu bar icon to return to settings or quit. If another switcher uses Option–Tab, quit it or pick a different shortcut in Controls. Start with app switching. For per-window switching, enable **Use individual windows** in Privacy. For previews, select **Thumbnails** in Appearance and **Load window snapshots** in Privacy.

Hold Option and tap Tab. Repeat to cycle, add Shift to reverse, or use arrow keys. Release Option to switch. Return or a click selects immediately. Escape cancels. Control–Tab and Control–Option–Tab are alternatives. Recent app order starts when Glide launches. The display, layout, size, accent, motion, app filters and login behavior are configurable.

## Access and privacy

* App mode uses NSWorkspace for regular running apps, icons and recent activations. Only process IDs are kept for ordering, in memory. The three standard modes register two specific Carbon shortcuts. While the panel is open, Glide checks modifier state and handles local navigation keys.
* Controls → Switch forward → ⌘ Tab replaces the system switcher while Glide runs. This opt-in mode uses a session-wide keyboard event tap. It receives key-down, key-up and modifier-change events. It consumes Command–Tab and Shift–Command–Tab presses and their Tab releases. Releasing Command commits the selection. It runs on a dedicated thread and never converts keys to text or records them. Glide rechecks the filter on wake and retries after failure. If setup fails, the previous standard shortcut remains available. Secure keyboard input can prevent interception.
* Once the filter is ready, the signed Contents/Helpers/GlideShortcutGuard (Tools/ShortcutGuard.c) checks that symbolic shortcuts 1 and 2 match the expected keys and modifiers. It temporarily suspends the native bindings using private macOS APIs CGSGetSymbolicHotKeyValue, CGSIsSymbolicHotKeyEnabled and CGSSetSymbolicHotKeyEnabled without writing shortcut preferences. These APIs can change. Unsupported or remapped bindings trigger fallback. The helper receives only lifecycle commands through a pipe and has no network or keyboard access in its code. Switching away, quitting or losing the parent process closes the pipe and restores the matching shortcuts it disabled. Force-killing both processes together could leave shortcuts disabled until you sign out and back in.
* Individual windows require enabling the option and granting window control. On macOS 27.3 the full System & App Protection Override grants extensive authority, including access to private data and actions in signed-in apps. Review the scope before choosing it. Limiting control to specific apps may prevent global switching. This powerful permission can control other apps. Glide queries accessible windows, titles and minimized state on invocation, then raises the selected window. Exclusions are applied before these queries. Unresponsive apps are omitted in visible-only mode and otherwise fall back to an app entry after 120 ms. Windows follow recent focus, then front-to-back order, unless sorted alphabetically. With visible-only mode off, minimized and offscreen windows can follow. Other Spaces and full-screen transitions can vary by app.
* For still previews, choose Thumbnails, enable Load window snapshots, and allow Screen Recording. ScreenCaptureKit enumerates on-screen window metadata, which may include excluded apps. Glide uses the frontmost eligible on-screen window for each included app in app mode. Individual windows match by owning process and window ID using the private _AXUIElementGetWindow API when available. A unique process and title match is the fallback if the API is unavailable. Appearance uses illustrations by default. Preview my windows captures up to three app snapshots on demand and releases them when settings lose focus or you leave the pane. Missing or ambiguous matches use icons. Titles can change and are not unique identifiers. Leave snapshots off for sensitive work. No audio or continuous recording is requested. Privacy → Reuse window previews in memory for 30 seconds is on by default for individual windows. It keeps up to 24 thumbnails in RAM after dismissal, never on disk. On reopen, visible windows with matching process, window ID and title hash can briefly show older content while fresh captures arrive. Privacy → Preload visible previews once at launch is optional and off by default. With both permissions, thumbnail mode, individual windows, snapshots and reuse enabled, Glide can request a single batch of up to 24 eligible visible window images at launch, before any shortcut. It honors exclusions and uses the same 30-second cache. There is no periodic capture. Turn reuse off to release snapshots after dismissal and pending work completes.
* Preferences, including exclusions, use standard UserDefaults. Login registration uses Apple's SMAppService only when toggled. To revoke access, remove Glide in System Settings → Privacy & Security. Turning a feature off does not revoke a macOS grant.
* No third-party packages, analytics, ads, network requests or remote code loading are implemented. The only external URLs open macOS privacy settings. The build uses the hardened runtime without notarization or App Sandbox restrictions. There is no OS-enforced network block. The source and import checks do not constitute an independent security audit.

## Package a DMG

Run `./package.sh` to build a fresh ad hoc signed app, verify it and create the compressed DMG and checksum in `.build/`. The release workflow publishes these files when a version tag matches the version in `Info.plist`. Update the cask checksum from the published DMG after each release.

## Verify and test

`./verify.sh` verifies signatures, lists linked libraries, checks selected imports and prints SHA-256 hashes of the app and shortcut helper.

Run these commands from the repository root for the layout, hover, shortcut and transition checks. The tests display sample windows and write local review images inside the ignored `.build` directory.

```sh
DEST=.build/review/Glide.app MODE="-Onone -DREVIEW" ./build.sh
.build/review/Glide.app/Contents/MacOS/Glide --review
.build/review/Glide.app/Contents/MacOS/Glide --review -motion NO
```

Settings.swift and Switcher.swift contain the interface. State.swift holds preferences, main.swift manages the panel and shortcuts, and Windows.swift contains the Accessibility and screenshot code. Review.swift is compiled only for testing.

## Window filters and actions

Use Show Only Visible Windows in the menu bar or Windows settings to switch between the current Space and your custom filters. The four extra switches keep their saved choices when the visible-only override is on. Minimized windows and hidden apps follow their own switches. Apps without windows appear as icons. Windows on other Spaces depend on which windows macOS exposes. System desktop surfaces and duplicate IDs stay excluded. Alphabetical sorting takes precedence over recent-window order.

Actions lets you control the hover behavior, toolbar and action keys. Each action has independent button and shortcut switches. The two master switches preserve the individual choices. In Controls, Also switch with ⌥ Tab can release the secondary shortcut when ⌘ Tab is active.

## Window switching

Under Windows, Show only visible windows is on by default. The switcher matches normal on-screen, nontransparent windows at least 60 points wide and tall to accessible window IDs. It skips the desktop, duplicates, background apps without windows and offscreen windows. Turn it off to restore the include-hidden and include-minimized switches. The filter applies in individual window mode with window-control access.

Move the pointer inside a tile to select it, or turn off Select windows on hover. Gaps and the outer three points of each tile preserve selection. Hover leaves scroll position alone. Glide uses native regular glass on macOS 26 and later and a blurred HUD background on earlier systems. The selected tile has minimize, quit and close buttons when applicable. With the switcher open, W requests a normal window close, M minimizes, H hides the app, and Q requests a normal quit. Glide never force-quits. Apps can decline a request or prompt to save. Reopen the switcher to refresh the list if a request is canceled.

With Replace ⌘ Tab enabled, ⌥ Tab also works by default. The menu bar toggle switches between replacement mode and your previous standard shortcut. In individual-window mode Glide tracks the front app’s window focus changes to maintain a bounded, in-memory list of window IDs.


Show Switcher in settings or the menu bar opens the panel until you choose a target, cancel with Escape, or move focus away. The shortcut still commits on modifier release. macOS 27.3 uses System & App Protection Override for ordinary apps requesting Accessibility APIs. See https://developer.apple.com/news/?id=oqng0zjk for the change.

The switcher prioritizes the focused window and requests minimized state and title together. Each switch overlaps ScreenCaptureKit discovery with window enumeration. Snapshot work starts before panel layout for grids that fit, including for quick taps. Glide prioritizes the selection and runs up to eight captures concurrently for visible rows, at up to 360 × 228 pixels each. With no matching cached previews, the panel can wait up to 80 ms for the first thumbnail while keyboard handling stays active. Scrolling drops offscreen snapshots and cancels pending work. Hidden and minimized windows use icons. The switcher responds to modifier changes and uses a fallback check every 80 ms only while open.

Icons and thumbnails use a centered grid. Tab moves through every item, Shift–Tab reverses, and Up and Down move between rows. Large sets scroll vertically within one continuous view.

Appearance → Animate transitions controls the AltSwitch-style spring entrance, 240 ms content fade, 260 ms selection slide and 140 ms exit fade. macOS Reduce Motion disables these transitions. Selection takes effect immediately on release, without waiting for dismissal.

## Credits

The glass background, switcher motion and shortcut handling were adapted from AltSwitch.

## License

Glide is available under the [MIT License](LICENSE).
