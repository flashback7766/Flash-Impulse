pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Provides some system info: distro, username.
 */
Singleton {
    id: root
    property string distroName: "Unknown"
    property string distroId: "unknown"
    property string distroIcon: "linux-symbolic"
    property string username: "user"
    property string homeUrl: ""
    property string documentationUrl: ""
    property string supportUrl: ""
    property string bugReportUrl: ""
    property string privacyPolicyUrl: ""
    // Straight from the environment rather than through a shell round-trip. The
    // process that used to fill these reported back after the first requests had
    // already been built, so the model was told it was on no desktop at all.
    property string desktopEnvironment: Quickshell.env("XDG_CURRENT_DESKTOP") ?? ""
    property string windowingSystem: (Quickshell.env("WAYLAND_DISPLAY") ?? "").length > 0 ? "Wayland" : "X11"

    /**
     * Parse /etc/os-release.
     *
     * Driven by the FileView's own onLoaded rather than by a timer that fired
     * one millisecond after startup and read the file before it had loaded —
     * which matched nothing, so the distro stayed "Unknown" for the life of the
     * process and every model was told it was on an unidentified system.
     */
    function parseOsRelease() {
        {
            const textOsRelease = fileOsRelease.text()

            // Extract the friendly name (PRETTY_NAME field, fallback to NAME).
            // Single-quoted values are legal os-release and broke the
            // double-quote-only patterns (port of upstream 115e7ee0).
            const prettyNameMatch = textOsRelease.match(/^PRETTY_NAME=['"](.+?)['"]/m)
            const nameMatch = textOsRelease.match(/^NAME=['"](.+?)['"]/m)
            distroName = prettyNameMatch ? prettyNameMatch[1] : (nameMatch ? nameMatch[1].replace(/Linux/i, "").trim() : "Unknown")

            // Extract the ID. Trimmed because os-release is not always tidy —
            // this machine ships `ID=arch  `, and the trailing spaces rode
            // through into the switch below, so no case matched and the bar
            // showed the generic Linux icon instead of the distro's own.
            const idMatch = textOsRelease.match(/^ID=['"]?(.+?)['"]?\s*$/m)
            distroId = idMatch ? idMatch[1].trim() : "unknown"

            // A local branding override can change ID and leave the previous
            // distribution's links behind. Only use matching vendor metadata.
            const links = distroId === "arch" && /^HOME_URL=['"]?https?:\/\/(?:www\.)?cachyos\.org\//m.test(textOsRelease)
                ? (/^ID=['"]?arch['"]?\s*$/m.test(vendorRelease.text()) ? vendorRelease.text() : "")
                : textOsRelease;
            function url(key) {
                const value = links.split("\n").find(line => line.startsWith(key + "="))
                    ?.slice(key.length + 1).trim().replace(/^['"]|['"]$/g, "") ?? "";
                return /^https?:\/\/[^\s]+$/.test(value) ? value : "";
            }
            homeUrl = url("HOME_URL");
            documentationUrl = url("DOCUMENTATION_URL");
            supportUrl = url("SUPPORT_URL");
            bugReportUrl = url("BUG_REPORT_URL");
            privacyPolicyUrl = url("PRIVACY_POLICY_URL");

            // Update the distroIcon property based on distroId
            switch (distroId) {
                case "artix":
                case "arch": distroIcon = "arch-symbolic"; break;
                case "endeavouros": distroIcon = "endeavouros-symbolic"; break;
                case "cachyos": distroIcon = "cachyos-symbolic"; break;
                case "nixos": distroIcon = "nixos-symbolic"; break;
                case "fedora": distroIcon = "fedora-symbolic"; break;
                case "linuxmint":
                case "ubuntu":
                case "zorin":
                case "popos": distroIcon = "ubuntu-symbolic"; break;
                case "debian":
                case "raspbian":
                case "kali": distroIcon = "debian-symbolic"; break;
                case "funtoo":
                case "gentoo": distroIcon = "gentoo-symbolic"; break;
                default: distroIcon = "linux-symbolic"; break;
            }
            if (textOsRelease.toLowerCase().includes("nyarch")) {
                distroIcon = "nyarch-symbolic"
            }

        }
    }

    Component.onCompleted: getUsername.running = true

    Process {
        id: getUsername
        command: ["whoami"]
        stdout: SplitParser {
            onRead: data => {
                root.username = data.trim()
            }
        }
    }

    FileView {
        id: vendorRelease
        path: "/usr/lib/os-release"
        onLoaded: if (fileOsRelease.loaded) root.parseOsRelease()
    }
    FileView {
        id: fileOsRelease
        path: "/etc/os-release"
        onLoaded: root.parseOsRelease()
    }
}