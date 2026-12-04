# Plasmoid package

```
package/
├── metadata.json                  KPackage metadata; Version is stamped by the build
└── contents/
    ├── code/                      Model: pure JS (.pragma library), no UI
    │   ├── core/                  notes.js, workspace.js, errors.js, util.js, migration.js, updates.js
    │   └── providers/             contract.js, registry.js, fake.js, keep/{index,gauth,keepapi,nodes}.js
    ├── ui/
    │   ├── main.qml               PlasmoidItem: wires services and ViewModels, picks the View
    │   ├── viewmodel/             AccountsViewModel, NotesViewModel, NoteEditorViewModel, UpdateViewModel (no visuals)
    │   ├── views/                 SignInView, MissingStorageView, NotesRoot (navigation), NotesScreen, LabelRail, NoteScreen (editor),
    │   │                          NoteCard, ColorPicker, keepColors.js (layout + bindings)
    │   ├── i18n/                  Translator.qml, translate.js and the catalogs de.js, es.js, fr.js, ru.js
    │   ├── services/              LocalDb (+ LocalDbSqlite), SecretStore, AccountsService, NotesCache, PictureCache, BrowserSignIn, UpdateCheck
    │   └── configGeneral.qml      settings page
    └── config/                    main.xml (KConfigXT schema), config.qml (config pages)
```

Plugin id: `io.github.navrocky.keeplet` (the `org.kde.*` namespace is reserved for KDE projects).

## Conventions
- Only modules shipped with Plasma 6 / Qt 6 / Kirigami. No compiled plugins. Distributions split Qt's QML modules into
  packages: load an optional one through `Qt.createComponent` of the single file that imports it (see `LocalDb`,
  `BrowserSignIn`, `LinkPreview`, `LinkSignInWindow`).
- HTTP via `XMLHttpRequest`; JSON in/out. Don't use `Content-Type` charset tricks: Qt appends `;charset=UTF-8`.
- D-Bus via `org.kde.plasma.workspace.dbus` (see [auth.md](auth.md) for its quirks).
- MVVM layering rules are in [architecture.md](architecture.md): `tr.i18n()` only in Views; ViewModels
  report errors as codes; dependencies are injected as `var` properties so tests can fake them.
