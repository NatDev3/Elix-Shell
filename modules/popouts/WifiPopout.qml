import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import "../../services"

Scope {
    id: root

    IpcHandler {
        target: "wifi"
        function toggle(): void { Popouts.toggleWifi(); }
    }

    readonly property bool mockMode: Quickshell.env("ELIX_WIFI_MOCK") === "1"
    property bool mockWifiEnabled: true
    property var mockNetworks: []
    property var mockWifi: null
    property var mockPending: null
    property var wifi: root.mockMode ? root.mockWifi
        : Networking.devices.values.filter(d => d.type === DeviceType.Wifi).find(d => d.connected)
        ?? Networking.devices.values.filter(d => d.type === DeviceType.Wifi)[0] ?? null
    property var sorted: []
    property var nodeBySsid: Object.create(null)
    property var orbitAngles: Object.create(null)
    property var graphNodes: []
    property real introClockMs: 0
    property real introDeadlineMs: Theme.wifiIntroDuration
    property bool introRunning: false
    property real scanRippleClockMs: 0
    property real orbitClockMs: 0
    readonly property real introProgress: Math.min(1,
        root.introClockMs / Theme.wifiIntroDuration)
    readonly property real mainIntroScale: root.easeOutBack(
        root.introProgress * Theme.wifiIntroDuration / Theme.wifiIntroMainDuration,
        Theme.wifiIntroOvershoot)
    readonly property real headerIntroProgress: root.easeOutQuint(
        root.introProgress * Theme.wifiIntroDuration / Theme.wifiIntroHeaderDuration)
    readonly property real mainRenderX: graphArea.width / 2
    readonly property real mainRenderY: mainNode.y + mainNode.height / 2
        + (Theme.wifiMainNodeDiameter / 2 - mainNode.height / 2) * mainNode.scale
    property real graphPanX: 0
    property real graphPanY: 0
    property real graphPanVelocityX: 0
    property real graphPanVelocityY: 0
    property real graphZoom: Theme.wifiGraphZoomDefault
    property bool graphPanning: false
    property bool viewResetting: false
    property real panPointerX: 0
    property real panPointerY: 0
    property real panLastPointerX: 0
    property real panLastPointerY: 0
    property real panStartX: 0
    property real panStartY: 0
    property var hoveredNode: null
    property var asking: null
    property var connecting: null
    property string connectionError: ""
    property var connectionErrorNode: null
    property var menuNode: null
    property real menuX: 0
    property real menuY: 0
    property string menuPassword: ""
    property bool passwordVisible: false
    property bool menuOpenerLeft: true
    property real menuScaleValue: Theme.wifiMenuClosedScale
    property real menuOpacity: 0
    property var linkedNode: null
    property real connectedLinkProgress: 0
    property var linkDetails: ({})
    property string distroId: ""
    property var distroIdLike: []
    property string distroGlyph: "\uf109"
    property string deviceName: ""
    property bool initialized: false
    readonly property var connectedNet: root.sorted.find(n => n.connected) ?? null
    readonly property bool wifiEnabled: root.mockMode ? root.mockWifiEnabled : Networking.wifiEnabled
    readonly property bool wifiDeviceAvailable: root.mockMode
        || Networking.devices.values.some(d => d.type === DeviceType.Wifi)
    readonly property string graphHoverStroke: Theme.wifiGraphHoverLine.toString()

    Behavior on graphZoom {
        enabled: !root.viewResetting
        NumberAnimation { duration: Theme.wifiGraphZoomDuration; easing.type: Easing.OutCubic }
    }

    Behavior on connectedLinkProgress {
        NumberAnimation { duration: Theme.wifiConnectedLinkDuration; easing.type: Easing.OutCubic }
    }

    ParallelAnimation {
        id: resetGraphAnimation
        NumberAnimation { target: root; property: "graphPanX"; to: 0; duration: Theme.wifiGraphResetDuration; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "graphPanY"; to: 0; duration: Theme.wifiGraphResetDuration; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "graphZoom"; to: Theme.wifiGraphZoomDefault; duration: Theme.wifiGraphResetDuration; easing.type: Easing.OutCubic }
        onFinished: root.viewResetting = false
    }

    NumberAnimation {
        id: introClockAnimation
        target: root
        property: "introClockMs"
        from: 0
        to: root.introDeadlineMs
        duration: root.introDeadlineMs
        easing.type: Easing.Linear
        onFinished: root.introRunning = false
    }

    NumberAnimation {
        id: scanRippleClockAnimation
        target: root
        property: "scanRippleClockMs"
        from: 0
        to: Theme.wifiScanRippleDuration
        duration: Theme.wifiScanRippleDuration
        loops: Animation.Infinite
        running: Popouts.wifiOpen && root.wifiEnabled && root.connectedNet === null
    }

    ParallelAnimation {
        id: menuEntranceAnimation
        NumberAnimation {
            target: root
            property: "menuScaleValue"
            from: Theme.wifiMenuClosedScale
            to: Theme.wifiGraphFullOpacity
            duration: Theme.wifiMenuScaleDuration
            easing.type: Easing.OutBack
            easing.overshoot: Theme.wifiMenuOvershoot
        }
        NumberAnimation {
            target: root
            property: "menuOpacity"
            from: 0
            to: Theme.wifiGraphFullOpacity
            duration: Theme.wifiMenuOpacityDuration
            easing.type: Easing.OutSine
        }
    }

    function easeOutQuint(progress) {
        const t = Math.max(0, Math.min(1, progress));
        return 1 - Math.pow(1 - t, 5);
    }

    function easeOutBack(progress, overshoot) {
        const t = Math.max(0, Math.min(1, progress));
        const shifted = t - 1;
        return 1 + (overshoot + 1) * shifted * shifted * shifted
            + overshoot * shifted * shifted;
    }

    function easeOutExpo(progress) {
        const t = Math.max(0, Math.min(1, progress));
        return t === 1 ? 1 : 1 - Math.pow(2, -10 * t);
    }

    function extendIntroDeadline(deadline) {
        if (deadline <= root.introDeadlineMs) return;
        root.introDeadlineMs = deadline;
        if (!root.introRunning) return;
        introClockAnimation.stop();
        introClockAnimation.from = root.introClockMs;
        introClockAnimation.to = root.introDeadlineMs;
        introClockAnimation.duration = root.introDeadlineMs - root.introClockMs;
        introClockAnimation.restart();
    }

    function startWifiIntro() {
        introClockAnimation.stop();
        root.introRunning = false;
        root.introClockMs = 0;
        root.introDeadlineMs = Theme.wifiIntroDuration;
        for (let i = 0; i < root.graphNodes.length; i++) {
            const node = root.graphNodes[i];
            if (!node.visible) continue;
            node.introSnapped = false;
            node.introStartMs = i * Theme.wifiIntroNodeStagger;
            root.introDeadlineMs = Math.max(root.introDeadlineMs,
                node.introStartMs + Theme.wifiIntroNodePositionDuration);
        }
        root.introRunning = true;
        introClockAnimation.from = 0;
        introClockAnimation.to = root.introDeadlineMs;
        introClockAnimation.duration = root.introDeadlineMs;
        introClockAnimation.restart();
    }

    function stopWifiIntro() {
        introClockAnimation.stop();
        root.introRunning = false;
    }

    onConnectedNetChanged: {
        root.linkDetails = ({});
        if (root.connectedNet) {
            root.linkedNode = root.nodeBySsid[root.connectedNet.name] ?? null;
            root.connectedLinkProgress = 1;
        } else {
            root.connectedLinkProgress = 0;
        }
        if (detailsProc.running) detailsProc.running = false;
        refreshDetails();
    }
    onWifiChanged: {
        if (!root.initialized) return;
        refresh();
        if (Popouts.wifiOpen && root.wifi) root.wifi.scannerEnabled = true;
    }
    onMockModeChanged: {
        if (root.initialized) {
            if (root.mockMode && root.mockNetworks.length === 0) root.initMockNetworks();
            refresh();
        }
    }

    function refresh() {
        const best = Object.create(null);
        for (const network of root.wifi?.networks.values ?? []) {
            if (!network.name) continue;
            const current = best[network.name];
            if (!current || network.connected || (!current.connected && network.signalStrength > current.signalStrength))
                best[network.name] = network;
        }

        const names = Object.keys(best).sort((left, right) => {
            const a = best[left], b = best[right];
            return (b.connected - a.connected) || (b.known - a.known)
                || (b.signalStrength - a.signalStrength) || (left < right ? -1 : left > right ? 1 : 0);
        });
        root.sorted = names.map(name => best[name]);

        for (const name in root.nodeBySsid) {
            if (best[name]) continue;
            const node = root.nodeBySsid[name];
            if (root.hoveredNode === node) root.hoveredNode = null;
            if (root.menuNode === node) root.closeNodeMenu();
            if (root.connecting === node) {
                connectionTimeout.stop();
                root.connecting = null;
            }
            delete root.orbitAngles[name];
            delete root.nodeBySsid[name];
            node.destroy();
        }
        for (const name of Object.keys(root.orbitAngles))
            if (!best[name]) delete root.orbitAngles[name];

        const initialAngles = Object.keys(root.orbitAngles).length === 0;

        const activeNodes = [];
        for (let i = 0; i < root.sorted.length; i++) {
            const network = root.sorted[i];
            let node = root.nodeBySsid[network.name];
            const entering = !node || !node.visible;
            const created = !node;
            if (!node) {
                node = wifiNodeComponent.createObject(nodeLayer, {
                    ssid: network.name,
                    graphAreaItem: graphArea,
                });
                if (!node) continue;
                root.nodeBySsid[network.name] = node;
            }
            const wasConnected = node.connected;
            const priorRenderAngle = node.renderAngle;

            if (root.orbitAngles[network.name] === undefined)
                root.orbitAngles[network.name] = initialAngles
                    ? i / Math.max(1, root.sorted.length) * 2 * Math.PI
                    : root.largestFreeOrbitAngle();
            node.angle = root.orbitAngles[network.name];
            node.renderAngle = node.angle;
            node.orbitIndex = i;
            if (!created && network.connected && !wasConnected) {
                node.connectedRenderAngle = priorRenderAngle;
            }
            if (created && network.connected) node.connectedRenderAngle = node.angle;
            if (entering) {
                node.introSnapped = !root.introRunning;
                node.introStartMs = root.introRunning
                    ? root.introClockMs + i * Theme.wifiIntroNodeStagger : 0;
                if (root.introRunning)
                    root.extendIntroDeadline(node.introStartMs + Theme.wifiIntroNodePositionDuration);
            }
            node.signalStrength = Math.max(0, Math.min(1, network.signalStrength ?? 0));
            node.known = network.known;
            node.connected = network.connected;
            node.network = network;
            if (!node.radiusSignalInitialized) {
                node.smoothedSignalStrength = node.signalStrength;
                node.lastSignalUpdateMs = root.orbitClockMs;
                node.radiusSignalInitialized = true;
            }
            if (node.connected && root.connectionErrorNode === node) {
                root.connectionError = "";
                root.connectionErrorNode = null;
            }
            if (created) node.angle = root.orbitAngles[network.name];
            node.visible = true;
            activeNodes.push(node);
        }

        if (root.hoveredNode && !activeNodes.includes(root.hoveredNode)) root.hoveredNode = null;
        if (root.menuNode && !activeNodes.includes(root.menuNode)) root.closeNodeMenu();
        if (root.connecting && !activeNodes.includes(root.connecting)) {
            connectionTimeout.stop();
            root.connecting = null;
        }

        root.graphNodes = activeNodes;
        root.updateOrbitSeparation();
        if (root.connectedNet) {
            root.linkedNode = root.nodeBySsid[root.connectedNet.name] ?? null;
            root.connectedLinkProgress = 1;
        }
        if (root.connecting && root.connecting.connected) {
            connectionTimeout.stop();
            root.connecting = null;
            root.connectionError = "";
            root.connectionErrorNode = null;
            root.menuPassword = "";
        }
        root.positionNodeMenu();
        if (graphCanvas) graphCanvas.requestPaint();
    }

    function normalizeOrbitAngle(angle) {
        const turn = Math.PI * 2;
        return ((angle % turn) + turn) % turn;
    }

    function largestFreeOrbitAngle() {
        const angles = Object.keys(root.orbitAngles)
            .map(name => root.normalizeOrbitAngle(root.orbitAngles[name]))
            .sort((a, b) => a - b);
        if (angles.length === 0) return 0;
        let largestGap = -1;
        let gapStart = angles[0];
        for (let i = 0; i < angles.length; i++) {
            const start = angles[i];
            const end = i === angles.length - 1 ? angles[0] + Math.PI * 2 : angles[i + 1];
            const gap = end - start;
            if (gap > largestGap) {
                largestGap = gap;
                gapStart = start;
            }
        }
        return root.normalizeOrbitAngle(gapStart + largestGap / 2);
    }

    function setNodeOrbitAngle(node, angle) {
        node.angle = root.normalizeOrbitAngle(angle);
        root.orbitAngles[node.ssid] = node.angle;
    }

    function orbitOuterRadiusX(node) {
        return Math.max(Theme.wifiOrbitInnerRadius,
            Math.min(graphArea.width * Theme.wifiOrbitOuterWidthFraction,
                graphArea.width / 2 - Theme.pad - node.dotDiameter / 2));
    }

    function orbitOuterRadiusY(node) {
        return Math.max(Theme.wifiOrbitInnerRadius,
            Math.min(graphArea.height * Theme.wifiOrbitOuterHeightFraction,
                graphArea.height / 2 - Theme.pad - node.dotDiameter / 2));
    }

    function orbitRadiusX(node) {
        const outer = root.orbitOuterRadiusX(node);
        if (node.connected) return Math.min(Theme.wifiOrbitInnerRadius, outer);
        const signal = Math.max(0, Math.min(1, node.smoothedSignalStrength));
        return outer - (outer - Math.min(Theme.wifiOrbitInnerRadius, outer)) * Math.sqrt(signal);
    }

    function orbitRadiusY(node) {
        const outer = root.orbitOuterRadiusY(node);
        if (node.connected) return Math.min(Theme.wifiOrbitInnerRadius, outer);
        const signal = Math.max(0, Math.min(1, node.smoothedSignalStrength));
        return outer - (outer - Math.min(Theme.wifiOrbitInnerRadius, outer)) * Math.sqrt(signal);
    }

    function orbitXFor(node) {
        const radius = root.orbitRadiusX(node);
        const x = graphArea.width / 2 + radius * Math.cos(node.renderAngle);
        return Math.max(Theme.pad + node.dotDiameter / 2,
            Math.min(graphArea.width - Theme.pad - node.dotDiameter / 2, x));
    }

    function orbitYFor(node) {
        const radius = root.orbitRadiusY(node);
        const y = graphArea.height / 2 + radius * Math.sin(node.renderAngle);
        return Math.max(Theme.pad + node.dotDiameter / 2,
            Math.min(graphArea.height - Theme.pad - node.dotDiameter / 2, y));
    }

    function orbitAngularVelocity(node) {
        const outer = (root.orbitOuterRadiusX(node) + root.orbitOuterRadiusY(node)) / 2;
        const radius = (root.orbitRadiusX(node) + root.orbitRadiusY(node)) / 2;
        const period = Theme.wifiOrbitOuterPeriod * Math.sqrt(Math.max(Theme.wifiOrbitInnerRadius, radius) / outer);
        return Math.min(Math.PI * 2 / Theme.wifiOrbitMinimumPeriod, Math.PI * 2 / period);
    }

    function labelEdgeSideFor(node) {
        return node.labelEdgeSide;
    }

    function screenXFor(node) {
        return (node.renderX - graphArea.width / 2) * root.graphZoom
            + graphArea.width / 2 + root.graphPanX;
    }

    function screenYFor(node) {
        return (node.renderY - graphArea.height / 2) * root.graphZoom
            + graphArea.height / 2 + root.graphPanY;
    }

    function updateLabelEdgeState(node) {
        const x = root.screenXFor(node);
        const labelWidth = node.labelWidth * root.graphZoom;
        const halfWidth = labelWidth / 2;
        const leftEdge = Theme.pad + halfWidth;
        const rightEdge = graphArea.width - Theme.pad - halfWidth;
        const hysteresis = Theme.wifiOrbitLabelEdgeHysteresis;
        if (node.labelEdgeSide === 0) {
            if (x < leftEdge) node.labelEdgeSide = -1;
            else if (x > rightEdge) node.labelEdgeSide = 1;
        } else if (node.labelEdgeSide < 0) {
            if (x > rightEdge) node.labelEdgeSide = 1;
            else if (x > leftEdge + hysteresis) node.labelEdgeSide = 0;
        } else {
            if (x < leftEdge) node.labelEdgeSide = -1;
            else if (x < rightEdge - hysteresis) node.labelEdgeSide = 0;
        }

        const y = root.screenYFor(node);
        const labelBottom = y + (node.dotDiameter / 2 + Theme.wifiNodeLabelGap + node.labelHeight) * root.graphZoom;
        if (!node.labelAbove && labelBottom > graphArea.height - Theme.pad)
            node.labelAbove = true;
        else if (node.labelAbove && y - (node.dotDiameter / 2 + Theme.wifiNodeLabelGap
            + node.labelHeight) * root.graphZoom > Theme.pad + hysteresis)
            node.labelAbove = false;
    }

    function labelColumnLeftFor(node) {
        const zoom = Math.max(0.01, root.graphZoom);
        const screenX = root.screenXFor(node);
        const side = root.labelEdgeSideFor(node);
        if (side < 0) return (Theme.pad - screenX) / zoom + node.width / 2;
        if (side > 0) return (graphArea.width - Theme.pad - node.labelWidth * zoom - screenX)
            / zoom + node.width / 2;
        return (node.width - node.labelWidth) / 2;
    }

    function labelAlignmentFor(node) {
        if (node.labelEdgeSide < 0) return Text.AlignLeft;
        if (node.labelEdgeSide > 0) return Text.AlignRight;
        return Text.AlignHCenter;
    }

    function updateOrbitSeparation() {
        const nodes = root.graphNodes;
        for (const node of nodes)
            node.renderAngle = node.connected ? node.connectedRenderAngle
                : node === root.hoveredNode || node.dragging
                ? node.hoverRenderAngle : node.angle;
        for (let pass = 0; pass < Theme.wifiOrbitSeparationPasses; pass++) {
            for (let i = 0; i < nodes.length; i++) {
                const a = nodes[i];
                const aRadius = (root.orbitRadiusX(a) + root.orbitRadiusY(a)) / 2;
                for (let j = i + 1; j < nodes.length; j++) {
                    const b = nodes[j];
                    const bRadius = (root.orbitRadiusX(b) + root.orbitRadiusY(b)) / 2;
                    if (Math.abs(aRadius - bRadius) > Theme.wifiOrbitRadiusBand) continue;
                    const radius = Math.max(Theme.wifiOrbitInnerRadius, (aRadius + bRadius) / 2);
                    const labelDistance = (a.labelWidth + b.labelWidth) / 2 + Theme.gap;
                    const requiredAngle = 2 * Math.asin(Math.min(1, labelDistance / (2 * radius)));
                    let delta = root.normalizeOrbitAngle(a.renderAngle - b.renderAngle);
                    if (delta > Math.PI) delta -= Math.PI * 2;
                    if (Math.abs(delta) >= requiredAngle) continue;
                    const direction = delta === 0 ? (a.orbitIndex < b.orbitIndex ? 1 : -1) : Math.sign(delta);
                    const correction = (requiredAngle - Math.abs(delta)) / 2;
                    const aPinned = a.connected || a === root.hoveredNode || a.dragging;
                    const bPinned = b.connected || b === root.hoveredNode || b.dragging;
                    if (aPinned && !bPinned)
                        b.renderAngle = root.normalizeOrbitAngle(b.renderAngle - direction * correction * 2);
                    else if (bPinned && !aPinned)
                        a.renderAngle = root.normalizeOrbitAngle(a.renderAngle + direction * correction * 2);
                    else if (!aPinned && !bPinned) {
                        a.renderAngle = root.normalizeOrbitAngle(a.renderAngle + direction * correction);
                        b.renderAngle = root.normalizeOrbitAngle(b.renderAngle - direction * correction);
                    }
                }
            }
        }
        for (const node of root.graphNodes) root.updateLabelEdgeState(node);
    }

    function advanceOrbits() {
        root.orbitClockMs += Theme.wifiOrbitTick;
        for (const node of root.graphNodes) {
            if (root.orbitClockMs - node.lastSignalUpdateMs >= Theme.wifiOrbitSignalUpdateInterval) {
                node.lastSignalUpdateMs = root.orbitClockMs;
                if (Math.abs(node.signalStrength - node.smoothedSignalStrength)
                    >= Theme.wifiOrbitSignalChangeThreshold)
                    node.smoothedSignalStrength = node.signalStrength;
            }
            if (!node.connected && !node.dragging && root.hoveredNode !== node) {
                node.angle = root.normalizeOrbitAngle(node.angle
                    + root.orbitAngularVelocity(node) * Theme.wifiOrbitTick);
                root.orbitAngles[node.ssid] = node.angle;
            }
        }
        root.updateOrbitSeparation();
        if (graphCanvas) graphCanvas.requestPaint();
        root.positionNodeMenu();
    }

    function panLimitX(scale) {
        return Theme.wifiGraphPanReach + Math.max(0, graphArea.width * (scale - 1) / 2);
    }

    function panLimitY(scale) {
        return Theme.wifiGraphPanReach + Math.max(0, graphArea.height * (scale - 1) / 2);
    }

    function elasticPan(value, limit) {
        if (value > limit)
            return limit + Math.min(Theme.wifiGraphPanElasticMax, (value - limit) * Theme.wifiGraphPanElasticResistance);
        if (value < -limit)
            return -limit - Math.min(Theme.wifiGraphPanElasticMax, (-limit - value) * Theme.wifiGraphPanElasticResistance);
        return value;
    }

    function zoomAt(cursorX, cursorY, wheelDelta) {
        if (wheelDelta === 0) return;
        if (root.viewResetting) {
            resetGraphAnimation.stop();
            root.viewResetting = false;
        }
        const direction = wheelDelta > 0 ? 1 : -1;
        const nextZoom = Math.max(Theme.wifiGraphZoomMin, Math.min(Theme.wifiGraphZoomMax,
            Math.round((root.graphZoom + direction * Theme.wifiGraphZoomStep) * 100) / 100));
        if (nextZoom === root.graphZoom) return;
        root.closeNodeMenu();
        const centerX = graphArea.width / 2;
        const centerY = graphArea.height / 2;
        const worldX = (cursorX - root.graphPanX - centerX) / root.graphZoom + centerX;
        const worldY = (cursorY - root.graphPanY - centerY) / root.graphZoom + centerY;
        root.graphPanX = root.elasticPan(cursorX - centerX - (worldX - centerX) * nextZoom,
            root.panLimitX(nextZoom));
        root.graphPanY = root.elasticPan(cursorY - centerY - (worldY - centerY) * nextZoom,
            root.panLimitY(nextZoom));
        root.graphPanVelocityX = 0;
        root.graphPanVelocityY = 0;
        root.graphZoom = nextZoom;
    }

    function positionNodeMenu() {
        if (!root.menuNode || !root.menuNode.visible || !graphArea || !nodeMenu) return;
        const dot = root.menuNode.mapToItem(graphArea, root.menuNode.width / 2, root.menuNode.dotDiameter / 2);
        const margin = Theme.wifiNodeMenuEdgeMargin;
        const gap = Theme.wifiNodeMenuOffset;
        const right = dot.x + gap;
        const left = dot.x - gap - nodeMenu.width;
        const fitsRight = right + nodeMenu.width <= graphArea.width - margin;
        root.menuOpenerLeft = fitsRight;
        root.menuX = Math.max(margin, Math.min(graphArea.width - nodeMenu.width - margin, fitsRight ? right : left));
        root.menuY = Math.max(margin, Math.min(graphArea.height - nodeMenu.height - margin, dot.y - nodeMenu.height / 2));
    }

    function openNodeMenu(node) {
        if (root.menuNode !== node) {
            root.menuPassword = "";
            root.passwordVisible = false;
            root.connectionError = "";
            root.connectionErrorNode = null;
        }
        menuEntranceAnimation.stop();
        root.menuScaleValue = Theme.wifiMenuClosedScale;
        root.menuOpacity = 0;
        root.menuNode = node;
        root.positionNodeMenu();
        menuEntranceAnimation.restart();
        Qt.callLater(root.positionNodeMenu);
    }

    function closeNodeMenu() {
        menuEntranceAnimation.stop();
        root.menuNode = null;
        root.menuPassword = "";
        root.passwordVisible = false;
        root.menuScaleValue = Theme.wifiMenuClosedScale;
        root.menuOpacity = 0;
        root.connectionError = "";
        root.connectionErrorNode = null;
    }

    function submitMenuPassword() {
        if (!root.menuNode || root.menuPassword.length < Theme.wifiPasswordMinimumLength) {
            root.connectionError = "Password must be at least " + Theme.wifiPasswordMinimumLength + " characters";
            root.connectionErrorNode = root.menuNode;
            return;
        }
        root.connectWithPsk(root.menuNode.network, root.menuPassword);
    }

    function resetGraphPan() {
        root.graphPanning = false;
        root.graphPanX = 0;
        root.graphPanY = 0;
        root.graphPanVelocityX = 0;
        root.graphPanVelocityY = 0;
    }

    function resetGraphView() {
        root.graphPanning = false;
        root.viewResetting = true;
        root.graphPanVelocityX = 0;
        root.graphPanVelocityY = 0;
        resetGraphAnimation.restart();
        root.positionNodeMenu();
        graphCanvas.requestPaint();
    }

    function graphFocusOpacity(node) {
        if (!root.hoveredNode) return node.known || node.connected ? Theme.wifiGraphFullOpacity : Theme.wifiGraphUnknownOpacity;
        if (node === root.hoveredNode) return Theme.wifiGraphFullOpacity;
        const dx = node.renderX - root.hoveredNode.renderX;
        const dy = node.renderDotY - root.hoveredNode.renderDotY;
        const limit = Theme.wifiGraphNeighborHighlightDistance;
        return dx * dx + dy * dy < limit * limit ? Theme.wifiGraphFullOpacity : Theme.wifiGraphFadedOpacity;
    }

    function graphLabelOpacity(node) {
        if (!node.known && !node.connected && node.signalStrength < Theme.wifiGraphWeakSignalThreshold)
            return root.graphZoom < Theme.wifiGraphLabelFadeZoom
                ? Theme.wifiGraphUnknownLowZoomLabelOpacity
                : Theme.wifiGraphWeakUnknownLabelOpacity;
        if (root.graphZoom < Theme.wifiGraphLabelFadeZoom && !node.known && !node.connected)
            return Theme.wifiGraphUnknownLowZoomLabelOpacity;
        return Theme.wifiGraphFullOpacity;
    }

    function advanceGraphPan() {
        if (root.graphPanning || root.viewResetting) return;
        const limitX = root.panLimitX(root.graphZoom);
        const limitY = root.panLimitY(root.graphZoom);
        if (root.graphPanX > limitX)
            root.graphPanVelocityX += (limitX - root.graphPanX) * Theme.wifiGraphPanSpringStrength;
        else if (root.graphPanX < -limitX)
            root.graphPanVelocityX += (-limitX - root.graphPanX) * Theme.wifiGraphPanSpringStrength;
        if (root.graphPanY > limitY)
            root.graphPanVelocityY += (limitY - root.graphPanY) * Theme.wifiGraphPanSpringStrength;
        else if (root.graphPanY < -limitY)
            root.graphPanVelocityY += (-limitY - root.graphPanY) * Theme.wifiGraphPanSpringStrength;
        root.graphPanVelocityX *= Theme.wifiGraphPanDamping;
        root.graphPanVelocityY *= Theme.wifiGraphPanDamping;
        root.graphPanX += root.graphPanVelocityX;
        root.graphPanY += root.graphPanVelocityY;
        const maxX = limitX + Theme.wifiGraphPanElasticMax;
        const maxY = limitY + Theme.wifiGraphPanElasticMax;
        if (Math.abs(root.graphPanX) > maxX) {
            root.graphPanX = Math.sign(root.graphPanX) * maxX;
            root.graphPanVelocityX = 0;
        }
        if (Math.abs(root.graphPanY) > maxY) {
            root.graphPanY = Math.sign(root.graphPanY) * maxY;
            root.graphPanVelocityY = 0;
        }
        root.positionNodeMenu();
        if (graphCanvas) graphCanvas.requestPaint();
    }

    function distroGlyphFor(contents) {
        const glyphs = {
            arch: "\uf303",
            ubuntu: "\uf31b",
            debian: "\uf306",
            fedora: "\uf30a",
            nixos: "\uf313",
            gentoo: "\uf30d",
            opensuse: "\uf314",
            linuxmint: "\uf30e",
            manjaro: "\uf312",
            pop: "\uf32a",
            endeavouros: "\uf322",
            garuda: "\uf337",
            artix: "\uf31f",
            void: "\uf32e",
            alpine: "\uf300",
            slackware: "\uf318",
            centos: "\uf304",
            rhel: "\uf316",
            kali: "\uf327",
            elementary: "\uf309",
            zorin: "\uf32f",
            solus: "\uf32d",
            "opensuse-tumbleweed": "\uf37d",
            "opensuse-leap": "\uf37e",
        };
        const lines = contents.split("\n");
        const valueFor = key => {
            const line = lines.find(entry => entry.startsWith(key + "="));
            return line ? line.slice(key.length + 1).trim().replace(/^[\"']|[\"']$/g, "").toLowerCase() : "";
        };
        root.distroId = valueFor("ID");
        root.distroIdLike = valueFor("ID_LIKE").split(/\s+/).filter(Boolean);
        const aliases = { "opensuse-tumbleweed": "opensuse-tumbleweed", "opensuse-leap": "opensuse-leap", "linuxmint": "linuxmint" };
        const candidates = [root.distroId, ...root.distroIdLike];
        for (const candidate of candidates) {
            const id = aliases[candidate] ?? candidate;
            if (glyphs[id]) return glyphs[id];
        }
        return "\uf109";
    }

    function detectDistro(contents) {
        root.distroGlyph = root.distroGlyphFor(contents);
    }

    function initMockNetworks() {
        const samples = [
            ["Aster House", 0.95, true, true, false],
            ["Cafe Meridian", 0.83, false, false, true],
            ["Northstar-5G", 0.78, true, false, false],
            ["Library Guest", 0.71, false, false, false],
            ["Moss & Mica", 0.68, true, false, false],
            ["Studio LAN", 0.64, true, false, false],
            ["Open Air", 0.61, false, false, true],
            ["Juniper", 0.57, false, false, false],
            ["Lumen Cafe", 0.53, true, false, false],
            ["Orchard WiFi", 0.49, false, false, false],
            ["Guest Network", 0.46, false, false, false],
            ["Bluebird", 0.43, true, false, false],
            ["Workshop-2G", 0.40, false, false, false],
            ["Transit_Free", 0.37, false, false, true],
            ["Paper Lantern", 0.34, true, false, false],
            ["Cloudline", 0.31, false, false, false],
            ["Open Studio", 0.28, false, false, true],
            ["Faraday Guest", 0.25, false, false, false],
        ];

        root.mockNetworks = samples.map(sample => ({
            name: sample[0],
            signalStrength: sample[1],
            known: sample[2],
            connected: sample[3],
            security: sample[4] ? WifiSecurityType.Open : WifiSecurityType.WpaPsk,
        }));
        root.mockWifi = {
            type: DeviceType.Wifi,
            name: "elix-mock0",
            address: "02:00:00:00:00:01",
            connected: true,
            scannerEnabled: false,
            networks: { values: root.mockNetworks },
        };
    }

    function secured(network) {
        return network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Owe;
    }

    function connect(network) {
        if (network.connected) return;
        if (root.connecting) return;
        if (!root.wifiEnabled) {
            root.connectionError = "Wi-Fi is off";
            root.connectionErrorNode = root.nodeBySsid[network.name] ?? null;
            return;
        }
        if (root.secured(network) && !network.known) {
            root.openNodeMenu(root.nodeBySsid[network.name]);
            return;
        }
        root.connecting = root.nodeBySsid[network.name] ?? null;
        root.connectionError = "";
        root.connectionErrorNode = null;
        connectionTimeout.restart();
        if (root.mockMode) root.queueMockAction("connect", network, "");
        else network.connect();
    }

    function connectWithPsk(network, password) {
        if (root.connecting || password.length < Theme.wifiPasswordMinimumLength) return;
        if (!root.wifiEnabled) {
            root.connectionError = "Wi-Fi is off";
            root.connectionErrorNode = root.nodeBySsid[network.name] ?? null;
            return;
        }
        root.connecting = root.nodeBySsid[network.name] ?? null;
        root.connectionError = "";
        root.connectionErrorNode = null;
        connectionTimeout.restart();
        if (root.mockMode) root.queueMockAction("connect", network, password);
        else network.connectWithPsk(password);
    }

    function disconnect(network) {
        if (root.connecting) return;
        if (root.mockMode) root.queueMockAction("disconnect", network);
        else network.disconnect();
    }

    function forget(network) {
        if (root.connecting) return;
        if (root.mockMode) root.queueMockAction("forget", network);
        else network.forget();
    }

    function queueMockAction(action, network, password) {
        root.mockPending = { action: action, network: network, password: password ?? "" };
        mockActionDelay.restart();
    }

    function finishMockAction() {
        const pending = root.mockPending;
        if (!pending) return;

        if (pending.action === "connect") {
            if (pending.password === "wrongpass") {
                connectionTimeout.stop();
                root.connectionError = "Incorrect password";
                root.connectionErrorNode = root.nodeBySsid[pending.network.name] ?? null;
                root.connecting = null;
            } else {
                for (const network of root.mockNetworks)
                    network.connected = network === pending.network;
                pending.network.known = true;
            }
        } else if (pending.action === "disconnect") {
            pending.network.connected = false;
        } else if (pending.action === "forget") {
            pending.network.known = false;
        }

        root.mockPending = null;
        root.refresh();
    }

    function refreshDetails() {
        if (root.mockMode || !Popouts.wifiOpen || !root.connectedNet || !root.wifi || detailsProc.running) return;
        detailsProc.command = ["iw", "dev", root.wifi.name, "link"];
        detailsProc.running = true;
    }

    Timer {
        id: mockActionDelay
        interval: Theme.wifiMockActionDelay
        onTriggered: root.finishMockAction()
    }

    Timer {
        id: connectionTimeout
        interval: Theme.wifiConnectionTimeout
        onTriggered: {
            if (!root.connecting) return;
            root.connectionError = "Connection timed out";
            root.connectionErrorNode = root.connecting;
            root.connecting = null;
        }
    }

    Timer {
        id: graphOrbit
        interval: Theme.wifiOrbitTick
        repeat: true
        running: Popouts.wifiOpen && !root.menuNode && root.graphNodes.length > 0
        onTriggered: root.advanceOrbits()
    }

    Timer {
        id: graphPanMotion
        interval: Theme.wifiGraphPanInterval
        repeat: true
        running: Popouts.wifiOpen && !root.graphPanning
            && (Math.abs(root.graphPanVelocityX) > 0.01 || Math.abs(root.graphPanVelocityY) > 0.01
                || Math.abs(root.graphPanX) > root.panLimitX(root.graphZoom)
                || Math.abs(root.graphPanY) > root.panLimitY(root.graphZoom))
        onTriggered: root.advanceGraphPan()
    }

    Process {
        id: distroProcess
        command: ["cat", "/etc/os-release"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.detectDistro(text)
        }
    }

    FileView {
        id: hostnameFile
        path: "/etc/hostname"
        printErrors: false
        onLoaded: root.deviceName = text().trim()
    }

    Process {
        id: detailsProc
        stdout: StdioCollector {
            onStreamFinished: {
                const frequency = /freq:\s*([\d.]+)/.exec(text);
                if (!frequency) {
                    root.linkDetails = ({});
                    return;
                }
                const mhz = parseFloat(frequency[1]);
                root.linkDetails = {
                    band: mhz >= 5925 ? "6 GHz" : mhz >= 4900 ? "5 GHz" : "2.4 GHz",
                };
            }
        }
    }

    Timer {
        interval: 10000
        running: Popouts.wifiOpen && root.connectedNet !== null
        repeat: true
        onTriggered: root.refreshDetails()
    }

    Component.onCompleted: {
        if (root.mockMode && root.mockNetworks.length === 0) root.initMockNetworks();
        root.initialized = true;
        refresh();
    }

    Connections {
        target: root.mockMode ? null : root.wifi?.networks ?? null
        function onValuesChanged() { if (root.initialized) root.refresh(); }
    }

    Connections {
        target: Popouts
        function onWifiOpenChanged() {
            if (Popouts.wifiOpen) {
                root.resetGraphPan();
                root.refresh();
                root.startWifiIntro();
                if (root.wifi) root.wifi.scannerEnabled = true;
            } else {
                root.stopWifiIntro();
                root.closeNodeMenu();
                root.hoveredNode = null;
                if (root.wifi) root.wifi.scannerEnabled = false;
            }
        }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.wifiOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        Shortcut {
            sequence: "Escape"
            context: Qt.WindowShortcut
            enabled: Popouts.wifiOpen
            onActivated: {
                if (root.menuNode) root.closeNodeMenu();
                else Popouts.closeAll();
            }
        }

        AttachedPopoutMotion {
            id: panelMotion
            requested: Popouts.wifiOpen
        }

        onVisibleChanged: {
            if (visible) {
                root.refresh();
                root.refreshDetails();
                if (root.wifi) root.wifi.scannerEnabled = true;
            } else if (root.wifi) {
                root.wifi.scannerEnabled = false;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            MouseArea {
                anchors.fill: parent
                onClicked: Popouts.closeAll()
            }
        }

        Item {
            id: popoutViewport
            anchors.left: parent.left
            anchors.right: parent.right
            y: Theme.barHeight
            height: popoutSlide.height * panelMotion.attachedProgress
            clip: true

            Item {
                id: popoutSlide
                width: parent.width
                height: Theme.wifiPopoutHeight
            }
        }

        AttachedPopoutCorners { parent: popoutSlide; target: wifiCard }

        Rectangle {
            id: wifiCard
            parent: popoutSlide
            anchors.right: parent.right
            y: 0
            anchors.rightMargin: Theme.popoutRight + Theme.radiusPanel
            width: Theme.wifiPopoutWidth
            height: popoutSlide.height * panelMotion.attachedProgress
            radius: Theme.radiusPanel
            topLeftRadius: 0
            topRightRadius: 0
            color: Theme.bg
            clip: true

            Column {
                anchors.fill: parent
                anchors.margins: Theme.pad
                spacing: Theme.gap

                Item {
                    width: parent.width
                    height: Theme.wifiHeaderHeight
                    opacity: root.headerIntroProgress
                    transform: Translate {
                        y: -Theme.wifiIntroHeaderSlideDistance
                            * (1 - root.headerIntroProgress)
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.gapSmall

                        Text {
                            text: "Wi-Fi"
                            color: Theme.text
                            font.pixelSize: Theme.sizeTitle
                            font.family: Theme.fontFamily
                            font.bold: true
                        }

                        Text {
                            text: root.sorted.length + " networks found"
                            color: Theme.wifiMuted
                            font.pixelSize: Theme.sizeSmall
                            font.family: Theme.fontFamily
                        }
                    }

                    Item {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.wifiToggleHitWidth
                        height: Theme.wifiToggleHitHeight

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.gapSmall

                            Rectangle {
                                width: Theme.wifiToggleTrackWidth
                                height: Theme.wifiToggleTrackHeight
                                radius: Theme.wifiToggleTrackHeight / 2
                                color: root.wifiEnabled ? Theme.accent : Theme.wifiToggleOff
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    width: Theme.wifiToggleThumbSize
                                    height: Theme.wifiToggleThumbSize
                                    radius: Theme.wifiToggleThumbSize / 2
                                    color: Theme.bg
                                    y: (parent.height - height) / 2
                                    x: root.wifiEnabled ? parent.width - width - Theme.wifiToggleInset : Theme.wifiToggleInset
                                    Behavior on x {
                                        enabled: Popouts.wifiOpen
                                        NumberAnimation { duration: Theme.wifiToggleDuration; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            Text {
                                text: root.wifiEnabled ? "On" : "Off"
                                color: Theme.accent
                                font.pixelSize: Theme.sizeSmall
                                font.family: Theme.fontFamily
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.mockMode) root.mockWifiEnabled = !root.mockWifiEnabled;
                                else {
                                    Networking.wifiEnabled = !Networking.wifiEnabled;
                                    if (Networking.wifiEnabled === false) {
                                        connectionTimeout.stop();
                                        const cancelledNode = root.connecting;
                                        root.connecting = null;
                                        root.connectionError = "Wi-Fi is off";
                                        root.connectionErrorNode = root.menuNode ?? cancelledNode;
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: graphArea
                    width: parent.width
                    // Keep graph coordinates stable while the card clips its entrance.
                    height: Theme.wifiPopoutHeight - Theme.pad - Theme.pad
                        - Theme.wifiHeaderHeight - Theme.gap
                    clip: true

                    MouseArea {
                        id: graphPanArea
                        anchors.fill: parent
                        z: 0
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: mouse => {
                            root.closeNodeMenu();
                            if (root.viewResetting) {
                                resetGraphAnimation.stop();
                                root.viewResetting = false;
                            }
                            root.graphPanning = true;
                            root.panPointerX = mouse.x;
                            root.panPointerY = mouse.y;
                            root.panLastPointerX = mouse.x;
                            root.panLastPointerY = mouse.y;
                            root.panStartX = root.graphPanX;
                            root.panStartY = root.graphPanY;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const dx = mouse.x - root.panPointerX;
                            const dy = mouse.y - root.panPointerY;
                            const moveX = mouse.x - root.panLastPointerX;
                            const moveY = mouse.y - root.panLastPointerY;
                            root.graphPanX = root.elasticPan(root.panStartX + dx, root.panLimitX(root.graphZoom));
                            root.graphPanY = root.elasticPan(root.panStartY + dy, root.panLimitY(root.graphZoom));
                            root.graphPanVelocityX = Math.max(-Theme.wifiGraphPanMaxSpeed, Math.min(Theme.wifiGraphPanMaxSpeed,
                                moveX * Theme.wifiGraphPanThrowFactor));
                            root.graphPanVelocityY = Math.max(-Theme.wifiGraphPanMaxSpeed, Math.min(Theme.wifiGraphPanMaxSpeed,
                                moveY * Theme.wifiGraphPanThrowFactor));
                            root.panLastPointerX = mouse.x;
                            root.panLastPointerY = mouse.y;
                            graphCanvas.requestPaint();
                        }
                        onReleased: {
                            root.graphPanning = false;
                            root.graphPanVelocityX *= Theme.wifiGraphReleaseFactor;
                            root.graphPanVelocityY *= Theme.wifiGraphReleaseFactor;
                        }
                        onCanceled: root.graphPanning = false
                        onDoubleClicked: root.resetGraphView()
                    }

                    Item {
                        id: graphView
                        width: parent.width
                        height: parent.height
                        x: root.graphPanX
                        y: root.graphPanY
                        scale: root.graphZoom
                        transformOrigin: Item.Center
                        z: 1

                        WheelHandler {
                            target: null
                            blocking: true
                            onWheel: event => {
                                let delta = event.angleDelta.y;
                                if (delta === 0) delta = event.pixelDelta.y;
                                if (event.inverted) delta = -delta;
                                const cursor = graphView.mapToItem(graphArea, event.x, event.y);
                                root.zoomAt(cursor.x, cursor.y, delta);
                                event.accepted = true;
                            }
                        }

                    Canvas {
                        id: ambientCanvas
                        anchors.fill: parent
                        z: -1
                        opacity: Theme.wifiAmbientOpacity
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        // Paint static gradients once, then drift the layer without repainting per frame.
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const drawBlob = (origin, radius, tint) => {
                                const centerX = width * origin.x;
                                const centerY = height * origin.y;
                                const gradient = ctx.createRadialGradient(centerX, centerY,
                                    0, centerX, centerY, radius);
                                gradient.addColorStop(0, tint.toString());
                                gradient.addColorStop(1, Theme.wifiAmbientTransparent.toString());
                                ctx.fillStyle = gradient;
                                ctx.fillRect(centerX - radius, centerY - radius,
                                    radius * 2,
                                    radius * 2);
                            };
                            drawBlob(Theme.wifiAmbientOriginA, Theme.wifiAmbientRadiusA, Theme.wifiAmbientTintA);
                            drawBlob(Theme.wifiAmbientOriginB, Theme.wifiAmbientRadiusB, Theme.wifiAmbientTintB);
                            drawBlob(Theme.wifiAmbientOriginC, Theme.wifiAmbientRadiusC, Theme.wifiAmbientTintC);
                        }
                    }

                    RotationAnimation {
                        target: ambientCanvas
                        property: "rotation"
                        from: 0
                        to: 360
                        duration: Theme.wifiAmbientCycleDuration
                        loops: Animation.Infinite
                        running: Popouts.wifiOpen
                    }

                    Canvas {
                        id: graphCanvas
                        anchors.fill: parent
                        z: 0
                        opacity: root.wifiEnabled ? 1 : Theme.wifiGraphOffOpacity
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            if (root.linkedNode && root.connectedLinkProgress > 0) {
                                const connectedNode = root.linkedNode;
                                if (connectedNode) {
                                    ctx.strokeStyle = Theme.accent;
                                    ctx.globalAlpha = Theme.wifiGraphFullOpacity;
                                    ctx.lineWidth = Theme.wifiGraphConnectedLineWidth;
                                    ctx.beginPath();
                                    ctx.moveTo(root.mainRenderX, root.mainRenderY);
                                    ctx.lineTo(root.mainRenderX
                                        + (connectedNode.renderX - root.mainRenderX) * root.connectedLinkProgress,
                                        root.mainRenderY
                                        + (connectedNode.renderY - root.mainRenderY) * root.connectedLinkProgress);
                                    ctx.stroke();
                                }
                            }

                            for (const node of root.graphNodes) {
                                if (node.connected || (!node.known && root.hoveredNode !== node)) continue;
                                const highlighted = root.hoveredNode === node;
                                ctx.strokeStyle = highlighted ? root.graphHoverStroke : Theme.wifiMesh.toString();
                                ctx.globalAlpha = highlighted ? Theme.wifiOrbitHoverPathOpacity
                                    : Theme.wifiGraphSavedLineOpacity;
                                ctx.lineWidth = Theme.wifiGraphSavedLineWidth;
                                ctx.beginPath();
                                ctx.ellipse(root.mainRenderX, root.mainRenderY,
                                    root.orbitRadiusX(node), root.orbitRadiusY(node), 0, 0, Math.PI * 2);
                                ctx.stroke();
                            }
                            ctx.globalAlpha = Theme.wifiGraphFullOpacity;
                        }
                    }

                    Item {
                        id: nodeLayer
                        anchors.fill: parent
                        z: 1

                        Repeater {
                            model: Theme.wifiScanRippleCount

                            delegate: Rectangle {
                                required property int index
                                readonly property real rippleElapsed: (root.scanRippleClockMs
                                    - index * Theme.wifiScanRippleStagger + Theme.wifiScanRippleDuration)
                                    % Theme.wifiScanRippleDuration
                                readonly property real rippleProgress: rippleElapsed / Theme.wifiScanRippleDuration
                                width: Theme.wifiScanRippleDiameter
                                height: width
                                x: root.mainRenderX - width / 2
                                y: root.mainRenderY - height / 2
                                radius: width / 2
                                color: Theme.wifiAmbientTransparent
                                border.color: Theme.wifiHaloColor
                                border.width: Theme.wifiOrbitRingStrokeWidth
                                visible: root.wifiEnabled && root.connectedNet === null
                                scale: 1
                                    + (Theme.wifiScanRippleMaxScale - 1)
                                        * Math.sin(rippleProgress * Math.PI / 2)
                                opacity: Theme.wifiScanRippleStartOpacity
                                    * (1 - Math.sin(rippleProgress * Math.PI / 2))
                            }
                        }

                        Item {
                            id: mainNode
                            z: 1
                            opacity: Theme.wifiGraphFullOpacity
                            scale: root.mainIntroScale
                            width: Theme.wifiNodeLabelWidth
                            height: Theme.wifiMainNodeDiameter + Theme.wifiMainLabelGap + Theme.wifiMainLabelHeight
                            x: (parent.width - width) / 2
                            y: parent.height / 2 - Theme.wifiMainNodeDiameter / 2
                            Rectangle {
                                width: Theme.wifiMainNodeDiameter
                                height: Theme.wifiMainNodeDiameter
                                radius: Theme.wifiMainNodeDiameter / 2
                                color: Theme.accent
                                anchors.horizontalCenter: parent.horizontalCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: root.distroGlyph
                                    color: Theme.bg
                                    font.pixelSize: Theme.wifiMainGlyphSize
                                    font.family: Theme.iconFontFamily
                                }
                            }

                            Text {
                                anchors.top: parent.top
                                anchors.topMargin: Theme.wifiMainNodeDiameter + Theme.wifiMainLabelGap
                                width: parent.width
                                height: Theme.wifiMainLabelHeight
                                text: root.deviceName || "This Laptop"
                                color: Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideMiddle
                            }
                        }
                    }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: Theme.gap
                        spacing: Theme.wifiZoomControlGap
                        z: 5

                        Rectangle {
                            width: Theme.wifiZoomControlSize
                            height: Theme.wifiZoomControlSize
                            radius: Theme.radiusCard
                            color: zoomOutMouse.containsMouse ? Theme.surface1 : Theme.card
                            Accessible.name: "Zoom out"
                            Accessible.role: Accessible.Button

                            Text {
                                anchors.centerIn: parent
                                text: "−"
                                color: Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }

                            MouseArea {
                                id: zoomOutMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.zoomAt(graphArea.width / 2, graphArea.height / 2, -1)
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(root.graphZoom * 100) + "%"
                            color: Theme.wifiMuted
                            font.pixelSize: Theme.sizeTiny
                            font.family: Theme.fontFamily
                        }

                        Rectangle {
                            width: Theme.wifiZoomControlSize
                            height: Theme.wifiZoomControlSize
                            radius: Theme.radiusCard
                            color: zoomInMouse.containsMouse ? Theme.surface1 : Theme.card
                            Accessible.name: "Zoom in"
                            Accessible.role: Accessible.Button

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }

                            MouseArea {
                                id: zoomInMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.zoomAt(graphArea.width / 2, graphArea.height / 2, 1)
                            }
                        }
                    }

                    Rectangle {
                        id: nodeMenu
                        visible: root.menuNode !== null
                        x: root.menuX
                        y: root.menuY
                        width: Theme.wifiNodeMenuWidth
                        height: menuContent.implicitHeight + Theme.wifiNodeMenuPadding * 2
                        opacity: root.menuOpacity
                        scale: root.menuScaleValue
                        transformOrigin: root.menuOpenerLeft ? Item.Left : Item.Right
                        radius: Theme.radiusCard
                        color: Theme.wifiNodeMenuBackground
                        border.color: Theme.wifiMesh
                        border.width: Theme.wifiNodeMenuBorderWidth
                        z: 4
                        onWidthChanged: root.positionNodeMenu()
                        onHeightChanged: Qt.callLater(root.positionNodeMenu)

                        MouseArea {
                            anchors.fill: parent
                        }

                        Column {
                            id: menuContent
                            anchors.fill: parent
                            anchors.margins: Theme.wifiNodeMenuPadding
                            spacing: Theme.wifiNodeMenuGap
                            z: 1

                            Rectangle {
                                width: parent.width
                                height: Theme.wifiNodeMenuRowHeight
                                radius: Theme.radiusCard
                                color: connectRowMouse.containsMouse ? Theme.surface1 : Theme.wifiNodeMenuIdle

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.gapSmall
                                    anchors.rightMargin: Theme.gapSmall
                                    spacing: Theme.gapSmall

                                    Text {
                                        visible: root.menuNode !== null && !root.menuNode.connected && root.secured(root.menuNode.network)
                                        width: visible ? Theme.sizeBody : 0
                                        text: "\uf023"
                                        color: Theme.text
                                        font.pixelSize: Theme.sizeSmall
                                        font.family: Theme.iconFontFamily
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        width: parent.width - (root.menuNode !== null && root.secured(root.menuNode.network) && !root.menuNode.connected ? Theme.sizeBody + Theme.gapSmall : 0)
                                        text: root.menuNode && root.menuNode.connected ? "Disconnect"
                                            : root.connecting === root.menuNode ? "Connecting…" : "Connect"
                                        color: Theme.text
                                        font.pixelSize: Theme.sizeSmall
                                        font.family: Theme.fontFamily
                                        verticalAlignment: Text.AlignVCenter
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: connectRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.connecting
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (root.menuNode && root.menuNode.connected) root.disconnect(root.menuNode.network);
                                        else if (root.menuNode && root.secured(root.menuNode.network) && !root.menuNode.known)
                                            menuPasswordInput.forceActiveFocus();
                                        else if (root.menuNode) root.connect(root.menuNode.network);
                                    }
                                }
                            }

                            Row {
                                visible: root.menuNode !== null && !root.menuNode.connected && root.secured(root.menuNode.network) && !root.menuNode.known
                                width: parent.width
                                height: visible ? Theme.wifiNodeMenuFieldHeight : 0
                                spacing: Theme.gapSmall

                                Rectangle {
                                    width: parent.width - Theme.wifiNodeMenuJoinWidth - Theme.wifiNodeMenuEyeSize - Theme.gapSmall * 2
                                    height: parent.height
                                    radius: Theme.radiusCard
                                    color: Theme.surface0

                                    TextInput {
                                        id: menuPasswordInput
                                        anchors.fill: parent
                                        anchors.leftMargin: Theme.gapSmall
                                        anchors.rightMargin: Theme.gapSmall
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: root.menuPassword
                                        onTextChanged: root.menuPassword = text
                                        echoMode: root.passwordVisible ? TextInput.Normal : TextInput.Password
                                        font.pixelSize: Theme.sizeSmall
                                        font.family: Theme.fontFamily
                                        color: Theme.text
                                        clip: true
                                        selectByMouse: true
                                        onAccepted: root.submitMenuPassword()
                                    }
                                }

                                Rectangle {
                                    width: Theme.wifiNodeMenuEyeSize
                                    height: parent.height
                                    radius: Theme.radiusCard
                                    color: eyeMouse.containsMouse ? Theme.surface1 : Theme.wifiNodeMenuIdle

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.passwordVisible ? "\uf070" : "\uf06e"
                                        color: Theme.wifiMuted
                                        font.pixelSize: Theme.wifiPasswordEyeGlyphSize
                                        font.family: Theme.iconFontFamily
                                    }

                                    MouseArea {
                                        id: eyeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.passwordVisible = !root.passwordVisible
                                    }
                                }

                                Rectangle {
                                    width: Theme.wifiNodeMenuJoinWidth
                                    height: parent.height
                                    radius: Theme.radiusCard
                                    color: joinMouse.enabled ? Theme.accent : Theme.surface1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Join"
                                        color: Theme.bg
                                        font.pixelSize: Theme.sizeSmall
                                        font.family: Theme.fontFamily
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: joinMouse
                                        anchors.fill: parent
                                        enabled: !root.connecting && root.menuPassword.length >= Theme.wifiPasswordMinimumLength
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: root.submitMenuPassword()
                                    }
                                }
                            }

                            Text {
                                visible: root.connectionError !== "" && root.connectionErrorNode === root.menuNode
                                width: parent.width
                                text: root.connectionError
                                color: Theme.danger
                                font.pixelSize: Theme.sizeTiny
                                font.family: Theme.fontFamily
                                wrapMode: Text.Wrap
                            }

                            Rectangle {
                                visible: root.menuNode !== null && root.menuNode.known
                                width: parent.width
                                height: visible ? Theme.wifiNodeMenuRowHeight : 0
                                radius: Theme.radiusCard
                                color: forgetMouse.containsMouse ? Theme.surface1 : Theme.wifiNodeMenuIdle

                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: Theme.gapSmall
                                    text: "Forget Network"
                                    color: Theme.text
                                    font.pixelSize: Theme.sizeSmall
                                    font.family: Theme.fontFamily
                                    verticalAlignment: Text.AlignVCenter
                                }

                                MouseArea {
                                    id: forgetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.connecting
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: if (root.menuNode) root.forget(root.menuNode.network)
                                }
                            }
                        }
                    }

                    Component {
                        id: wifiNodeComponent

                        Item {
                            id: node
                            property string ssid: ""
                            property var network: null
                            property real signalStrength: 0
                            property real smoothedSignalStrength: 0
                            property real lastSignalUpdateMs: 0
                            property bool radiusSignalInitialized: false
                            property bool known: false
                            property bool connected: false
                            property real angle: 0
                            property real renderAngle: 0
                            property real hoverRenderAngle: 0
                            property real connectedRenderAngle: 0
                            property int orbitIndex: 0
                            property int labelEdgeSide: 0
                            property bool labelAbove: false
                            property bool dragging: false
                            property bool introSnapped: true
                            property real introStartMs: 0
                            readonly property real introT: introSnapped
                                ? 1
                                : Math.max(0, Math.min(1,
                                    (root.introClockMs - introStartMs) / Theme.wifiIntroNodePositionDuration))
                            readonly property real introPositionEase: root.easeOutExpo(introT)
                            readonly property real introOpacity: introSnapped
                                ? 1
                                : root.easeOutQuint((root.introClockMs - introStartMs)
                                    / Theme.wifiIntroNodeOpacityDuration)
                            property real connectionPulseScale: Theme.wifiNodeDefaultScale
                            property real haloScale: 1
                            property Item graphAreaItem: null
                            readonly property real orbitX: root.orbitXFor(node)
                            readonly property real orbitY: root.orbitYFor(node)
                            readonly property real renderX: root.mainRenderX + (orbitX - root.mainRenderX) * introPositionEase
                            readonly property real renderY: root.mainRenderY + (orbitY - root.mainRenderY) * introPositionEase
                            readonly property real renderDotY: renderY
                                + (Theme.wifiNodeLabelGap + Theme.wifiNodeLabelHeight) / 2 * (1 - scale)
                            readonly property real dotDiameter: (Theme.wifiNodeDiameter + smoothedSignalStrength * Theme.wifiNodeSignalSize)
                                * (connected ? Theme.wifiNodeConnectedScale : Theme.wifiNodeDefaultScale)
                            readonly property real orbitRadiusX: root.orbitRadiusX(node)
                            readonly property real orbitRadiusY: root.orbitRadiusY(node)
                            readonly property string detailLabel: connected
                                ? "Connected • " + Math.round(signalStrength * 100) + "%"
                                    + (root.linkDetails.band ? " • " + root.linkDetails.band : "")
                                : node.known || signalStrength >= Theme.wifiGraphWeakSignalThreshold
                                    ? Math.round(signalStrength * 100) + "%" : ""
                            readonly property real labelWidth: Math.min(Theme.wifiNodeLabelWidth,
                                Math.max(nameLabelMetrics.advanceWidth, detailLabelMetrics.advanceWidth))
                            readonly property real labelHeight: nodeLabels.implicitHeight

                            Behavior on smoothedSignalStrength {
                                enabled: Popouts.wifiOpen && node.radiusSignalInitialized
                                NumberAnimation {
                                    duration: Theme.wifiOrbitRadiusGlideDuration
                                    easing.type: Easing.OutExpo
                                }
                            }

                            TextMetrics {
                                id: nameLabelMetrics
                                text: node.ssid
                                font.pixelSize: Theme.sizeSmall
                                font.family: Theme.fontFamily
                                font.bold: node.connected
                            }

                            TextMetrics {
                                id: detailLabelMetrics
                                text: node.detailLabel
                                font.pixelSize: Theme.sizeTiny
                                font.family: Theme.fontFamily
                            }

                            width: Theme.wifiNodeLabelWidth
                            height: dotDiameter + Theme.wifiNodeLabelGap + Theme.wifiNodeLabelHeight
                            x: renderX - width / 2
                            y: renderY - dotDiameter / 2
                            opacity: (root.wifiEnabled ? root.graphFocusOpacity(node) : Theme.wifiGraphOffOpacity)
                                * introOpacity
                            scale: root.hoveredNode === node ? Theme.wifiGraphHoverScale
                                : root.connecting === node ? node.connectionPulseScale : Theme.wifiNodeDefaultScale
                            z: root.hoveredNode === node || dragging ? 3 : 2
                            Behavior on scale {
                                enabled: Popouts.wifiOpen
                                NumberAnimation { duration: Theme.wifiHoverDuration; easing.type: Easing.OutQuint }
                            }

                            SequentialAnimation {
                                running: Popouts.wifiOpen && node.visible && (node.connected || root.connecting === node)
                                loops: Animation.Infinite
                                NumberAnimation {
                                    target: node
                                    property: "haloScale"
                                    from: 1
                                    to: Theme.wifiHaloMaxScale
                                    duration: Theme.wifiHaloHalfCycleDuration
                                    easing.type: Easing.InOutSine
                                }
                                NumberAnimation {
                                    target: node
                                    property: "haloScale"
                                    from: Theme.wifiHaloMaxScale
                                    to: 1
                                    duration: Theme.wifiHaloHalfCycleDuration
                                    easing.type: Easing.InOutSine
                                }
                            }

                            SequentialAnimation on connectionPulseScale {
                                running: Popouts.wifiOpen && root.connecting === node
                                loops: Animation.Infinite
                                NumberAnimation { to: Theme.wifiNodePulseScale; duration: Theme.wifiNodePulseDuration / 2; easing.type: Easing.InOutSine }
                                NumberAnimation { to: Theme.wifiNodeDefaultScale; duration: Theme.wifiNodePulseDuration / 2; easing.type: Easing.InOutSine }
                            }

                            Rectangle {
                                id: nodeHalo
                                visible: node.visible && (node.connected || root.connecting === node
                                    || nodeMouseArea.containsMouse)
                                width: node.dotDiameter + Theme.wifiHaloInset * 2
                                height: width
                                radius: width / 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: (node.dotDiameter - height) / 2
                                scale: node.haloScale
                                opacity: nodeMouseArea.containsMouse && !node.connected
                                    ? Theme.wifiGraphFullOpacity : Theme.wifiHaloOpacity
                                color: Theme.wifiAmbientTransparent
                                border.color: Theme.wifiHaloColor
                                border.width: Theme.wifiOrbitRingStrokeWidth
                            }

                            Rectangle {
                                width: node.dotDiameter
                                height: node.dotDiameter
                                radius: node.dotDiameter / 2
                                color: node.connected ? Theme.wifiNodeConnected
                                    : nodeMouseArea.containsMouse ? Theme.wifiNodeHover : Theme.wifiNode
                                anchors.horizontalCenter: parent.horizontalCenter
                                Behavior on color {
                                    enabled: Popouts.wifiOpen
                                    ColorAnimation { duration: Theme.wifiNodeColorDuration }
                                }
                            }

                            Column {
                                id: nodeLabels
                                x: root.labelColumnLeftFor(node)
                                y: node.labelAbove
                                    ? -Theme.wifiNodeLabelGap - node.labelHeight
                                    : node.dotDiameter + Theme.wifiNodeLabelGap
                                width: node.labelWidth
                                spacing: Theme.gapSmall
                                opacity: root.graphLabelOpacity(node)

                                Text {
                                    width: parent.width
                                    text: node.ssid
                                    textFormat: Text.PlainText
                                    color: Theme.text
                                    font.pixelSize: Theme.sizeSmall
                                    font.family: Theme.fontFamily
                                    font.bold: node.connected
                                    horizontalAlignment: root.labelAlignmentFor(node)
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: node.detailLabel
                                    color: Theme.wifiMuted
                                    font.pixelSize: Theme.sizeTiny
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: root.labelAlignmentFor(node)
                                    elide: Text.ElideRight
                                    visible: node.known || node.connected
                                        || node.signalStrength >= Theme.wifiGraphWeakSignalThreshold
                                }
                            }

                            MouseArea {
                                id: nodeMouseArea
                                readonly property real baseHitWidth: Math.max(parent.width,
                                    Theme.wifiNodeHitTarget / (root.graphZoom * node.scale))
                                readonly property real labelLeft: root.labelColumnLeftFor(node)
                                readonly property real labelTop: node.labelAbove
                                    ? -Theme.wifiNodeLabelGap - node.labelHeight : 0
                                x: Math.min((parent.width - baseHitWidth) / 2, labelLeft)
                                y: labelTop < 0 ? labelTop : (parent.height - height) / 2
                                width: Math.max(baseHitWidth, labelLeft + node.labelWidth - x)
                                height: Math.max(parent.height,
                                    Theme.wifiNodeHitTarget / (root.graphZoom * node.scale)) + Math.max(0, -labelTop)
                                hoverEnabled: true
                                cursorShape: node.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                property real pressX: 0
                                property real pressY: 0
                                property real lastGraphX: 0
                                property real lastGraphY: 0
                                property bool crossedThreshold: false
                                onEntered: {
                                    node.hoverRenderAngle = node.renderAngle;
                                    root.hoveredNode = node;
                                    root.updateOrbitSeparation();
                                    graphCanvas.requestPaint();
                                }
                                onExited: {
                                    if (!pressed && root.hoveredNode === node) {
                                        root.hoveredNode = null;
                                        root.updateOrbitSeparation();
                                        graphCanvas.requestPaint();
                                    }
                                }
                                onPressed: mouse => {
                                    pressX = mouse.x;
                                    pressY = mouse.y;
                                    const cursor = mapToItem(graphView, mouse.x, mouse.y);
                                    lastGraphX = cursor.x;
                                    lastGraphY = cursor.y;
                                    crossedThreshold = false;
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return;
                                    const dx = mouse.x - pressX;
                                    const dy = mouse.y - pressY;
                                    const dragThreshold = Theme.wifiGraphDragThreshold / (root.graphZoom * node.scale);
                                    if (!crossedThreshold && dx * dx + dy * dy >= dragThreshold * dragThreshold) {
                                        crossedThreshold = true;
                                        node.dragging = true;
                                        node.introSnapped = true;
                                    }
                                    if (!node.dragging) return;
                                    const cursor = mapToItem(graphView, mouse.x, mouse.y);
                                    const pointerAngle = Math.atan2(cursor.y - graphArea.height / 2,
                                        cursor.x - graphArea.width / 2);
                                    root.setNodeOrbitAngle(node, pointerAngle);
                                    node.hoverRenderAngle = node.angle;
                                    if (node.connected) node.connectedRenderAngle = node.angle;
                                    root.updateOrbitSeparation();
                                    lastGraphX = cursor.x;
                                    lastGraphY = cursor.y;
                                    graphCanvas.requestPaint();
                                }
                                onReleased: {
                                    if (node.dragging) {
                                        node.dragging = false;
                                    } else {
                                        root.onNodeClicked(node);
                                    }
                                    if (containsMouse) node.hoverRenderAngle = node.renderAngle;
                                    root.hoveredNode = containsMouse ? node : null;
                                    root.updateOrbitSeparation();
                                    graphCanvas.requestPaint();
                                }
                                onCanceled: {
                                    node.dragging = false;
                                    root.hoveredNode = containsMouse ? node : null;
                                    if (containsMouse) node.hoverRenderAngle = node.renderAngle;
                                    root.updateOrbitSeparation();
                                    graphCanvas.requestPaint();
                                }
                            }
                        }
                    }

                    Text {
                        z: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: Theme.wifiMainNodeDiameter / 2
                            + Theme.wifiMainLabelGap + Theme.wifiMainLabelHeight + Theme.gap
                        opacity: root.headerIntroProgress
                        visible: root.sorted.length === 0
                        text: !root.wifiDeviceAvailable ? "No Wi-Fi adapter found"
                            : root.wifiEnabled ? "No networks found" : "Wi-Fi is off"
                        color: Theme.wifiMuted
                        font.pixelSize: Theme.sizeSmall
                        font.family: Theme.fontFamily
                    }
                }
            }
        }
    }

    function onNodeClicked(node) {
        root.openNodeMenu(node);
    }

}
