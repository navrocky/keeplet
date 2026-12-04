import QtQuick
import QtQuick.Window
import QtTest
import "../package/contents/ui/viewmodel" as VM
import "../package/contents/ui/views" as V
import "../package/contents/code/providers/fake.js" as Fake

// UI test: a note dropped into another account (its header, its tab or one of its labels) asks whether to
// copy or move it. The drop is handed to the rail directly (as its DropAreas do), the dialog is clicked.
// Needs the Plasma/Kirigami QML modules (scripts/test-ui.sh).
Item {
    id: win
    width: 640
    height: 480

    readonly property var me: ({ key: "fake:me", providerId: "fake", accountId: "me", displayName: "me", meta: {} })
    readonly property var work: ({ key: "fake:work", providerId: "fake", accountId: "work", displayName: "work", meta: {} })

    function provider() {
        return { id: "fake", name: "Fake", icon: "knotes", capabilities: Fake.capabilities }
    }

    QtObject {
        id: accounts
        property bool multiAccount: true
        property var sessions: [{
            account: win.me, provider: win.provider(),
            session: Fake.createSession(win.me, "s", { data: {
                labels: [{ id: "L1", name: "Work" }],
                notes: [
                    { id: "n1", title: "Plain", text: "one", order: 30 },
                    { id: "n2", title: "Second", text: "two", order: 20, labels: [{ id: "L1", name: "Work" }] }
                ]
            } })
        }, {
            account: win.work, provider: win.provider(),
            session: Fake.createSession(win.work, "s", { data: {
                labels: [{ id: "W1", name: "Work" }, { id: "W2", name: "Ideas" }],
                notes: [{ id: "w1", title: "Theirs", text: "w", order: 1 }]
            } })
        }]
    }
    VM.NotesViewModel { id: notes; accounts: accounts; writeDelay: 50 }
    VM.NoteEditorViewModel { id: editor; notes: notes }

    V.NotesRoot { id: root; anchors.fill: parent; vm: notes; accountsVm: accounts; editor: editor }

    TestCase {
        name: "TransferBetweenAccounts"
        when: windowShown

        function find(item, pred) {
            if (!item)
                return null
            if (pred(item))
                return item
            var kids = item.children
            for (var i = 0; i < kids.length; i++) {
                var r = find(kids[i], pred)
                if (r)
                    return r
            }
            return null
        }
        function center(item) { return item.mapToItem(win, item.width / 2, item.height / 2) }
        function card(id) {
            return find(root, function (i) { return i.note !== undefined && i.note && i.note.id === id && i.width > 100 })
        }
        function rail() {
            return find(root, function (i) { return i.hasOwnProperty("collapsed") && i.hasOwnProperty("multiAccount") })
        }
        function row(pred) {
            return find(rail(), function (i) { return i.modelData !== undefined && i.modelData && i.hasOwnProperty("dropKey") && pred(i) })
        }
        // A visible button of the open dialog (it lives on the window overlay, or in the rail without one).
        function button(text) {
            var top = win.Window.contentItem || win
            return find(top, function (i) { return i.text === text && i.visible && i.hasOwnProperty("checkable") && i.width > 0 && !i.hasOwnProperty("modelData") })
        }
        // What the target's DropArea does when the note is released over it.
        function drop(noteKey, target) {
            verify(target.takesDrag === false)                       // nothing is carried now
            verify(notes.canDrop(noteKey, target.dropKey), "target takes the note")
            verify(rail()._drop(noteKey, "caption", target.dropKey))
        }
        function titlesOf(accountKey) {
            return notes.notes.filter(function (n) { return n.accountKey === accountKey })
                              .map(function (n) { return n.title }).sort().join()
        }

        function init() {
            tryVerify(function () { return notes.loaded && !notes.syncing && notes.notes.length >= 3 })
            wait(700)
        }

        function test_1_dropOnTheAccountHeaderAsksAndCopies() {
            var header = row(function (i) { return i.isHeader && i.modelData.accountKey === "fake:work" })
            verify(header, "work header")
            drop("fake:me/n1", header)
            var copy
            tryVerify(function () { copy = button("Copy"); return copy !== null })
            verify(button("Move"), "move button")
            var p = center(copy)
            mouseClick(win, p.x, p.y)
            tryVerify(function () { return titlesOf("fake:work") === "Plain,Theirs" })
            verify(notes.noteByKey("fake:me/n1") !== null)           // copied, not moved
            compare(notes.lastAction.kind, "copiedTo")
        }

        function test_2_dropOnAnotherAccountsLabelMoves() {
            var label = row(function (i) { return i.dropKey === "label:fake:work|W2" })
            verify(label, "work label")
            drop("fake:me/n2", label)
            var move
            tryVerify(function () { move = button("Move"); return move !== null })
            var p = center(move)
            mouseClick(win, p.x, p.y)
            tryVerify(function () { return notes.noteByKey("fake:me/n2") === null })
            var moved = notes.notes.filter(function (n) { return n.accountKey === "fake:work" && n.title === "Second" })[0]
            verify(moved, "moved note")
            // "Work" exists in the target too and is kept, the target label is added
            compare(moved.labels.map(function (l) { return l.id }).join(), "W1,W2")
            compare(notes.lastAction.kind, "movedTo")
        }

        function test_3_cancelLeavesEverything() {
            var header = row(function (i) { return i.isHeader && i.modelData.accountKey === "fake:work" })
            var before = titlesOf("fake:work")
            drop("fake:me/n1", header)
            var cancel
            tryVerify(function () { cancel = button("Cancel"); return cancel !== null })
            var p = center(cancel)
            mouseClick(win, p.x, p.y)
            wait(200)
            compare(titlesOf("fake:work"), before)
        }
    }
}
