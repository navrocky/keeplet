import QtQuick
import QtTest
import "../package/contents/code/core/distro.js" as Distro

TestCase {
    name: "Distro"

    function family(text) { return Distro.storageModulePackage(Distro.parseOsRelease(text)).family }

    function test_parse() {
        var info = Distro.parseOsRelease('# comment\n\nNAME="Ubuntu"\nID=ubuntu\nID_LIKE=debian\nPRETTY_NAME="Ubuntu 24.04.1 LTS"\n')
        compare(info.id, "ubuntu")
        compare(info.idLike, ["debian"])
        compare(info.name, "Ubuntu 24.04.1 LTS")
    }

    function test_parseQuotesAndFallbacks() {
        var info = Distro.parseOsRelease("NAME='Arch Linux'\nID=\"Arch\"\nID_LIKE=\"\"\n")
        compare(info.id, "arch")
        compare(info.idLike, [])
        compare(info.name, "Arch Linux")
        compare(Distro.parseOsRelease('PRETTY_NAME="A \\"B\\""').name, 'A "B"')
    }

    function test_parseEmpty() {
        compare(Distro.parseOsRelease("").id, "")
        compare(Distro.parseOsRelease(undefined).name, "")
        compare(Distro.storageModulePackage(Distro.parseOsRelease("")), { family: "unknown", command: "" })
        compare(Distro.storageModulePackage(null).family, "unknown")
    }

    function test_families_data() {
        return [
            { tag: "ubuntu", text: "ID=ubuntu\nID_LIKE=debian", family: "debian" },
            { tag: "kubuntu", text: "ID=kubuntu\nID_LIKE=\"ubuntu debian\"", family: "debian" },
            { tag: "neon", text: "ID=neon\nID_LIKE=\"ubuntu debian\"", family: "debian" },
            { tag: "debian", text: "ID=debian", family: "debian" },
            { tag: "mint", text: "ID=linuxmint\nID_LIKE=\"ubuntu debian\"", family: "debian" },
            { tag: "tumbleweed", text: "ID=\"opensuse-tumbleweed\"\nID_LIKE=\"opensuse suse\"", family: "suse" },
            { tag: "leap", text: "ID=\"opensuse-leap\"\nID_LIKE=\"suse opensuse\"", family: "suse" },
            { tag: "fedora", text: "ID=fedora", family: "fedora" },
            { tag: "nobara", text: "ID=nobara\nID_LIKE=\"rhel centos fedora\"", family: "fedora" },
            { tag: "arch", text: "ID=arch", family: "arch" },
            { tag: "manjaro", text: "ID=manjaro\nID_LIKE=arch", family: "arch" },
            { tag: "gentoo", text: "ID=gentoo", family: "unknown" },
            { tag: "nixos", text: "ID=nixos", family: "unknown" }
        ]
    }

    function test_families(data) {
        compare(family(data.text), data.family)
    }

    function test_commands() {
        compare(Distro.storageModulePackage({ id: "ubuntu", idLike: [] }).command,
                "sudo apt install qml6-module-qtquick-localstorage")
        compare(Distro.storageModulePackage({ id: "opensuse-tumbleweed", idLike: [] }).command,
                "sudo zypper install qt6-declarative-imports")
        compare(Distro.storageModulePackage({ id: "fedora", idLike: [] }).command, "sudo dnf install qt6-qtdeclarative")
        compare(Distro.storageModulePackage({ id: "arch", idLike: [] }).command, "sudo pacman -S qt6-declarative")
    }
}
