import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Common
import qs.Services

// Shared composite daemon: runs at most ONE python3 + parec (libaubio) process
// regardless of how many displays have the widget placed. Subscribing widget
// instances register themselves in the plugin's "beatRefs" global variable.
Item {
    id: root

    property var pluginService: null
    property string pluginId: ""
    property var popoutService: null

    property int subscriberCount: 0
    property int _beatTick: 0

    readonly property MprisPlayer activePlayer: MprisController.activePlayer
    readonly property bool hoverPreview: MprisController.isFirefoxYoutubeHoverPreview(activePlayer)
    readonly property bool hasPlayer: activePlayer !== null && !hoverPreview
    readonly property bool isPlaying: hasPlayer && activePlayer.playbackState === MprisPlaybackState.Playing
    readonly property bool beatNeeded: root.subscriberCount > 0 && root.hasPlayer
    // Keep detector warm briefly on pause so quick resumes stay instant,
    // then stop python3 and parec completely on longer pauses.
    readonly property bool shouldRun: root.beatNeeded && (root.isPlaying || stopTimer.running)
    readonly property string _scriptPath: Paths.strip(Qt.resolvedUrl("beat_detector.py").toString())

    function syncSubscribers() {
        if (!pluginService || !pluginId) {
            subscriberCount = 0;
            return;
        }
        const refs = pluginService.getGlobalVar(pluginId, "beatRefs", {}) || {};
        subscriberCount = Object.keys(refs).length;
    }

    onPluginServiceChanged: syncSubscribers()
    onPluginIdChanged: syncSubscribers()
    Component.onCompleted: syncSubscribers()

    onIsPlayingChanged: {
        if (root.isPlaying) {
            stopTimer.stop();
        } else if (root.beatNeeded) {
            stopTimer.restart();
        }
    }

    onBeatNeededChanged: {
        if (!root.beatNeeded)
            stopTimer.stop();
    }

    Timer {
        id: stopTimer
        interval: 8000
        repeat: false
    }

    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null

        function onGlobalVarChanged(changedId, varName) {
            if (changedId === root.pluginId && varName === "beatRefs")
                root.syncSubscribers();
        }
    }

    Process {
        id: beatProcess
        running: root.shouldRun
        environment: ({
            "PIPEWIRE_LATENCY": "2400/48000",
            "PULSE_LATENCY_MSEC": "50"
        })
        command: ["python3", root._scriptPath]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                if (!root.shouldRun || !root.isPlaying || !data.startsWith("BEAT"))
                    return;
                if (!root.pluginService || !root.pluginId)
                    return;
                root._beatTick += 1;
                root.pluginService.setGlobalVar(root.pluginId, "beatTick", root._beatTick);
            }
        }
    }
}
