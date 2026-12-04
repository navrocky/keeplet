import org.kde.plasma.configuration
import "../ui/i18n"

ConfigModel {
    readonly property Translator tr: Translator {}

    ConfigCategory {
        name: tr.i18n("General")
        icon: "configure"
        source: "configGeneral.qml"
    }
    ConfigCategory {
        name: tr.i18n("Accounts")
        icon: "user-identity"
        source: "configAccounts.qml"
    }
}
