import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

// Capture uses ScreencopyView/grabToImage; grim is the fallback.
Scope {
    id: root

    property var windows: []
    property var mon: null // Hyprland monitor matching this screen
    property var hoverWin: null
    property rect sel: Qt.rect(0, 0, 0, 0)
    property bool dragging: false
    property point dragStart: Qt.point(0, 0)
    property bool hasDrag: false
    property bool infoReady: false

    function windowAt(x, y) {
        // windows is sorted topmost first, so the first hit wins.
        for (const w of root.windows) {
            if (x >= w.x && x < w.x + w.w && y >= w.y && y < w.y + w.h)
                return w;
        }
        return null;
    }

    function normRect(x0, y0, x1, y1) {
        const l = Math.max(0, Math.min(x0, x1));
        const t = Math.max(0, Math.min(y0, y1));
        const r = Math.min(win.width, Math.max(x0, x1));
        const b = Math.min(win.height, Math.max(y0, y1));
        return Qt.rect(l, t, Math.max(0, r - l), Math.max(0, b - t));
    }

    // Crop the selection out of the frozen frame and hand it to the
    // service. Falls back to grim on the live screen when the frozen
    // frame is empty or the readback fails.
    function confirm(r) {
        if (r.width < 1 || r.height < 1)
            return;
        const x0 = Math.round(r.x), y0 = Math.round(r.y);
        const w = Math.round(r.width), h = Math.round(r.height);
        const gx = (root.mon?.x ?? 0) + x0, gy = (root.mon?.y ?? 0) + y0;
        const sx = capture.sourceSize.width / capture.width;
        const sy = capture.sourceSize.height / capture.height;
        if (!capture.hasContent || !(sx > 0 && sy > 0)) {
            Screenshot.captureLive(gx, gy, w, h);
            return;
        }
        // Snap to whole buffer pixels so the crop maps 1:1 onto the frame.
        const px = Math.round(x0 * sx), py = Math.round(y0 * sy);
        const pw = Math.round(w * sx), ph = Math.round(h * sy);
        crop.sourceRect = Qt.rect(px / sx, py / sy, pw / sx, ph / sy);
        crop.textureSize = Qt.size(pw, ph);
        crop.width = w;
        crop.height = h;
        const path = Screenshot.scratchPath();
        if (!path) {
            Screenshot.notifyMissingRuntime();
            return;
        }
        Screenshot.busy = true;
        // grabToImage multiplies the requested size by the window's
        // device pixel ratio, so asking for w x h yields pw x ph pixels.
        const scheduled = crop.grabToImage(result => {
            if (!Screenshot.busy) // cancelled while the frame was read back
                return;
            if (result.saveToFile(path)) {
                Screenshot.deliver(path);
                return;
            }
            Screenshot.captureLive(gx, gy, w, h);
        }, Qt.size(w, h));
        if (!scheduled)
            Screenshot.captureLive(gx, gy, w, h);
    }

    IpcHandler {
        target: "screenshot"
        function region(mode: string): void { Screenshot.openOverlay(mode); }
        function fullscreen(mode: string): void { Screenshot.fullscreen(mode); }
        function cancel(): void { Screenshot.closeOverlay(); }
    }

    // One hyprctl call for monitors + clients; the replies are split
    // on two blank lines (lyne-dots' batch pattern).
    Process {
        id: info
        command: ["hyprctl", "-j", "--batch", "monitors; clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("\n\n\n").map(part => {
                    try { return JSON.parse(part); } catch (e) { return null; }
                });
                const mons = parts[0] ?? [];
                const screenName = win.screen.name;
                root.mon = mons.find(m => m.name === screenName) ?? mons[0] ?? null;
                const activeId = root.mon?.activeWorkspace?.id;
                const specialId = root.mon?.specialWorkspace?.name ? root.mon.specialWorkspace.id : null;
                const list = (parts[1] ?? []).filter(c => c.mapped && !c.hidden && c.monitor === screenName
                    && (c.workspace?.id === activeId || (specialId !== null && c.workspace?.id === specialId) || c.pinned));
                // Hyprland assigns 0 to the most recently focused window.
                list.sort((a, b) => (a.focusHistoryID ?? Number.MAX_SAFE_INTEGER)
                    - (b.focusHistoryID ?? Number.MAX_SAFE_INTEGER));
                root.windows = list.map(c => ({
                    x: c.at[0] - (root.mon?.x ?? 0),
                    y: c.at[1] - (root.mon?.y ?? 0),
                    w: c.size[0],
                    h: c.size[1],
                    title: c.title
                }));
                root.infoReady = true;
                infoTimeout.stop();
            }
        }
    }

    Timer {
        id: infoTimeout
        interval: 700
        onTriggered: root.infoReady = true
    }

    PanelWindow {
        id: win
        visible: Screenshot.overlayOpen
        screen: Quickshell.screens[0]
        WlrLayershell.namespace: "elix-screenshot"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Screenshot.overlayOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        onVisibleChanged: {
            if (visible) {
                root.sel = Qt.rect(0, 0, 0, 0);
                root.hoverWin = null;
                root.dragging = false;
                root.hasDrag = false;
                root.windows = [];
                root.infoReady = false;
                capture.captureSource = win.screen;
                infoTimeout.restart();
                if (info.running) info.running = false;
                info.running = true;
                keys.forceActiveFocus();
            } else {
                infoTimeout.stop();
                info.running = false;
                capture.captureSource = null;
            }
        }

        ScreencopyView {
            id: capture
            anchors.fill: parent
            live: false
            paintCursor: false
        }

        Rectangle { x: 0; y: 0; width: parent.width; height: root.sel.y; color: "black"; opacity: 0.5 }
        Rectangle { x: 0; y: root.sel.y + root.sel.height; width: parent.width; height: parent.height - (root.sel.y + root.sel.height); color: "black"; opacity: 0.5 }
        Rectangle { x: 0; y: root.sel.y; width: root.sel.x; height: root.sel.height; color: "black"; opacity: 0.5 }
        Rectangle { x: root.sel.x + root.sel.width; y: root.sel.y; width: parent.width - (root.sel.x + root.sel.width); height: root.sel.height; color: "black"; opacity: 0.5 }

        Rectangle {
            visible: root.sel.width > 0 && root.sel.height > 0
            x: root.sel.x - Theme.shotBorder
            y: root.sel.y - Theme.shotBorder
            width: root.sel.width + Theme.shotBorder * 2
            height: root.sel.height + Theme.shotBorder * 2
            color: "transparent"
            border.color: Theme.accent
            border.width: Theme.shotBorder
        }

        Rectangle {
            visible: root.sel.width > 0 && root.sel.height > 0
            x: root.sel.x
            y: root.sel.y > Theme.sizeLabel + Theme.gap ? root.sel.y - Theme.sizeLabel - Theme.gapSmall : root.sel.y + root.sel.height + Theme.gapSmall
            width: sizeText.width + Theme.pad
            height: Theme.sizeBody + Theme.gap
            radius: Theme.radiusCard
            color: Theme.card
            Text {
                id: sizeText
                anchors.centerIn: parent
                text: Math.round(root.sel.width) + " × " + Math.round(root.sel.height)
                color: Theme.text
                font.pixelSize: Theme.sizeBody
                font.family: Theme.fontFamily
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.padLarge
            width: hintText.width + Theme.pad * 2
            height: Theme.sizeBody + Theme.gap
            radius: Theme.radiusCard
            color: Theme.card
            Text {
                id: hintText
                anchors.centerIn: parent
                text: (Screenshot.mode === "edit" ? "Edit in satty" : "Save + copy") + "  ·  drag or click a window  ·  Enter: confirm  ·  Esc: cancel"
                color: Theme.text
                font.pixelSize: Theme.sizeBody
                font.family: Theme.fontFamily
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor
            onPressed: (m) => {
                if (m.button === Qt.RightButton) {
                    Screenshot.closeOverlay();
                    return;
                }
                root.dragStart = Qt.point(m.x, m.y);
                root.dragging = true;
                root.hasDrag = false;
                // The press itself may be the first event over a window
                // (no hover move before it), so snap here too.
                root.hoverWin = root.windowAt(m.x, m.y);
                root.sel = Qt.rect(m.x, m.y, 0, 0);
            }
            onPositionChanged: (m) => {
                if (root.dragging) {
                    if (Math.abs(m.x - root.dragStart.x) > 4 || Math.abs(m.y - root.dragStart.y) > 4)
                        root.hasDrag = true;
                    root.sel = root.normRect(root.dragStart.x, root.dragStart.y, m.x, m.y);
                } else {
                    root.hoverWin = root.windowAt(m.x, m.y);
                    if (root.hoverWin)
                        root.sel = Qt.rect(root.hoverWin.x, root.hoverWin.y, root.hoverWin.w, root.hoverWin.h);
                    else
                        root.sel = Qt.rect(0, 0, 0, 0);
                }
            }
            onReleased: (m) => {
                if (m.button !== Qt.LeftButton)
                    return;
                root.dragging = false;
                if (root.hasDrag) {
                    root.confirm(root.sel);
                } else if (root.hoverWin) {
                    root.confirm(Qt.rect(root.hoverWin.x, root.hoverWin.y, root.hoverWin.w, root.hoverWin.h));
                } else {
                    root.sel = Qt.rect(0, 0, 0, 0);
                }
            }
        }

        Item {
            id: keys
            anchors.fill: parent
            focus: Screenshot.overlayOpen
            Keys.onEscapePressed: Screenshot.closeOverlay()
            Keys.onReturnPressed: {
                if (root.sel.width > 0 && root.sel.height > 0)
                    root.confirm(root.sel);
            }
            Keys.onEnterPressed: {
                if (root.sel.width > 0 && root.sel.height > 0)
                    root.confirm(root.sel);
            }
        }

        ShaderEffectSource {
            id: crop
            visible: false
            sourceItem: capture
        }
    }
}
