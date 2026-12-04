<div align="center">

<img src="art/keeplet.svg" alt="Keeplet logo" width="96">

# Keeplet

**Google Keep notes in a KDE Plasma 6 widget, on your panel or desktop.**

[![KDE Store](https://img.shields.io/badge/KDE_Store-get_Keeplet-1d99f3?logo=kde&logoColor=white)](https://store.kde.org/p/2379427/)
[![Release](https://img.shields.io/github/v/release/navrocky/keeplet)](https://github.com/navrocky/keeplet/releases)
[![CI](https://github.com/navrocky/keeplet/actions/workflows/ci.yml/badge.svg)](https://github.com/navrocky/keeplet/actions/workflows/ci.yml)
![Plasma 6](https://img.shields.io/badge/Plasma-6-1d99f3?logo=kdeplasma&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="art/screenshot-dark.png">
  <img src="art/screenshot.png" alt="Keeplet showing notes, checklists and labels" width="640">
</picture>

</div>

> [!WARNING]
> Keeplet uses Google Keep's private (unofficial) API. Google may change it at any time,
> and using it is against Google's Terms of Service. Use at your own risk.

## Features
- **Notes and checklists** — nested and multi-line items, drag to reorder, *Done* section,
  convert between text and list
- **Editor** — autosave, undo/redo, Keep colors and background pictures, pin, archive, trash
- **Organize** — create, rename and delete labels; drag notes onto labels, Archive or Trash, or into your own order
- **Several accounts** — Google Keep and local notebooks in one list; drag a note into another account
  to copy or move it
- **Search** and filtering by label and account
- **Links** — clickable web, e-mail and phone links, page previews on hover
- **Offline** — notes are cached; edits are synced when the connection is back
- **Plasma integration** — light and dark themes, keyboard shortcuts, KWallet, update notices
- **Languages** — English, Deutsch, Español, Français, Русский

Images in notes are view only.

## Install
**From the KDE Store:** right-click the panel or desktop → *Add Widgets…* → *Get New Widgets…* →
*Download New Plasma Widgets* → search for **Keeplet** → *Install*.

**From a file:** download `keeplet-X.Y.Z.plasmoid` from
[Releases](https://github.com/navrocky/keeplet/releases), then:
```sh
kpackagetool6 -t Plasma/Applet -i keeplet-X.Y.Z.plasmoid
```
Then add it: right-click the panel or desktop → *Add Widgets…* → *Keeplet*.

**Requirements:** KDE Plasma 6 and the Qt module QtQuick.LocalStorage. Some distributions ship it separately
(the widget tells you when it is missing):
```sh
sudo apt install qml6-module-qtquick-localstorage   # Kubuntu, Ubuntu, Debian, KDE neon
sudo zypper install qt6-declarative-imports         # openSUSE
sudo dnf install qt6-qtdeclarative                  # Fedora
sudo pacman -S qt6-declarative                      # Arch Linux
```
Then log out and back in.
QtWebEngine is optional: it enables signing in inside the widget and link previews.

**Updates:** the widget tells you when a new version is out; it starts after Plasma is restarted or on the
next login.

## Sign in
Click the Keeplet icon and choose **Sign in with Google**. A Google window opens; Keeplet never sees your
password, only a one-time token.

<details>
<summary>Without QtWebEngine: paste the token manually</summary>

1. Open <https://accounts.google.com/EmbeddedSetup> in a desktop browser and sign in.
   Continue until the page stops loading or shows an error — that's expected.
2. Open developer tools (`F12`) → **Application** (Chrome) or **Storage** (Firefox) → **Cookies** →
   `https://accounts.google.com`.
3. Copy the value of the **`oauth_token`** cookie (starts with `oauth2_4/`).
4. In Keeplet choose **Enter token manually**, enter your Google e-mail, paste the token and click **Sign In**.

The token works only once.
</details>

Keeplet exchanges the token for a long-lived key that **gives full access to your Google account**. It is
stored in KWallet; if KWallet is disabled, it is stored [unencrypted in your home directory](docs/auth.md#storing-the-master-token).
You can revoke access in your Google account → *Security* → *Your devices*.

**No Google account?** Add an account of the type **Local notes**: no sign-in, the notes stay on this computer
(unencrypted, no backup or export yet).

## Use
- Click a note to open it; changes are saved automatically.
- **+** creates a note or a list.
- Pick a group on the left: all notes, a label, Archive or Trash.
- Hold a note to drag it: onto a label, onto another account, or between notes.
- Right-click a note for more actions.
- Menu ☰ → **Settings…** — accounts, language, sync interval, shortcuts and more.

| Shortcut | Action |
|---|---|
| `Ctrl+N` | New note (can be changed) |
| `Ctrl+Shift+N` | New list (can be changed) |
| `Ctrl+Z` / `Ctrl+Shift+Z` | Undo / redo in the open note |
| `Ctrl`+click | Open a link in the editor |

You can also set a global shortcut that shows the widget. Full guide: [docs/usage.md](docs/usage.md).

## Privacy
- Keeplet talks to the services of your accounts, loads note background pictures from Google, and checks
  store.kde.org once a day for a new version (can be turned off).
- Anonymous usage statistics (features used, error codes, widget version and language — never note contents,
  labels or account details) are sent to Google Analytics only if you agree.
  Details: [docs/analytics.md](docs/analytics.md).
- Link previews load the page of the link you point at, signed in if you signed in to that site for previews.
  They can be turned off.

## Uninstall
Right-click the widget → *Remove*, then:
```sh
kpackagetool6 -t Plasma/Applet -r io.github.navrocky.keeplet
```
If you used KWallet, also delete the `Keeplet` folder in KWalletManager.

## Contributing
See [docs/development.md](docs/development.md) and [docs/architecture.md](docs/architecture.md).

## Credits
Keep protocol and authentication are based on [gkeepapi](https://github.com/kiwiz/gkeepapi)
and [gpsoauth](https://github.com/simon-weber/gpsoauth) (both MIT).

## License
[MIT](LICENSE)
