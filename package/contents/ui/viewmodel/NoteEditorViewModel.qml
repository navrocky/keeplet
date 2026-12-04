import QtQuick
import "../../code/core/history.js" as History
import "../../code/core/checklist.js" as Checklist

// ViewModel of the open note: a working copy, undo/redo over everything in the note (title, text, items,
// color, labels, pin, archive, trash) and autosave through NotesViewModel. No visuals, no user-facing text.
// Closing the note resets the history.
//
// `notes` is the NotesViewModel (needs currentNoteKey, noteByKey, saveNote, removeNote, canWrite,
// capabilities, closeNote, labelsOf, writableAccounts). `analytics` ({track(name, params)}) is optional.
QtObject {
    id: vm

    required property var notes
    property var analytics: notes.analytics || null

    // Pause after the last change before it is saved (ms) and the window in which typing counts as one
    // undo step; both are overridable for tests.
    property int saveDelay: 800
    property int coalesceWindow: 700
    property int historyLimit: 100

    // --- Output
    readonly property string noteKey: notes.currentNoteKey
    property var note: null          // working copy: provider-neutral note plus accountKey/key
    readonly property bool isOpen: note !== null
    property bool canUndo: false
    property bool canRedo: false
    // Trashed notes and read-only providers are view-only.
    readonly property bool editable: note !== null && !note.trashed && notes.canWrite(note.accountKey)
    readonly property bool trashed: note !== null && note.trashed
    readonly property var colors: note !== null && notes.capabilities(note.accountKey)
                                  ? notes.capabilities(note.accountKey).colors : []
    readonly property var backgrounds: note !== null && notes.capabilities(note.accountKey)
                                       && notes.capabilities(note.accountKey).backgrounds
                                       ? notes.capabilities(note.accountKey).backgrounds : []
    readonly property bool nestedItems: note !== null && !!notes.capabilities(note.accountKey)
                                        && !!notes.capabilities(note.accountKey).nestedItems

    // convertType "copy": the provider converts by making a new note, which would lose the images.
    readonly property bool canConvert: editable && !!notes.capabilities(note.accountKey)
                                       && !!notes.capabilities(note.accountKey).convertType
                                       && !(notes.capabilities(note.accountKey).convertType === "copy"
                                            && !!note.images && note.images.length > 0)

    // Checklist split into sections: indexes into note.items of the unchecked / checked items, in item order
    // (so an item keeps its relative place when it is checked and unchecked again). They change only when
    // an item is added, removed, moved or (un)checked, never while typing, so Views can use them as models.
    // Stable id of every item of the open note (client side only, never saved): lets a View keep one row per item
    // while items are inserted, removed or moved. Changes only when that sequence changes.
    property var itemUids: []
    function itemIndexOf(uid) {
        if (note === null)
            return -1
        for (var i = 0; i < note.items.length; i++) {
            if (note.items[i].uid === uid)
                return i
        }
        return -1
    }
    property var openIndexes: []
    property var doneIndexes: []
    readonly property bool hasDone: doneIndexes.length > 0

    // Labels of the note's account that can be switched on and off: [{id, name, on}]. Empty when the
    // provider has no labels.
    readonly property var labelChoices: {
        if (note === null)
            return []
        var caps = notes.capabilities(note.accountKey)
        if (!caps || caps.labels === "none")
            return []
        var on = {}
        note.labels.forEach(function (l) { on[l.id] = true })
        return notes.labelsOf(note.accountKey).map(function (l) {
            return { id: l.id, name: l.name, on: !!on[l.id] }
        }).sort(function (a, b) { return a.name.localeCompare(b.name) })
    }
    readonly property bool labelsSingle: note !== null && !!notes.capabilities(note.accountKey)
                                         && notes.capabilities(note.accountKey).labels === "single"

    // Whether the account of the note lets the user create labels (the picker offers "New label").
    readonly property bool canCreateLabel: note !== null && notes.canEditLabels(note.accountKey)

    // A note being created (even after its first autosave) may still be moved to another account.
    readonly property bool isNewUnsaved: note !== null && note.id === ""
    readonly property bool isDraft: note !== null && noteKey === notes.draftKey
    readonly property var accountChoices: isDraft ? notes.writableAccounts() : []

    // Asks the View to focus an item (after addItem).
    signal itemFocusRequested(int index)

    // --- Private
    property var _history: History.create({ limit: 100, window: 700 })
    property bool _unsaved: false

    property Timer _timer: Timer {
        interval: vm.saveDelay
        repeat: false
        onTriggered: vm._save()
    }

    // --- Commands: every command is one undo step (typing is coalesced per field)
    function setTitle(text) { _change("title", function (n) { n.title = text }) }
    function setText(text) { _change("text", function (n) { n.text = text }) }
    function setColor(name) { _change("", function (n) { n.color = name }) }
    function setBackground(name) { _change("", function (n) { n.background = name }) }
    function togglePinned() { _change("", function (n) { n.pinned = !n.pinned }) }
    function setArchived(archived) { _change("", function (n) { n.archived = !!archived }) }
    // Switches one label of the note on or off (single-category providers keep at most one).
    function toggleLabel(labelId) {
        var choice = labelChoices.filter(function (l) { return l.id === labelId })[0]
        if (!choice)
            return
        _change("", function (n) {
            if (choice.on) {
                n.labels = n.labels.filter(function (l) { return l.id !== labelId })
            } else {
                var added = { id: choice.id, name: choice.name }
                n.labels = labelsSingle ? [added] : n.labels.concat([added])
            }
        })
    }

    // Why `name` cannot be a new label of the note's account: "" | "empty" | "exists".
    function labelNameError(name) {
        return note === null ? "empty" : notes.labelNameError(note.accountKey, name)
    }

    // Creates a label in the note's account and puts the note into it (one undo step for the assignment;
    // the label itself stays). Returns "" or the reason it failed ("empty", "exists", "unsupported").
    function createLabel(name) {
        if (note === null || !canCreateLabel)
            return "unsupported"
        var err = notes.labelNameError(note.accountKey, name)
        if (err !== "")
            return err
        var made = notes.createLabel(note.accountKey, name)
        if (!made)
            return "unsupported"
        _change("", function (n) {
            var added = { id: made.id, name: made.name }
            n.labels = labelsSingle ? [added] : n.labels.concat([added])
        })
        return ""
    }

    // Moves a note being created to another account; labels belong to an account, so they are dropped.
    // A copy that was already autosaved is deleted from the old account once the new one is stored.
    function setAccount(accountKey) {
        if (!isDraft || !notes.canWrite(accountKey) || note.accountKey === accountKey)
            return
        if (note.id && !_moveFrom)
            _moveFrom = { key: note.key, id: note.id, accountKey: note.accountKey }
        var target = notes.writableAccounts().filter(function (a) { return a.key === accountKey })[0]
        _change("", function (n) {
            n.accountKey = accountKey
            n.accountName = target ? target.name : ""
            n.labels = []
            if (_moveFrom) {
                n.id = ""
                n.key = ""
                n.items.forEach(function (it) { it.id = "" })
            }
        })
    }

    function setLabels(labels) {
        _change("", function (n) {
            n.labels = labels.map(function (l) { return { id: l.id, name: l.name } })
        })
    }

    function setItemText(index, text) {
        _change("item:" + index, function (n) { if (n.items[index]) n.items[index].text = text })
    }
    function toggleItem(index) {
        _change("", function (n) { if (n.items[index]) n.items[index].checked = !n.items[index].checked })
    }
    function setItemIndent(index, indent) {
        if (!nestedItems)
            return
        _change("", function (n) {
            if (n.items[index])
                n.items[index].indent = Math.max(0, Math.min(1, indent))
        })
    }
    // Inserts an empty item below `afterIndex` (-1: at the top) and asks the View to focus it.
    function addItem(afterIndex) {
        var at = afterIndex + 1
        _change("", function (n) {
            var indent = n.items[afterIndex] ? n.items[afterIndex].indent : 0
            n.items.splice(at, 0, { id: "", text: "", checked: false, indent: indent })
        })
        itemFocusRequested(at)
    }
    // Inserts an empty item above `index` (same indent) and asks the View to focus it.
    function addItemAbove(index) {
        if (!note || !note.items[index])
            return
        _change("", function (n) {
            n.items.splice(index, 0, { id: "", text: "", checked: false, indent: n.items[index].indent })
        })
        itemFocusRequested(index)
    }
    function removeItem(index) {
        _change("", function (n) { n.items.splice(index, 1) })
    }
    // Removes every checked item (with the sub-items of a removed item).
    function clearDone() {
        _track("checklist_clear_done")
        _change("", function (n) {
            var parentGone = false
            n.items = n.items.filter(function (it) {
                if (it.indent > 0)
                    return !parentGone && !it.checked
                parentGone = it.checked
                return !it.checked
            })
        })
    }

    // Moves an item (with its sub-items) within the section it is in: `fromPos` and `toPos` are positions in
    // openIndexes (done = false) or doneIndexes (done = true).
    function moveItemInSection(done, fromPos, toPos) {
        var list = done ? doneIndexes : openIndexes
        if (fromPos === toPos || fromPos < 0 || toPos < 0 || fromPos >= list.length || toPos >= list.length)
            return
        var from = list[fromPos]
        var ref = list[toPos]
        _change("", function (n) {
            function blockLength(i) {
                var j = i + 1
                if (n.items[i].indent > 0)
                    return 1
                while (j < n.items.length && n.items[j].indent > 0)
                    j++
                return j - i
            }
            var refItem = n.items[ref]
            var block = n.items.splice(from, blockLength(from))
            var at = n.items.indexOf(refItem)
            if (toPos > fromPos)
                at += blockLength(at)
            if (at === 0)
                block[0].indent = 0
            n.items.splice.apply(n.items, [at, 0].concat(block))
        })
    }

    // Text note -> checklist: every non-empty line becomes an item; "[x] ..." / "- [ ] ..." lines carry their check mark.
    // `headings` ({open, done}, from the View) are the section heading lines to skip.
    function convertToList(headings) {
        if (!canConvert || note.type === "LIST")
            return
        _track("note_convert", { to: "LIST" })
        _change("", function (n) {
            var items = Checklist.fromText(n.text, nestedItems, headings)
            n.type = "LIST"
            n.items = items.length > 0 ? items : [{ id: "", text: "", checked: false, indent: 0 }]
            n.text = ""
        })
    }
    // Checklist -> text note: one line per item, plain lines when nothing is checked; otherwise "- [ ] ..." lines,
    // then "- [x] ..." ones, under the section `headings` ({open, done}, from the View) when both are present.
    function convertToText(headings) {
        if (!canConvert || note.type !== "LIST")
            return
        _track("note_convert", { to: "NOTE" })
        _change("", function (n) {
            n.type = "NOTE"
            n.text = Checklist.toText(n.items, false, headings)
            n.items = []
        })
    }
    // The note as text for the clipboard: title, then the body (checklists with Markdown check marks).
    function asText(headings) {
        if (note === null)
            return ""
        return Checklist.noteText(note, headings)
    }

    function undo() {
        var previous = History.undo(_history, _clone(note))
        if (previous) {
            _track("editor_undo")
            _adopt(previous)
        }
    }
    function redo() {
        var next = History.redo(_history, _clone(note))
        if (next) {
            _track("editor_redo")
            _adopt(next)
        }
    }

    function _track(name, params) {
        if (analytics)
            analytics.track(name, params)
    }

    // Moves the open note to the trash and closes it.
    function trash() {
        if (!editable)
            return
        _change("", function (n) { n.trashed = true })
        close()
    }
    function restore() {
        if (note === null || !note.trashed || !notes.canWrite(note.accountKey))
            return
        var n = _clone(note)
        History.record(_history, _clone(note), "", Date.now())
        n.trashed = false
        note = n
        _unsaved = true
        _save()
        _refreshFlags()
    }
    function deleteForever() {
        if (note === null)
            return
        _timer.stop()
        _unsaved = false
        notes.removeNote(note)
        notes.closeNote()
    }

    // Saves pending changes now.
    function flush() { _save() }

    // Saves and returns to the list.
    function close() {
        _save()
        notes.closeNote()
    }

    // --- Internals
    property var _moveFrom: null    // {key, id, accountKey} of the stored copy a draft is being moved away from

    function _isBlank(n) {
        return n.title === "" && n.text === "" && !n.items.some(function (i) { return i.text !== "" })
    }

    function _clone(o) { return JSON.parse(JSON.stringify(o)) }

    property int _uidSeq: 0
    function _ensureUids(n) {
        n.items.forEach(function (it) { if (!it.uid) it.uid = "u" + (++_uidSeq) })
    }

    function _refreshSections() {
        var uids = note === null ? [] : note.items.map(function (it) { return it.uid })
        if (JSON.stringify(uids) !== JSON.stringify(itemUids))
            itemUids = uids
        var open = [], done = []
        if (note !== null && note.type === "LIST")
            note.items.forEach(function (it, i) { (it.checked ? done : open).push(i) })
        if (JSON.stringify(open) !== JSON.stringify(openIndexes))
            openIndexes = open
        if (JSON.stringify(done) !== JSON.stringify(doneIndexes))
            doneIndexes = done
    }
    onNoteChanged: _refreshSections()

    function _refreshFlags() {
        canUndo = History.canUndo(_history)
        canRedo = History.canRedo(_history)
    }

    function _change(key, fn) {
        if (!editable)
            return
        var before = _clone(note)
        var after = _clone(note)
        fn(after)
        _ensureUids(after)
        if (JSON.stringify(after) === JSON.stringify(before))
            return
        History.record(_history, before, key, Date.now())
        note = after
        _unsaved = true
        _refreshFlags()
        _timer.restart()
    }

    // Switches the working copy to a snapshot from the history and schedules its save.
    function _adopt(snapshot) {
        if (snapshot.id)
            _moveFrom = null    // undone before the new copy was stored: the old note stays as it was
        // A conversion may have stored the note under a new id (convertType "copy"): the history still names the
        // old one, which is gone. Snapshots of the same account always mean the note that is open now.
        if (snapshot.id && note && note.id && snapshot.id !== note.id && snapshot.accountKey === note.accountKey) {
            snapshot.id = note.id
            snapshot.key = note.key
        }
        note = snapshot
        _unsaved = true
        _refreshFlags()
        _timer.restart()
    }

    function _save() {
        _timer.stop()
        if (!_unsaved || note === null)
            return
        _unsaved = false
        // A new note with nothing in it is not stored (switching its account must not leave an empty note behind).
        if (!note.id && !_moveFrom && _isBlank(note))
            return
        // The note may have been deleted elsewhere while it was open: don't bring it back.
        if (note.id && notes.noteByKey(note.key) === null)
            return
        _saving = true
        var key = notes.saveNote(note)
        _saving = false
        if (!key)
            return
        if (_moveFrom) {
            // The new copy is stored (the open draft now points at it); only then the old one goes.
            notes.removeNote(_moveFrom)
            _moveFrom = null
            _history = History.create({ limit: historyLimit, window: coalesceWindow })
            _refreshFlags()
        }
        var stored = notes.noteByKey(key)
        if (stored)
            _adoptIds(stored)
    }

    // Ids of new notes and items are generated by the provider; keep them in the working copy (not an undo step).
    function _adoptIds(stored) {
        if (note === null)
            return
        var n = _clone(note)
        n.id = stored.id
        n.key = stored.key
        n.accountKey = stored.accountKey
        if (stored.items.length === n.items.length) {
            for (var i = 0; i < n.items.length; i++)
                n.items[i].id = stored.items[i].id
        }
        note = n
    }

    function _load() {
        _timer.stop()
        _history = History.create({ limit: historyLimit, window: coalesceWindow })
        _unsaved = false
        _moveFrom = null
        var stored = noteKey ? notes.noteByKey(noteKey) : null
        var copy = stored ? _clone(stored) : null
        if (copy)
            _ensureUids(copy)
        note = copy
        _refreshFlags()
    }

    property bool _saving: false    // a save that stores the note under a new id moves currentNoteKey: not a new note

    onNoteKeyChanged: {
        if (_saving)
            return
        // Leaving a note (also when it vanished) must not lose edits that are still waiting for the timer.
        if (_unsaved)
            _save()
        _load()
    }

    Component.onCompleted: _load()
    Component.onDestruction: _save()
}
