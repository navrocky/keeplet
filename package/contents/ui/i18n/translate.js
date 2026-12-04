.pragma library
.import "de.js" as De
.import "es.js" as Es
.import "fr.js" as Fr
.import "ru.js" as Ru

// The widget's own translations (the KDE i18n() catalogs follow only the system language, and the widget has a
// language setting of its own). Catalogs are de.js, es.js, ... next to this file: `messages` maps an English source
// string to its translation, a plural (i18np) to an array of forms ordered as the language's `plural(n)` numbers them,
// and a string with a context (i18nc) is keyed "context\u0004text" (gettext's msgctxt). English is the source
// language and has no catalog. A missing translation shows the English text.

// Languages in the language setting, in their own names. "" (automatic) is added by the View.
var LANGUAGES = [
    { id: "en", name: "English" },
    { id: "de", name: De.name },
    { id: "fr", name: Fr.name },
    { id: "es", name: Es.name },
    { id: "ru", name: Ru.name }
]

var CATALOGS = { de: De, es: Es, fr: Fr, ru: Ru }

function languageName(id) {
    for (var i = 0; i < LANGUAGES.length; i++) {
        if (LANGUAGES[i].id === id)
            return LANGUAGES[i].name
    }
    return id
}

function englishPlural(n) { return n === 1 ? 0 : 1 }

function supported(id) {
    return id === "en" || CATALOGS.hasOwnProperty(id)
}

// The language to show: the setting when it names a known language, else the first known one of the system's UI
// languages (Qt.locale().uiLanguages: KDE's language list, "ru-RU", "de", "en-US", ...), else English.
function resolve(setting, uiLanguages) {
    if (setting && supported(setting))
        return setting
    var list = uiLanguages || []
    for (var i = 0; i < list.length; i++) {
        var id = String(list[i]).split(/[-_.@]/)[0].toLowerCase()
        if (supported(id))
            return id
    }
    return "en"
}

// "%1".."%9" replaced by args[0..]; a placeholder without an argument stays as it is.
function substitute(text, args) {
    return String(text).replace(/%(\d)/g, function (m, d) {
        var i = parseInt(d) - 1
        return i < args.length && args[i] !== undefined && args[i] !== null ? String(args[i]) : m
    })
}

function lookup(lang, key) {
    var catalog = CATALOGS[lang]
    if (!catalog || !catalog.messages.hasOwnProperty(key))
        return undefined
    return catalog.messages[key]
}

function i18n(lang, text, args) {
    var t = lookup(lang, text)
    return substitute(typeof t === "string" && t !== "" ? t : text, args || [])
}

function i18nc(lang, context, text, args) {
    var t = lookup(lang, context + "\u0004" + text)
    return substitute(typeof t === "string" && t !== "" ? t : text, args || [])
}

// %1 is n; further arguments are %2...
function i18np(lang, singular, plural, n, args) {
    var all = [n].concat(args || [])
    var forms = lookup(lang, singular)
    if (Array.isArray(forms) && forms.length > 0) {
        var i = CATALOGS[lang].plural(n)
        if (i < forms.length && forms[i])
            return substitute(forms[i], all)
    }
    return substitute(englishPlural(n) === 0 ? singular : plural, all)
}
