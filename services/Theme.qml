pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    property real uiScale: 1.0

    function px(v) {
        return Math.round(v * uiScale);
    }

    // ---------- Type scale ----------
    readonly property string fontFamily: "JetBrainsMono"
    readonly property string iconFontFamily: statusIconFont.status === FontLoader.Ready
        ? statusIconFont.name : "Symbols Nerd Font Mono"
    readonly property string clockFontFamily: "JetBrainsMono"

    FontLoader {
        id: statusIconFont
        source: Qt.resolvedUrl("../assets/fonts/SymbolsNerdFontMono-Regular.ttf")
    }
    readonly property int sizeSmall: px(12) // secondary info, status text
    readonly property int sizeTiny: px(11) // tertiary info, metadata
    readonly property int sizeBody: px(13) // rows, bar items, empty states
    readonly property int sizeLabel: px(14) // clock, buttons, card titles
    readonly property int sizeTitle: px(16) // panel headings, search
    readonly property int sizeCode: px(28) // pairing passkey

    // ---------- Shape ----------
    readonly property int radiusPanel: px(12) // outer panels
    readonly property int radiusCard: px(8) // rows, cards, buttons

    // ---------- Spacing ----------
    readonly property int pad: px(12) // inner panel margin
    readonly property int padLarge: px(16) // launcher inner margin
    readonly property int gap: px(10) // between sections
    readonly property int gapSmall: px(4) // within a row / list spacing
    readonly property int barMargin: px(8) // bar edge margin

    // ---------- Bar ----------
    readonly property int barHeight: px(37)
    readonly property int headerHeight: px(24) // popout / panel header row
    readonly property int barTextWidth: px(120) // bar SSID / BT name max width
    readonly property int wsSlot: px(22) // workspace slot (square)
    readonly property int barStatusIconSize: px(14) // Serpantinum compact grouped glyph
    readonly property int barStatusAudioSize: px(14) // volume glyph; independently adjustable
    readonly property int barStatusSlot: px(18) // Serpantinum compact icon cell
    readonly property int barStatusModulePadding: px(12) // text-style module width around each icon
    readonly property int barStatusSpacing: px(7) // default gap between standalone status modules
    readonly property int barStatusGroupGap: px(-4) // overlap between grouped modules
    readonly property int barStatusGroupPadding: px(4) // inset inside the shared status pill
    readonly property int wsIndicatorDuration: 230 // active workspace pill glide in ms
    readonly property int barHoverDelay: 90 // wait before showing bar hover feedback in ms
    readonly property int barHoverExitDelay: 160 // bridge gaps while the next target's hover delay completes
    readonly property int barHoverDuration: 140 // color transition for bar hover feedback in ms
    readonly property real wsOccupiedOpacity: 0.06 // subtle fill for occupied slots
    readonly property real wsActiveOpacity: 0.24 // accent fill for active workspace

    // ---------- Tray ----------
    readonly property int trayIconSize: px(16)
    readonly property int traySpacing: px(8)

    // ---------- Popouts ----------
    readonly property int popoutWidth: px(320)
    readonly property int popoutHeight: px(380)
    readonly property int popoutTop: px(40) // distance below the bar
    readonly property int popoutRight: px(10)
    readonly property int audioLabelWidth: px(120) // stream row app label

    // ---------- Rows, cards, fields ----------
    readonly property int rowHeight: px(40) // wifi / bluetooth rows
    readonly property int launcherRowHeight: px(32)
    readonly property int cardHeight: px(70) // notification cards
    readonly property int fieldHeight: px(36) // text inputs

    // ---------- Launcher / power menu / notifications ----------
    readonly property int launcherWidth: px(600)
    readonly property int launcherHeight: px(400)
    readonly property int powerButtonWidth: px(100)
    readonly property int powerButtonHeight: px(60)
    readonly property int powerGap: px(16)
    readonly property int toastWidth: px(380)
    readonly property int centerWidth: px(380)
    readonly property int centerWindowWidth: px(400)

    // ---------- Pairing prompt ----------
    readonly property int promptButtonWidth: px(120)
    readonly property int promptButtonHeight: px(36)
    readonly property int promptFieldWidth: px(200)

    // ---------- Screenshot ----------
    readonly property int shotBorder: px(2) // overlay selection border

    // ---------- Media ----------
    readonly property int mediaPopoutWidth: px(600) // media popout (horizontal player card)
    readonly property int mediaDiskSize: px(200) // spinning disk diameter
    readonly property int mediaRingGap: px(6) // disk edge to progress ring
    readonly property int mediaRingDot: px(5) // dotted progress ring dot
    readonly property int mediaTitleSize: px(20) // popout track title
    readonly property int mediaBySize: px(14) // "By artist" / album lines
    readonly property int mediaPillHeight: px(22) // output / player pills
    readonly property int mediaPillText: px(12) // pill label text
    readonly property int mediaSeekHeight: px(50) // wavy seek bar height
    readonly property int mediaTransportSmall: px(40) // prev/next hit targets
    readonly property int mediaTransportPlay: px(46) // play/pause hit target
    readonly property int mediaTransportGlyphSmall: px(20) // flat prev/next glyphs
    readonly property int mediaTransportGlyphPlay: px(23) // flat play/pause glyph
    readonly property int mediaMarqueeSpacing: px(50) // gap between title and its marquee clone
    readonly property int mediaScrubTimeSize: px(28) // big target time while scrubbing the rim
    readonly property int mediaVolMuteSize: px(30) // inline volume mute target
    readonly property int mediaVolGlyphSize: px(18) // mute icon glyph size
    readonly property int mediaVolTrackHeight: px(7) // slim, Lyne-inspired player volume track
    readonly property int mediaVolHandleSize: px(10) // small thumb for the player volume slider
    readonly property int mediaInlineVolumeSliderWidth: px(80) // compact slider beside media controls
    readonly property real mediaBgBlur: 1.0 // blurred cover background strength (0..1)
    readonly property int mediaBgBlurMax: px(64) // blurred cover background max radius
    readonly property real mediaBgScrim: 0.75 // dark scrim over blurred cover (0..1)
    readonly property int mediaPopoutFrameInset: px(10) // visible frame around the player surface
    readonly property real mediaPopoutBorderOpacity: 0// subtle outline around the player panel
    readonly property int mediaBarCover: px(25) // bar chip cover
    readonly property int mediaBarWidth: px(140) // bar chip title max width

    // ---------- Sliders ----------
    readonly property int sliderTrack: px(10) // slider track height (qsdots: 10)
    readonly property int sliderHandle: px(16) // slider handle diameter

    // ---------- Calendar ----------
    readonly property int calendarCell: px(32) // month grid cell

    // ---------- Colors (Lyne Mono Light palette; Matugen can replace these later) ----------
    readonly property color bg: "#f1f2f0"
    readonly property color card: "#e6e8e6"
    readonly property color hover: "#d9dcde"
    readonly property color accent: "#222326"
    readonly property color muted: "#777b82"
    readonly property color text: "#292d32"
    readonly property color danger: "#b9545b"

    // Anserin-named roles (adapted player): aliases onto Elix colors
    // where they match, literals where Elix has no equivalent.
    readonly property color mantle: "#e2e4e3"
    readonly property color crust: "#d5d8d9"
    readonly property color surface0: card
    readonly property color surface1: hover
    readonly property color surface2: "#c9ccce"
    readonly property color overlay0: "#92969c"
    readonly property color overlay1: "#686d75"
    readonly property color subtext0: muted
    readonly property color subtext1: "#555b64"
    readonly property color mauve: accent

    // The media popout sits over a darkened album-art backdrop even when
    // the rest of the shell uses Mono Light, so it has its own high-contrast
    // monochrome roles.
    readonly property color mediaPanel: "#202124"
    readonly property color mediaText: "#f4f3f1"
    readonly property color mediaMuted: "#b8b8b8"
    readonly property color mediaAccent: "#f0efed"
    readonly property color mediaSurface: "#303135"
    readonly property color mediaSurfaceHover: "#45464a"
    readonly property color mediaTrack: "#56575b"
    readonly property color mediaHandle: "#f4f3f1"
}
