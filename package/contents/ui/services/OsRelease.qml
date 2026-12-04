import QtQuick

// Text of /etc/os-release (falls back to /usr/lib/os-release), read once when created.
// The reading is in OsReleaseReader.qml, loaded at run time: without the Plasma5Support module (or when the
// command fails) `text` stays "" and `done` becomes true.
QtObject {
    id: service

    property string text: ""
    property bool done: false
    property var _reader: null

    function _finish(text) {
        service.text = text || ""
        service.done = true
        if (_reader) {
            _reader.destroy()
            _reader = null
        }
    }

    Component.onCompleted: {
        var comp = Qt.createComponent("OsReleaseReader.qml")
        if (comp.status !== Component.Ready) {
            _finish("")
            return
        }
        _reader = comp.createObject(service)
        if (!_reader) {
            _finish("")
            return
        }
        _reader.finished.connect(_finish)
        _reader.start()
    }
}
