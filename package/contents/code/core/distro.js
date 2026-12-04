.pragma library

// The Linux distribution the widget runs on (from os-release(5)) and how to install a missing Qt module there.
// Used for the "QtQuick.LocalStorage is missing" instruction (views/MissingStorageView.qml).

// {id, idLike: [ids], name} of an os-release file's text; id is "" when nothing could be read.
function parseOsRelease(text) {
    var fields = {}
    String(text || "").split("\n").forEach(function (line) {
        var m = /^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/.exec(line)
        if (!m)
            return
        var v = m[2]
        var q = v.charAt(0)
        if ((q === '"' || q === "'") && v.length >= 2 && v.charAt(v.length - 1) === q)
            v = v.slice(1, -1).replace(/\\(["'$`\\])/g, "$1")
        fields[m[1]] = v
    })
    return {
        id: (fields.ID || "").toLowerCase(),
        idLike: (fields.ID_LIKE || "").toLowerCase().split(/\s+/).filter(function (s) { return s !== "" }),
        name: fields.PRETTY_NAME || fields.NAME || ""
    }
}

// Families with a known package for QtQuick.LocalStorage, checked in this order against ID, then ID_LIKE.
var FAMILIES = [
    { family: "debian", ids: ["debian", "ubuntu", "kubuntu", "neon"],
      command: "sudo apt install qml6-module-qtquick-localstorage" },
    { family: "suse", ids: ["suse", "opensuse", "opensuse-tumbleweed", "opensuse-leap", "opensuse-slowroll", "sles", "sled"],
      command: "sudo zypper install qt6-declarative-imports" },
    { family: "fedora", ids: ["fedora", "rhel", "centos", "rocky", "almalinux"],
      command: "sudo dnf install qt6-qtdeclarative" },
    { family: "arch", ids: ["arch", "archlinux", "manjaro", "endeavouros", "cachyos"],
      command: "sudo pacman -S qt6-declarative" }
]

function _byId(id) {
    for (var i = 0; i < FAMILIES.length; i++) {
        if (FAMILIES[i].ids.indexOf(id) >= 0)
            return FAMILIES[i]
    }
    return null
}

// {family, command} for installing QtQuick.LocalStorage on `info` (parseOsRelease()); family "unknown"
// and an empty command when the distribution is not recognized.
function storageModulePackage(info) {
    var candidates = info ? [info.id].concat(info.idLike || []) : []
    for (var i = 0; i < candidates.length; i++) {
        var f = candidates[i] ? _byId(candidates[i]) : null
        if (f)
            return { family: f.family, command: f.command }
    }
    return { family: "unknown", command: "" }
}
