# Touch

A small button for the Finder toolbar that creates a new text file, named after the Unix `touch` command. Click it and an empty `untitled.txt` appears in the folder you are looking at, already selected with its name ready to edit.

![Clicking Touch in the Finder toolbar creates untitled.txt, ready to be renamed](docs/demo.gif)

- If `untitled.txt` already exists, it uses `untitled 2.txt`, `untitled 3.txt`, and so on.
- The button icon is drawn to match the Finder toolbar's own buttons, and switches between Light and Dark Mode.

It is a plain AppleScript app with a small helper for the icon.

## Requirements

macOS 11 or later, on Apple silicon or Intel. Made and tested on macOS 26 Tahoe and later.

## Install

Paste this into Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/okjune/Touch/main/install.sh | zsh
```

It downloads the app from the [latest release](https://github.com/okjune/Touch/releases/latest), puts it in Applications and opens a Finder window with **Touch** selected. Nothing is compiled, so you don't need Xcode.

Then, in that Finder window, hold **⌘ Command** and drag **Touch** into the toolbar.

![Holding ⌘ and dragging Touch.app from a Finder window into its toolbar](docs/drag.gif)

<details>
<summary>Without Terminal</summary>

1. Download `Touch.zip` from the [latest release](https://github.com/okjune/Touch/releases/latest) and open it.
2. Move **Touch** into your Applications folder.
3. Open it. macOS stops it the first time, because the app is signed with its own certificate rather than notarized by Apple: click **Done**, then go to **System Settings → Privacy & Security**, scroll down to "Touch was blocked…", and click **Open Anyway**.
4. Touch sets itself up and tells you to hold **⌘ Command** and drag it into the Finder toolbar.

</details>

## First click

macOS asks for two permissions the first time you click the button:

1. **Control Finder** (Automation): to create the file in the current folder.
2. **Accessibility** (System Settings → Privacy & Security → Accessibility, called **Device Control and Data Access** in newer macOS): to press Return so you can rename the file right away.

If you deny Accessibility, the file is still created; you just have to press Return yourself to rename it. Touch then explains how to turn the permission on, with a **Don't Ask Again** button.

## Update

Run the install command again. The toolbar button and the permissions you gave keep working: every release is signed with the same certificate, so macOS knows it as the same app.

Coming from version 2.2 or earlier (signed differently): if renaming stops working, remove Touch with **−** in **System Settings → Privacy & Security → Accessibility** (or **Device Control and Data Access**), then click the button again and allow it.

## Uninstall

```sh
/Applications/Touch.app/Contents/Resources/setup.sh --uninstall
```

(`~/Applications/Touch.app/...` if your account could not write to `/Applications` and the installer put it there.) This stops the icon helper and deletes the app. Then hold ⌘ and drag the button out of the Finder toolbar.

## Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/okjune/Touch.git
cd Touch
./build.sh             # build and install in /Applications
./build.sh --release   # or: build dist/Touch.zip, the file attached to a release
```

Releases are signed with a self-signed code signing certificate named "June" that lives in the maintainer's keychain. Without it, `build.sh` signs ad hoc, and macOS asks for the permissions again after every build. To sign with your own certificate, set `TOUCH_SIGN_IDENTITY` to its name.

## Files

| Path | What it is |
|---|---|
| `src/Touch.applescript` | The script the app runs; the first time, it sets the app up instead |
| `src/setup.sh` | Ships inside the app: starts the icon helper (`--check`, `--uninstall`) |
| `icon/watch_appearance.swift` | The icon helper: draws the icons and puts on the one that matches Light or Dark Mode |
| `install.sh` | The one-line installer: downloads the latest release and runs `setup.sh` |
| `build.sh` | Builds the app (and the release zip), signs it, and installs it |

## About the icon

Apps dragged into the Finder toolbar are shown with their own icon, so the icon is made to look like a toolbar glyph: the SF Symbol `square.and.pencil`, glyph only, sized and weighted like the neighbouring buttons, black in Light Mode and white in Dark Mode.

Finder ignores the Dark Mode images inside an app's custom icon, so a small helper puts on the matching one:

- `Touch.app/Contents/Helpers/watch_appearance`: the helper. It draws both icons when it starts, sets the matching one, and switches as soon as the appearance changes, including the automatic switch at sunset and sunrise. It does nothing else. Its log is `~/Library/Logs/Touch.log`.
- `~/Library/LaunchAgents/io.github.okjune.Touch.appearance.plist`: starts the helper at login. `setup.sh` writes it.

Finder redraws a changed custom icon only after it has seen the app without one, so the button briefly (about a third of a second) shows the default AppleScript icon while it switches. Swapping in a second copy of the app avoided that, but open Finder windows keep the toolbar button tied to the app they first found, so they lost track of it after a swap.

The icons are drawn on your Mac from the SF Symbols installed with macOS; neither the repository nor the release contains Apple artwork. SF Symbols are subject to Apple's license.

Finder draws its built-in buttons inside rounded "glass" backgrounds; it does not do that for apps in the toolbar, so this button has no background.

## License

[MIT](LICENSE). This covers the code in this repository, not the SF Symbols the icon is drawn from (see above).
