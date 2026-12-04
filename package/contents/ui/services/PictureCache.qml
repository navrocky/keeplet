import QtQuick

// Keeps SVG pictures from the web (note backgrounds) in the shared database, so each one is downloaded once and
// never again, and hands them out as data: URLs. Qt Quick has no disk cache for network images and downloads a
// picture again for every size it is drawn at; a data: URL is only rendered.
//
// source(url) answers at once: the data: URL when the picture is here, otherwise "" and the picture is loaded
// (from the database, else downloaded). `version` goes up whenever a picture arrives, so bindings that call
// source() should depend on it. A failed download is retried after retryDelay (`version` goes up then too, so
// the pictures still wanted are asked for again).
QtObject {
    id: cache

    property var db: null
    property int version: 0
    // Pictures larger than this are not stored (and not shown); Keep's are at most ~130 KB.
    property int maxBytes: 512 * 1024
    property int retryDelay: 60 * 1000
    // fn(url) -> Promise of the SVG text; null = download it. Replaced by tests.
    property var fetch: null

    readonly property string _ns: "pictures"
    property var _ready: ({})     // url -> data: URL
    property var _busy: ({})      // url -> true while loading
    property var _failed: ({})    // url -> time of the last failure (ms)

    function source(url) {
        if (!url)
            return ""
        var ready = _ready[url]
        if (ready !== undefined)
            return ready
        if (!_busy[url] && !(Date.now() - (_failed[url] || 0) < retryDelay))
            _load(url)
        return ""
    }

    function _load(url) {
        _busy[url] = true
        var stored = db ? db.get(_ns, url) : Promise.resolve("")
        stored.then(function (text) {
            if (_valid(text)) {
                _done(url, text)
                return
            }
            return Promise.resolve((cache.fetch || cache._download)(url)).then(function (fetched) {
                if (!_valid(fetched))
                    throw new Error("not an SVG picture")
                if (db)
                    db.set(_ns, url, fetched)
                _done(url, fetched)
            })
        }).catch(function () {
            delete _busy[url]
            _failed[url] = Date.now()
            _retry.restart()
        })
    }

    property Timer _retry: Timer {
        interval: cache.retryDelay
        onTriggered: {
            cache._failed = {}
            cache.version++
        }
    }

    function _valid(text) {
        return typeof text === "string" && text.length > 0 && text.length <= maxBytes && text.indexOf("<svg") >= 0
    }

    function _done(url, text) {
        _ready[url] = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(text)
        delete _busy[url]
        delete _failed[url]
        version++
    }

    function _download(url) {
        return new Promise(function (resolve, reject) {
            var xhr = new XMLHttpRequest()
            xhr.onreadystatechange = function () {
                if (xhr.readyState !== XMLHttpRequest.DONE)
                    return
                if (xhr.status === 200)
                    resolve(xhr.responseText)
                else
                    reject(new Error("HTTP " + xhr.status))
            }
            xhr.open("GET", url)
            xhr.send()
        })
    }
}
