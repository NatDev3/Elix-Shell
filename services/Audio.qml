pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var sources: Pipewire.nodes.values.filter(n => !n.isStream && !n.isSink && n.audio
        && n.properties?.["device.class"] !== "monitor"
        && !n.name?.endsWith(".monitor"))
    readonly property var streams: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioOutStream
        && n.properties?.["application.id"] !== "org.PulseAudio.pavucontrol")

    PwObjectTracker { objects: [...root.sinks, ...root.sources, ...root.streams] }

    function nodeName(node) {
        return node?.properties?.["device.description"] || node?.description || node?.nickname || node?.name || "";
    }

    function streamLabel(node) {
        const app = node?.properties?.["application.name"] || node?.properties?.["application.process.binary"] || node?.description || "";
        const media = node?.properties?.["media.name"] || "";
        return media ? app + " · " + media : app;
    }

    function setDefaultSink(node) {
        if (node) Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node) {
        if (node) Pipewire.preferredDefaultAudioSource = node;
    }

    function toggleMute(node) {
        if (node) node.audio.muted = !node.audio.muted;
    }

    // Slider drags are throttled to 50ms (Serpantinum/Anserin pattern);
    // raising above 0 unmutes first.
    property var pendingVolumes: []

    function setVolume(node, v) {
        if (!node) return;
        const entry = { node: node, volume: Math.max(0, Math.min(1.5, v)) };
        const i = root.pendingVolumes.findIndex(p => p.node === node);
        if (i >= 0) root.pendingVolumes[i] = entry;
        else root.pendingVolumes.push(entry);
        flushTimer.restart();
    }

    Timer {
        id: flushTimer
        interval: 50
        onTriggered: {
            for (const p of root.pendingVolumes) {
                if (p.node) {
                    if (p.volume > 0) p.node.audio.muted = false;
                    p.node.audio.volume = p.volume;
                }
            }
            root.pendingVolumes = [];
        }
    }
}
