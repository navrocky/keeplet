import QtQuick
import QtTest
import "../package/contents/ui/viewmodel" as VM

TestCase {
    name: "MissingStorageViewModel"

    // Stand-in for services/OsRelease.qml.
    Component { id: osComp; QtObject { property string text: ""; property bool done: false } }
    Component { id: vmComp; VM.MissingStorageViewModel {} }

    function make() {
        var os = createTemporaryObject(osComp, this)
        var vm = createTemporaryObject(vmComp, this, { osRelease: os })
        return { os: os, vm: vm }
    }

    function test_detecting() {
        var c = make()
        verify(c.vm.detecting)
        compare(c.vm.family, "unknown")
        compare(c.vm.command, "")
        compare(c.vm.distroName, "")
    }

    function test_known() {
        var c = make()
        c.os.text = 'ID=kubuntu\nID_LIKE="ubuntu debian"\nPRETTY_NAME="Kubuntu 25.04"\n'
        c.os.done = true
        verify(!c.vm.detecting)
        compare(c.vm.family, "debian")
        compare(c.vm.command, "sudo apt install qml6-module-qtquick-localstorage")
        compare(c.vm.distroName, "Kubuntu 25.04")
    }

    function test_unknownOrFailed() {
        var c = make()
        c.os.done = true
        compare(c.vm.family, "unknown")
        compare(c.vm.command, "")
        c.os.text = 'ID=gentoo\nPRETTY_NAME="Gentoo Linux"'
        compare(c.vm.family, "unknown")
        compare(c.vm.command, "")
        compare(c.vm.distroName, "Gentoo Linux")
    }
}
