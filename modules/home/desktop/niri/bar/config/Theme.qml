pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Layout tokens
    readonly property string fontFamily: "JetBrainsMono Nerd Font Propo, LXGW WenKai Screen, Font Awesome 7 Free"
    readonly property int barHeight: 36
    readonly property int barMarginTop: 6
    readonly property int barMarginSide: 10
    readonly property int pillRadius: 18
    readonly property int itemRadius: 14
    readonly property int pressedRadius: 8
    readonly property int islandExpandedRadius: 24

    // Material You palette populated live from Noctalia's bar-colors.json.
    // Note: QML reserves `on[A-Z]*` for signal handlers, so foreground roles use `textOn*`.
    property string mode: "dark"
    property color background: "#1a1b26"
    property color textOnBackground: "#c0caf5"
    property color surface: "#1a1b26"
    property color textOnSurface: "#c0caf5"
    property color surfaceVariant: "#24283b"
    property color textOnSurfaceVariant: "#9aa5ce"
    property color surfaceContainerLow: "#1f2335"
    property color surfaceContainer: "#24283b"
    property color surfaceContainerHigh: "#292e42"
    property color surfaceContainerHighest: "#333952"
    property color primary: "#7aa2f7"
    property color textOnPrimary: "#15161e"
    property color primaryContainer: "#2e3c64"
    property color textOnPrimaryContainer: "#c0caf5"
    property color secondary: "#bb9af7"
    property color textOnSecondary: "#15161e"
    property color secondaryContainer: "#3b2f5c"
    property color textOnSecondaryContainer: "#e0d4ff"
    property color tertiary: "#7dcfff"
    property color textOnTertiary: "#15161e"
    property color tertiaryContainer: "#234054"
    property color textOnTertiaryContainer: "#c9eeff"
    property color error: "#f7768e"
    property color textOnError: "#15161e"
    property color outline: "#565f89"
    property color outlineVariant: "#414868"

    // Translucent layered surfaces & specular glass highlights
    readonly property bool isLight: mode === "light"
    readonly property color pillBg: Qt.rgba(surfaceContainer.r, surfaceContainer.g, surfaceContainer.b, isLight ? 0.86 : 0.84)
    readonly property color islandBg: Qt.rgba(surfaceContainerLow.r, surfaceContainerLow.g, surfaceContainerLow.b, isLight ? 0.90 : 0.90)
    readonly property color islandExpandedBg: Qt.rgba(surfaceContainerLow.r, surfaceContainerLow.g, surfaceContainerLow.b, isLight ? 0.95 : 0.94)
    readonly property color tileBg: Qt.rgba(surfaceContainerHigh.r, surfaceContainerHigh.g, surfaceContainerHigh.b, isLight ? 0.72 : 0.72)
    readonly property color tooltipBg: Qt.rgba(surfaceContainerHighest.r, surfaceContainerHighest.g, surfaceContainerHighest.b, 0.95)
    readonly property color borderSubtle: Qt.rgba(outlineVariant.r, outlineVariant.g, outlineVariant.b, isLight ? 0.45 : 0.50)
    readonly property color borderHover: Qt.rgba(primary.r, primary.g, primary.b, 0.62)
    readonly property color glassRim: isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.11)
    readonly property color glideFill: Qt.rgba(primary.r, primary.g, primary.b, isLight ? 0.14 : 0.16)
    readonly property color focusFill: Qt.rgba(primary.r, primary.g, primary.b, isLight ? 0.18 : 0.22)
    readonly property color trackColor: Qt.rgba(textOnSurfaceVariant.r, textOnSurfaceVariant.g, textOnSurfaceVariant.b, 0.24)
    readonly property color emptyWorkspace: Qt.rgba(textOnSurfaceVariant.r, textOnSurfaceVariant.g, textOnSurfaceVariant.b, 0.22)
    readonly property color occupiedWorkspace: Qt.rgba(secondary.r, secondary.g, secondary.b, 0.55)

    function colorOr(obj, key, fallback) {
        if (!obj || typeof obj[key] !== "string" || obj[key].length < 4)
            return fallback;
        return obj[key];
    }

    function applyPalette(rawText) {
        if (!rawText || rawText.trim().length === 0)
            return;
        try {
            const p = JSON.parse(rawText);
            if (typeof p.mode === "string")
                root.mode = p.mode;
            root.background = colorOr(p, "background", root.background);
            root.textOnBackground = colorOr(p, "on_background", root.textOnBackground);
            root.surface = colorOr(p, "surface", root.surface);
            root.textOnSurface = colorOr(p, "on_surface", root.textOnSurface);
            root.surfaceVariant = colorOr(p, "surface_variant", root.surfaceVariant);
            root.textOnSurfaceVariant = colorOr(p, "on_surface_variant", root.textOnSurfaceVariant);
            root.surfaceContainerLow = colorOr(p, "surface_container_low", root.surfaceContainerLow);
            root.surfaceContainer = colorOr(p, "surface_container", root.surfaceContainer);
            root.surfaceContainerHigh = colorOr(p, "surface_container_high", root.surfaceContainerHigh);
            root.surfaceContainerHighest = colorOr(p, "surface_container_highest", root.surfaceContainerHighest);
            root.primary = colorOr(p, "primary", root.primary);
            root.textOnPrimary = colorOr(p, "on_primary", root.textOnPrimary);
            root.primaryContainer = colorOr(p, "primary_container", root.primaryContainer);
            root.textOnPrimaryContainer = colorOr(p, "on_primary_container", root.textOnPrimaryContainer);
            root.secondary = colorOr(p, "secondary", root.secondary);
            root.textOnSecondary = colorOr(p, "on_secondary", root.textOnSecondary);
            root.secondaryContainer = colorOr(p, "secondary_container", root.secondaryContainer);
            root.textOnSecondaryContainer = colorOr(p, "on_secondary_container", root.textOnSecondaryContainer);
            root.tertiary = colorOr(p, "tertiary", root.tertiary);
            root.textOnTertiary = colorOr(p, "on_tertiary", root.textOnTertiary);
            root.tertiaryContainer = colorOr(p, "tertiary_container", root.tertiaryContainer);
            root.textOnTertiaryContainer = colorOr(p, "on_tertiary_container", root.textOnTertiaryContainer);
            root.error = colorOr(p, "error", root.error);
            root.textOnError = colorOr(p, "on_error", root.textOnError);
            root.outline = colorOr(p, "outline", root.outline);
            root.outlineVariant = colorOr(p, "outline_variant", root.outlineVariant);
        } catch (err) {
            console.warn("ryoko-bar: failed to parse colors.json:", err);
        }
    }

    FileView {
        id: paletteFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/ryoko-bar/colors.json"
        watchChanges: true
        onLoaded: root.applyPalette(paletteFile.text())
        onFileChanged: paletteFile.reload()
    }
}
