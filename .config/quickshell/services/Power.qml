pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property int rawProfile: PowerProfiles.profile
    readonly property bool available: true
    readonly property bool performanceAvailable: PowerProfiles.hasPerformanceProfile === true

    readonly property string profile: {
        if (root.rawProfile === PowerProfile.PowerSaver)
            return "power-saver";
        if (root.rawProfile === PowerProfile.Performance)
            return "performance";
        return "balanced";
    }

    readonly property string profileLabel: {
        if (root.profile === "power-saver")
            return "Power Saver";
        if (root.profile === "performance")
            return "Performance";
        return "Balanced";
    }

    readonly property string icon: {
        if (root.profile === "power-saver")
            return "energy_savings_leaf";
        if (root.profile === "performance")
            return "bolt";
        return "balance";
    }

    readonly property string tooltipText: "Power · " + root.profileLabel

    readonly property var profiles: [
        {
            key: "power-saver",
            label: "Power Saver",
            icon: "energy_savings_leaf"
        },
        {
            key: "balanced",
            label: "Balanced",
            icon: "balance"
        },
        {
            key: "performance",
            label: "Performance",
            icon: "bolt"
        }
    ]

    function isAvailable(key) {
        if (key === "performance")
            return root.performanceAvailable;
        return true;
    }

    function setProfile(key) {
        if (!root.isAvailable(key))
            return;
        if (key === "power-saver")
            PowerProfiles.profile = PowerProfile.PowerSaver;
        else if (key === "performance")
            PowerProfiles.profile = PowerProfile.Performance;
        else
            PowerProfiles.profile = PowerProfile.Balanced;
    }

    function cycleProfile() {
        var order = ["power-saver", "balanced", "performance"];
        var idx = order.indexOf(root.profile);
        for (var step = 1; step <= order.length; step++) {
            var next = order[(Math.max(0, idx) + step) % order.length];
            if (root.isAvailable(next)) {
                root.setProfile(next);
                return;
            }
        }
    }
}
