import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import "keepBackgrounds.js" as KeepBackgrounds

// A note's background picture (KeepBackgrounds), cut to the note's rounded corners. Like Keep, it covers the
// whole note and is anchored to its bottom. Nothing is drawn until the picture has loaded (or at all without
// network): the owner paints KeepBackgrounds.fill() underneath, the picture's own top color, and the picture
// fades in over it. A picture already in the image cache is there at once, without fading.
// The rounding needs shaders; with the software renderer the picture is drawn with square corners instead.
Item {
    id: root

    property string background: "NONE"
    property bool dark: false
    property real radius: 0
    // The small picture, for swatches.
    property bool thumbnail: false
    // NotesViewModel: serves the pictures from its cache. Without one they are loaded from the web directly.
    property var vm: null

    readonly property string url: thumbnail ? KeepBackgrounds.thumbUrl(background, dark)
                                            : KeepBackgrounds.url(background, dark)
    readonly property string source: vm !== null ? (vm.picturesVersion, vm.pictureSource(url)) : url
    // Square pictures cover the note: render them at its longer side, in steps so that notes of similar
    // size share one rendering in the image cache and resizing doesn't re-render all the time.
    readonly property int side: thumbnail ? 64 : Math.max(256, Math.ceil(Math.max(width, height) / 256) * 256)

    readonly property bool shaders: GraphicsInfo.api !== GraphicsInfo.Software

    visible: url !== "" && opacity > 0
    opacity: picture.status === Image.Ready ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }

    Image {
        id: picture
        anchors.fill: parent
        visible: !root.shaders
        source: root.source
        sourceSize.width: root.side
        sourceSize.height: root.side
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignBottom
        asynchronous: true
        cache: true
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: root.shaders
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.shaders
        source: picture
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
