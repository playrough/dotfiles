pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var dev: UPower.displayDevice

    readonly property var batDev: {
        var list = UPower.devices ? UPower.devices.values : [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].isLaptopBattery && list[i].isPresent)
                return list[i];
        }
        return dev;
    }

    readonly property var levelDev: {
        if (dev && dev.ready !== false && dev.state !== UPowerDeviceState.Unknown)
            return dev;

        var fallback = null;
        var list = UPower.devices ? UPower.devices.values : [];

        for (var i = 0; i < list.length; i++) {
            const d = list[i];

            if (!d || !d.isLaptopBattery || !d.isPresent)
                continue;

            if (d.state === UPowerDeviceState.Discharging || d.state === UPowerDeviceState.Charging)
                return d;

            if (fallback === null)
                fallback = d;
        }

        return fallback ?? batDev;
    }

    readonly property bool present: batDev !== null && batDev.isLaptopBattery && batDev.isPresent
    readonly property real frac: levelDev ? Math.max(0, Math.min(1, levelDev.percentage)) : 0
    readonly property int pct: Math.round(frac * 100)
    readonly property int state: levelDev ? levelDev.state : UPowerDeviceState.Unknown

    readonly property bool charging: state === UPowerDeviceState.Charging
    readonly property bool full: state === UPowerDeviceState.FullyCharged || pct >= 100
    readonly property bool discharging: state === UPowerDeviceState.Discharging
    readonly property bool low: !charging && pct <= 20

    readonly property bool onAc: !UPower.onBattery

    readonly property real rateW: !levelDev ? 0 : (discharging ? -levelDev.changeRate : (charging ? levelDev.changeRate : 0))
    readonly property real capacityWh: batDev ? batDev.energyCapacity : 0

    readonly property bool healthSupported: batDev ? batDev.healthSupported : false
    readonly property int health: batDev ? Math.round(batDev.healthPercentage) : 0

    readonly property bool hasTime: !levelDev ? false : (charging ? levelDev.timeToFull > 0 : (discharging ? levelDev.timeToEmpty > 0 : false))
    readonly property string timeStr: !levelDev ? "" : (charging ? fmt(levelDev.timeToFull) : (discharging ? fmt(levelDev.timeToEmpty) : ""))

    readonly property string stateLabel: charging ? "Charging" : (full ? (onAc ? "On AC · Full" : "Full") : (discharging ? "Discharging" : (onAc ? "On AC" : "Not charging")))

    function fmt(sec) {
        var s = Math.max(0, Math.round(sec));
        var h = Math.floor(s / 3600);
        var m = Math.floor((s % 3600) / 60);

        if (h > 0)
            return "%1h %2m".arg(h).arg(m);

        return "%1m".arg(m);
    }
}
