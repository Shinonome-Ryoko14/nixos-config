pragma Singleton

import QtQuick
import Quickshell

// Material 3 Expressive + Keystone asymmetric motion curves.
// Spatial expansions carry a subtle organic overshoot; exits/collapses are
// critically damped so closing surfaces never bounce back into view.
Singleton {
    id: root

    // Curves (QtQuick Easing.BezierSpline format: pairs of control points + end [1, 1])
    readonly property var standard: [0.2, 0, 0, 1, 1, 1]
    readonly property var emphasized: [0.05, 0, 0.1333, 0.06, 0.1667, 0.4, 0.2083, 0.82, 0.25, 1, 1, 1]
    readonly property var emphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property var emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]

    readonly property var expressiveFastSpatial: [0.42, 1.67, 0.21, 0.9, 1, 1]
    readonly property var expressiveDefaultSpatial: [0.38, 1.21, 0.22, 1, 1, 1]
    readonly property var expressiveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1, 1]

    readonly property var expressiveFastEffects: [0.31, 0.94, 0.34, 1, 1, 1]
    readonly property var expressiveDefaultEffects: [0.34, 0.8, 0.34, 1, 1, 1]

    // Asymmetric island morph curves (inspired by Clavis KeystoneMotion + Mandara)
    readonly property var islandExpand: [0.1, 0.68, 0.28, 1.02, 0.64, 1.035, 0.78, 1.035, 0.96, 1, 1, 1]
    readonly property var islandShrink: [0.16, 0.68, 0.36, 1, 1, 1]
    readonly property var islandHover: [0.2, 0, 0, 1, 1, 1]

    // Durations (ms)
    readonly property int fastEffectsMs: 140
    readonly property int defaultEffectsMs: 210
    readonly property int fastSpatialMs: 340
    readonly property int defaultSpatialMs: 460
    readonly property int islandExpandMs: 480
    readonly property int islandShrinkMs: 340
    readonly property int islandHoverMs: 280
    readonly property int islandRadiusMs: 340
    readonly property int rippleMs: 420
    readonly property int gaugeMs: 220
    readonly property int workspaceMs: 300
    readonly property int contentEnterMs: 200
    readonly property int contentExitMs: 110
}
