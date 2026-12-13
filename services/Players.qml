pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root

    readonly property var notMusic: ["firefox", "zen", "chromium", "chrome", "brave", "vivaldi", "opera", "edge", "librewolf", "telegram", "ayugram", "discord", "vesktop", "element", "signal"]
    readonly property var all: Mpris.players.values.filter(p => !p.dbusName.includes("playerctld"))
    readonly property var music: all.filter(p => !notMusic.some(b => (p.dbusName + " " + p.desktopEntry + " " + p.identity).toLowerCase().includes(b)))
    readonly property var withTrack: music.concat(all.filter(p => !music.includes(p))).filter(p => !!p.trackTitle)

    // A manual pick stays active until a different player starts playing.
    property MprisPlayer chosen: null
    property double manualAt: 0
    property var lastPlaying: null
    property double lastPlayingAt: 0

    // The active player. A manual pick remains selected when that same player
    // starts playback; a different player starting later can supersede it.
    // Otherwise prefer the last player to start playing, then any playing
    // source, then the first source with a track.
    readonly property MprisPlayer current: {
        if (root.chosen && root.withTrack.includes(root.chosen)
                && (root.lastPlayingAt <= root.manualAt || root.lastPlaying === root.chosen))
            return root.chosen;
        if (root.lastPlaying && root.withTrack.includes(root.lastPlaying) && root.lastPlaying.isPlaying)
            return root.lastPlaying;
        return root.withTrack.find(p => p.isPlaying) ?? root.withTrack[0] ?? null;
    }

    readonly property bool hasTrack: !!current && !!current.trackTitle
    readonly property string title: current?.trackTitle ?? ""
    readonly property string artist: current?.trackArtist ?? ""
    readonly property string album: current?.trackAlbum ?? ""
    readonly property string artUrl: current?.trackArtUrl ?? ""
    readonly property string identity: current?.identity ?? ""
    readonly property bool isPlaying: current?.isPlaying ?? false
    readonly property bool canTogglePlaying: current?.canTogglePlaying ?? false
    readonly property bool canGoNext: current?.canGoNext ?? false
    readonly property bool canGoPrevious: current?.canGoPrevious ?? false
    readonly property bool canSeek: current?.canSeek ?? false
    readonly property real length: current?.length ?? 0
    readonly property bool seekable: canSeek && length > 0
    readonly property bool shuffle: current?.shuffle ?? false
    readonly property bool shuffleSupported: current?.shuffleSupported ?? false
    readonly property int loopState: current?.loopState ?? MprisLoopState.None
    readonly property bool loopSupported: current?.loopSupported ?? false

    // MPRIS position is computed on read, so it is sampled: every 500ms
    // while playing, plus a re-read whenever the player reports a change.
    property real position: 0

    function sync() {
        position = current?.position ?? 0;
    }

    function fmt(s) {
        s = Math.max(0, Math.floor(s));
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = String(s % 60).padStart(2, "0");
        return h ? h + ":" + String(m).padStart(2, "0") + ":" + sec : m + ":" + sec;
    }

    function choose(player) {
        chosen = player;
        manualAt = Date.now();
    }

    function cycle() {
        if (!withTrack.length) return;
        const i = withTrack.indexOf(current);
        choose(withTrack[(i + 1) % withTrack.length]);
    }

    function playPause() {
        if (canTogglePlaying) current.togglePlaying();
    }

    function nextTrack() {
        if (canGoNext) current.next();
    }

    function prevTrack() {
        if (canGoPrevious) current.previous();
    }

    function seekTo(frac) {
        if (!seekable) return;
        const f = Math.max(0, Math.min(0.999, frac));
        position = f * length;
        current.position = position;
    }

    function toggleShuffle() {
        if (shuffleSupported) current.shuffle = !current.shuffle;
    }

    function cycleLoop() {
        if (!loopSupported) return;
        current.loopState = current.loopState === MprisLoopState.None ? MprisLoopState.Playlist
            : current.loopState === MprisLoopState.Playlist ? MprisLoopState.Track
            : MprisLoopState.None;
    }

    onCurrentChanged: sync()

    Timer {
        interval: 500
        repeat: true
        running: root.isPlaying
        onTriggered: root.sync()
    }

    Connections {
        target: root.current
        function onPositionChanged() { root.sync(); }
    }

    Instantiator {
        model: Mpris.players
        delegate: QtObject {
            required property MprisPlayer modelData
            readonly property bool playing: modelData.isPlaying
            onPlayingChanged: {
                if (playing) {
                    root.lastPlaying = modelData;
                    root.lastPlayingAt = Date.now();
                }
            }
        }
    }

    readonly property string artDir: Quickshell.cachePath("art")
    property var artFiles: ({})
    property var artPending: ({})

    function artLocal(url) {
        if (!/^https?:/.test(url))
            return url;
        return artFiles[url] ?? "";
    }

    function fetchArt(url) {
        if (!/^https?:/.test(url) || url in artFiles || url in artPending)
            return;
        artPending[url] = true;
        artJob.createObject(root, { url: url, path: artDir + "/" + Qt.md5(url) });
    }

    Instantiator {
        model: Mpris.players

        delegate: QtObject {
            required property MprisPlayer modelData
            readonly property string art: modelData.trackArtUrl

            onArtChanged: root.fetchArt(art)
            Component.onCompleted: root.fetchArt(art)
        }
    }

    Component {
        id: artJob

        Process {
            id: proc

            required property string url
            required property string path

            // A hit only refreshes the mtime, which keeps it from being pruned
            command: ["sh", "-c", `
                mkdir -p "$(dirname "$2")"
                if [ -s "$2" ]; then touch "$2"; exit; fi
                curl -sfL -m 20 --retry 2 -o "$2.part" "$1" && mv "$2.part" "$2" || { rm -f "$2.part"; exit 1; }
                find "$(dirname "$2")" -type f -mtime +30 -delete`, "sh", url, path]
            running: true

            onExited: code => {
                delete root.artPending[url];
                if (code === 0)
                    root.artFiles = Object.assign({}, root.artFiles, { [url]: "file://" + path });
                proc.destroy();
            }
        }
    }
}
