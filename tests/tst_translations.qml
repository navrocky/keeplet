import QtQuick
import QtTest
import "../package/contents/ui/i18n/translate.js" as T
import "i18n_strings.js" as Source

// The catalogs in package/contents/ui/i18n/ against the strings of the sources (tests/i18n_strings.js, made by
// scripts/i18n-extract.pl), and the translation functions.
TestCase {
    name: "Translations"

    readonly property var forms: ({ de: 2, es: 2, fr: 2, ru: 3 })

    function key(s) {
        return s.context !== "" ? s.context + "\u0004" + s.text : s.text
    }
    function placeholders(text) {
        return (String(text).match(/%\d/g) || []).sort().filter(function (p, i, a) { return a.indexOf(p) === i }).join(" ")
    }
    function tags(text) {
        return (String(text).match(/<[^>]*>/g) || []).sort().join(" ")
    }

    function test_catalogsComplete() {
        var problems = []
        Object.keys(T.CATALOGS).forEach(function (lang) {
            var messages = T.CATALOGS[lang].messages
            var wanted = {}
            Source.strings.forEach(function (s) {
                var k = key(s)
                wanted[k] = true
                var t = messages[k]
                if (t === undefined) {
                    problems.push(lang + ": missing " + JSON.stringify(k))
                    return
                }
                var list = s.plural !== "" ? t : [t]
                if (s.plural !== "" && (!Array.isArray(t) || t.length !== forms[lang])) {
                    problems.push(lang + ": " + JSON.stringify(k) + " needs " + forms[lang] + " plural forms")
                    return
                }
                list.forEach(function (form) {
                    if (typeof form !== "string" || form === "")
                        problems.push(lang + ": empty " + JSON.stringify(k))
                    else if (placeholders(form) !== placeholders(s.text))
                        problems.push(lang + ": placeholders differ in " + JSON.stringify(k))
                    else if (tags(form) !== tags(s.text))
                        problems.push(lang + ": markup differs in " + JSON.stringify(k))
                })
            })
            Object.keys(messages).forEach(function (k) {
                if (!wanted[k])
                    problems.push(lang + ": unused " + JSON.stringify(k))
            })
        })
        compare(problems.join("\n"), "")
    }

    function test_languages() {
        compare(T.LANGUAGES.map(function (l) { return l.id }).join(","), "en,de,fr,es,ru")
        compare(T.languageName("ru"), "Русский")
        compare(T.languageName("xx"), "xx")
    }

    function test_resolve() {
        compare(T.resolve("de", ["ru-RU"]), "de")
        compare(T.resolve("", ["ru-RU", "en-US"]), "ru")
        compare(T.resolve("", ["pt-BR", "fr_CA", "en"]), "fr")
        compare(T.resolve("", ["en-US", "ru"]), "en")
        compare(T.resolve("", ["pt-BR"]), "en")
        compare(T.resolve("xx", ["es"]), "es")
        compare(T.resolve("", undefined), "en")
    }

    function test_i18n() {
        compare(T.i18n("ru", "Sync failed: %1", ["timeout"]), "Ошибка синхронизации: timeout")
        compare(T.i18n("en", "Sync failed: %1", ["timeout"]), "Sync failed: timeout")
        compare(T.i18n("de", "Not in any catalog %1 %2", ["a"]), "Not in any catalog a %2")
        compare(T.i18n("de", "%1 (%2)", ["a", "b"]), "a (b)")
        compare(T.i18nc("de", "note color", "Red", []), "Rot")
        compare(T.i18nc("de", "other", "Red", []), "Red")
    }

    function test_plural() {
        var ru = function (n) { return T.i18np("ru", "%1 minute", "%1 minutes", n, []) }
        compare(ru(1), "1 минуту")
        compare(ru(3), "3 минуты")
        compare(ru(5), "5 минут")
        compare(ru(11), "11 минут")
        compare(ru(21), "21 минуту")
        compare(ru(112), "112 минут")
        compare(T.i18np("fr", "%1 minute", "%1 minutes", 0, []), "0 minute")
        compare(T.i18np("de", "%1 minute", "%1 minutes", 2, []), "2 Minuten")
        compare(T.i18np("en", "%1 minute", "%1 minutes", 1, []), "1 minute")
        compare(T.i18np("en", "%1 minute", "%1 minutes", 7, []), "7 minutes")
        compare(T.i18np("de", "%1 thing of %2", "%1 things of %2", 2, ["x"]), "2 things of x")
    }
}
