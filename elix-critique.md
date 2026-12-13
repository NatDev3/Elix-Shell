## Impeccable critique — whole Elix shell

**Design specificity:** Elix feels authored for a Quickshell desktop: the compact status bar, monochrome palette, album-art disc, and wavy seek bar give it a recognizable identity. The main opportunity is to make behavior and visual rules as consistent as the visual concept.

**Overall impression:** The bar and media player have a strong, personal look, and the shared theme tokens give the project a good foundation. The first fixes should improve keyboard and assistive access across common controls, then make Wi-Fi failures recoverable. The spacing and player-frame issues are visible polish work after those interaction gaps.

### Design health

| # | Heuristic | Score | What earns the next point |
|---|---|---:|---|
| 1 | Visibility of system status | 2/4 | F2 → 3 |
| 2 | Match with the real world | 3/4 | F8 → 4 |
| 3 | User control and freedom | 3/4 | F3 → 4 |
| 4 | Consistency and standards | 2/4 | F4, F6 → 3 |
| 5 | Error prevention | 2/4 | F2, F3 → 3 |
| 6 | Recognition rather than recall | 2/4 | F1, F8 → 3 |
| 7 | Flexibility and efficiency | 2/4 | F1, F7 → 3 |
| 8 | Aesthetic and minimalist design | 3/4 | F4, F5, F6 → 4 |
| 9 | Error recovery | 2/4 | F2 → 3 |
| 10 | Help and documentation | 1/4 | F1 → 2 |
| **Total** | | **22/40 — Acceptable** | |

### What's working

- `services/Theme.qml` centralizes colors, sizes, and spacing, which gives future theme work a clear base.
- Panels generally support Escape and outside-click dismissal, so users can leave overlays easily.
- The media player’s album disc, progress ring, and wavy seek bar make the shell distinct from generic status bars.

### Priority issues

**F1 · P1 — Common controls lack a keyboard and accessible path**  
**Heuristics:** Flexibility, recognition, help  
**Where:** `modules/bar/Bar.qml`, `modules/popouts/VolumePopout.qml`, `modules/powermenu/PowerMenu.qml`  
Many bar and panel controls are mouse-only `MouseArea`s. Several bar actions are icon-only, and there is no visible keyboard focus state. Add keyboard focus and activation, clear accessible names for icon controls, and visible focus styling. This can be done without restoring hover tooltips.

**F2 · P1 — Wi-Fi password failures give no feedback or recovery**  
**Heuristics:** Visibility of status, error prevention, error recovery  
**Where:** `modules/popouts/WifiPopout.qml`, password submission around line 301  
After `connectWithPsk(text)`, the password field closes immediately. If the password is wrong or the connection fails, the user gets no progress or error state and must start again. Keep the attempt visible, retain the field on failure, and show an actionable message.

**F3 · P2 — Session-ending power actions run immediately**  
**Heuristic:** Error prevention  
**Where:** `modules/powermenu/PowerMenu.qml`, lines 38–42  
Log out, reboot, and shut down execute immediately from equally styled buttons. Add a confirmation step to prevent accidental session loss; locking and suspending can remain direct actions.

**F4 · P2 — Status icon spacing still feels uneven**  
**Heuristics:** Consistency, recognition, aesthetics  
**Where:** `modules/bar/Bar.qml` status groups; `services/Theme.qml` bar spacing and icon-size tokens  
The reference comparisons show the right-side status cluster looking less even than Serpantinum’s. The implementation has several different cell widths and spacing values, including a negative group gap. Establish one shared icon-cell and spacing rule, with explicit exceptions only where a label needs more room.

**F5 · P2 — Small muted text misses normal-text contrast**  
**Heuristic:** Aesthetic and minimalist design  
**Where:** `services/Theme.qml`, `muted` color  
`#777b82` on the Mono Light background `#f1f2f0` is about **3.79:1**. Several uses are small text, which needs 4.5:1 for WCAG AA. Darken the muted token and check it against both the background and card surfaces.

**F6 · P2 — Media player still reads as an inset card below the bar**  
**Heuristic:** Consistency and visual coherence  
**Where:** `modules/popouts/media/MediaPopout.qml` frame and surface; `services/Theme.qml`, `mediaPopoutFrameInset`  
The player surface is inset by 10 px inside a separate frame. That makes it feel detached from the bar, matching the corner and border mismatch you called out. Align the outer edge with the bar’s attached-panel shape and reduce or remove the inset.

**F7 · P2 — Panels always open on screen zero**  
**Heuristic:** Flexibility and efficiency  
**Where:** `modules/bar/Bar.qml` and panel QML files using `Quickshell.screens[0]`  
On a multi-monitor setup, panels and overlays stay on screen zero even when opened from another display. Anchor each panel to the bar or the monitor where the action occurred.

**F8 · P2 — Notification entries have no clear activation or empty state**  
**Heuristics:** Match with the real world, recognition  
**Where:** `modules/notifications/NotificationCenter.qml`  
Entries show a close control, but no obvious way to open or activate a notification. With no notifications, the center is blank. Make supported notification actions available and show a simple empty state.

### Cognitive load

**Moderate: 2 of 8 checklist failures.** A busy Wi-Fi environment can show more than four network choices at once, and the muted text weakens hierarchy between headings, status, and controls. The popouts otherwise group related choices reasonably well.

### Emotional journey and persona red flags

The bar gives a quick sense of control, and the media popout is the visual peak. Confidence drops when a Wi-Fi connection fails without feedback, or when a session-ending action happens with no confirmation.

- **Alex, impatient power user:** Mouse-only bar and panel controls interrupt keyboard-driven use.
- **Jordan, first-timer:** Wi-Fi’s “On” text looks like a status label but acts as a toggle; clicking a network row may connect or disconnect it without explaining the result.

### Minor observations

The icon spacing and player frame have come up repeatedly in your screenshots and feedback. They are worth treating as shared layout rules in `Theme.qml`, rather than tuning each module independently.

### All findings

| ID | P | H | Where | What | Fix |
|---|---|---|---|---|---|
| F1 | P1 | 6, 7, 10 | Bar, volume popout, power menu | Many controls lack keyboard access, accessible names, or visible focus | Add keyboard focus/activation, accessible names, and focus styling |
| F2 | P1 | 1, 5, 9 | Wi-Fi popout | Failed password attempts have no visible result or recovery | Show connection progress/errors and retain the password field on failure |
| F3 | P2 | 5 | Power menu | Log out, reboot, and shut down execute immediately | Confirm session-ending actions |
| F4 | P2 | 4, 6, 8 | Bar and theme tokens | Status icon cells and gaps use uneven rules | Standardize icon cells and group spacing |
| F5 | P2 | 8 | Theme muted color | Small muted text is about 3.79:1 against the light background | Darken and verify the muted token on all surfaces |
| F6 | P2 | 4, 8 | Media popout and theme tokens | Inset frame separates player from bar | Align the panel edge and reduce/remove the inset |
| F7 | P2 | 7 | Bar and panel windows | Panels target screen zero | Use the initiating bar’s screen |
| F8 | P2 | 2, 6 | Notification center | No obvious activation action or empty state | Expose notification actions and add an empty state |
