import QtQuick
import QtTest
import "../package/contents/ui/i18n"

// Translator outside a widget (no Plasmoid): the language follows its property, and bindings that call it update.
TestCase {
    name: "Translator"

    Translator { id: tr }
    Text { id: label; text: tr.i18n("Sync failed: %1", "x") + " / " + tr.i18np("%1 minute", "%1 minutes", 5) }

    function cleanup() { tr.language = "" }

    function test_followsTheLanguage() {
        tr.language = "en"
        compare(label.text, "Sync failed: x / 5 minutes")
        tr.language = "ru"
        compare(tr.lang, "ru")
        compare(label.text, "Ошибка синхронизации: x / 5 минут")
        tr.language = "de"
        compare(label.text, "Synchronisierung fehlgeschlagen: x / 5 Minuten")
        compare(tr.i18nc("note color", "Red"), "Rot")
    }

    function test_automaticWithoutAWidget() {
        compare(tr.language, "")
        verify(tr.languages.length === 5)
        compare(tr.lang, tr.systemLang)
    }
}
