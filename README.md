# Touch

A small button for the Finder toolbar that creates a new text file, named after the Unix `touch` command. Click it and an empty `untitled.txt` appears in the folder you are looking at, already selected with its name ready to edit.

- If `untitled.txt` already exists, it uses `untitled 2.txt`, `untitled 3.txt`, and so on.
- The button icon is drawn to match the Finder toolbar's own buttons, and switches between Light and Dark Mode.

It is a plain AppleScript app, built on your Mac from the source in this repository.

## Requirements

- macOS (made and tested on macOS 26 Tahoe and later)
- For the toolbar icon: Xcode Command Line Tools (`xcode-select --install`). Without them the app still works, with the default AppleScript icon.

## Install

```sh
git clone https://github.com/okjune/Touch.git
cd Touch
./build.sh
```

This builds `Touch.app`, installs it in `/Applications`, gives it its toolbar icon and starts a small helper that switches the icon between Light and Dark Mode (see [About the icon](#about-the-icon)).

Then add it to the Finder toolbar: open `/Applications` in Finder, hold **⌘ Command** and drag **Touch** into the toolbar.

## First run

macOS asks for two permissions the first time you click the button:

1. **Control Finder** (Automation): to create the file in the current folder.
2. **Accessibility** (System Settings → Privacy & Security → Accessibility): to press Return so you can rename the file right away.

If you deny Accessibility, the file is still created; you just have to press Return yourself to rename it.

## Update

```sh
git pull
./build.sh
```

The toolbar button keeps working. macOS may ask for the permissions again because the app was rebuilt.

## Uninstall

```sh
./build.sh --uninstall
```

This removes the app and the icon helper. Then hold ⌘ and drag the button out of the Finder toolbar.

## Files

| Path | What it is |
|---|---|
| `src/Touch.applescript` | The script the app runs |
| `build.sh` | Compiles the app, sets its name and bundle ID, signs it locally, installs it and sets the icon |
| `icon/make_icon.swift` | Draws the Light and Dark Mode icons (`build/light.icns`, `build/dark.icns`) from the SF Symbol `square.and.pencil` |
| `icon/watch_appearance.swift` | The icon helper: puts on the icon that matches Light or Dark Mode, without touching the app's code signature |

## About the icon

Apps dragged into the Finder toolbar are shown with their own icon, so the icon is made to look like a toolbar glyph: the SF Symbol `square.and.pencil`, glyph only, sized and weighted like the neighbouring buttons, black in Light Mode and white in Dark Mode.

Finder ignores the Dark Mode images inside an app's custom icon, so `build.sh` installs two icons and a small helper that puts on the matching one:

- `~/Library/Application Support/Touch/`: `light.icon` and `dark.icon` (ready-made custom icon files) and the helper `watch_appearance`. Its log is `helper.log` in the same folder.
- `~/Library/LaunchAgents/io.github.okjune.Touch.appearance.plist`: starts the helper at login.

The helper sets the matching icon when it starts and as soon as the appearance changes, including the automatic switch at sunset and sunrise. It does nothing else.

Finder redraws a changed custom icon only after it has seen the app without one, so the button briefly (a fraction of a second) shows the default AppleScript icon while it switches, and the new icon arrives just after the rest of the window has changed. Swapping in a second copy of the app avoided that, but open Finder windows keep the toolbar button tied to the app they first found, so they lost track of it after a swap.

The icons are generated on your Mac from the SF Symbols installed with macOS; the repository contains no Apple artwork. SF Symbols are subject to Apple's license, so keep the generated icons for your own use.

Finder draws its built-in buttons inside rounded "glass" backgrounds; it does not do that for apps in the toolbar, so this button has no background.

## License

[MIT](LICENSE). This covers the code in this repository, not the SF Symbols the icon is drawn from (see above).
