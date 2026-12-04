import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "links.js" as Links
import "../i18n"

// Notes screen. Presentation only: reads and commands go through the ViewModels.
// The root is a plain Item: the drag layer must be a sibling of the layout, never a child of it.
Item {
    id: view
    Translator { id: tr }

    required property var vm          // NotesViewModel
    required property var accountsVm  // AccountsViewModel
    property var analyticsVm: null    // AnalyticsViewModel (asks for consent to usage statistics)
    property var updateVm: null       // UpdateViewModel (a newer version is out)
    property var linkPreview: null    // LinkPreview, shared by the screens

    // One gap everywhere: between the toolbar and the list, and between the rail and the list.
    readonly property int gap: Kirigami.Units.largeSpacing

    // Accounts are managed in the widget's settings dialog.
    function openSettings() {
        Plasmoid.internalAction("configure").trigger()
    }

    function errorText(error) {
        var who = view.accountsVm.multiAccount ? error.displayName + ": " : ""
        switch (error.kind) {
        case "network": return who + tr.i18n("Can't reach the service. Showing saved notes.")
        case "auth": return who + tr.i18n("The saved session is no longer valid. Please sign in again.")
        case "storage": return who + tr.i18n("The stored notes could not be read. Editing is disabled to protect them.")
        case "unauthorized": return who + tr.i18n("The service refused the session. Try again in a moment.")
        default: return who + tr.i18n("Sync failed: %1", error.detail)
        }
    }

    function actionText(action) {
        if (!action)
            return ""
        switch (action.kind) {
        case "trashed": return tr.i18n("Note moved to the trash.")
        case "archived": return tr.i18n("Note archived.")
        case "unarchived": return tr.i18n("Note unarchived.")
        case "labeled": return tr.i18n("Added to \u201c%1\u201d.", action.label)
        case "unlabeled": return tr.i18n("Removed from all labels.")
        case "moved": return tr.i18n("Note moved.")
        case "copiedTo": return tr.i18n("Copied to %1.", action.label)
        case "movedTo": return tr.i18n("Moved to %1.", action.label)
        default: return ""
        }
    }

    // The ghost's caption: the title, else the first non-empty line of the text (or first item of a list).
    function dragCaption(note) {
        if (note.title !== "")
            return note.title
        var lines = (note.text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
            if (lines[i].trim() !== "")
                return lines[i].trim()
        }
        var items = note.items || []
        for (var j = 0; j < items.length; j++) {
            if (items[j].text && items[j].text.trim() !== "")
                return items[j].text.trim()
        }
        return tr.i18n("Untitled note")
    }

    // --- drag of a note onto a group: the ghost follows the pointer, groups accept the drop
    function beginDrag(note, card, scenePosition) {
        var origin = card.mapToItem(view, 0, 0)
        var pointer = view.mapFromItem(null, scenePosition.x, scenePosition.y)
        dragHeight = card.height
        dragLayer.begin(note.key, view.dragCaption(note),
                        pointer.x, pointer.y, origin.x, origin.y, card.width, card.height, card.color)
        placeholderLive = false
        updateInsertion()      // the placeholder is there at once, in the carried card's own place
        liveTimer.restart()    // and glides only after it has been placed (the slot's binding lands a moment later)
    }
    function moveDrag(scenePosition) {
        var p = view.mapFromItem(null, scenePosition.x, scenePosition.y)
        dragLayer.moveTo(p.x, p.y)
        updateInsertion()
    }
    function endDrag() {
        var key = dragLayer.noteKey
        var index = insertIndex
        var action = dragLayer.drop()          // a group in the rail may take the note
        insertIndex = -1
        carriedIndex = -1
        placeholderLive = false
        liveTimer.stop()
        // Not taken by a group: if it was held over the list, put it there (manual order).
        // The cards are already where the drag put them: the reorder must not animate them a second time.
        reordering = true
        settle.restart()
        if (action === Qt.IgnoreAction && index >= 0 && key !== "")
            view.vm.moveNote(key, index)
    }

    // --- manual order: where the carried note would be inserted
    // Slots never change their height: the cards between the old and the new place slide by the size of the
    // carried card and a placeholder of that size marks the place.
    property int carriedIndex: -1     // list index of the carried note
    property int insertIndex: -1      // where it would go, as an index of the list without it (-1: not over the list)
    property real placeholderY: 0     // content y of the placeholder (set by the slot it lands on, see the delegate)
    Timer { id: liveTimer; interval: 60; onTriggered: view.placeholderLive = true }
    property bool reordering: false
    Timer { id: settle; interval: 150; onTriggered: view.reordering = false }
    property bool placeholderLive: false   // the placeholder glides (not at the start, where it just appears)
    property real dragHeight: 0       // height of the carried card = size of the placeholder

    function updateInsertion() {
        var index = -1
        var carried = -1
        if (dragLayer.active && view.vm.reorderEnabled) {
            var p = list.mapFromItem(dragLayer, dragLayer.pointer.x, dragLayer.pointer.y)
            var inside = p.x >= 0 && p.x <= list.width && p.y >= -scrollZone && p.y <= list.height + scrollZone
            if (inside) {
                var c = list.contentItem.mapFromItem(dragLayer, dragLayer.pointer.x, dragLayer.pointer.y)
                var notes = view.vm.notes
                for (var i = 0; i < notes.length; i++) {
                    if (notes[i].key === dragLayer.noteKey)
                        carried = i
                }
                // First card whose natural centre (slots do not move) is below the pointer: insert in front of it.
                var found = -1
                var lastSeen = -1
                for (var j = 0; j < list.count; j++) {
                    var slot = list.itemAtIndex(j)
                    if (!slot || j === carried)
                        continue
                    lastSeen = j
                    if (c.y < slot.y + slot.height / 2) {
                        found = j
                        break
                    }
                }
                if (found < 0 && lastSeen >= 0)
                    found = lastSeen + 1
                if (found >= 0) {
                    index = carried >= 0 && found > carried ? found - 1 : found
                    // Over the other section (pinned / not pinned): the nearest place of its own one.
                    var bounds = view.vm.moveBounds(dragLayer.noteKey)
                    index = bounds ? Math.max(bounds.from, Math.min(bounds.to, index)) : -1
                }
            }
        }
        carriedIndex = carried
        insertIndex = index
    }

    // --- scrolling the list while a card is held near its top or bottom edge
    readonly property real scrollZone: Kirigami.Units.gridUnit * 2.5
    readonly property real scrollSpeed: Kirigami.Units.gridUnit * 0.8   // px per tick at the very edge

    function autoScrollStep() {
        if (!dragLayer.active)
            return
        var p = list.mapFromItem(dragLayer, dragLayer.pointer.x, dragLayer.pointer.y)
        var h = list.height
        var v = 0
        if (p.y < scrollZone)
            v = -Math.min(1, (scrollZone - p.y) / scrollZone)       // above the list counts as the very edge
        else if (p.y > h - scrollZone)
            v = Math.min(1, (p.y - (h - scrollZone)) / scrollZone)
        if (v === 0)
            return
        var minY = list.originY
        var maxY = list.originY + Math.max(0, list.contentHeight - h)
        list.contentY = Math.max(minY, Math.min(maxY, list.contentY + v * scrollSpeed))
        updateInsertion()          // the cards moved under a pointer that did not
    }

    Timer {
        interval: 16
        repeat: true
        running: dragLayer.active
        onTriggered: view.autoScrollStep()
    }

    // Back from a note: the list scrolls to it, wherever it landed (a new note, or one moved by the edit).
    Connections {
        target: view.vm
        function onNoteClosed(noteKey) {
            Qt.callLater(function () {
                var notes = view.vm.notes
                for (var i = 0; i < notes.length; i++) {
                    if (notes[i].key === noteKey) {
                        list.positionViewAtIndex(i, ListView.Contain)
                        return
                    }
                }
            })
        }
    }

    // A drag must not outlive the situation it started in.
    Connections {
        target: view.vm
        function onSelectedChanged() { dragLayer.cancel() }
        function onAccountFilterChanged() { dragLayer.cancel() }
        function onCurrentNoteKeyChanged() { dragLayer.cancel() }
    }

    // Scrolling by wheel or the scroll bar while a card is carried moves the cards under the pointer.
    Connections {
        target: list
        function onContentYChanged() {
            if (dragLayer.active)
                view.updateInsertion()
        }
    }

    // A cancelled drag leaves no gap behind.
    Connections {
        target: dragLayer
        function onCancelled() {
            view.insertIndex = -1
            view.carriedIndex = -1
            view.placeholderLive = false
            liveTimer.stop()
        }
    }

    // "Undo" notice for the last trash/archive/label action; hides itself after a while. It floats over the
    // bottom of the list, so showing or hiding it never moves the notes; it fades and slides in and out.
    property string noticeText: ""
    Connections {
        target: view.vm
        function onLastActionChanged() {
            // Keep the text while the notice fades out.
            if (view.vm.lastAction !== null)
                view.noticeText = view.actionText(view.vm.lastAction)
        }
    }
    Kirigami.InlineMessage {
        id: undoNotice
        z: 50
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            margins: view.gap
        }
        type: Kirigami.MessageType.Information
        showCloseButton: false
        visible: view.vm.lastAction !== null
        opacity: visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.InOutQuad }
        }
        text: view.noticeText
        actions: [
            Kirigami.Action {
                text: tr.i18n("Undo")
                icon.name: "edit-undo"
                onTriggered: view.vm.undoLast()
            }
        ]
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: view.gap

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents.ToolButton {
                visible: view.vm.railVisible
                icon.name: view.vm.railCollapsed ? "sidebar-expand" : "sidebar-collapse"
                onClicked: view.vm.railCollapsed = !view.vm.railCollapsed
                PlasmaComponents.ToolTip.text: view.vm.railCollapsed ? tr.i18n("Show group names") : tr.i18n("Collapse groups")
                PlasmaComponents.ToolTip.visible: hovered
            }

            PlasmaExtras.SearchField {
                Layout.fillWidth: true
                placeholderText: tr.i18n("Search notes")
                onTextChanged: view.vm.searchText = text
            }

            PlasmaComponents.ToolButton {
                id: addButton
                icon.name: "list-add"
                enabled: view.vm.canCreate
                onClicked: { addMenu.visualParent = addButton; addMenu.openRelative() }
                PlasmaComponents.ToolTip.text: tr.i18n("New note")
                PlasmaComponents.ToolTip.visible: hovered

                PlasmaExtras.Menu {
                    id: addMenu
                    PlasmaExtras.MenuItem {
                        text: tr.i18n("New note")
                        icon: "document-new"
                        onClicked: view.vm.openNewNote("NOTE")
                    }
                    PlasmaExtras.MenuItem {
                        text: tr.i18n("New list")
                        icon: "view-list-details"
                        onClicked: view.vm.openNewNote("LIST")
                    }
                }
            }

            PlasmaComponents.ToolButton {
                id: syncButton
                icon.name: "view-refresh"
                onClicked: {
                    if (!view.vm.syncing)
                        view.vm.refresh()
                }
                PlasmaComponents.ToolTip.text: tr.i18n("Sync now")
                PlasmaComponents.ToolTip.visible: hovered

                // The icon turns while a sync runs; nothing is added to the layout, so the list never jumps.
                RotationAnimator {
                    target: syncButton.contentItem
                    running: view.vm.syncing
                    from: 0
                    to: 360
                    duration: 1000
                    loops: Animation.Infinite
                    onRunningChanged: {
                        if (!running && target)
                            target.rotation = 0
                    }
                }
            }

            PlasmaComponents.ToolButton {
                id: menuButton
                icon.name: "application-menu"
                onClicked: { menu.visualParent = menuButton; menu.openRelative() }

                PlasmaExtras.Menu {
                    id: menu

                    PlasmaExtras.MenuItem {
                        text: tr.i18n("Settings…")
                        icon: "configure"
                        onClicked: view.openSettings()
                    }
                    PlasmaExtras.MenuItem {
                        visible: !!view.updateVm
                        enabled: !!view.updateVm && view.updateVm.checkResult !== "checking"
                        text: tr.i18n("Check for updates")
                        icon: "update-none"
                        onClicked: view.updateVm.checkNow()
                    }
                }
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            visible: !!view.analyticsVm && view.analyticsVm.askConsent
            showCloseButton: false
            text: tr.i18n("Help improve Keeplet by sending anonymous usage statistics? Note contents and account details are never sent. You can change this in the settings.")
            actions: [
                Kirigami.Action {
                    text: tr.i18n("Allow")
                    icon.name: "dialog-ok"
                    onTriggered: view.analyticsVm.allow()
                },
                Kirigami.Action {
                    text: tr.i18n("No, thanks")
                    icon.name: "dialog-cancel"
                    onTriggered: view.analyticsVm.decline()
                },
                Kirigami.Action {
                    text: tr.i18n("What is sent")
                    icon.name: "help-about"
                    onTriggered: Qt.openUrlExternally("https://github.com/navrocky/keeplet/blob/main/docs/analytics.md")
                }
            ]
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: view.updateVm && view.updateVm.installed ? Kirigami.MessageType.Positive
                                                           : Kirigami.MessageType.Information
            visible: !!view.updateVm && view.updateVm.available
            // Hidden through the ViewModel, not the close button: that would break the visible binding.
            showCloseButton: false
            text: !view.updateVm ? ""
                  : view.updateVm.installed
                    ? tr.i18n("Keeplet %1 is installed. It starts after Plasma is restarted or on the next login.", view.updateVm.latestVersion)
                    : tr.i18n("Keeplet %1 is out.", view.updateVm.latestVersion)
            actions: view.updateVm && view.updateVm.installed ? [hideAction]
                                                              : [updateAction, whatsNewAction, laterAction]

            Kirigami.Action {
                id: updateAction
                text: tr.i18n("Update…")
                icon.name: "update-none"
                onTriggered: updateInstaller.open()
            }
            Kirigami.Action {
                id: whatsNewAction
                text: tr.i18n("What's new")
                icon.name: "help-about"
                onTriggered: Qt.openUrlExternally(view.updateVm.storeUrl)
            }
            Kirigami.Action {
                id: laterAction
                text: tr.i18n("Not now")
                icon.name: "dialog-cancel"
                onTriggered: view.updateVm.dismiss()
            }
            Kirigami.Action {
                id: hideAction
                text: tr.i18n("Hide")
                icon.name: "dialog-close"
                onTriggered: view.updateVm.dismiss()
            }
            UpdateInstaller {
                id: updateInstaller
                vm: view.updateVm
            }
        }

        // Answer to "Check for updates" when there is nothing to install (a newer version shows the notice above).
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            readonly property string result: view.updateVm ? view.updateVm.checkResult : ""
            type: result === "failed" ? Kirigami.MessageType.Warning
                  : result === "upToDate" ? Kirigami.MessageType.Positive
                  : Kirigami.MessageType.Information
            visible: result !== ""
            showCloseButton: false
            text: result === "checking" ? tr.i18n("Checking for updates…")
                  : result === "upToDate" ? tr.i18n("Keeplet %1 is the latest version.", view.updateVm.currentVersion)
                  : result === "failed" ? tr.i18n("Could not reach the KDE Store. Try again later.")
                  : ""
            actions: result === "checking" ? [] : [checkHideAction]

            Kirigami.Action {
                id: checkHideAction
                text: tr.i18n("Hide")
                icon.name: "dialog-close"
                onTriggered: view.updateVm.dismissCheckResult()
            }
        }

        Repeater {
            model: view.vm.errors

            Kirigami.InlineMessage {
                required property var modelData
                Layout.fillWidth: true
                type: Kirigami.MessageType.Warning
                text: view.errorText(modelData)
                visible: true
                actions: modelData.kind === "auth" ? [signInAction] : []

                Kirigami.Action {
                    id: signInAction
                    text: tr.i18n("Open Settings")
                    onTriggered: view.openSettings()
                }
            }
        }

        Timer {
            id: noticeTimer
            interval: 7000
            running: view.vm.lastAction !== null
            onTriggered: view.vm.dismissAction()
        }
        Connections {
            target: view.vm
            function onLastActionChanged() {
                if (view.vm.lastAction !== null)
                    noticeTimer.restart()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: view.vm.selected === "trash" && view.vm.notes.length > 0

            PlasmaComponents.Label {
                Layout.fillWidth: true
                opacity: 0.7
                text: tr.i18n("Notes in the trash can be restored or deleted for good.")
                wrapMode: Text.Wrap
            }
            PlasmaComponents.Button {
                icon.name: "edit-delete"
                text: tr.i18n("Empty trash")
                onClicked: confirmEmpty.open()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: view.gap

            LabelRail {
                Layout.fillHeight: true
                visible: view.vm.railVisible
                vm: view.vm
                multiAccount: view.accountsVm.multiAccount
                dragNoteKey: dragLayer.active ? dragLayer.noteKey : ""
            }

            // Switching the group: the new list slides in from the rail side while the old one (a frozen
            // snapshot of the list, `ghost`) slides out to the right and fades.
            Item {
                id: listHost
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                readonly property real slideDistance: Kirigami.Units.gridUnit * 2
                // The ghost keeps copying the list (nearly invisible) so that it holds the previous content
                // when the group changes; an item with opacity 0 would not be rendered at all.
                readonly property real idleGhost: 0.003

                ShaderEffectSource {
                    id: ghost
                    anchors.fill: parent
                    sourceItem: listScroll
                    live: true
                    opacity: listHost.idleGhost
                    transform: Translate { id: ghostSlide }
                }

                ParallelAnimation {
                    id: slideIn
                    NumberAnimation {
                        target: slide; property: "x"; from: -listHost.slideDistance; to: 0
                        duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: listScroll; property: "opacity"; from: 0; to: 1
                        duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: ghostSlide; property: "x"; from: 0; to: listHost.slideDistance
                        duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: ghost; property: "opacity"; from: 1; to: listHost.idleGhost
                        duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic
                    }
                    onFinished: ghost.live = true
                }
                Connections {
                    target: view.vm
                    function onSelectedChanged() {
                        ghost.live = false     // freeze what is on screen now, before the model changes
                        slideIn.restart()
                    }
                }

                PlasmaComponents.ScrollView {
                    id: listScroll
                    anchors.fill: parent
                    clip: true

                    // Switching the group: the list slides out of the rail to the right.
                    transform: Translate { id: slide }
                    ListView {
                        id: list
                        // Not a binding: a new array resets the view to the top, the scroll position is kept by hand.
                        property bool keepTop: false    // another group is shown: start from the top
                        Component.onCompleted: model = view.vm.notes
                        Connections {
                            target: view.vm
                            function onSelectedChanged() { list.keepTop = true }
                            function onNotesChanged() {
                                var y = list.keepTop ? 0 : list.contentY
                                list.keepTop = false
                                list.model = view.vm.notes
                                list.forceLayout()
                                list.contentY = Math.max(0, Math.min(y, list.contentHeight - list.height))
                            }
                        }
                        spacing: Kirigami.Units.largeSpacing
                        clip: true
                        interactive: !hold.armed

                        // The link under a point (content coordinates) of a slot's card: a click opens it instead of the note.
                        function linkAt(slot, position) {
                            var p = slot.cardItem.mapFromItem(list.contentItem, position.x, position.y)
                            return slot.cardItem.linkAt(p.x, p.y)
                        }

                        // Pointer handling lives here, on the list, because it must outlive the cards: a delegate is
                        // destroyed when it scrolls out of view, and a drag has to survive that.
                        // (Handlers declared in a ListView work in content coordinates, as ListView.itemAt expects.)
                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: eventPoint => {
                                var slot = list.itemAt(eventPoint.position.x, eventPoint.position.y)
                                if (!slot || hold.carried)
                                    return
                                var url = list.linkAt(slot, eventPoint.position)
                                if (url !== "")
                                    Qt.openUrlExternally(url)
                                else
                                    view.vm.openNote(slot.modelData.key)
                            }
                        }

                        // Over a link the pointer is a hand: a click there opens the link, not the note.
                        // Resting on a web link shows its preview.
                        HoverHandler {
                            id: linkHover
                            readonly property string link: {
                                if (!hovered || hold.active)
                                    return ""
                                var slot = list.itemAt(point.position.x, point.position.y)
                                return slot ? list.linkAt(slot, point.position) : ""
                            }
                            cursorShape: link !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onLinkChanged: {
                                if (!view.linkPreview)
                                    return
                                if (link !== "" && Links.kind(link) === "web") {
                                    var h = Kirigami.Units.gridUnit
                                    view.linkPreview.hover(link, parent, Qt.rect(point.position.x, point.position.y - h / 2, 1, h))
                                } else {
                                    view.linkPreview.unhover()
                                }
                            }
                        }
                        onContentYChanged: if (view.linkPreview) view.linkPreview.dismiss()

                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: eventPoint => {
                                var slot = list.itemAt(eventPoint.position.x, eventPoint.position.y)
                                if (slot)
                                    noteMenu.openFor(slot.modelData, list.linkAt(slot, eventPoint.position),
                                                     list.contentItem, eventPoint.position)
                            }
                        }

                        // A card is picked up by holding it still for a moment; after that it follows the pointer in any
                        // direction (towards the rail to give it a group, up/down to put it in another place).
                        // Moving before the hold is over is a scroll.
                        PointHandler {
                            id: hold
                            acceptedButtons: Qt.LeftButton
                            property bool armed: false
                            property bool moved: false
                            property string pressedKey: ""    // card under a press that may still turn into a hold
                            property bool carried: false      // this press picked a card up: its release is not a tap
                            readonly property real slop: Kirigami.Units.gridUnit * 0.6

                            onActiveChanged: {
                                if (active) {
                                    moved = false
                                    carried = false
                                    var pressed = list.itemAt(point.pressPosition.x, point.pressPosition.y)
                                    pressedKey = pressed ? pressed.modelData.key : ""
                                } else {
                                    pressedKey = ""
                                }
                                if (!active && armed) {
                                    armed = false
                                    view.endDrag()
                                }
                            }
                            onPointChanged: {
                                if (!active)
                                    return
                                if (armed) {
                                    view.moveDrag(point.scenePosition)
                                } else if (Math.abs(point.position.x - point.pressPosition.x) > slop
                                           || Math.abs(point.position.y - point.pressPosition.y) > slop) {
                                    moved = true
                                    pressedKey = ""
                                }
                            }
                        }

                        Timer {
                            interval: 450
                            running: hold.active && !hold.armed && !hold.moved
                            onTriggered: {
                                var slot = list.itemAt(hold.point.pressPosition.x, hold.point.pressPosition.y)
                                if (!slot)
                                    return
                                hold.armed = true
                                hold.pressedKey = ""
                                hold.carried = true
                                view.beginDrag(slot.modelData, slot.cardItem, hold.point.scenePosition)
                            }
                        }

                        // Cards slide to their new places when notes appear, vanish or the order changes.
                        displaced: Transition {
                            enabled: !view.reordering
                            NumberAnimation { properties: "y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                        }
                        remove: Transition {
                            NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.shortDuration }
                        }

                        // A slot around the card (its height never changes); during a drag the card slides inside it.
                        delegate: Item {
                            id: slot
                            required property int index
                            required property var modelData
                            readonly property bool dragged: dragLayer.active && dragLayer.noteKey === modelData.key
                            readonly property alias cardItem: card
                            // The card slides out of the way of the carried one (see insertIndex).
                            readonly property real shift: {
                                var t = view.insertIndex, c = view.carriedIndex
                                if (t < 0 || c < 0 || dragged)
                                    return 0
                                var d = view.dragHeight + list.spacing
                                if (t < c && index >= t && index < c)
                                    return d
                                if (t > c && index > c && index <= t)
                                    return -d
                                return 0
                            }

                            width: list.width
                            height: card.implicitHeight

                            // The placeholder takes the place of the slot it lands on. A binding, not a one-off
                            // measurement: while the list scrolls the slots are created and laid out later.
                            Binding {
                                target: view
                                property: "placeholderY"
                                when: view.carriedIndex >= 0 && view.insertIndex === slot.index
                                value: slot.index <= view.carriedIndex ? slot.y : slot.y + slot.height - view.dragHeight
                            }

                            NoteCard {
                                id: card
                                vm: view.vm
                                y: slot.shift
                                Behavior on y {
                                    enabled: dragLayer.active
                                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                                }
                                width: slot.width
                                // Carried: the placeholder stands in; without one (nowhere to drop) it stays dimmed.
                                opacity: slot.dragged ? (view.insertIndex >= 0 ? 0 : 0.35) : 1
                                // Pressed in place: the card sinks a little, a hint that holding picks it up.
                                scale: hold.pressedKey === slot.modelData.key ? 0.97 : 1
                                Behavior on scale {
                                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                                }
                                Behavior on opacity {
                                    NumberAnimation { duration: Kirigami.Units.shortDuration }
                                }
                                note: slot.modelData
                                showAccount: view.vm.showAccounts
                                accountIcon: view.vm.accountIcon(slot.modelData.accountKey)
                            }
                        }

                        // Marks where the carried note would land.
                        Rectangle {
                            // In content coordinates, like the slots (otherwise it drifts by the scrolled distance).
                            parent: list.contentItem
                            visible: view.insertIndex >= 0
                            x: 0
                            y: view.placeholderY
                            Behavior on y {
                                enabled: view.placeholderLive
                                NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                            }
                            width: list.width
                            height: view.dragHeight
                            radius: Kirigami.Units.smallSpacing * 2
                            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.12)
                            border.width: 2
                            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.6)
                        }

                        PlasmaComponents.Label {
                            anchors.centerIn: parent
                            width: parent.width - Kirigami.Units.gridUnit * 2
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            opacity: 0.7
                            visible: list.count === 0 && !view.vm.syncing
                            text: !view.vm.loaded ? tr.i18n("Nothing here yet.")
                                  : view.vm.searchText !== "" ? tr.i18n("No notes match your search.")
                                  : tr.i18n("No notes.")
                        }
                    }
                }
            }
        }
    }

    // Floats above the layout while a note is dragged; DropAreas in the rail receive its Drag events.
    DragLayer {
        id: dragLayer
        anchors.fill: parent
        z: 100
    }

    // Hidden field used only to reach the clipboard (plain QML has no clipboard API).
    TextEdit { id: clipboard; visible: false }
    function copyToClipboard(text) {
        clipboard.text = text
        clipboard.selectAll()
        clipboard.copy()
        clipboard.text = ""
    }

    PlasmaExtras.Menu {
        id: noteMenu
        property var note: null
        property string link: ""    // the link under the pointer, if any
        readonly property string linkKind: Links.kind(link)
        readonly property bool inTrash: note !== null && note.trashed
        readonly property var colors: note !== null && view.vm.capabilities(note.accountKey)
                                      ? view.vm.capabilities(note.accountKey).colors : []
        readonly property var backgrounds: note !== null && view.vm.capabilities(note.accountKey)
                                           && view.vm.capabilities(note.accountKey).backgrounds
                                           ? view.vm.capabilities(note.accountKey).backgrounds : []

        // The menu is a window of its own (native look, shadow); it opens at the pointer.
        function openFor(n, url, item, position) {
            note = n
            link = url
            visualParent = item
            open(Math.round(position.x), Math.round(position.y))
        }

        PlasmaExtras.MenuItem {
            visible: noteMenu.link !== ""
            text: noteMenu.linkKind === "phone" ? tr.i18n("Call")
                : noteMenu.linkKind === "email" ? tr.i18n("Send e-mail") : tr.i18n("Open link")
            icon: noteMenu.linkKind === "phone" ? "call-start"
                : noteMenu.linkKind === "email" ? "mail-message-new" : "internet-web-browser"
            onClicked: Qt.openUrlExternally(noteMenu.link)
        }
        PlasmaExtras.MenuItem {
            visible: noteMenu.link !== ""
            text: noteMenu.linkKind === "phone" ? tr.i18n("Copy phone number")
                : noteMenu.linkKind === "email" ? tr.i18n("Copy e-mail address") : tr.i18n("Copy link address")
            icon: "edit-copy"
            onClicked: view.copyToClipboard(Links.address(noteMenu.link))
        }
        PlasmaExtras.MenuItem { separator: true; visible: noteMenu.link !== "" }
        PlasmaExtras.MenuItem {
            visible: !noteMenu.inTrash
            text: noteMenu.note !== null && noteMenu.note.pinned ? tr.i18n("Unpin") : tr.i18n("Pin")
            icon: "pin"
            onClicked: view.vm.setPinned(noteMenu.note.key, !noteMenu.note.pinned)
        }
        PlasmaExtras.MenuItem {
            visible: !noteMenu.inTrash && (noteMenu.colors.length > 0 || noteMenu.backgrounds.length > 0)
            text: noteMenu.backgrounds.length > 0 ? tr.i18n("Color and background…") : tr.i18n("Color…")
            icon: "color-management"
            onClicked: colorPopup.openFor(noteMenu.note)
        }
        PlasmaExtras.MenuItem {
            text: tr.i18n("Copy as text")
            icon: "edit-copy"
            onClicked: view.copyToClipboard(view.vm.noteText(noteMenu.note.key, { open: tr.i18n("Not done:"), done: tr.i18n("Done:") }))
        }
        PlasmaExtras.MenuItem {
            visible: !noteMenu.inTrash
            text: noteMenu.note !== null && noteMenu.note.archived ? tr.i18n("Unarchive") : tr.i18n("Archive")
            icon: "archive-insert"
            onClicked: view.vm.archiveNote(noteMenu.note.key, !noteMenu.note.archived)
        }
        PlasmaExtras.MenuItem {
            visible: !noteMenu.inTrash
            text: tr.i18n("Move to trash")
            icon: "user-trash"
            onClicked: view.vm.trashNote(noteMenu.note.key)
        }
        PlasmaExtras.MenuItem {
            visible: noteMenu.inTrash
            text: tr.i18n("Restore")
            icon: "edit-undo"
            onClicked: view.vm.restoreNote(noteMenu.note.key)
        }
        PlasmaExtras.MenuItem {
            visible: noteMenu.inTrash
            text: tr.i18n("Delete forever…")
            icon: "edit-delete"
            onClicked: confirmDelete.openFor(noteMenu.note)
        }
    }

    QQC2.Popup {
        id: colorPopup
        property var note: null
        parent: view
        x: Math.round((view.width - width) / 2)
        y: Math.round(view.height / 3)
        padding: Kirigami.Units.largeSpacing
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

        function openFor(n) {
            note = n
            open()
        }

        contentItem: ColorPicker {
            vm: view.vm
            colors: colorPopup.note !== null && view.vm.capabilities(colorPopup.note.accountKey)
                    ? view.vm.capabilities(colorPopup.note.accountKey).colors : []
            current: colorPopup.note !== null ? colorPopup.note.color : "DEFAULT"
            backgrounds: colorPopup.note !== null && view.vm.capabilities(colorPopup.note.accountKey)
                         && view.vm.capabilities(colorPopup.note.accountKey).backgrounds
                         ? view.vm.capabilities(colorPopup.note.accountKey).backgrounds : []
            currentBackground: colorPopup.note !== null ? (colorPopup.note.background || "NONE") : "NONE"
            onPicked: name => {
                view.vm.setColor(colorPopup.note.key, name)
                colorPopup.close()
            }
            onPickedBackground: name => {
                view.vm.setBackground(colorPopup.note.key, name)
                colorPopup.close()
            }
        }
    }

    QQC2.Dialog {
        id: confirmDelete
        property var note: null
        parent: view
        anchors.centerIn: parent
        modal: true
        title: tr.i18n("Delete forever?")
        width: Math.min(view.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 20)
        standardButtons: QQC2.Dialog.Yes | QQC2.Dialog.No
        function openFor(n) {
            note = n
            open()
        }
        // The label gets the dialog's (fixed) width first, so its height can't feed back into the width.
        contentItem: Item {
            implicitHeight: deleteMessage.implicitHeight
            PlasmaComponents.Label {
                id: deleteMessage
                width: parent.width
                wrapMode: Text.Wrap
                text: tr.i18n("This note will be deleted permanently and can't be restored.")
            }
        }
        onAccepted: view.vm.deleteForever(note.key)
    }

    QQC2.Dialog {
        id: confirmEmpty
        parent: view
        anchors.centerIn: parent
        modal: true
        title: tr.i18n("Empty trash?")
        width: Math.min(view.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 20)
        standardButtons: QQC2.Dialog.Yes | QQC2.Dialog.No
        // The label gets the dialog's (fixed) width first, so its height can't feed back into the width.
        contentItem: Item {
            implicitHeight: emptyMessage.implicitHeight
            PlasmaComponents.Label {
                id: emptyMessage
                width: parent.width
                wrapMode: Text.Wrap
                text: tr.i18n("All notes in the trash will be deleted permanently and can't be restored.")
            }
        }
        onAccepted: view.vm.emptyTrash()
    }
}
