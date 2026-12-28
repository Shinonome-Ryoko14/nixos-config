pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Design tokens
    readonly property string fontFamily: "JetBrainsMono Nerd Font Propo, LXGW WenKai Screen, Font Awesome 7 Free"
    readonly property int barHeight: 36
    readonly property int barMarginTop: 6
    readonly property int barMarginSide: 10
    readonly property int pillRadius: 18
    readonly property int itemRadius: 12
    readonly property int cardRadius: 18

    // Palette hydrated from Noctalia's bar-colors.json (Tokyo-Night fallback)
    property string mode: "dark"
    property color background: "#1a1b26"
    property color onBackground: "#c0caf5"
    property color surface: "#1a1b26"
    property color onSurface: "#c0caf5"
    property color surfaceVariant: "#24283b"
    property color onSurfaceVariant: "#9aa5ce"
    property color surfaceContainerLow: "#1f2335"
    property color surfaceContainer: "#24283b"
    property color surfaceContainerHigh: "#292e42"
    property color surfaceContainerHighest: "#333952"
    property color primary: "#7aa2f7"
    property color onPrimary: "#15161e"
    property color primaryContainer: "#2e3c64"
    property color onPrimaryContainer: "#c0caf5"
    property color secondary: "#bb9af7"
    property color onSecondary: "#15161e"
    property color secondaryContainer: "#3b2f5c"
    property color onSecondaryContainer: "#e0d4ff"
    property color tertiary: "#7dcfff"
    property color onTertiary: "#15161e"
    property color tertiaryContainer: "#234054"
    property color onTertiaryContainer: "#c9eeff"
    property color error: "#f7768e"
    property color onError: "#15161e"
    property color outline: "#565f89"
    property color outlineVariant: "#414868"

    // Translucent surfaces derived from active palette
    readonly property color pillBg: Qt.rgba(surfaceContainer.r, surfaceContainer.g, surfaceContainer.b, 0.82)
    readonly property color pillBgElevated: Qt.rgba(surfaceContainerHigh.r, surfaceContainerHigh.g, surfaceContainerHigh.b, 0.90)
    readonly property color cardBg: Qt.rgba(surfaceContainerLow.r, surfaceContainerLow.g, surfaceContainerLow.b, 0.92)
    readonly property color borderSubtle: Qt.rgba(outlineVariant.r, outlineVariant.g, outlineVariant.b, 0.55)
    readonly property color borderHover: Qt.rgba(primary.r, primary.g, primary.b, 0.50)
    readonly property color hoverFill: Qt.rgba(primary.r, primary.g, primary.b, 0.16)
    readonly property color activeFill: Qt.rgba(primary.r, primary.g, primary.b, 0.26)
    readonly property color focusFill: Qt.rgba(primary.r, primary.g, primary.b, 0.22)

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
            root.onBackground = colorOr(p, "on_background", root.onBackground);
            root.surface = colorOr(p, "surface", root.surface);
            root.onSurface = colorOr(p, "on_surface", root.onSurface);
            root.surfaceVariant = colorOr(p, "surface_variant", root.surfaceVariant);
            root.onSurfaceVariant = colorOr(p, "on_surface_variant", root.onSurfaceVariant);
            root.surfaceContainerLow = colorOr(p, "surface_container_low", root.surfaceContainerLow);
            root.surfaceContainer = colorOr(p, "surface_container", root.surfaceContainer);
            root.surfaceContainerHigh = colorOr(p, "surface_container_high", root.surfaceContainerHigh);
            root.surfaceContainerHighest = colorOr(p, "surface_container_highest", root.surfaceContainerHighest);
            root.primary = colorOr(p, "primary", root.primary);
            root.onPrimary = colorOr(p, "on_primary", root.onPrimary);
            root.primaryContainer = colorOr(p, "primary_container", root.primaryContainer);
            root.onPrimaryContainer = colorOr(p, "on_primary_container", root.onPrimaryContainer);
            root.secondary = colorOr(p, "secondary", root.secondary);
            root.onSecondary = colorOr(p, "on_secondary", root.onSecondary);
            root.secondaryContainer = colorOr(p, "secondary_container", root.secondaryContainer);
            root.onSecondaryContainer = colorOr(p, "on_secondary_container", root.onSecondaryContainer);
            root.tertiary = colorOr(p, "tertiary", root.tertiary);
            root.onTertiary = colorOr(p, "on_tertiary", root.onTertiary);
            root.tertiaryContainer = colorOr(p, "tertiary_container", root.tertiaryContainer);
            root.onTertiaryContainer = colorOr(p, "on_tertiary_container", root.onTertiaryContainer);
            root.error = colorOr(p, "error", root.error);
            root.onError = colorOr(p, "on_error", root.onError);
            root.outline = colorOr(p, "outline", root.outline);
            root.outlineVariant = colorOr(p, "outline_variant", root.outlineVariant);
        } catch (err) {
            console.warn("ryoko-bar: failed to parse colors.json:", err);
        }
    }

    FileView {
        id: paletteFile
        path: Quickshell.env("HOME") + "/.config/quickshell/ryoko-bar/colors.json"
        watchChanges: true
        onLoaded: root.applyPalette(paletteFile.text())
        onFileChanged: paletteFile.reload()
    }
}