- ViewModel tests import the `viewmodel/` directory but must not pull in `services/` (they need
  D-Bus / LocalStorage modules that the build image doesn't have).
- Accounts and secrets are global (see [decisions/0002-accounts-and-storage.md](decisions/0002-accounts-and-storage.md));
  `config/main.xml` keeps only per-instance data plus the legacy single-account keys read once by the migration.
  Don't declare legacy keys as `cfg_*` in config pages: the dialog writes every declared `cfg_*` back on Apply.
- Properties are assigned in arbitrary order when an object is created: don't call a method that needs an injected
  dependency from `onXxxChanged` of another property; use `Component.onCompleted`.
- Don't name a property the same as the id you bind it to (`Foo { auth: auth }` is a binding loop).

## Translations
- Languages: English (the source), German, French, Spanish, Russian. Setting `language` (General, per widget):
  `""` = automatic, else `en`/`de`/`fr`/`es`/`ru`. Automatic takes the first supported language of
  `Qt.locale().uiLanguages` (KDE's language list), else English.
- KDE's `i18n()` is not used: its catalogs follow only the system language. Every View file that shows text has
  `Translator { id: tr }` (`ui/i18n/`; `config.qml` holds it in a property) and calls `tr.i18n(text, args…)`,
  `tr.i18nc(context, text, args…)`, `tr.i18np(singular, plural, n, args…)` with the same meaning as KDE's
  (`%1`…`%9`; in `i18np` `%1` is `n`). `Translator` reads `Plasmoid.configuration.language` (outside a widget: `""`),
  and the functions read its `lang`, so bindings change language as soon as the setting is applied.
- Catalogs are `.pragma library` files `ui/i18n/<lang>.js`: `name` (in the language itself), `plural(n)` (index of
  the form) and `messages`: English text → translation; a plural → array of forms; with a context the key is
  `"context\u0004text"`. A missing translation shows the English text.
- `scripts/i18n-extract.pl` collects the strings (literal arguments of `tr.i18n*` in `package/**/*.qml`, literals
  joined with `+` included, plus the providers' `credentialFields` labels that `SignInView` translates) into
  `tests/i18n_strings.js`; the build fails when that file is out of date (`--check`). `tests/tst_translations.qml`
  requires every catalog to have every string, the right number of plural forms, the same `%N` placeholders and HTML
  tags, and no unused entries.
- Adding or changing a string: write it in English with `tr.i18n`, run `scripts/i18n-extract.pl`, add the
  translations to every catalog. A new language: a catalog file, an `.import` and entries in `CATALOGS`/`LANGUAGES`
  in `translate.js`, and its plural form count in `tst_translations.qml`.
- `metadata.json` has its own translated `Name`/`Description[<lang>]` (shown by Plasma in the system language).

## Performance notes
- `tests-ui/bench_checklist.qml` (run with `qmltestrunner6 -input tests-ui/bench_checklist.qml`, prints `BENCH` lines) times add/remove/toggle/flush on a 40-item list inside a 1500-note account (6000 nodes).
  Before/after: add item 46 -> 8 ms, remove 49 -> 3 ms, the save 0.8 s after the last change 275 -> 8 ms.
- After a local edit `NotesViewModel._afterWrite(a, noteId)` rebuilds only that note (`session.note`, `Nodes.buildNote`) instead of every note
  (`Nodes.buildNotes` costs ~120-170 ms for 6000 nodes); sync results and structural changes still rebuild everything.

## Storage is asynchronous
- Services (`LocalDb`, `NotesCache`, `AccountsService`, `SecretStore`) return **Promises**; nothing in a ViewModel may wait for
  storage. `LocalDb` queues operations and runs one per event-loop turn, coalesces writes to one key, answers a read of a key
  with a pending write from memory, and `drain()`s the queue when it is destroyed. `NotesViewModel` loads an account's cache,
  shows it, and only then starts the first sync; the cache snapshot is written after `cacheDelay` of quiet and flushed on destruction.
- SQLite itself still runs on the UI thread: `QtQuick.LocalStorage` has only a synchronous API and its module cannot be
  imported in a `WorkerScript` (checked on Qt 6.11). Measured cost of that: ~5 ms to write a 1.6 MB snapshot (5000 notes),
  `JSON.stringify` of it ~21 ms. If it ever matters, only `LocalDb` has to change.
- `QtQuick.LocalStorage` is a separate package on Debian/Ubuntu/Kubuntu (`qml6-module-qtquick-localstorage`, not installed
  by default; openSUSE: `qt6-declarative-imports`). Only `services/LocalDbSqlite.qml` imports it, and `LocalDb` loads it
  with `Qt.createComponent`: when it's missing, `LocalDb.available` is false, operations store nothing, and `main.qml` /
  the Accounts page show `MissingStorageView` with the install command instead of failing to load.
  The command is chosen for the distribution: `services/OsRelease.qml` reads `/etc/os-release` through Plasma5Support's
  `executable` engine (only `services/OsReleaseReader.qml` imports it, loaded with `Qt.createComponent`; XHR can't read
  `file://` in Qt 6), `code/core/distro.js` maps `ID`/`ID_LIKE` to a package (apt `qml6-module-qtquick-localstorage`,
  zypper `qt6-declarative-imports`, dnf `qt6-qtdeclarative`, pacman `qt6-declarative`). An unrecognized distribution
  gets a general instruction naming the module and the usual package names, without a command.
- Test doubles for services must return Promises too (see `tests/tst_accountsviewmodel.qml`); `tests-ui/tst_localdb.qml` runs the real `LocalDb`.

## Colors
- Providers list the color names they support in `capabilities.colors` (empty = none; the first entry is
  the "no color" default). Keep: `DEFAULT, RED, ORANGE, YELLOW, GREEN, TEAL, BLUE, CERULEAN, PURPLE, PINK, BROWN, GRAY`.
- `views/keepColors.js` maps a name to a shade for the light (pastel) or dark (muted) palette and picks readable
  text; `DEFAULT`/unknown names use the theme. `dark` comes from the theme background luminance
  (`KeepColors.isDark(Kirigami.Theme.backgroundColor)`); `NoteCard`, `NoteScreen` and `ColorPicker` expose it as an
  overridable `dark` property for previews and tests. `tests/tst_keepcolors.qml` enforces WCAG contrast >= 4.5.
- `ColorPicker` only emits `picked(name)`; `NoteScreen` hosts it in a popup and calls `NoteEditorViewModel.setColor`.

## Editor
- `NoteEditorViewModel` keeps a working copy of the open note, records undo steps in `core/history.js`
  (typing coalesces per field, other actions are separate steps) and saves through `NotesViewModel.saveNote`
  after `saveDelay`, on close and when the open note changes. The history is dropped when the note closes.
- Views never recreate text fields while typing: the checklist `Repeater` uses the item *count* as its model and
  each delegate reads its item by index, so focus survives every keystroke. Text fields bind to the working copy and
  write back only when the text really differs (`onTextEdited` / equality guard), which also makes undo update them.
- Undo/redo keys are handled in the fields' `Keys.onPressed` (text controls swallow the standard shortcuts).
- A new note is a *draft* in `NotesViewModel` (`draftKey` = `"<new>"`): it is created in the provider on the first
  change, the editor keeps its history, and the key stays `"<new>"` while the editor is open.

- Checklist: `NoteEditorViewModel` exposes `openIndexes` / `doneIndexes` (indexes into `note.items`; they change only on
  structure/check changes, not while typing). The array itself is never split, so a checked item keeps its relative place
  when unchecked. `NoteScreen` positions rows by hand (one delegate per item, `y` from section and place): checking,
  dragging (handle at the row start, `moveItemInSection`) and folding the Done section are animations of `y`, `opacity`
  and height. Items are multi-line (`TextArea`, Enter = next item, Shift+Enter = line break); rows are as tall as their text but not below the one-line height, rows report their heights and `tops` stacks them. Rows are **identity-stable**: every item has a client-side `uid` (`NoteEditorViewModel.itemUids`, never saved) and `NoteScreen` keeps a `ListModel` of rows in step with it (insert/remove/move), so an insert creates one row and the others just slide (their `y` follows the item's new place) instead of being rebound to other items.
- `convertToList` / `convertToText` (capability `convertType`) switch the note type, keeping check marks as Markdown task lines (`- [x] text`, `core/checklist.js`; plain lines when nothing is checked); unchecked items come first, then checked ones, each part under a heading passed in by the View (`Not done:` / `Done:`, translated) when both are present, and the headings are skipped when converting back (English ones always); `asText(headings)` feeds "Copy as text" in the same format; `clearDone` removes checked items.

## Links
- `views/links.js` finds web addresses (`http(s)://`, `ftp://`, `www.` → `https://`), e-mail addresses (→ `mailto:`)
  and phone numbers (→ `tel:` with the digits and a leading `+`) in plain text, trimming sentence punctuation and
  unpaired closing brackets (`tests/tst_links.qml`). A phone is 7–15 digits with spaces, dashes, dots or brackets:
  with `+` any such number, without it 10+ digits or a grouped local number (`123-45-67`); dates, IP addresses,
  thousands (`1 000 000`) and digits glued to letters are not phones. Menus name the action by `Links.kind`
  (Call / Send e-mail / Open link); copying gives the number or address without the scheme. KDE opens `tel:` with
  KDE Connect (a call on the paired phone) and `mailto:` with the mail client.
- Cards render text and items as `Text.StyledText` (`Links.toStyledText`, `linkColor` = text color). `onLinkActivated`
  is deliberately not connected, so the label never takes the press from the list's handlers; the list's tap asks
  `NoteCard.linkAt` and opens the link instead of the note, the right-button tap adds Open / Copy link to the note menu.
- Editor fields stay plain text (rich text would leak into editing). `LinkLayer` fills a field: it draws underlines
  from `positionToRectangle` (one per wrapped line), opens a link on Ctrl+click (a plain click when the field is
  read-only) and shows `LinkMenu` on right click; any other press is rejected and reaches the field.
- Web links get a preview: `LinkPreview` (one per widget, owned by `NotesRoot`, passed to both screens as
  `linkPreview`) is a non-modal `Popup` in the window's overlay. The list's `HoverHandler` and `LinkLayer` call
  `hover(url, item, rect)` / `unhover()`; it opens after the pointer rests ~0.7 s, next to the link (below, or above
  when there is more room; never over it), and closes ~0.4 s after the pointer left both the link and the popup, on a
  press in the field, on scroll and when the screen changes. Closing unloads the page. The page is
  `LinkPreviewPage.qml`: muted, no new windows, `zoomFactor` 0.5. Without QtWebEngine the component does not load
  and previews are off. Setting: `linkPreviews` (General, default on) → `NotesViewModel.linkPreviews` → `LinkPreview.active`.
- Previews use one persistent web profile, `PreviewProfile.qml` (storage `keeplet-preview`, cookies kept), created
  once per process by `views/previewProfile.js` (`.pragma library`): all widgets share plasmashell's QML engine, and
  QtWebEngine can't open one storage from two profiles (measured on Qt 6.12: a second `WebEngineProfile` hangs its
  pages, a second `WebEngineProfilePrototype.instance()` is null). The settings dialog has an engine of its own, so it
  never touches the profile. Qt ≥ 6.9 logs a deprecation hint for `WebEngineProfile`; it is harmless.
- **Sign in…** (the person button in the preview header) opens `LinkSignInWindow.qml`: the link in a normal window with
  the same profile; new-window requests stay in it (single sign-on). Settings → **Forget sign-ins on sites** bumps
  `forgetSiteSignIns`; `main.qml` then runs `PreviewSignOut.qml`, which clears the profile's cookies through the DevTools
  protocol of a hidden view (`Network.clearBrowserCookies`; QML has no cookie API) and its HTTP cache.
- New versions: `UpdateCheck` reads the product's *Version* on the KDE Store (`core/updates.js`, OCS
  `content/data/2379427`) at most once a day for all instances (a failed check is retried on the next 3-hourly
  poll); `UpdateViewModel.available` when it is newer than `Plasmoid.metaData.version` and not dismissed. Local
  builds (`0.0.0-dev…`, `x.y.z-N-gSHA`) never see the notice. The notice in `NotesScreen` offers **Update…**:
  `UpdateInstaller` loads `UpdateDialog.qml`, the only file importing `org.kde.newstuff`, a `NewStuff.Dialog` with
  `plasmoids.knsrc` opened by `showEntryDetails("api.kde-look.org", "2379427")`. KNewStuff installs the package
  through KPackage and records it, so Discover updates it later. Without the module the store page opens instead.
  The running plasmashell keeps the old QML: the notice then says the new version starts after a Plasma restart.
  Setting: `checkUpdates` (General, default on) → `UpdateCheck.enabled`.
  The menu next to *Settings…* has **Check for updates**: `UpdateViewModel.checkNow()` → `UpdateCheck.check(true)` asks
  the store at once (past the daily limit and the setting) and clears a dismissed version; the notice shows a newer
  one, otherwise `checkResult` (`checking`, `upToDate`, `failed`) shows a short message.

## List interactions
- Pointer handling is on the **list**, not on the cards: a `TapHandler` (open), a `HoverHandler` (hand cursor only over a link), a right-button `TapHandler`
  (context menu) and a `PointHandler` + hold `Timer`: a card is picked up by holding it still (~450 ms; it sinks
  slightly while pressed as a hint), then it follows the pointer in any direction and the list stops flicking.
  Moving before the hold ends is a plain scroll. Delegates are destroyed when they scroll out of view; handlers on them would lose the end of a running drag.
- `DragLayer` is the floating ghost. It is a **sibling** of the screen's layout (never inside it: a full-size
  child of a layout takes the room of the content) and is invisible unless a drag runs. A drag always ends:
  drop, cancel (selection, account filter or open note changed) or the watchdog.
- Drop targets: rail rows (and, for the account, its header and its tab) are `DropArea`s that ask
  `NotesViewModel.canDrop`; `isTransfer` targets (another account) open the copy / move dialog of `LabelRail`,
  which calls `transferNote`, the others call `dropNote`; if nobody takes
  the note and the pointer is over the list, `moveNote` puts it at the insertion point (`insertBefore` /
  `insertIndex` in `NotesScreen`; delegates open a gap, a footer item opens one at the end).
- The carried card's slot collapses (height animation) so the other cards close the gap; the card keeps its size
  inside the slot. While carrying, rail rows scale up if they can take the note and dim if not.
- Edge scrolling: a 16 ms timer moves `contentY` while the pointer is within `scrollZone` of the list's top or
  bottom (also above/below it), faster towards the edge.
- Everything else goes through `NotesViewModel` commands; trash/archive/drop are undoable via `lastAction`/`undoLast`.
- `scripts/test-ui.sh` runs `tests-ui/` with synthetic mouse events on the real screens (needs the Plasma QML modules).

## Gotchas
- The widget icon is `"Icon": "/icons/keeplet.svg"` in metadata.json: a leading `/` means a file in `contents/`. The widget
  explorer understands it (Plasma 6.0+), the About page only since 6.7 (bug 509896; before that it shows a generic icon),
  and the applet itself keeps the raw string, so `main.qml` sets `Plasmoid.icon` to the real URL. A theme name would need
  the icon installed into the icon theme, which a KDE Store install doesn't do.
- `console.log` goes to journald unless `QT_FORCE_STDERR_LOGGING=1` is set.
- Offscreen preview harnesses (`QT_QPA_PLATFORM=offscreen qml6 harness.qml` + `grabToImage`) render no icons unless the
  harness also loads the Plasma views (e.g. `NotesRoot`); a bare `Kirigami.Icon` stays empty there. Not a widget bug.
- In a `Repeater` delegate, `required property modelData` must be declared on the delegate's root item.
- Synchronous `file://` PUT via XHR truncates the file and writes nothing; use async (only relevant for tooling).
- plasmashell caches QML of loaded widgets; restart it after reinstalling (see [development.md](development.md)).
- `Plasma5Support` `executable` DataSource runs shell commands; avoid passing secrets through it (visible in `ps`).

## Keyboard
- Plasma gives a widget one global shortcut ("Activate widget" in its widget settings); it only shows the widget. Plasma 6 has no
  QML API for more global shortcuts (`Plasmoid.setAction` is gone, and a `shortcut` on `contextualActions` does nothing).
- New note / new list are widget-local shortcuts (`NotesRoot.qml`), editable in Settings → General (`ShortcutEdit.qml`, a
  `KeySequenceItem`; config entries `newNoteShortcut`, `newListShortcut`, empty = off). Defaults: Ctrl+N, Ctrl+Shift+N.

## Primary account
- `primaryAccount` (per widget instance, `config/main.xml`) is set with the star on the Accounts page. `NotesViewModel` lists that account
  first (rail headers, account switcher, account choice of a draft) and creates new notes there when the view says nothing
  (account filter and the selected group's account win; then primary, last used, first writable).
