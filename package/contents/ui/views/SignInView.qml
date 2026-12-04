import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import "../i18n"

// Sign-in form built from the provider's credentialFields. Presentation only.
ColumnLayout {
    id: view
    Translator { id: tr }

    required property var accounts   // AccountsViewModel
    // Inside the settings dialog: no heading, the form fits its page.
    property bool embedded: false
    // {providerId, accountId} when an existing account signs in again: type and name are fixed.
    readonly property var target: accounts.signInTarget

    readonly property var provider: accounts.providers.length > 0
                                    ? accounts.providers[Math.max(0, providerCombo.currentIndex)] : null
    property var values: ({})
    // Sign in through the provider's web page; the token form below is the alternative.
    readonly property bool browserMode: !!provider && !!provider.browserSignIn && accounts.browserAvailable
    property bool manual: false
    readonly property bool showFields: !browserMode || manual

    spacing: Kirigami.Units.largeSpacing

    function errorText(code, detail) {
        switch (code) {
        case "": return ""
        case "network": return tr.i18n("Can't reach the service. Check your connection.")
        case "badCredentials": return tr.i18n("The service rejected these credentials. Get a new token and try again.")
        case "exists": return tr.i18n("An account with this name already exists.")
        case "wrongAccount": return tr.i18n("You signed in to a different account. Choose the account you are signing in again.")
        default: return tr.i18n("Sign-in failed: %1", detail)
        }
    }

    // Provider-specific instructions live here because they are user-facing text.
    function helpText(p) {
        if (p && p.id === "keep" && !view.showFields)
            return tr.i18n("A Google sign-in window opens. Keeplet never sees your password: it only receives a one-time token.")
        if (p && p.id === "keep") {
            return tr.i18n("1. Open <a href=\"%1\">accounts.google.com/EmbeddedSetup</a> in your browser and sign in.<br/>"
                        + "2. Open developer tools (F12) → Application/Storage → Cookies.<br/>"
                        + "3. Copy the value of the <b>oauth_token</b> cookie and paste it below.",
                        p.signInHelpUrl)
        }
        if (p && p.id === "local")
            return tr.i18n("Notes are stored only on this computer. No sign-in is needed: just give the notebook a name.")
        return ""
    }

    Kirigami.Heading {
        Layout.fillWidth: true
        level: 2
        visible: !view.embedded
        text: view.accounts.signedIn ? tr.i18n("Add an account") : tr.i18n("Sign in")
        wrapMode: Text.Wrap
    }

    QQC2.ComboBox {
        id: providerCombo
        Layout.fillWidth: true
        visible: view.accounts.providers.length > 1
        model: view.accounts.providers
        textRole: "name"
        enabled: !view.accounts.busy && !view.target
        onCurrentIndexChanged: view.values = ({})

        // An account that signs in again keeps its type.
        function select(target) {
            if (!target)
                return
            for (var i = 0; i < model.length; ++i) {
                if (model[i].id === target.providerId)
                    currentIndex = i
            }
        }
        Component.onCompleted: select(view.target)
    }
    onTargetChanged: providerCombo.select(target)
    onProviderChanged: manual = false

    PlasmaComponents.Label {
        Layout.fillWidth: true
        visible: text !== ""
        wrapMode: Text.Wrap
        textFormat: Text.StyledText
        text: view.helpText(view.provider)
        onLinkActivated: link => Qt.openUrlExternally(link)

        HoverHandler {
            cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: view.browserMode

        PlasmaComponents.Button {
            text: tr.i18n("Sign in with Google")
            icon.name: "internet-services"
            highlighted: true
            enabled: !view.accounts.busy
            onClicked: view.accounts.signInWithBrowser(view.provider.id)
        }

        PlasmaComponents.Button {
            visible: view.accounts.signedIn || view.embedded
            text: tr.i18n("Cancel")
            onClicked: view.accounts.cancelSignIn()
        }

        PlasmaComponents.BusyIndicator {
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
            visible: view.accounts.busy
            running: visible
        }
    }

    PlasmaComponents.ToolButton {
        visible: view.browserMode
        text: view.manual ? tr.i18n("Hide manual sign-in") : tr.i18n("Enter token manually")
        icon.name: view.manual ? "arrow-up" : "arrow-down"
        onClicked: view.manual = !view.manual
    }

    Repeater {
        id: fields
        model: view.showFields && view.provider ? view.provider.credentialFields : []

        PlasmaComponents.TextField {
            required property var modelData
            Layout.fillWidth: true
            placeholderText: tr.i18n(modelData.label)
            // The name of the account that signs in again is fixed.
            text: !modelData.secret && view.target ? view.target.accountId : ""
            readOnly: !modelData.secret && !!view.target
            echoMode: modelData.secret ? TextInput.Password : TextInput.Normal
            enabled: !view.accounts.busy
            onTextChanged: {
                // A copy: assigning the same object would not re-evaluate the bindings that read `values`.
                var v = Object.assign({}, view.values)
                v[modelData.key] = text
                view.values = v
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: view.showFields

        PlasmaComponents.Button {
            text: view.provider && !view.provider.credentialFields.some(function (f) { return f.secret })
                  ? tr.i18n("Add") : tr.i18n("Sign In")
            icon.name: "go-next"
            enabled: !view.accounts.busy && view.provider !== null
                     && view.provider.credentialFields.every(function (f) {
                         return String(view.values[f.key] || "").trim() !== ""
                     })
            onClicked: {
                view.accounts.signIn(view.provider.id, view.values)
                for (var i = 0; i < fields.count; ++i) {
                    var field = fields.itemAt(i)
                    if (field.modelData.secret)
                        field.clear()
                }
            }
        }

        PlasmaComponents.Button {
            visible: view.accounts.signedIn || view.embedded
            text: tr.i18n("Cancel")
            onClicked: view.accounts.cancelSignIn()
        }

        PlasmaComponents.BusyIndicator {
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
            visible: view.accounts.busy
            running: visible
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Error
        text: view.errorText(view.accounts.error, view.accounts.errorDetail)
        visible: text !== ""
    }

    Item { Layout.fillHeight: !view.embedded }
}
