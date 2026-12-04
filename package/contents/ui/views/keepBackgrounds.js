.pragma library

// Presentation of note background pictures (Keep's gallery). Provider background names (GROCERIES, ...)
// map to Keep's own pictures on gstatic, a light and a dark one, like the Keep apps; "NONE" and unknown
// names mean "no picture". A picture is drawn instead of the note color. Until it loads (or without
// network) the note gets the picture's top color, so it looks the same, only without the drawing.

var BASE = "https://www.gstatic.com/keep/backgrounds/"

// name -> file stem, top color on the light and the dark picture, whether gstatic has small thumbnails.
var _pictures = {
    GROCERIES:   { file: "grocery",     light: "#eee7d6", dark: "#284d87", thumb: { light: true, dark: true } },
    FOOD:        { file: "food",        light: "#f7d4c7", dark: "#2e454a", thumb: { light: true, dark: true } },
    MUSIC:       { file: "music",       light: "#bdcfd6", dark: "#445051", thumb: { light: true, dark: true } },
    RECIPES:     { file: "recipe",      light: "#fdb189", dark: "#6c2d2a", thumb: { light: true, dark: true } },
    NOTES:       { file: "notes",       light: "#ffedc2", dark: "#225ac9", thumb: { light: true, dark: false } },
    PLACES:      { file: "places",      light: "#f1e4de", dark: "#834d5a", thumb: { light: true, dark: true } },
    TRAVEL:      { file: "travel",      light: "#96d0ef", dark: "#153962", thumb: { light: true, dark: true } },
    VIDEO:       { file: "video",       light: "#ffce96", dark: "#50536c", thumb: { light: true, dark: true } },
    CELEBRATION: { file: "celebration", light: "#fa6156", dark: "#282845", thumb: { light: false, dark: false } }
}

// Display order of the swatches; the first one is "no picture".
var NAMES = ["NONE", "GROCERIES", "FOOD", "MUSIC", "RECIPES", "NOTES", "PLACES", "TRAVEL", "VIDEO", "CELEBRATION"]

function names() {
    return NAMES.slice()
}

// True when the name has a picture ("NONE" and unknown names do not).
function has(name) {
    return name in _pictures
}

// Picture URL, "" when there is none.
function url(name, dark) {
    var p = _pictures[name]
    return p ? BASE + p.file + (dark ? "_dark" : "_light") + "_0609.svg" : ""
}

// Small picture for a swatch; the full one where gstatic has no thumbnail.
function thumbUrl(name, dark) {
    var p = _pictures[name]
    if (!p)
        return ""
    return p.thumb[dark ? "dark" : "light"] ? BASE + p.file + (dark ? "_dark" : "_light") + "_thumb_0615.svg"
                                           : url(name, dark)
}

// Color of the note under the picture, "" when there is no picture.
function fill(name, dark) {
    var p = _pictures[name]
    return p ? (dark ? p.dark : p.light) : ""
}
