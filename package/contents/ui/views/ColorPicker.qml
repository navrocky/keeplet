import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "keepColors.js" as KeepColors
import "keepBackgrounds.js" as KeepBackgrounds
import "../i18n"

// Swatch grids for choosing a note color and a background picture. Presentation only: the owner decides
// what a pick does.
Item {
    id: picker
    Translator { id: tr }

    // Color names offered (provider capability `colors`); the first is the "no color" default.
    property var colors: KeepColors.names()
    property string current: "DEFAULT"
    // Background names offered (provider capability `backgrounds`); empty hides the row.
    property var backgrounds: []
    property string currentBackground: "NONE"
    // NotesViewModel, for the background pictures (cached); optional.
    property var vm: null
    property bool dark: KeepColors.isDark(Kirigami.Theme.backgroundColor)
    property int columns: 6

    signal picked(string name)
    signal pickedBackground(string name)

    readonly property int swatch: Kirigami.Units.gridUnit * 2

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    // Color names are user-facing text, so they are translated here.
    function label(name) {
        switch (name) {
        case "DEFAULT": return tr.i18nc("note color", "Default")
        case "RED": return tr.i18nc("note color", "Red")
        case "ORANGE": return tr.i18nc("note color", "Orange")
        case "YELLOW": return tr.i18nc("note color", "Yellow")
        case "GREEN": return tr.i18nc("note color", "Green")
        case "TEAL": return tr.i18nc("note color", "Teal")
        case "BLUE": return tr.i18nc("note color", "Blue")
        case "CERULEAN": return tr.i18nc("note color", "Dark blue")
        case "PURPLE": return tr.i18nc("note color", "Purple")
        case "PINK": return tr.i18nc("note color", "Pink")
        case "BROWN": return tr.i18nc("note color", "Brown")
        case "GRAY": return tr.i18nc("note color", "Gray")
        default: return name
        }
    }

    function backgroundLabel(name) {
        switch (name) {
        case "NONE": return tr.i18nc("note background", "No background")
        case "GROCERIES": return tr.i18nc("note background", "Groceries")
        case "FOOD": return tr.i18nc("note background", "Food")
        case "MUSIC": return tr.i18nc("note background", "Music")
        case "RECIPES": return tr.i18nc("note background", "Recipes")
        case "NOTES": return tr.i18nc("note background", "Notes")
        case "PLACES": return tr.i18nc("note background", "Places")
        case "TRAVEL": return tr.i18nc("note background", "Travel")
        case "VIDEO": return tr.i18nc("note background", "Video")
        case "CELEBRATION": return tr.i18nc("note background", "Celebration")
        default: return name
        }
    }

    ColumnLayout {
        id: column
        spacing: Kirigami.Units.largeSpacing

        GridLayout {
            id: grid
            visible: picker.colors.length > 0
            columns: picker.columns
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing

            Repeater {
                model: picker.colors

                Rectangle {
                    id: swatch
                    required property string modelData
                    readonly property bool isCurrent: modelData === picker.current
                    readonly property string shade: KeepColors.background(modelData, picker.dark)

                    Layout.preferredWidth: picker.swatch
                    Layout.preferredHeight: picker.swatch
                    radius: width / 2
                    color: shade !== "" ? shade : Kirigami.Theme.backgroundColor
                    border.width: isCurrent ? 3 : 1
                    border.color: isCurrent ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.3)

                    // "No color" is drawn as an empty circle with a slash.
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        visible: swatch.shade === ""
                        source: "dialog-cancel"
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        opacity: 0.6
                    }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        visible: swatch.isCurrent && swatch.shade !== ""
                        source: "checkmark"
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        color: KeepColors.textOn(swatch.modelData, picker.dark)
                    }

                    TapHandler {
                        onTapped: picker.picked(swatch.modelData)
                        cursorShape: Qt.PointingHandCursor
                    }

                    QQC2.ToolTip.text: picker.label(modelData)
                    QQC2.ToolTip.visible: hover.hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    HoverHandler { id: hover }
                }
            }
        }

        Kirigami.Separator {
            Layout.fillWidth: true
            visible: grid.visible && backgroundGrid.visible
        }

        GridLayout {
            id: backgroundGrid
            visible: picker.backgrounds.length > 0
            columns: picker.columns
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing

            Repeater {
                model: picker.backgrounds

                Rectangle {
                    id: tile
                    required property string modelData
                    readonly property bool isCurrent: modelData === picker.currentBackground
                    readonly property bool pictured: KeepBackgrounds.has(modelData)

                    Layout.preferredWidth: picker.swatch
                    Layout.preferredHeight: picker.swatch
                    radius: width / 2
                    color: pictured ? KeepBackgrounds.fill(modelData, picker.dark) : Kirigami.Theme.backgroundColor

                    // The picture, cut to a circle (NoteBackground does the rounding).
                    NoteBackground {
                        anchors.fill: parent
                        background: tile.modelData
                        dark: picker.dark
                        vm: picker.vm
                        radius: width / 2
                        thumbnail: true
                    }

                    // The ring is drawn above the picture.
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: tile.isCurrent ? 3 : 1
                        border.color: tile.isCurrent ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.3)
                    }

                    // "No background" is drawn like "no color": an empty circle with a slash.
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        visible: !tile.pictured
                        source: "dialog-cancel"
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        opacity: 0.6
                    }

                    TapHandler {
                        onTapped: picker.pickedBackground(tile.modelData)
                        cursorShape: Qt.PointingHandCursor
                    }

                    QQC2.ToolTip.text: picker.backgroundLabel(modelData)
                    QQC2.ToolTip.visible: tileHover.hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    HoverHandler { id: tileHover }
                }
            }
        }
    }
}
