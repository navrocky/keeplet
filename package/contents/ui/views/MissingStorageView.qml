import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "../services" as Services
import "../viewmodel" as VM
import "../i18n"

// Shown instead of everything else when the QtQuick.LocalStorage module is missing (LocalDb.available is false):
// accounts and notes cannot be stored. Some distributions (Debian, Ubuntu, Kubuntu, openSUSE) ship that module
// as a separate package. The instruction names the package of the detected distribution, or the module in general.
// The view wires its own service and ViewModel: it is shown only in this broken state, and only then is the
// distribution worth detecting.
Item {
    id: view
    Translator { id: tr }

    implicitHeight: message.implicitHeight

    Services.OsRelease { id: osRelease }
    VM.MissingStorageViewModel { id: vm; osRelease: osRelease }

    QQC2.Action {
        id: copyAction
        icon.name: "edit-copy"
        text: tr.i18n("Copy command")
        onTriggered: {
            clipboard.text = vm.command
            clipboard.selectAll()
            clipboard.copy()
            clipboard.text = ""
        }
    }

    Kirigami.PlaceholderMessage {
        id: message
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.gridUnit * 2
        icon.name: "dialog-warning"
        text: tr.i18n("Keeplet needs the Qt module QtQuick.LocalStorage")
        explanation: vm.command !== ""
                     ? tr.i18n("It is where accounts and notes are stored. On %1 install it with:<br><br><tt>%2</tt><br><br>Then log out and back in.",
                            vm.distroName || tr.i18n("this system"), vm.command)
                     : tr.i18n("It is where accounts and notes are stored. Install the Qt 6 QML module QtQuick.LocalStorage with your distribution's package manager. It is part of Qt Declarative (qtdeclarative); depending on the distribution the package is called like qt6-declarative, qt6-qtdeclarative or qml6-module-qtquick-localstorage. Then log out and back in.")
        helpfulAction: vm.command !== "" ? copyAction : null
    }

    // Hidden field used only to reach the clipboard (plain QML has no clipboard API).
    TextEdit { id: clipboard; visible: false }
}
