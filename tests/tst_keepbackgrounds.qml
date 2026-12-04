import QtQuick
import QtTest
import "../package/contents/ui/views/keepBackgrounds.js" as KeepBackgrounds
import "../package/contents/ui/views/keepColors.js" as KeepColors
import "../package/contents/code/providers/keep/nodes.js" as Nodes

TestCase {
    name: "KeepBackgrounds"

    function test_namesMatchProviderBackgroundsInOrder() {
        compare(KeepBackgrounds.names().join(), Nodes.BACKGROUNDS.join())
        compare(KeepBackgrounds.names()[0], "NONE")
    }

    function test_everyPictureHasUrlsAndFillsInBothThemes() {
        KeepBackgrounds.names().slice(1).forEach(function (name) {
            verify(KeepBackgrounds.has(name), name)
            ;[false, true].forEach(function (dark) {
                var url = KeepBackgrounds.url(name, dark)
                verify(url.indexOf("https://www.gstatic.com/keep/backgrounds/") === 0, name)
                verify(url.indexOf(dark ? "_dark_" : "_light_") > 0, name)
                verify(KeepBackgrounds.thumbUrl(name, dark) !== "", name)
                verify(/^#[0-9a-f]{6}$/.test(KeepBackgrounds.fill(name, dark)), name)
            })
        })
    }

    function test_noneAndUnknownHaveNoPicture() {
        ;["NONE", "NO_SUCH"].forEach(function (name) {
            verify(!KeepBackgrounds.has(name))
            compare(KeepBackgrounds.url(name, false), "")
            compare(KeepBackgrounds.thumbUrl(name, true), "")
            compare(KeepBackgrounds.fill(name, false), "")
        })
    }

    // Text on a picture uses the color palette's text colors; the picture's top must stay readable.
    function test_textIsReadableOnTheFill() {
        KeepBackgrounds.names().slice(1).forEach(function (name) {
            ;[false, true].forEach(function (dark) {
                var ratio = KeepColors.contrast(KeepColors.textOn("DEFAULT", dark), KeepBackgrounds.fill(name, dark))
                verify(ratio >= 4.5, name + (dark ? " dark " : " light ") + ratio)
            })
        })
    }
}
