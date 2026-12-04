import QtQuick
import "../../code/core/updates.js" as Updates

// A newer version of the widget: whether to show the notice, and its commands.
// Dependency: `service` (services/UpdateCheck.qml or a stand-in with enabled, latest, dismissed, check, dismiss).
QtObject {
    id: vm

    required property var service
    property string currentVersion: ""

    readonly property string latestVersion: service.latest
    // A check the user asked for shows its answer even with automatic checks off.
    property bool requested: false
    // Answer to checkNow(): "" (none, or a newer version is out: see available), "checking", "upToDate", "failed".
    property string checkResult: ""
    readonly property bool available: (service.enabled || requested) && Updates.isNewer(service.latest, currentVersion)
                                      && service.dismissed !== service.latest
    // Installed from the update dialog: the new code runs only once Plasma loads the widget again.
    property bool installed: false

    // For the View's install dialog (KNewStuff) and its fallback, the store page.
    readonly property string providerId: Updates.PROVIDER_ID
    readonly property string productId: Updates.PRODUCT_ID
    readonly property string storeUrl: Updates.STORE_URL

    function dismiss() { service.dismiss(service.latest) }

    // Asks the store now, whatever the daily limit and the setting say.
    function checkNow() {
        if (checkResult === "checking")
            return
        requested = true
        checkResult = "checking"
        return service.check(true).then(function (version) {
            checkResult = !version ? "failed" : Updates.isNewer(version, currentVersion) ? "" : "upToDate"
        })
    }
    function dismissCheckResult() { checkResult = "" }
    function markInstalled() { installed = true }
}
