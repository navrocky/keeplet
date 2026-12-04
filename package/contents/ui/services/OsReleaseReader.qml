import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Runs `cat` on os-release through Plasma5Support's executable engine (pure QML cannot read local files:
// XMLHttpRequest refuses file:// in Qt 6). Only OsRelease.qml loads this file.
P5Support.DataSource {
    id: reader

    signal finished(string text)

    readonly property string _cmd: "cat /etc/os-release 2>/dev/null || cat /usr/lib/os-release"

    engine: "executable"

    function start() { connectSource(_cmd) }

    onNewData: (source, data) => {
        disconnectSource(source)
        reader.finished(data["exit code"] === 0 ? String(data["stdout"] || "") : "")
    }
}
