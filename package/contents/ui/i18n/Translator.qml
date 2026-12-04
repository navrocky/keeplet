import QtQuick
import org.kde.plasma.plasmoid
import "translate.js" as T

// Translates a View's text into the widget's language. Every View file that shows text has one (`Translator { id: tr }`)
// and calls tr.i18n / tr.i18nc / tr.i18np like KDE's i18n functions. Bindings that call them follow the language
// setting at once: the functions read `lang`.
QtObject {
    // The "language" setting of this widget; "" follows the system. Outside a widget (tests) Plasmoid is missing: "".
    property string language: {
        try {
            return Plasmoid.configuration.language || ""
        } catch (e) {
            return ""
        }
    }
    readonly property string lang: T.resolve(language, Qt.locale().uiLanguages)
    // For the language setting: what "automatic" gives, and the languages offered ({ id, name }).
    readonly property string systemLang: T.resolve("", Qt.locale().uiLanguages)
    readonly property var languages: T.LANGUAGES

    function languageName(id) {
        return T.languageName(id)
    }

    function i18n(text) {
        return T.i18n(lang, text, Array.prototype.slice.call(arguments, 1))
    }
    function i18nc(context, text) {
        return T.i18nc(lang, context, text, Array.prototype.slice.call(arguments, 2))
    }
    function i18np(singular, plural, n) {
        return T.i18np(lang, singular, plural, n, Array.prototype.slice.call(arguments, 3))
    }
}
