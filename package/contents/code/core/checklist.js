.pragma library

// Checklist <-> text. Items are written the way Markdown task lists are: "- [ ] text", "- [x] text", sub-items
// indented by two spaces. Unchecked items come first and checked ones after them, like the editor shows them; when
// both kinds are present each part gets a heading line. Pure functions; used by the note editor to convert and copy
// notes. Headings are user-facing, so the View passes them in: `headings` is {open, done} (both optional).

var LINE = /^(\s*)(?:[-*+]\s+)?\[([ xX]?)\]\s?(.*)$/

// Headings always understood when reading text back (text copied with another language).
var DEFAULT_HEADINGS = { open: "Not done:", done: "Done:" }

// Items split into [unchecked, checked], each keeping the original order. A sub-item keeps its indent only when its
// parent ends up in the same part (a checked sub-item of an unchecked item stands on its own among the checked ones).
function sections(items) {
    var open = [], done = []
    var parentChecked = null
    items.forEach(function (it) {
        var nested = it.indent > 0 && parentChecked !== null
        if (!nested)
            parentChecked = !!it.checked
        var indent = nested && parentChecked === !!it.checked ? 1 : 0
        var copy = { text: it.text, checked: !!it.checked, indent: indent }
        ;(it.checked ? done : open).push(copy)
    })
    return [open, done]
}

// One line per item. Without any checked item the markers are left out: the result is plain text.
// `markers` forces them on (copying to the clipboard).
function toText(items, markers, headings) {
    var any = items.some(function (it) { return it.checked })
    if (!any && !markers)
        return items.map(function (it) { return it.text }).join("\n")
    function line(it) {
        return (it.indent > 0 ? "  " : "") + "- [" + (it.checked ? "x" : " ") + "] " + it.text
    }
    var parts = sections(items)
    if (parts[0].length === 0 || parts[1].length === 0)
        return parts[0].concat(parts[1]).map(line).join("\n")
    var h = headings || DEFAULT_HEADINGS
    function block(title, list) {
        return (title ? [title] : []).concat(list.map(line)).join("\n")
    }
    return block(h.open || "", parts[0]) + "\n\n" + block(h.done || "", parts[1])
}

function _isHeading(line, headings) {
    var t = line.trim().toLowerCase()
    return [headings && headings.open, headings && headings.done, DEFAULT_HEADINGS.open, DEFAULT_HEADINGS.done]
        .some(function (h) { return !!h && h.trim().toLowerCase() === t })
}

// Lines to items: "[x] a", "- [ ] b" give checked / unchecked items, any other non-empty line an unchecked item.
// A line indented by at least one space becomes a sub-item when `nested` is true. Heading lines (see toText) are
// skipped; the first item after one is never a sub-item.
function fromText(text, nested, headings) {
    var items = []
    var sectionStart = true
    text.split("\n").forEach(function (line) {
        if (line.trim() === "")
            return
        if (_isHeading(line, headings)) {
            sectionStart = true
            return
        }
        var m = LINE.exec(line)
        var lead = m ? m[1] : /^\s*/.exec(line)[0]
        items.push({
            id: "",
            text: m ? m[3] : line.trim(),
            checked: !!m && m[2].toLowerCase() === "x",
            indent: nested && lead.length > 0 && !sectionStart ? 1 : 0
        })
        sectionStart = false
    })
    return items
}

// A whole note as text: title, blank line, body (checklists with Markdown check marks, always).
function noteText(note, headings) {
    var body = note.type === "LIST" ? toText(note.items, true, headings) : (note.text || "")
    return [note.title || "", body].filter(function (p) { return p !== "" }).join("\n\n")
}
