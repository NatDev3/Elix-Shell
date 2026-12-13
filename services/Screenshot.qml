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
        const dir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp";
        return dir + "/elix-screenshot-" + Date.now() + ".png";
    }

    function deliver(path: string): void {
        overlayOpen = false;
        busy = false;
        Quickshell.execDetached(["sh", "-c", consumer(path)]);
    }

    function consumer(path: string): string {
        const dir = Quickshell.env("HOME") + "/Pictures/Screenshots";
        const lines = [
            "mkdir -p \"" + dir + "\"",
            "ts=$(date +%Y-%m-%d_%H-%M-%S)",
            "out=\"" + dir + "/Screenshot_$ts.png\"",
            "i=1",
            "while [ -e \"$out\" ]; do out=\"" + dir + "/Screenshot_${ts}-$i.png\"; i=$((i + 1)); done",
            "cp \"" + path + "\" \"$out\" || exit 1",
            "wl-copy --type image/png < \"$out\" || notify-send -u critical -a Screenshot \"Clipboard failed\" \"wl-copy is not installed.\"",
            "notify-send -a Screenshot -i \"$out\" \"Screenshot saved\" \"$out\""
        ];
        if (mode === "edit")
            lines.push("if command -v satty >/dev/null 2>&1; then satty --filename \"$out\" --output-filename \"$out\" --init-tool brush --copy-command \"wl-copy --type image/png\"; else notify-send -u critical -a Screenshot \"Edit failed\" \"satty is not installed.\"; fi");
        lines.push("rm -f \"" + path + "\"");
        return lines.join("\n");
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
        Quickshell.execDetached(["sh", "-c", fullCommand(path)]);
    }

    function fullCommand(path: string): string {
        const lines = [
            "MON=$(hyprctl -j monitors | jq -r '.[] | select(.focused == true) | .name')",
            "if [ -n \"$MON\" ]; then grim -o \"$MON\" \"" + path + "\"; else grim \"" + path + "\"; fi",
            "if [ -f \"" + path + "\" ]; then",
            consumer(path),
            "else",
            "notify-send -u critical -a Screenshot \"Screenshot failed\" \"grim produced no file.\"",
            "fi",
            "rm -f \"" + path + "\""
        ];
        return lines.join("\n");
    }

    Timer {
        id: grab
        interval: 120
        onTriggered: {
            const path = root.scratchPath();
            const lines = [
                "grim -g \"" + root.pendingGeometry + "\" \"" + path + "\"",
                "if [ -f \"" + path + "\" ]; then",
                root.consumer(path),
                "else",
                "notify-send -u critical -a Screenshot \"Screenshot failed\" \"grim produced no file.\"",
                "fi",
                "rm -f \"" + path + "\""
            ];
            Quickshell.execDetached(["sh", "-c", lines.join("\n")]);
        }
    }
}
