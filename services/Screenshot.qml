pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool overlayOpen: false
    property string mode: "save" // "save" or "edit"
    property bool busy: false
    property string pendingGeometry: ""

    function openOverlay(m: string): void {
        mode = m === "edit" ? "edit" : "save";
        busy = false;
        // No closeAll() here on purpose: popouts stay open so they are
        // in the frozen frame and can be region-selected. Closing them
        // first made every popout vanish from screenshots.
        overlayOpen = true;
    }

    function closeOverlay(): void {
        overlayOpen = false;
        busy = false;
    }

    function scratchPath(): string {
        const dir = Quickshell.env("XDG_RUNTIME_DIR");
        if (!dir) return "";
        const nonce = Math.random().toString(36).slice(2);
        return dir + "/elix-screenshot-" + Date.now() + "-" + nonce + ".png";
    }

    function screenshotDirectory(): string {
        const home = Quickshell.env("HOME");
        return home ? home + "/Pictures/Screenshots" : "";
    }

    function consumerBody(): string {
        return [
            'if [ -z "$dir" ]; then notify-send -u critical -a Screenshot "Screenshot failed" "HOME is not set."; rm -f -- "$path"; exit 1; fi',
            'mkdir -p -- "$dir" || { notify-send -u critical -a Screenshot "Screenshot failed" "Cannot create screenshot folder."; rm -f -- "$path"; exit 1; }',
            'ts=$(date +%Y-%m-%d_%H-%M-%S)',
            'out="$dir/Screenshot_$ts.png"',
            'i=1',
            'while [ -e "$out" ]; do out="$dir/Screenshot_${ts}-$i.png"; i=$((i + 1)); done',
            'cp -- "$path" "$out" || { notify-send -u critical -a Screenshot "Screenshot failed" "Could not save image."; rm -f -- "$path"; exit 1; }',
            'wl-copy --type image/png < "$out" || notify-send -u critical -a Screenshot "Clipboard failed" "wl-copy is not installed."',
            'notify-send -a Screenshot -i "$out" "Screenshot saved" "$out"',
            'if [ "$mode" = edit ]; then if command -v satty >/dev/null 2>&1; then satty --filename "$out" --output-filename "$out" --init-tool brush --copy-command "wl-copy --type image/png"; else notify-send -u critical -a Screenshot "Edit failed" "satty is not installed."; fi; fi',
            'rm -f -- "$path"'
        ].join("\n");
    }

    function deliver(path: string): void {
        if (!path) {
            notifyMissingRuntime();
            return;
        }
        const dir = screenshotDirectory();
        const selectedMode = mode;
        overlayOpen = false;
        busy = false;
        Quickshell.execDetached(["sh", "-c", 'path=$1; dir=$2; mode=$3\n' + consumerBody(),
            "elix-screenshot", path, dir, selectedMode]);
    }

    function captureLive(x: int, y: int, w: int, h: int): void {
        if (w < 1 || h < 1)
            return;
        pendingGeometry = x + "," + y + " " + w + "x" + h;
        overlayOpen = false;
        busy = false;
        grab.restart();
    }

    function fullscreen(m: string): void {
        mode = m === "edit" ? "edit" : "save";
        const path = scratchPath();
        if (!path) {
            notifyMissingRuntime();
            return;
        }
        Quickshell.execDetached(["sh", "-c", fullCommand(), "elix-screenshot", path,
            screenshotDirectory(), mode]);
    }

    function fullCommand(): string {
        return 'path=$1; dir=$2; mode=$3\n'
            + 'MON=$(hyprctl -j monitors | jq -r ".[] | select(.focused == true) | .name" | head -n 1)\n'
            + 'if [ -n "$MON" ]; then grim -o "$MON" "$path"; else grim "$path"; fi\n'
            + 'if [ -f "$path" ]; then\n' + consumerBody()
            + '\nelse\nnotify-send -u critical -a Screenshot "Screenshot failed" "grim produced no file."\nrm -f -- "$path"\nfi';
    }

    function notifyMissingRuntime(): void {
        Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Screenshot",
            "Screenshot failed", "XDG_RUNTIME_DIR is not set."]);
    }

    Timer {
        id: grab
        interval: 120
        onTriggered: {
            const path = root.scratchPath();
            if (!path) {
                root.notifyMissingRuntime();
                return;
            }
            Quickshell.execDetached(["sh", "-c", 'path=$1; dir=$2; mode=$3; geometry=$4\n'
                + 'grim -g "$geometry" "$path"\n'
                + 'if [ -f "$path" ]; then\n' + root.consumerBody()
                + '\nelse\nnotify-send -u critical -a Screenshot "Screenshot failed" "grim produced no file."\nrm -f -- "$path"\nfi',
                "elix-screenshot", path, root.screenshotDirectory(), root.mode, root.pendingGeometry]);
        }
    }
}
