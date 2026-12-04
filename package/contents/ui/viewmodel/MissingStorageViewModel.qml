import QtQuick
import "../../code/core/distro.js" as Distro

// What to tell the user when QtQuick.LocalStorage is missing: the distribution and its install command.
// Dependency: `osRelease` (services/OsRelease.qml or a stand-in with `text` and `done`).
QtObject {
    id: vm

    required property var osRelease

    readonly property bool detecting: !osRelease.done
    readonly property var _info: Distro.parseOsRelease(osRelease.text)
    readonly property var _package: Distro.storageModulePackage(_info)

    // "debian", "suse", "fedora", "arch" or "unknown" (also while detecting).
    readonly property string family: detecting ? "unknown" : _package.family
    readonly property string command: detecting ? "" : _package.command
    // The distribution's own name (PRETTY_NAME), "" when unknown.
    readonly property string distroName: detecting ? "" : _info.name
}
