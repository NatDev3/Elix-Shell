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
    property var graphNodes: []
    property var graphMasks: []
    property int graphMaskCount: 0
    property var graphLineIntervals: []
    property var graphLineIntervalPool: []
    property real introClockMs: 0
    property real introDeadlineMs: Theme.wifiIntroDuration
    property bool introRunning: false
    property real scanRippleClockMs: 0
    property real graphOrbitAngle: 0
    property real graphWanderPhase: 0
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
    readonly property string graphSavedStroke: Theme.wifiMesh.toString()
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

        const activeNodes = [];
        for (let i = 0; i < root.sorted.length; i++) {
            const network = root.sorted[i];
            const spread = root.scatterFor(i, root.sorted.length, network.connected);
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

            node.scatterIndex = spread.index;
            node.spreadX = spread.x;
            node.spreadY = spread.y;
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
            if (node.connected && root.connectionErrorNode === node) {
                root.connectionError = "";
                root.connectionErrorNode = null;
            }
            node.anchorX = root.anchorXFor(node, node.spreadX, node.spreadY);
            node.anchorY = root.anchorYFor(node, node.spreadX, node.spreadY);
            if (created) {
                node.positionX = node.anchorX;
                node.positionY = node.anchorY;
            }
            if (node.connected) root.clampConnectedNode(node);
            node.visible = true;
            activeNodes.push(node);
        }

        for (const name in root.nodeBySsid) {
            const node = root.nodeBySsid[name];
            if (!activeNodes.includes(node)) node.visible = false;
        }

        if (root.hoveredNode && !activeNodes.includes(root.hoveredNode)) root.hoveredNode = null;
        if (root.menuNode && !activeNodes.includes(root.menuNode)) root.closeNodeMenu();
        if (root.connecting && !activeNodes.includes(root.connecting)) {
            connectionTimeout.stop();
            root.connecting = null;
        }

        root.graphNodes = activeNodes;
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

    function scatterFor(index, count, connected) {
        if (connected) return { x: 1, y: 0, index: index };

        const hasConnected = root.sorted.some(network => network.connected);
        const networkIndex = index - (hasConnected && index > 0 ? 1 : 0);
        const ringNetworkCount = count - (hasConnected ? 1 : 0);
        let ring = 0;
        let ringIndex = networkIndex;
        let ringCount = ringNetworkCount;
        let radiusX = Theme.wifiGraphOuterRingWidthFraction;
        let radiusY = Theme.wifiGraphOuterRingHeightFraction;
        let angle = 0;

        if (count <= Theme.wifiGraphSparseRingFullCount) {
            const progress = Math.max(0, Math.min(1,
                (count - 2) / (Theme.wifiGraphSparseRingFullCount - 2)));
            const scale = Theme.wifiGraphSparseRingMinScale
                + progress * (Theme.wifiGraphSparseRingMaxScale - Theme.wifiGraphSparseRingMinScale);
            radiusX *= scale;
            radiusY *= scale;
            angle = networkIndex / Math.max(1, ringNetworkCount) * 2 * Math.PI
                + (hasConnected ? Math.PI / Math.max(1, ringNetworkCount) : 0);
        } else {
            ring = networkIndex % 2;
            ringIndex = Math.floor(networkIndex / 2);
            ringCount = ring === 0 ? Math.ceil(ringNetworkCount / 2) : Math.floor(ringNetworkCount / 2);
            const outerStep = 2 * Math.PI / Math.ceil(ringNetworkCount / 2);
            angle = ringIndex / Math.max(1, ringCount) * 2 * Math.PI
                + (ring === 1 ? outerStep / 2 : 0);
            if (ring === 1) {
                radiusX = Theme.wifiGraphInnerRingWidthFraction;
                radiusY = Theme.wifiGraphInnerRingHeightFraction;
            }
        }

        const radians = angle;
        return {
            x: Math.cos(radians) * graphArea.width * radiusX,
            y: Math.sin(radians) * graphArea.height * radiusY,
            index: index,
        };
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

    function resetGraphNodeSeeds() {
        root.graphWanderPhase = 0;
        for (const node of root.graphNodes) {
            node.anchorX = root.anchorXFor(node, node.spreadX, node.spreadY);
            node.anchorY = root.anchorYFor(node, node.spreadX, node.spreadY);
            node.positionX = node.anchorX;
            node.positionY = node.anchorY;
            node.velocityX = 0;
            node.velocityY = 0;
            if (node.connected) root.clampConnectedNode(node);
        }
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

    function limitConnectedTether(node, targetX, targetY) {
        let dx = targetX - graphArea.width / 2;
        let dy = targetY - graphArea.height / 2;
        const distance = Math.sqrt(dx * dx + dy * dy);
        const restRadius = Theme.wifiGraphConnectedAnchorRadius;
        const maxRadius = Theme.wifiGraphConnectedTetherRadius;
        if (distance > restRadius) {
            const resistedRadius = Math.min(maxRadius,
                restRadius + (distance - restRadius) * Theme.wifiGraphTetherResistance);
            const scale = resistedRadius / distance;
            dx *= scale;
            dy *= scale;
        }
        node.positionX = graphArea.width / 2 + dx;
        node.positionY = graphArea.height / 2 + dy;
        root.clampConnectedNode(node);
    }

    function clampConnectedTether(node) {
        let dx = node.positionX - graphArea.width / 2;
        let dy = node.positionY - graphArea.height / 2;
        const distance = Math.sqrt(dx * dx + dy * dy);
        const tetherRadius = Theme.wifiGraphConnectedTetherRadius;
        if (distance <= tetherRadius || distance === 0) return;
        const scale = tetherRadius / distance;
        node.positionX = graphArea.width / 2 + dx * scale;
        node.positionY = graphArea.height / 2 + dy * scale;
        root.clampConnectedNode(node);
    }

    function segmentBoxInterval(x1, y1, x2, y2, left, top, right, bottom, result) {
        const dx = x2 - x1;
        const dy = y2 - y1;
        let start = 0;
        let end = 1;
        if (dx === 0) {
            if (x1 < left || x1 > right) return false;
        } else {
            const tx1 = (left - x1) / dx;
            const tx2 = (right - x1) / dx;
            start = Math.max(start, Math.min(tx1, tx2));
            end = Math.min(end, Math.max(tx1, tx2));
            if (start > end) return false;
        }
        if (dy === 0) {
            if (y1 < top || y1 > bottom) return false;
        } else {
            const ty1 = (top - y1) / dy;
            const ty2 = (bottom - y1) / dy;
            start = Math.max(start, Math.min(ty1, ty2));
            end = Math.min(end, Math.max(ty1, ty2));
            if (start > end) return false;
        }
        if (end < 0 || start > 1) return false;
        result[0] = Math.max(0, start);
        result[1] = Math.min(1, end);
        return true;
    }

    function sortGraphIntervals(intervals) {
        for (let i = 1; i < intervals.length; i++) {
            const current = intervals[i];
            let j = i;
            while (j > 0 && intervals[j - 1][0] > current[0]) {
                intervals[j] = intervals[j - 1];
                j--;
            }
            intervals[j] = current;
        }
    }

    function drawGraphSegment(ctx, x1, y1, x2, y2, start, end) {
        if (end <= start) return;
        ctx.beginPath();
        ctx.moveTo(x1 + (x2 - x1) * start, y1 + (y2 - y1) * start);
        ctx.lineTo(x1 + (x2 - x1) * end, y1 + (y2 - y1) * end);
        ctx.stroke();
    }

    function addGraphMask(left, top, width, height) {
        let mask = root.graphMasks[root.graphMaskCount];
        if (!mask) mask = root.graphMasks[root.graphMaskCount] = {};
        mask.left = left;
        mask.top = top;
        mask.right = left + width;
        mask.bottom = top + height;
        root.graphMaskCount++;
    }

    function prepareGraphMasks() {
        root.graphMaskCount = 0;
        const mainCenterX = root.mainRenderX;
        const mainCenterY = root.mainRenderY;
        const mainDotSize = Theme.wifiMainNodeDiameter * mainNode.scale;
        root.addGraphMask(mainCenterX - mainDotSize / 2,
            mainCenterY - mainDotSize / 2,
            mainDotSize, mainDotSize);
        for (const node of root.graphNodes) {
            const scale = node.scale;
            const dotSize = node.dotDiameter * scale;
            const dotCenterY = node.renderDotY;
            root.addGraphMask(node.renderX - dotSize / 2, dotCenterY - dotSize / 2, dotSize, dotSize);
        }
    }

    function drawGraphLine(ctx, x1, y1, x2, y2) {
        const intervals = root.graphLineIntervals;
        intervals.length = 0;
        let intervalCount = 0;
        const linePadding = Theme.wifiGraphLineMaskPadding;
        const lineLeft = Math.min(x1, x2) - linePadding;
        const lineRight = Math.max(x1, x2) + linePadding;
        const lineTop = Math.min(y1, y2) - linePadding;
        const lineBottom = Math.max(y1, y2) + linePadding;
        for (let i = 0; i < root.graphMaskCount; i++) {
            const mask = root.graphMasks[i];
            if (mask.right + linePadding < lineLeft
                || mask.left - linePadding > lineRight || mask.bottom + linePadding < lineTop
                || mask.top - linePadding > lineBottom) continue;
            let interval = root.graphLineIntervalPool[intervalCount];
            if (!interval) interval = root.graphLineIntervalPool[intervalCount] = [0, 0];
            if (root.segmentBoxInterval(x1, y1, x2, y2,
                mask.left - linePadding, mask.top - linePadding,
                mask.right + linePadding, mask.bottom + linePadding, interval)) {
                intervals.push(interval);
                intervalCount++;
            }
        }
        root.sortGraphIntervals(intervals);
        let mergedCount = 0;
        for (let i = 0; i < intervals.length; i++) {
            const interval = intervals[i];
            const last = intervals[mergedCount - 1];
            if (last && interval[0] <= last[1]) last[1] = Math.max(last[1], interval[1]);
            else intervals[mergedCount++] = interval;
        }
        let cursor = 0;
        for (let i = 0; i < mergedCount; i++) {
            const interval = intervals[i];
            root.drawGraphSegment(ctx, x1, y1, x2, y2, cursor, interval[0]);
            cursor = Math.max(cursor, interval[1]);
        }
        root.drawGraphSegment(ctx, x1, y1, x2, y2, cursor, Theme.wifiGraphFullOpacity);
    }

    function anchorXFor(node, spreadX, spreadY) {
        if (!node.connected) {
            const orbitX = spreadX * Math.cos(root.graphOrbitAngle) - spreadY * Math.sin(root.graphOrbitAngle);
            const dotRadius = node.dotDiameter * root.nodeScale(node) / 2;
            return Math.max(Theme.pad + dotRadius, Math.min(graphArea.width - Theme.pad - dotRadius,
                graphArea.width / 2 + orbitX));
        }
        const half = node.width * root.nodeScale(node) / 2 + Theme.pad;
        const center = graphArea.width / 2 + spreadX / (Math.sqrt(spreadX * spreadX + spreadY * spreadY) || 1)
            * Theme.wifiGraphConnectedAnchorRadius;
        return Math.max(half, Math.min(graphArea.width - half, center));
    }

    function anchorYFor(node, spreadX, spreadY) {
        if (!node.connected) {
            const orbitY = spreadX * Math.sin(root.graphOrbitAngle) + spreadY * Math.cos(root.graphOrbitAngle);
            const dotRadius = node.dotDiameter * root.nodeScale(node) / 2;
            return Math.max(Theme.pad + dotRadius, Math.min(graphArea.height - Theme.pad - dotRadius,
                graphArea.height / 2 + orbitY));
        }
        const scale = root.nodeScale(node);
        const totalHeight = node.height * scale;
        const centerOffset = (Theme.wifiNodeLabelGap + Theme.wifiNodeLabelHeight) / 2;
        const topExtent = Math.max(0, totalHeight / 2 - centerOffset);
        const bottomExtent = totalHeight / 2 + centerOffset;
        const center = graphArea.height / 2 + spreadY / (Math.sqrt(spreadX * spreadX + spreadY * spreadY) || 1)
            * Theme.wifiGraphConnectedAnchorRadius;
        return Math.max(topExtent + Theme.pad,
            Math.min(graphArea.height - bottomExtent - Theme.pad, center));
    }

    function nodeScale(node) {
        return root.hoveredNode === node ? Theme.wifiGraphHoverScale : Theme.wifiNodeDefaultScale;
    }

    function labelLeftFor(node) {
        const desiredLeft = node.renderX - node.labelCollisionWidth / 2;
        const clampedLeft = Math.max(Theme.pad, Math.min(graphArea.width - Theme.pad - node.labelCollisionWidth,
            desiredLeft));
        return clampedLeft - (node.renderX - node.width / 2);
    }

    function labelAlignmentFor(node) {
        const centeredLeft = (node.width - node.labelCollisionWidth) / 2;
        const actualLeft = root.labelLeftFor(node);
        if (actualLeft > centeredLeft) return Text.AlignLeft;
        if (actualLeft < centeredLeft) return Text.AlignRight;
        return Text.AlignHCenter;
    }

    function labelAboveFor(node) {
        return node.renderY + node.dotDiameter / 2 + Theme.wifiNodeLabelGap
            + node.labelCollisionHeight > graphArea.height - Theme.pad;
    }

    function labelCenterXFor(node) {
        return node.renderX - node.width / 2 + root.labelLeftFor(node) + node.labelCollisionWidth / 2;
    }

    function labelCenterYFor(node) {
        const top = root.labelAboveFor(node)
            ? -Theme.wifiNodeLabelGap - node.labelCollisionHeight
            : node.dotDiameter + Theme.wifiNodeLabelGap;
        return node.renderY - node.dotDiameter / 2 + top + node.labelCollisionHeight / 2;
    }

    function clampConnectedNode(node) {
        const scale = root.nodeScale(node);
        const halfWidth = node.width * scale / 2;
        const totalHeight = node.height * scale;
        const centerOffset = (Theme.wifiNodeLabelGap + Theme.wifiNodeLabelHeight) / 2;
        const topExtent = Math.max(0, totalHeight / 2 - centerOffset);
        const bottomExtent = totalHeight / 2 + centerOffset;
        const minX = halfWidth + Theme.pad;
        const maxX = graphArea.width - halfWidth - Theme.pad;
        const minY = topExtent + Theme.pad;
        const maxY = graphArea.height - bottomExtent - Theme.pad;
        node.positionX = Math.max(minX, Math.min(maxX, node.positionX));
        node.positionY = Math.max(minY, Math.min(maxY, node.positionY));
    }

    function clampNodeInsidePanel(node) {
        const dotRadius = node.dotDiameter * node.scale / 2;
        node.positionX = Math.max(Theme.pad + dotRadius,
            Math.min(graphArea.width - Theme.pad - dotRadius, node.positionX));
        node.positionY = Math.max(Theme.pad + dotRadius,
            Math.min(graphArea.height - Theme.pad - dotRadius, node.positionY));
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

    function advancePhysics() {
        const nodes = root.graphNodes;
        const radius = Theme.wifiGraphRepulsionDistance;
        const radiusSquared = radius * radius;
        root.graphWanderPhase = (root.graphWanderPhase
            + 2 * Math.PI * Theme.wifiGraphPhysicsInterval / Theme.wifiGraphWanderPeriod) % (2 * Math.PI);
        for (let i = 0; i < nodes.length; i++) {
            const a = nodes[i];
            if (a.dragging) continue;
            if (!a.connected) {
                a.anchorX = root.anchorXFor(a, a.spreadX, a.spreadY);
                a.anchorY = root.anchorYFor(a, a.spreadX, a.spreadY);
            }
            const springStrength = a.connected ? Theme.wifiGraphConnectedSpringStrength : Theme.wifiGraphSpringStrength;
            let ax = (a.anchorX - a.positionX) * springStrength;
            let ay = (a.anchorY - a.positionY) * springStrength;
            ax += Math.sin(root.graphWanderPhase + a.scatterIndex) * Theme.wifiGraphWander;
            ay += Math.cos(root.graphWanderPhase * 1.13 + a.scatterIndex * 2) * Theme.wifiGraphWander;
            const aScale = a.scale;
            const aLabelCenterX = root.labelCenterXFor(a);
            const aLabelCenterY = root.labelCenterYFor(a);
            const mainLabelDx = aLabelCenterX - graphArea.width / 2;
            const mainLabelDy = aLabelCenterY - (graphArea.height / 2 + Theme.wifiMainNodeDiameter / 2
                + Theme.wifiMainLabelGap + Theme.wifiMainLabelHeight / 2);
            const mainLabelOverlapX = (a.labelCollisionWidth * aScale + mainNode.labelCollisionWidth) / 2
                + Theme.gap - Math.abs(mainLabelDx);
            const mainLabelOverlapY = (a.labelCollisionHeight * aScale + Theme.wifiMainLabelHeight) / 2
                + Theme.gap - Math.abs(mainLabelDy);
            if (mainLabelOverlapX > 0 && mainLabelOverlapY > 0) {
                let xDirection = mainLabelDx < 0 ? -1 : 1;
                if (mainLabelDx === 0) xDirection = a.scatterIndex % 2 === 0 ? 1 : -1;
                if (mainLabelOverlapX <= mainLabelOverlapY) {
                    ax += xDirection * mainLabelOverlapX * Theme.wifiGraphRepulsionStrength;
                } else {
                    const yDirection = mainLabelDy < 0 ? -1 : mainLabelDy > 0 ? 1 : xDirection;
                    ay += yDirection * mainLabelOverlapY * Theme.wifiGraphRepulsionStrength;
                }
            }
            let mainDx = a.graphX - graphArea.width / 2;
            let mainDy = a.graphY - graphArea.height / 2;
            const mainDistanceSquared = mainDx * mainDx + mainDy * mainDy;
            if (mainDistanceSquared < radiusSquared) {
                let mainDistance = Math.sqrt(mainDistanceSquared);
                const mainSeparation = (a.dotDiameter * a.scale + Theme.wifiMainNodeDiameter) / 2 + Theme.gap;
                if (mainDistance < mainSeparation) {
                    if (mainDistance < 0.001) {
                        const angle = a.scatterIndex * Math.PI * 2 / Math.max(1, nodes.length);
                        mainDx = Math.cos(angle);
                        mainDy = Math.sin(angle);
                        mainDistance = 1;
                    }
                    const mainForce = (mainSeparation - mainDistance) * Theme.wifiGraphRepulsionStrength / mainDistance;
                    ax += mainDx * mainForce;
                    ay += mainDy * mainForce;
                }
            }
            for (let j = 0; j < nodes.length; j++) {
                if (i === j) continue;
                const b = nodes[j];
                const bScale = b.scale;
                const aCenterY = aLabelCenterY;
                const bCenterY = root.labelCenterYFor(b);
                let dx = aLabelCenterX - root.labelCenterXFor(b);
                let dy = aCenterY - bCenterY;
                let distanceSquared = dx * dx + dy * dy;
                if (distanceSquared >= radiusSquared) continue;
                const overlapX = (a.labelCollisionWidth * aScale + b.labelCollisionWidth * bScale) / 2
                    + Theme.gap - Math.abs(dx);
                const overlapY = (a.labelCollisionHeight * aScale
                    + b.labelCollisionHeight * bScale) / 2 + Theme.gap - Math.abs(dy);
                if (overlapX > 0 && overlapY > 0) {
                    let direction = dx < 0 ? -1 : 1;
                    if (dx === 0) {
                        direction = a.scatterIndex < b.scatterIndex ? 1 : -1;
                    }
                    if (overlapX <= overlapY) {
                        ax += direction * overlapX * Theme.wifiGraphRepulsionStrength;
                    } else {
                        let yDirection = dy < 0 ? -1 : 1;
                        if (dy === 0) yDirection = direction;
                        ay += yDirection * overlapY * Theme.wifiGraphRepulsionStrength;
                    }
                }
            }
            a.velocityX = Math.max(-Theme.wifiGraphMaxSpeed, Math.min(Theme.wifiGraphMaxSpeed,
                (a.velocityX + ax) * Theme.wifiGraphDamping));
            a.velocityY = Math.max(-Theme.wifiGraphMaxSpeed, Math.min(Theme.wifiGraphMaxSpeed,
                (a.velocityY + ay) * Theme.wifiGraphDamping));
            a.positionX += a.velocityX;
            a.positionY += a.velocityY;
            if (a.connected) {
                root.clampConnectedTether(a);
            } else root.clampNodeInsidePanel(a);
        }
        if (!root.graphPanning && !root.viewResetting) {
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
            root.graphPanVelocityX *= Theme.wifiGraphDamping;
            root.graphPanVelocityY *= Theme.wifiGraphDamping;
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
        }
        root.positionNodeMenu();
        graphCanvas.requestPaint();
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
        id: graphPhysics
        interval: Theme.wifiGraphPhysicsInterval
        repeat: true
        running: Popouts.wifiOpen
        onTriggered: root.advancePhysics()
    }

    Timer {
        id: graphOrbit
        interval: Theme.wifiGraphPhysicsInterval
        repeat: true
        running: Popouts.wifiOpen && !root.hoveredNode && !root.menuNode
            && !root.graphNodes.some(node => node.dragging)
        onTriggered: root.graphOrbitAngle = (root.graphOrbitAngle
            + 2 * Math.PI * interval / Theme.wifiGraphOrbitPeriod) % (2 * Math.PI)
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
                root.resetGraphNodeSeeds();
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
                                moveX * Theme.wifiGraphThrowFactor));
                            root.graphPanVelocityY = Math.max(-Theme.wifiGraphPanMaxSpeed, Math.min(Theme.wifiGraphPanMaxSpeed,
                                moveY * Theme.wifiGraphThrowFactor));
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
                            root.prepareGraphMasks();

                            if (root.linkedNode && root.connectedLinkProgress > 0) {
                                const connectedNode = root.linkedNode;
                                if (connectedNode) {
                                    ctx.strokeStyle = Theme.accent;
                                    ctx.globalAlpha = Theme.wifiGraphFullOpacity;
                                    ctx.lineWidth = Theme.wifiGraphConnectedLineWidth;
                                    root.drawGraphLine(ctx, root.mainRenderX, root.mainRenderY,
                                        root.mainRenderX + (connectedNode.renderX - root.mainRenderX) * root.connectedLinkProgress,
                                        root.mainRenderY + (connectedNode.renderDotY - root.mainRenderY) * root.connectedLinkProgress);
                                }
                            }

                            for (const node of root.graphNodes) {
                                if (!node.known || node === root.linkedNode) continue;
                                const highlighted = root.hoveredNode === node;
                                ctx.strokeStyle = highlighted ? root.graphHoverStroke : root.graphSavedStroke;
                                ctx.globalAlpha = highlighted ? Theme.wifiGraphFullOpacity : Theme.wifiGraphSavedLineOpacity;
                                ctx.lineWidth = Theme.wifiGraphSavedLineWidth;
                                root.drawGraphLine(ctx, root.mainRenderX, root.mainRenderY,
                                    node.renderX, node.renderDotY);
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
                                border.width: Theme.wifiGraphLineMaskPadding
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
                            readonly property real labelCollisionWidth: Math.min(Theme.wifiNodeLabelWidth,
                                mainLabelMetrics.advanceWidth)

                            TextMetrics {
                                id: mainLabelMetrics
                                text: root.deviceName || "This Laptop"
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                                font.bold: true
                            }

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
                            property bool known: false
                            property bool connected: false
                            property real spreadX: 0
                            property real spreadY: 0
                            property int scatterIndex: 0
                            property real anchorX: 0
                            property real anchorY: 0
                            property real positionX: 0
                            property real positionY: 0
                            property real velocityX: 0
                            property real velocityY: 0
                            property bool dragging: false
                            property bool introDrag: false
                            property bool introSnapped: true
                            property real introStartMs: 0
                            readonly property real introT: introSnapped
                                ? 1
                                : Math.max(0, Math.min(1,
                                    (root.introClockMs - introStartMs) / Theme.wifiIntroNodePositionDuration))
                            readonly property real introPositionEase: root.easeOutBack(introT, Theme.wifiIntroOvershoot)
                            readonly property real introOpacity: introSnapped
                                ? 1
                                : root.easeOutQuint((root.introClockMs - introStartMs)
                                    / Theme.wifiIntroNodeOpacityDuration)
                            property real connectionPulseScale: Theme.wifiNodeDefaultScale
                            property real haloScale: 1
                            property Item graphAreaItem: null
                            readonly property real graphX: positionX
                            readonly property real graphY: positionY
                            readonly property real renderX: root.mainRenderX + (graphX - root.mainRenderX) * introPositionEase
                            readonly property real renderY: root.mainRenderY + (graphY - root.mainRenderY) * introPositionEase
                            readonly property real renderDotY: renderY
                                + (Theme.wifiNodeLabelGap + Theme.wifiNodeLabelHeight) / 2 * (1 - scale)
                            readonly property real dotDiameter: (Theme.wifiNodeDiameter + signalStrength * Theme.wifiNodeSignalSize)
                                * (connected ? Theme.wifiNodeConnectedScale : Theme.wifiNodeDefaultScale)
                            readonly property string detailLabel: connected
                                ? "Connected • " + Math.round(signalStrength * 100) + "%"
                                    + (root.linkDetails.band ? " • " + root.linkDetails.band : "")
                                : node.known || signalStrength >= Theme.wifiGraphWeakSignalThreshold
                                    ? Math.round(signalStrength * 100) + "%" : ""
                            readonly property real labelCollisionWidth: Math.min(Theme.wifiNodeLabelWidth,
                                Math.max(nameLabelMetrics.advanceWidth, detailLabelMetrics.advanceWidth))
                            readonly property real labelCollisionHeight: nodeLabels.implicitHeight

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
                                border.width: Theme.wifiGraphLineMaskPadding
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
                                x: root.labelLeftFor(node)
                                y: root.labelAboveFor(node)
                                    ? -Theme.wifiNodeLabelGap - node.labelCollisionHeight
                                    : node.dotDiameter + Theme.wifiNodeLabelGap
                                width: node.labelCollisionWidth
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
                                readonly property real labelLeft: root.labelLeftFor(node)
                                readonly property real labelTop: root.labelAboveFor(node)
                                    ? -Theme.wifiNodeLabelGap - node.labelCollisionHeight : 0
                                x: Math.min((parent.width - baseHitWidth) / 2, labelLeft)
                                y: labelTop < 0 ? labelTop : (parent.height - height) / 2
                                width: Math.max(baseHitWidth, labelLeft + node.labelCollisionWidth - x)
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
                                    root.hoveredNode = node;
                                    if (node.connected) root.clampConnectedNode(node);
                                    graphCanvas.requestPaint();
                                }
                                onExited: {
                                    if (!pressed && root.hoveredNode === node) {
                                        root.hoveredNode = null;
                                        if (node.connected) root.clampConnectedNode(node);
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
                                    node.velocityX = 0;
                                    node.velocityY = 0;
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return;
                                    const dx = mouse.x - pressX;
                                    const dy = mouse.y - pressY;
                                    const dragThreshold = Theme.wifiGraphDragThreshold / (root.graphZoom * node.scale);
                                    if (!crossedThreshold && dx * dx + dy * dy >= dragThreshold * dragThreshold) {
                                        crossedThreshold = true;
                                        node.dragging = true;
                                        if (!node.introSnapped) {
                                            const displayedX = node.renderX;
                                            const displayedY = node.renderY;
                                            node.positionX = displayedX;
                                            node.positionY = displayedY;
                                            node.introSnapped = true;
                                            node.introDrag = true;
                                        }
                                    }
                                    if (!node.dragging) return;
                                    const cursor = mapToItem(graphView, mouse.x, mouse.y);
                                    if (node.connected) root.limitConnectedTether(node, cursor.x, cursor.y);
                                    else {
                                        node.positionX = cursor.x;
                                        node.positionY = cursor.y;
                                    }
                                    node.velocityX = Math.max(-Theme.wifiGraphMaxSpeed, Math.min(Theme.wifiGraphMaxSpeed,
                                        (cursor.x - lastGraphX) * Theme.wifiGraphThrowFactor));
                                    node.velocityY = Math.max(-Theme.wifiGraphMaxSpeed, Math.min(Theme.wifiGraphMaxSpeed,
                                        (cursor.y - lastGraphY) * Theme.wifiGraphThrowFactor));
                                    lastGraphX = cursor.x;
                                    lastGraphY = cursor.y;
                                    graphCanvas.requestPaint();
                                }
                                onReleased: {
                                    if (node.dragging) {
                                        node.dragging = false;
                                        if (node.connected) root.clampConnectedNode(node);
                                        if (node.introDrag) {
                                            node.anchorX = node.positionX;
                                            node.anchorY = node.positionY;
                                            node.introDrag = false;
                                        }
                                    } else {
                                        root.onNodeClicked(node);
                                    }
                                    root.hoveredNode = containsMouse ? node : null;
                                    graphCanvas.requestPaint();
                                }
                                onCanceled: {
                                    if (node.dragging && !node.introSnapped) {
                                        node.positionX = node.renderX;
                                        node.positionY = node.renderY;
                                        node.introSnapped = true;
                                        node.introDrag = true;
                                    }
                                    node.dragging = false;
                                    if (node.introDrag) {
                                        if (node.connected) root.clampConnectedNode(node);
                                        node.anchorX = node.positionX;
                                        node.anchorY = node.positionY;
                                        node.introDrag = false;
                                    }
                                    root.hoveredNode = containsMouse ? node : null;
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
