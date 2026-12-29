import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.DCommon.Widgets
import "MaterialShapes.js" as MaterialShapes

DesktopPluginComponent {
    id: root

    width: widgetWidth
    height: widgetHeight
    implicitWidth: widgetWidth
    implicitHeight: widgetHeight

    minWidth: 140
    minHeight: 140
    readonly property int defaultWidth: 240
    readonly property int defaultHeight: 240
    readonly property bool forceSquare: true

    // Settings
    property string widgetShape: pluginData.widgetShape ?? "circle"
    property bool rotateCookie: pluginData.rotateCookie ?? true
    property string buttonColorMode: pluginData.buttonColorMode ?? "system"
    property color customButtonColor: pluginData.customButtonColor ?? "#D8E2FF"
    property color customIconColor: pluginData.customIconColor ?? "#2E476E"
    property int iconCornerRadius: pluginData.iconCornerRadius ?? 65
    property bool showBeatBadge: pluginData.showBeatBadge ?? true
    property string clickCommand: pluginData.clickCommand ?? "dms ipc call dash toggle media"
    property bool hideWhenIdle: pluginData.hideWhenIdle ?? false

    // MPRIS state
    property MprisPlayer activePlayer: MprisController.activePlayer
    property real scrollAccumulatorY: 0
    property real touchpadThreshold: 100
    readonly property string _instanceId: Math.random().toString(36).slice(2) + "_" + Date.now()
    property bool _beatRefHeld: false

    readonly property bool hoverPreview: MprisController.isFirefoxYoutubeHoverPreview(activePlayer)
    readonly property bool hasPlayer: activePlayer !== null && !hoverPreview
    readonly property bool hideChrome: hideWhenIdle && !hasPlayer
    readonly property bool isPlaying: hasPlayer && activePlayer.playbackState === MprisPlaybackState.Playing

    // Button & rhythm badge colors: system theme, album art (container or vibrant), or custom
    readonly property color playButtonBg: {
        if (buttonColorMode === "custom")
            return customButtonColor;
        if (buttonColorMode === "media_container")
            return MediaAccentService.accentContainer;
        if (buttonColorMode === "media")
            return MediaAccentService.accent;
        return Theme.primaryContainer !== undefined ? Theme.primaryContainer : Theme.primary;
    }

    readonly property color playButtonIcon: {
        if (buttonColorMode === "custom")
            return customIconColor;
        if (buttonColorMode === "media_container")
            return MediaAccentService.onAccentContainer;
        if (buttonColorMode === "media")
            return MediaAccentService.onAccent;
        return Theme.onPrimaryContainer !== undefined ? Theme.onPrimaryContainer : Theme.surface;
    }

    readonly property color badgeBg: {
        if (buttonColorMode === "custom")
            return customButtonColor;
        if (buttonColorMode === "media_container")
            return MediaAccentService.accentSecondaryContainer;
        if (buttonColorMode === "media")
            return MediaAccentService.accent;
        return Theme.secondaryContainer !== undefined ? Theme.secondaryContainer : Theme.surfaceContainerHighest;
    }

    readonly property color badgeIcon: {
        if (buttonColorMode === "custom")
            return customIconColor;
        if (buttonColorMode === "media_container")
            return MediaAccentService.onAccentSecondaryContainer;
        if (buttonColorMode === "media")
            return MediaAccentService.onAccent;
        return (Theme.onSecondaryContainer && Theme.onSecondaryContainer.a > 0.05) ? Theme.onSecondaryContainer : Theme.surfaceText;
    }

    readonly property string artUrl: {
        const resolved = TrackArtService.resolvedArtUrl;
        if (resolved !== "")
            return resolved;
        const p = activePlayer;
        if (!p)
            return "";
        if (p.trackArtUrl)
            return p.trackArtUrl;
        const m = p.metadata;
        return m && m["mpris:artUrl"] ? m["mpris:artUrl"].toString() : "";
    }
    readonly property string displayArt: artUrl
    readonly property bool hasArt: displayArt !== "" && hasPlayer

    // Proportions matching the Android 16 YouTube Music widget screenshot:
    // Album art fills the widget area; M3 rounded-square play/pause button
    // sits at the bottom-left corner overlapping the album art edge.
    // Inset slightly by hoverPad so the button never clips on hover scale.
    readonly property real side: Math.min(width, height)
    readonly property real hoverScale: 1.04
    readonly property real hoverPad: Math.ceil(Math.max(46, side * 0.335) * (hoverScale - 1.0) * 0.5) + 4
    readonly property real contentSize: Math.max(100, side - hoverPad * 2)
    readonly property real artSize: contentSize
    readonly property real buttonSize: Math.round(Math.max(44, contentSize * 0.335))
    readonly property real buttonIconSize: Math.round(buttonSize * 0.36)
    readonly property real beatBadgeSize: Math.round(Math.max(36, contentSize * 0.27) / 2) * 2
    readonly property real beatIconSize: Math.round((beatBadgeSize * 0.50) / 2) * 2

    // Material 3 Expressive shape cycle (matches official Android 16 / M3 PIN & LoadingIndicator shapes)
    readonly property var beatShapes: [
        "soft_burst",
        "cookie",
        "pentagon",
        "diamond",
        "clover",
        "sunny",
        "cookie4"
    ]
    // Area-centroid Y offsets (in normalized [-0.5, 0.5] units) so asymmetric shapes
    // (like pentagon and 9-sided cookie) rotate and pulse around their true optical center.
    readonly property var beatCentroidOffsetY: ({
        "pentagon": -0.033,
        "cookie": -0.010
    })
    property string prevBeatShape: beatShapes[0]
    property string currBeatShape: beatShapes[0]
    property int beatShapeIndex: 0
    property real beatMorphProgress: 1.0
    property real beatPulseScale: 1.0
    property real beatRotation: 0.0

    readonly property bool isDynamicShape: root.widgetShape === "dynamic"
    readonly property bool isRotatingCookie: root.widgetShape === "cookie" && root.rotateCookie
    // Subscribe to the single shared BeatDaemon only while this instance is visible
    // and actually needs beat events (never spawns per-monitor audio capture).
    readonly property bool wantsBeat: (root.showBeatBadge || root.isDynamicShape) && root.hasPlayer && !root.hideChrome && root.visible

    function _syncBeatRef() {
        if (!root.pluginId)
            return;
        const want = root.wantsBeat;
        if (want === root._beatRefHeld)
            return;
        root._beatRefHeld = want;
        const current = PluginService.getGlobalVar(root.pluginId, "beatRefs", {}) || {};
        const next = Object.assign({}, current);
        if (want) {
            next[root._instanceId] = true;
        } else {
            delete next[root._instanceId];
        }
        PluginService.setGlobalVar(root.pluginId, "beatRefs", next);
    }

    onWantsBeatChanged: _syncBeatRef()
    onPluginIdChanged: _syncBeatRef()
    Component.onCompleted: _syncBeatRef()
    Component.onDestruction: {
        if (root._beatRefHeld && root.pluginId) {
            root._beatRefHeld = false;
            const current = PluginService.getGlobalVar(root.pluginId, "beatRefs", {}) || {};
            const next = Object.assign({}, current);
            delete next[root._instanceId];
            PluginService.setGlobalVar(root.pluginId, "beatRefs", next);
        }
    }

    // Safe scale factor per shape so rotated corners never clip against the square mask bounds
    readonly property var beatSafeScale: ({
        "soft_burst": 0.98,
        "cookie": 0.96,
        "pentagon": 0.93,
        "diamond": 0.98,
        "clover": 0.85,
        "sunny": 0.98,
        "cookie4": 0.83
    })
    readonly property real dynamicMaskScaleFrom: beatSafeScale[root.prevBeatShape] ?? 0.90
    readonly property real dynamicMaskScaleTo: beatSafeScale[root.currBeatShape] ?? 0.90
    readonly property real dynamicMaskScale: dynamicMaskScaleFrom + (dynamicMaskScaleTo - dynamicMaskScaleFrom) * root.beatMorphProgress

    // Smooth angle tracked separately for cookie continuous spin vs dynamic beat nudges
    property real cookieSpinAngle: 0.0
    property real dynamicAngle: 0.0

    RotationAnimation {
        target: root
        property: "cookieSpinAngle"
        from: 0
        to: 360
        duration: 20000
        loops: Animation.Infinite
        running: root.isRotatingCookie && !root.hideChrome
        paused: root.isRotatingCookie && !root.hideChrome && !root.isPlaying
    }

    onIsRotatingCookieChanged: {
        if (!isRotatingCookie)
            root.cookieSpinAngle = 0.0;
    }

    NumberAnimation {
        id: dynamicAngleAnim
        target: root
        property: "dynamicAngle"
        duration: 280
        easing.type: Easing.OutCubic
    }

    function _triggerBeat() {
        root.prevBeatShape = root.currBeatShape;
        root.beatShapeIndex = (root.beatShapeIndex + 1) % root.beatShapes.length;
        root.currBeatShape = root.beatShapes[root.beatShapeIndex];

        beatMorphAnim.stop();
        root.beatMorphProgress = 0.0;
        beatMorphAnim.start();

        beatPulseAnim.stop();
        beatPulseAnim.start();

        root.beatRotation = (root.beatRotation + 24) % 360;
        if (root.isDynamicShape) {
            dynamicAngleAnim.stop();
            dynamicAngleAnim.from = root.dynamicAngle;
            dynamicAngleAnim.to = root.dynamicAngle + 24;
            dynamicAngleAnim.start();
        }
    }

    NumberAnimation {
        id: beatMorphAnim
        target: root
        property: "beatMorphProgress"
        from: 0.0
        to: 1.0
        duration: 240
        easing.type: Easing.OutBack
        easing.overshoot: 1.35
    }

    SequentialAnimation {
        id: beatPulseAnim
        NumberAnimation {
            target: root
            property: "beatPulseScale"
            to: 1.15
            duration: 80
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "beatPulseScale"
            to: 1.0
            duration: 190
            easing.type: Easing.OutBack
            easing.overshoot: 1.1
        }
    }

    // Listen for beats broadcast by the shared BeatDaemon
    Connections {
        target: PluginService
        enabled: root.wantsBeat && root.isPlaying

        function onGlobalVarChanged(changedId, varName) {
            if (changedId === root.pluginId && varName === "beatTick")
                root._triggerBeat();
        }
    }

    // Executes user-configurable command on clicking the album cover
    function runClickAction() {
        const cmd = (root.clickCommand || "").trim();
        if (cmd === "")
            return;
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    function handleVolumeWheel(wheelEvent) {
        if (root.hideChrome || !AudioService.sink?.audio)
            return;

        wheelEvent.accepted = true;
        const deltaY = wheelEvent.angleDelta.y;
        if (deltaY === 0)
            return;

        const step = AudioService.wheelVolumeStep || SettingsData.audioWheelScrollAmount || 5;
        const isMouseWheelY = Math.abs(deltaY) >= 120 && (Math.abs(deltaY) % 120) === 0;
        if (isMouseWheelY) {
            AudioService.adjustDefaultSinkVolume(String(step), deltaY > 0 ? 1 : -1);
            return;
        }

        root.scrollAccumulatorY += deltaY;
        if (Math.abs(root.scrollAccumulatorY) >= root.touchpadThreshold) {
            AudioService.adjustDefaultSinkVolume("1", root.scrollAccumulatorY > 0 ? 1 : -1);
            root.scrollAccumulatorY = 0;
        }
    }

    Item {
        id: container
        anchors.centerIn: parent
        width: root.contentSize
        height: root.contentSize
        visible: !root.hideChrome

        // Vector alpha mask for the album art using official Material 3 geometry.
        // Matches DMS MediaArtSurface.qml pattern: no layer.samples, CurveRenderer,
        // maskThresholdMin: 0.5, maskSpreadAtMin: 1.0.
        Item {
            id: maskSourceItem
            anchors.fill: artContainer
            visible: false
            layer.enabled: true

            Shape {
                id: maskShape
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                rotation: root.isRotatingCookie ? root.cookieSpinAngle : (root.isDynamicShape ? root.dynamicAngle : 0.0)
                scale: root.isRotatingCookie ? 0.96 : (root.isDynamicShape ? root.dynamicMaskScale : 1.0)
                ShapePath {
                    fillColor: "white"
                    fillRule: ShapePath.WindingFill
                    strokeColor: "transparent"
                    strokeWidth: 0
                    PathSvg {
                        path: root.isDynamicShape
                            ? MaterialShapes.getMorphSvgPath(
                                root.prevBeatShape,
                                root.currBeatShape,
                                root.beatMorphProgress,
                                root.artSize,
                                root.artSize,
                                0
                            )
                            : MaterialShapes.getSvgPath(root.widgetShape, root.artSize, root.artSize, 0)
                    }
                }
            }
        }

        // Masked album art layer
        Item {
            id: artContainer
            width: root.artSize
            height: root.artSize
            anchors.centerIn: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: maskSourceItem
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            // Background surface when no cover art is available
            Rectangle {
                anchors.fill: parent
                color: Theme.surfaceContainerHigh !== undefined ? Theme.surfaceContainerHigh : Theme.surfaceContainer
            }

            Image {
                id: cover
                anchors.fill: parent
                source: root.displayArt
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                opacity: (root.hasArt && status === Image.Ready) ? 1.0 : 0.0
                Behavior on opacity {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            // Placeholder icon when idle / no cover
            DIcon {
                anchors.centerIn: parent
                name: "music_note"
                size: Math.round(Math.max(Theme.iconSizeLarge, root.side * 0.28))
                color: Theme.surfaceVariantText
                visible: cover.opacity < 0.05
            }
        }

        // Mouse click action + wheel volume control over the cover art
        MouseArea {
            anchors.fill: artContainer
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: (root.clickCommand || "").trim() !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.runClickAction()
            onWheel: wheel => root.handleVolumeWheel(wheel)
        }

        // Overlapping top-right circular beat badge (in place of the like button).
        // Displays Material 3 Expressive shapes morphing to the rhythm of the music.
        // Scales smoothly into its own center on pause and springs back out on play.
        Item {
            id: beatBadge
            width: root.beatBadgeSize
            height: root.beatBadgeSize
            anchors.right: parent.right
            anchors.top: parent.top
            z: 2

            readonly property bool badgeActive: root.showBeatBadge && !root.isDynamicShape && root.isPlaying
            property real revealProgress: 0.0

            scale: Math.max(0.0, revealProgress)
            opacity: Math.max(0.0, Math.min(1.0, revealProgress * 1.25))
            visible: revealProgress > 0.01

            states: [
                State {
                    name: "active"
                    when: beatBadge.badgeActive
                    PropertyChanges {
                        target: beatBadge
                        revealProgress: 1.0
                    }
                },
                State {
                    name: "hidden"
                    when: !beatBadge.badgeActive
                    PropertyChanges {
                        target: beatBadge
                        revealProgress: 0.0
                    }
                }
            ]

            transitions: [
                Transition {
                    from: "hidden"
                    to: "active"
                    NumberAnimation {
                        property: "revealProgress"
                        duration: 340
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.25
                    }
                },
                Transition {
                    from: "active"
                    to: "hidden"
                    NumberAnimation {
                        property: "revealProgress"
                        duration: 240
                        easing.type: Easing.InCubic
                    }
                }
            ]

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: root.badgeBg
            }

            Item {
                id: beatIconPivot
                anchors.centerIn: parent
                width: root.beatIconSize
                height: root.beatIconSize
                scale: root.beatPulseScale
                rotation: root.beatRotation

                readonly property real offsetFrom: root.beatCentroidOffsetY[root.prevBeatShape] ?? 0.0
                readonly property real offsetTo: root.beatCentroidOffsetY[root.currBeatShape] ?? 0.0
                readonly property real centroidShiftY: (offsetFrom + (offsetTo - offsetFrom) * root.beatMorphProgress) * root.beatIconSize

                Behavior on rotation {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }

                Shape {
                    id: beatShapeIcon
                    width: root.beatIconSize
                    height: root.beatIconSize
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: beatIconPivot.centroidShiftY
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: root.badgeIcon
                        fillRule: ShapePath.WindingFill
                        strokeColor: "transparent"
                        strokeWidth: 0
                        PathSvg {
                            path: MaterialShapes.getMorphSvgPath(
                                root.prevBeatShape,
                                root.currBeatShape,
                                root.beatMorphProgress,
                                beatShapeIcon.width,
                                beatShapeIcon.height,
                                0
                            )
                        }
                    }
                }
            }
        }

        // Overlapping bottom-left M3 Play/Pause button (no like button)
        Item {
            id: playButton
            width: root.buttonSize
            height: root.buttonSize
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            z: 2

            scale: buttonMouse.pressed ? 0.92 : (buttonMouse.containsMouse ? root.hoverScale : 1.0)
            Behavior on scale {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            // Official MaterialShapes.Square button silhouette rendered natively as GPU curves
            // (stays razor-sharp at any hover scale with zero rasterization/pixelation)
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: root.playButtonBg
                    strokeColor: "transparent"
                    strokeWidth: 0
                    PathSvg {
                        path: MaterialShapes.getSvgPath("m3_button", root.buttonSize, root.buttonSize, 0)
                    }
                }
            }

            // Animated Play <-> Pause morphing vector icon using GPU CurveRenderer:
            // Left pause bar morphs into left half of play triangle (trapezoid),
            // right pause bar morphs into right half of play triangle (tip).
            // At progress >= 0.995 renders a single unified triangle path so no seam is possible.
            Shape {
                id: playPauseIcon
                anchors.centerIn: parent
                width: root.buttonIconSize
                height: root.buttonIconSize
                preferredRendererType: Shape.CurveRenderer

                property real morphProgress: root.isPlaying ? 0.0 : 1.0

                Behavior on morphProgress {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }

                function lerp(a, b, t) {
                    return a + (b - a) * t;
                }

                // User-configurable corner radius (0..100% mapped to 0.00..0.10 normalized;
                // default 65% = 0.065). Geometry is dynamically inset by s so the matching
                // RoundJoin stroke keeps exact outer bounds at any radius.
                readonly property real cornerRadiusNorm: Math.max(0.0, Math.min(100.0, root.iconCornerRadius)) * 0.001

                function buildIconPath(t, w, h, s) {
                    var cx = w / 2.0;
                    var cy = h / 2.0;
                    var fx = function(nx) { return (cx + nx * w).toFixed(3); };
                    var fy = function(ny) { return (cy + ny * h).toFixed(3); };

                    // Inset Play triangle coordinates along inward edge normals
                    var m = 0.44 / 0.72;
                    var cosA = 0.72 / Math.sqrt(0.72 * 0.72 + 0.44 * 0.44);
                    var dy = s / cosA;
                    var triLeftX = -0.30 + s;
                    var triTopY = -0.44 + dy + s * m;
                    var triTipX = 0.42 - dy / m;
                    var triMidY = triTopY * (triTipX / Math.max(1e-4, triTipX - triLeftX));

                    // Final Play triangle: single closed path, zero seam.
                    if (t >= 0.995) {
                        return "M " + fx(triLeftX) + " " + fy(triTopY) +
                               " L " + fx(triTipX) + " " + fy(0.0) +
                               " L " + fx(triLeftX) + " " + fy(-triTopY) + " Z";
                    }

                    // Inset Pause bar coordinates
                    var pL0 = -0.30 + s;
                    var pL1 = -0.09 - s;
                    var pR0 = 0.09 + s;
                    var pR1 = 0.30 - s;
                    var pTopY = -0.40 + s;
                    var pBotY = 0.40 - s;

                    // Smoothly bring the two inset halves together near t=1 so their
                    // RoundJoin strokes fuse cleanly into the single triangle.
                    var overlap = t > 0.7 ? ((t - 0.7) / 0.3) * 0.01 : 0.0;

                    // Left bar -> Left half of inset Play triangle (trapezoid up to x=0), CW
                    var l_x0 = lerp(pL0, triLeftX, t);
                    var l_x1 = lerp(pL1, 0.0 + overlap, t);
                    var l_y0_l = lerp(pTopY, triTopY, t);
                    var l_y0_r = lerp(pTopY, triMidY, t);
                    var l_y1_r = lerp(pBotY, -triMidY, t);
                    var l_y1_l = lerp(pBotY, -triTopY, t);

                    // Right bar -> Right half of inset Play triangle (to tip), CW
                    var r_x0 = lerp(pR0, 0.0 - overlap, t);
                    var r_x1 = lerp(pR1, triTipX, t);
                    var r_y0_l = lerp(pTopY, triMidY, t);
                    var r_y0_r = lerp(pTopY, 0.0, t);
                    var r_y1_r = lerp(pBotY, 0.0, t);
                    var r_y1_l = lerp(pBotY, -triMidY, t);

                    var leftPath =
                        "M " + fx(l_x0) + " " + fy(l_y0_l) +
                        " L " + fx(l_x1) + " " + fy(l_y0_r) +
                        " L " + fx(l_x1) + " " + fy(l_y1_r) +
                        " L " + fx(l_x0) + " " + fy(l_y1_l) + " Z";

                    var rightPath =
                        "M " + fx(r_x0) + " " + fy(r_y0_l) +
                        " L " + fx(r_x1) + " " + fy(r_y0_r) +
                        " L " + fx(r_x1) + " " + fy(r_y1_r) +
                        " L " + fx(r_x0) + " " + fy(r_y1_l) + " Z";

                    return leftPath + " " + rightPath;
                }

                ShapePath {
                    fillColor: root.playButtonIcon
                    fillRule: ShapePath.WindingFill
                    strokeColor: playPauseIcon.cornerRadiusNorm > 0.001 ? root.playButtonIcon : "transparent"
                    strokeWidth: playPauseIcon.cornerRadiusNorm > 0.001 ? playPauseIcon.width * playPauseIcon.cornerRadiusNorm * 2.0 : 0
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap
                    PathSvg {
                        path: playPauseIcon.buildIconPath(playPauseIcon.morphProgress, playPauseIcon.width, playPauseIcon.height, playPauseIcon.cornerRadiusNorm)
                    }
                }
            }

            MouseArea {
                id: buttonMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: root.hasPlayer ? Qt.PointingHandCursor : Qt.ArrowCursor
                enabled: root.hasPlayer && (root.activePlayer?.canTogglePlaying ?? true)
                onClicked: {
                    if (root.activePlayer?.canTogglePlaying)
                        root.activePlayer.togglePlaying();
                }
            }
        }
    }
}
