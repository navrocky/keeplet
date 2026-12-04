import QtQuick
import QtTest
import "../package/contents/ui/services" as Services

TestCase {
    id: tc
    name: "PictureCache"
    when: windowShown

    readonly property string url: "https://example.org/pic.svg"
    readonly property string svg: "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"4\" height=\"4\"><rect width=\"4\" height=\"4\" fill=\"#123456\"/></svg>"

    // In-memory stand-in for services/LocalDb.qml.
    Component {
        id: dbComp
        QtObject {
            property var data: ({})
            function get(ns, key) { return Promise.resolve(data[ns + "/" + key] || "") }
            function set(ns, key, v) { data[ns + "/" + key] = v; return Promise.resolve() }
            function remove(ns, key) { delete data[ns + "/" + key]; return Promise.resolve() }
            function drain() {}
        }
    }
    Component { id: cacheComp; Services.PictureCache {} }

    // fetch stand-in: answers with `answer` (a string, or an Error to fail) and counts the calls.
    function make(stored, answer) {
        var db = dbComp.createObject(tc, { data: stored || {} })
        var calls = []
        var cache = cacheComp.createObject(tc, { db: db, retryDelay: 50 })
        cache.fetch = function (u) {
            calls.push(u)
            return answer instanceof Error ? Promise.reject(answer) : Promise.resolve(answer)
        }
        return { db: db, cache: cache, calls: calls }
    }

    function test_downloadsOnceStoresAndServesADataUrl() {
        var c = make({}, svg)
        compare(c.cache.source(url), "")             // not here yet
        compare(c.cache.source(url), "")             // asked again while loading: no second download
        tryVerify(function () { return c.cache.version > 0 })
        var s = c.cache.source(url)
        verify(s.indexOf("data:image/svg+xml") === 0)
        compare(decodeURIComponent(s.substring(s.indexOf(",") + 1)), svg)
        compare(c.calls.length, 1)
        compare(c.db.data["pictures/" + url], svg)
    }

    function test_storedPictureIsNotDownloaded() {
        var stored = {}
        stored["pictures/" + url] = svg
        var c = make(stored, new Error("offline"))
        c.cache.source(url)
        tryVerify(function () { return c.cache.source(url) !== "" })
        compare(c.calls.length, 0)
    }

    function test_failedDownloadIsRetriedLater() {
        var c = make({}, new Error("offline"))
        c.cache.source(url)
        tryVerify(function () { return c.calls.length === 1 })
        var v = c.cache.version
        compare(c.cache.source(url), "")
        compare(c.calls.length, 1)                     // not again before retryDelay
        tryVerify(function () { return c.cache.version > v })   // the timer asks the bindings again
        c.cache.source(url)
        tryVerify(function () { return c.calls.length === 2 })
    }

    function test_rejectsWhatIsNotAnSvgOrTooBig() {
        var c = make({}, "<html>error page</html>")
        c.cache.source(url)
        tryVerify(function () { return c.calls.length === 1 })
        wait(20)
        compare(c.cache.source(url), "")
        verify(!(("pictures/" + url) in c.db.data))

        var big = make({}, svg)
        big.cache.maxBytes = 10
        big.cache.source(url)
        tryVerify(function () { return big.calls.length === 1 })
        wait(20)
        compare(big.cache.source(url), "")
    }

    function test_emptyUrl() {
        var c = make({}, svg)
        compare(c.cache.source(""), "")
        compare(c.calls.length, 0)
    }
}
