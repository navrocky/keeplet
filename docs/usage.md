# Using Keeplet

## Notes list
- Click the widget to open your notes. Pinned notes are on top.
- The left rail lists groups: **All notes**, **No label** (notes you have not sorted yet), your labels,
  **Archive** and **Trash**. Click one to show only its notes. The button next to the search box collapses
  the rail to icons.
- With several accounts, a switcher above the groups shows one account or all of them.
- The search box filters the notes of the selected group.
- The **+** button creates a note or a list in the account and label you are looking at.
- Right-click a note for pin, color, copy as text, archive and trash. Checklists are copied as Markdown tasks.
- In the trash: restore, delete forever, or **Empty trash**. A note in the trash is read-only until restored.

## Editing a note
- Click a note to open it; the arrow in the corner takes you back to the list.
- Changes are saved automatically a moment after you stop typing and when you leave the note. Offline edits
  are kept and sent when the connection is back.
- **Undo / Redo** revert and restore anything in the open note: text, items, color, pin. The history is
  dropped when you leave the note.
- The toolbar has the color and background palette, the pin, labels, and the note type (text or list).
  The **⋮** menu archives the note or moves it to the trash.
- Google Keep cannot change the type of an existing note, so converting one makes a new note in its place.
- Images in notes can be viewed, not added or removed.

### Checklists
- Items can span several lines and (in Google Keep) be nested.
- **Enter** adds an item, **Shift+Enter** a line break, **Backspace** in an empty item removes it,
  arrows move between items.
- Drag items to reorder them. Checked items are collected in a collapsible **Done** section, which can be
  cleared at once.

## Labels
Create, rename and delete labels in the rail, or create one right from the note editor. Deleting a label
keeps its notes. The tag button in an open note switches its labels on and off.

## Drag and drop
Hold a card to pick it up. While you carry it the note shrinks to a chip, the groups that can take it grow
and the others dim. Hold it near the top or bottom edge of the list to scroll. A short **Undo** notice
follows the drop.

- **Onto a label** — adds the label. Dragging a note out of a label's group removes that label.
- **Onto No label** — removes all its labels.
- **Onto Archive or Trash** — archives it or moves it to the trash.
- **Between two other notes** — manual order (saved in Google Keep). This works while the list shows one
  account, there is no search and you are not in the trash; pinned notes stay among the pinned ones.
- **Onto another account** (its icon, its name in the rail, its **No label** or one of its labels) — choose
  **Copy** or **Move**. The target label is added, the one you drag the note out of is dropped, and the others
  are kept where the target account has a label of the same name. Notes with images and notes in the trash
  cannot be moved this way.

## Accounts
Accounts are shared by all Keeplet widgets: sign in once and every widget shows your notes. Manage them in
**Settings…** → **Accounts**: status, **Add Account…**, **Sign Out**. The starred account is the primary one:
it is listed first and new notes go there by default.

**Local notes** need no sign-in and live only on this computer, unencrypted. Deleting such an account deletes
its notes; there is no backup or export yet.

## Links and previews
- Web, e-mail and phone links are underlined. Click one on a card (**Ctrl+click** in the editor) to open it;
  the context menu opens or copies it.
- Rest the pointer on a web link to see a preview of the page (needs QtWebEngine). It can be turned off in the
  settings.
- If a site wants you to sign in (Jira, Confluence, GitLab…), click the person button in the preview, sign in
  in the window that opens and close it; later previews of that site show its pages. These sign-ins are used
  for previews only and stored in `~/.local/share/plasmashell/QtWebEngine/keeplet-preview/`.
  Settings → General → **Forget sign-ins on sites** signs you out of all of them.

## Settings
Settings → General: language, sync interval, link previews, shortcuts for a new note and list, update check
and usage statistics. The widget's global shortcut (set on Plasma's *Keyboard Shortcuts* page of the widget
settings) shows the widget.

## Where data is stored
The offline cache and local notes are in a database under
`~/.local/share/plasmashell/QML/OfflineStorage/`. Google keys are kept in KWallet, or in the same place when
KWallet is disabled — see [auth.md](auth.md#storing-the-master-token).
