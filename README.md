# Finder Toolbar: New Text File

A small button for the Finder toolbar. Click it and an empty `untitled.txt` appears in the folder you are looking at, already selected with its name ready to edit.

- If `untitled.txt` already exists, it uses `untitled 2.txt`, `untitled 3.txt`, and so on.
- The button icon is drawn to match the Finder toolbar's own buttons, and switches between Light and Dark Mode.

It is a plain AppleScript app, built on your Mac from the source in this repository.

## Requirements

- macOS (made and tested on macOS 26 Tahoe and later)
- For the toolbar icon: Xcode Command Line Tools (`xcode-select --install`). Without them the app still works, with the default AppleScript icon.

## Install

```sh
git clone https://github.com/okjune/finder-toolbar-new-file.git
cd finder-toolbar-new-file
./build.sh
```

This builds `New Text File.app`, installs it in `/Applications`, gives it its toolbar icon and starts a small helper that switches the icon between Light and Dark Mode (see [About the icon](#about-the-icon)).

Then add it to the Finder toolbar: open `/Applications` in Finder, hold **⌘ Command** and drag **New Text File** into the toolbar.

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
| `src/NewTextFile.applescript` | The script the app runs |
| `build.sh` | Compiles the app, sets its name and bundle ID, signs it locally, installs it and sets the icon |
| `icon/make_icon.swift` | Draws the Light and Dark Mode icons (`build/light.icns`, `build/dark.icns`) from the SF Symbol `square.and.pencil` |
| `icon/apply_icon.sh` | Sets an `.icns` as the app's custom icon without touching its code signature |
| `icon/watch_appearance.swift` | The icon helper: puts in the icon that matches Light or Dark Mode |

## About the icon

Apps dragged into the Finder toolbar are shown with their own icon, so the icon is made to look like a toolbar glyph: the SF Symbol `square.and.pencil`, glyph only, sized and weighted like the neighbouring buttons, black in Light Mode and white in Dark Mode.

Finder ignores the Dark Mode images inside an app's custom icon, and it only re-reads a changed custom icon after showing the app without one for a moment. So `build.sh` installs two identical copies of the app, one with the black icon and one with the white icon, plus a small helper:

- `/Applications/New Text File.app`: the copy the toolbar button opens.
- `~/Library/Application Support/New Text File/spare.noindex/New Text File.app`: the copy with the other icon. The `.noindex` folder keeps it out of Spotlight, so Spotlight shows only one New Text File.
- `~/Library/Application Support/New Text File/watch_appearance`: the helper. Its log is `helper.log` in the same folder.
- `~/Library/LaunchAgents/io.github.okjune.NewTextFile.appearance.plist`: starts the helper at login.

When the appearance changes, including the automatic switch at sunset and sunrise, the helper swaps the two copies in one atomic rename. The toolbar shows the new icon at once, with no other icon in between. The helper does nothing else.

The icons are generated on your Mac from the SF Symbols installed with macOS; the repository contains no Apple artwork. SF Symbols are subject to Apple's license, so keep the generated icons for your own use.

Finder draws its built-in buttons inside rounded "glass" backgrounds; it does not do that for apps in the toolbar, so this button has no background.

## License

[MIT](LICENSE). This covers the code in this repository, not the SF Symbols the icon is drawn from (see above).
