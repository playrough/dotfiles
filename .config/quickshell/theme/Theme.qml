pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Design tokens and the wallpaper palette.
// Every color role comes from matugen; there are no hardcoded neutrals.
// Values update live when theme/colors.json changes, without a shell reload.
Singleton {
    id: root

    // Surfaces.
    readonly property color bg: palette.background
    readonly property color surface: palette.surfaceContainer
    readonly property color surfaceLow: palette.surfaceContainerLow
    readonly property color surfaceHigh: palette.surfaceContainerHigh
    readonly property color surfaceBright: palette.surfaceBright
    readonly property color panel: palette.surfaceContainerHigh

    // Translucent glass backdrops.
    // Layer-shell surfaces are not affected by Umbriel's window opacity, while
    // xdg floating windows are multiplied by 0.75: 0.6 * 0.75 = 0.45.
    readonly property color barBg: Qt.alpha(palette.background, 0.4)
    readonly property color panelBg: Qt.alpha(palette.background, 0.45)
    readonly property color floatingBg: Qt.alpha(palette.background, 0.6)

    // Controls sit on the 0.45 panel glass; keep their fills light so they do
    // not read as opaque black blocks against the translucent backdrop.
    readonly property color controlBg: Qt.alpha(palette.surfaceContainer, 0.22)
    readonly property color controlBgHover: Qt.alpha(palette.surfaceContainerHigh, 0.34)
    readonly property color controlBgDisabled: Qt.alpha(palette.surfaceContainer, 0.16)
    readonly property color fieldBg: Qt.alpha(palette.surfaceContainerHigh, 0.26)
    readonly property color fieldBgFocus: Qt.alpha(palette.surfaceContainerHigh, 0.34)

    // Text.
    readonly property color text: palette.textPrimary
    readonly property color subtext: palette.textMuted
    readonly property color textSoft: Qt.alpha(palette.textPrimary, 0.8)
    readonly property color subtextSoft: Qt.alpha(palette.textMuted, 0.8)
    readonly property color muted: palette.outlineVariant
    readonly property color outline: palette.outline

    // Wallpaper-driven accents.
    readonly property color accent: palette.primary
    readonly property color onAccent: palette.accentText
    readonly property color secondary: palette.secondary
    readonly property color tertiary: palette.tertiary
    readonly property color urgent: palette.error
    readonly property color panelText: palette.textPrimary

    // ── type ─────────────────────────────────────────────────────────────
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string jp: "Noto Sans CJK JP"
    readonly property string material: "Material Symbols Rounded"

    // Bar metrics.
    readonly property int barHeight: 42
    readonly property int barIcon: 20
    readonly property int radius: 15
    readonly property int panelRadius: 6
    readonly property int anim: 220
    readonly property int animSpatial: 500

    // ── widget text ──────────────────────────────────────────────────────
    readonly property int glyphSize: 20
    readonly property int labelSize: 20
    readonly property int clockSize: 12
    readonly property int smallSize: 9

    // ── motion (QS Bar's measured envelopes) ─────────────────────────────
    readonly property int durHover: 120
    readonly property int durTooltip: 320
    readonly property int durPill: 200
    readonly property int durReveal: 250
    readonly property int durPanel: 160
    readonly property int durPanelOpen: 170
    readonly property int durPanelClose: 110
    readonly property int easeOut: Easing.OutCubic
    readonly property int easePanelOpen: Easing.OutCubic
    readonly property int easePanelClose: Easing.OutCubic
    readonly property real panelRevealCutoff: 0.04
    readonly property real panelScaleFrom: 0.96
    readonly property int panelSlide: 14

    // Motion curves.
    readonly property list<real> standard: [0.2, 0, 0, 1, 1, 1]
    readonly property list<real> emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property list<real> spatial: [0.38, 1.21, 0.22, 1, 1, 1]

    function reload(): void {
        paletteFile.reload();
    }

    FileView {
        id: paletteFile
        path: Quickshell.shellPath("theme/colors.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        adapter: JsonAdapter {
            id: palette

            // Fallbacks keep the shell usable before matugen has ever run.
            property string primary: "#c8bfff"
            property string accentText: "#30285f"
            property string secondary: "#c9c3dc"
            property string tertiary: "#ecb8cd"
            property string error: "#ffb4ab"
            property string background: "#141318"
            property string surface: "#141318"
            property string surfaceContainerLow: "#1c1b20"
            property string surfaceContainer: "#201f25"
            property string surfaceContainerHigh: "#2b292f"
            property string surfaceBright: "#3a383e"
            property string textPrimary: "#e5e1e9"
            property string textMuted: "#c9c5d0"
            property string outline: "#928f99"
            property string outlineVariant: "#48454f"
        }
    }
}
