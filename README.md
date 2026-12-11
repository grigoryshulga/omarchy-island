# Omarchy Island

![Omarchy Island — native Quickshell plugin with braille effects, media controls, notifications, and weather](preview.png)

A native Quickshell plugin that replaces the Omarchy bar clock with notifications, media controls, weather, a calendar, and system controls. It follows the live Omarchy theme and reduced-motion settings without changing system files.

[Version 1.0.0](https://github.com/grigoryshulga/omarchy-island/releases/tag/v1.0.0) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)

## Features

- **Overview:** a bounded summary with compact media controls, quota rows, T3 activity counts, and up to three recent notifications. The notification block is hidden when there are no active notifications. The main window has no tabs: its current date and weather open Calendar and Weather, and Back or Escape returns to the summary. Media has a seekable braille progress bar shared with battery charge and Agent Limits with no submenu. A translucent neutral-gray dot track shows the full range beneath the colored fill; OSD gauges and download progress use the same treatment. Click a module heading for details in the same window. Back sits at the leading edge of each page header (left in English and Russian, right in right-to-left layouts). Back or Escape restores the summary and its keyboard focus. The main window fits its content up to 640 scaled pixels or the available monitor height, whichever is smaller. Long content scrolls inside that limit, without visible scrollbars; wheel, touchpad and keyboard scrolling remain available. Message actions appear below the notification text and wrap on narrow cards. Each sender action applies to its own message. Notification details include grouped notifications, sender actions, history, copyable verification codes, and per-source mute. **Archive all** moves active notifications into history. Clearing history shows the affected count and focuses **Cancel**. MPRIS playback controls appear directly on the popup background without a source heading, with artwork behind the popup. All sources must expose an MPRIS session; browser support depends on the browser/site media integration. Automatic selection prefers playing sources, then paused media; an explicitly selected source stays selected while available. Track changes show one toast on the monitor focused at the time of the change. DND suppresses these toasts. Track-change toasts show only the media controls, without an outer container or section heading. They include seeking and volume when supported by the player, with elapsed and total time at the ends of the progress bar. Devices with a battery also show a braille charge gauge and power profiles. The remaining time moves to its own line on narrow displays. The gauge uses the theme danger role below 20% and shows a travelling pulse through its braille dots while charging (unless reduced motion is enabled). Below 20% while running on battery, a warning icon and percentage appear beside the clock; click to open Overview.
- **Controls in Overview:** a favorites grid with an inline arrow tile opening the full Controls view, embedded Audio, Bluetooth, Network, Tailscale, and Monitors panels, plus quick toggles for microphone mute, DND, night light, idle inhibition, and recording.
- **Calendar and weather:** month/year navigation, read-only ICS subscriptions, native Omarchy reminders, ISO week numbers, configurable week start, current conditions, a seven-day forecast, city search, and °C / °F / K.
- **Bar indicators and OSD:** recording, remote sessions, updates, microphone mute, DND, night light, and idle inhibition. Volume and brightness appear as temporary braille gauges; layout changes briefly replace the clock with the language name.
- **Downloads:** watches `~/downloads` recursively, shows active file sizes, and opens the containing folder while keeping the entry in the list. A brief alert announces a download, and **Now** shows its ongoing progress. Completed items remain for up to 30 minutes, capped at 30. **Remove from list** removes the completed entry and keeps the file. File copies also trigger detection; the activity indicator does not represent a download percentage.
- **Agent limits (optional):** pinned quota windows, automatic low-quota cards, an optional clock indicator, and an expandable Limits / Usage / Cost center with provider connections. Shares configuration and aggregate caches with Agent Limits; no separate plugin is required.
- **T3 Code (optional):** live session cards in Overview, a bar indicator for completed threads, failures, and pending requests, and inline answers to questions. Cards preserve drafts and focus while sessions update. Click a thread row’s background to open inline details; its title opens the thread in T3. Permission and authentication requests open in T3.
- **OpenBot (optional):** read-only monitoring of local OpenBot agents, routines, and workflow runs from `~/.config/OpenBot`. Shows status counters and top active agents in Overview, a bar indicator for attention/failures/working/unread counts, **Now** entries for agents or workflows awaiting attention, and one-click navigation via `openbot://`.
- **Braille effects:** audio-reactive artwork, weather scenes, hover spotlights, and click ripples, with support for reduced motion. Hex, Voxtype and Superwhisper dictation show a status icon, timer, and flowing pixel ribbon without taking focus.

## Installation

Requires the **Quickshell-based Omarchy shell** with `qs.Commons` and `qs.Ui`; Waybar editions are unsupported. Tested with Omarchy 4.5.0-3 and Quickshell 0.3.2.

Dependencies: `git`, `python`, `quickshell`, `wl-clipboard`, and `libpulse` (`parec`). Prebuilt Qt shaders are included; no build is needed to install.

Run in an unlocked Omarchy session, without `sudo`:

```bash
omarchy plugin add https://github.com/grigoryshulga/omarchy-island.git --yes
omarchy plugin disable omarchy.notifications
omarchy plugin enable gshulga.island
~/.config/omarchy/plugins/gshulga.island/bin/enable-indicators
omarchy restart shell
```

Disable the built-in notification daemon before enabling Island to avoid competing D-Bus servers. Omarchy replaces its clock with Island while preserving the clock format and position.

The indicator installer adds the `gshulga.island-osd` adapter and adjusts user bar configuration, with backups in `~/.local/state/omarchy/island/`. Native OSD remains the fallback when Island is unavailable; existing system actions and shortcuts are preserved.

### Use Island as the whole panel

After the native installation above, run:

```bash
~/.config/omarchy/plugins/gshulga.island/bin/enable-panel
```

This selects **Island Panel** as Omarchy's active bar. Each monitor gets one centered Island with its clock, indicators, hover preview, and pinned popup. System controls are available inside Island. Standard bar widgets such as workspaces and the tray are hidden in this mode. The panel follows the configured screen edge and Omarchy's bar visibility toggle.

The capsule fits the clock, indicators, and on-screen gauges, with a small inset from the screen edge. A click or incoming toast expands the capsule into the popup. It returns to the clock when the popup closes. Hover previews leave the clock visible. Choose a screen edge under **Settings → Panel → Panel position** or use `omarchy bar position`, for example `omarchy bar position bottom`.

Each side takes the space needed by its visible indicators. The open card resizes around its center as messages arrive, including when an incoming message interrupts a transition. Closely spaced new messages from the same source and urgency share a count and a preview of the latest message. Click the count to open Notifications. Updates to a message with the same ID refresh its visible card in place. After a right-click hides the card, those updates appear in Notifications without opening another popup. While a panel is pinned, events on another monitor update their respective lists without opening a popup.

Under **Settings → Panel → Appearance**, choose **Notch** (attached to the screen edge), **Pill** (floating capsule), or **Bar** (a full-length strip with a compact clock in its center). The fill can follow the Omarchy theme, use pure OLED black, be transparent, or use Hyprland's `decoration:active_opacity` with the theme color. The Hyprland value is refreshed on configuration reload and applies to the fill.

Switch back to the existing widget layout with `omarchy bar use omarchy.bar`. Select Island Panel again with `omarchy bar use gshulga.island-bar`. Both modes use the same Island settings.

### Update

```bash
omarchy plugin update gshulga.island
~/.config/omarchy/plugins/gshulga.island/bin/enable-indicators
omarchy restart shell
```

### Remove

If Island Panel is active, first run `omarchy bar use omarchy.bar`. If installed, remove the Island Panel adapter with `omarchy plugin remove gshulga.island-bar`.

```bash
~/.config/omarchy/plugins/gshulga.island/bin/enable-indicators --disable
omarchy plugin remove gshulga.island
omarchy plugin enable omarchy.notifications
```

Omarchy restores the clock. Skip the last command if built-in notifications were already disabled before installation. Island history is retained.

### Legacy installations

Copies installed with `bin/install` still use `git pull --ff-only`, `./bin/install`, and `./bin/uninstall` from the original clone. Use `omarchy plugin update` for copies managed by Omarchy.

To migrate, run `./bin/uninstall` from the old clone, move the old plugin directory to a backup, then follow the installation steps above:

```bash
mv ~/.config/omarchy/plugins/gshulga.island ~/.config/omarchy/plugins/.gshulga.island.before-native-$(date +%Y%m%d-%H%M%S)
```

## Controls

System panels are adapted from the installed Omarchy sources when opened, preserving native device and connection logic. Generated copies live in `$XDG_CACHE_HOME/omarchy-island/controls/` (default `~/.cache/omarchy-island/controls/`) and rebuild when the sources or adapter change. Custom installations can set `OMARCHY_PATH`. Panels close and release resources when leaving their section. An incompatible panel shows an error with details in the Quickshell log; system files remain unchanged. No separate Dashboard or Side Panel installation is required.

| Action | Result |
|---|---|
| Hover over the clock | Preview Overview |
| Click the clock or the free upper area of the preview | Pin the popup |
| Press Escape or click outside | Close the popup. While using the stock bar, clicking the clock again also closes it. |
| Middle-click the clock | Toggle the calendar |
| Right-click the clock | Cycle and save the clock format |
| Right-click any part of an event popup | Hide the popup while keeping the notification or activity. Dictation continues in the background. |
| Right-click a free area of the popup | Close immediately; control right-click actions are preserved |
| Scroll over the clock | Open the full popup and cycle tabs |
| Horizontal swipe, touchpad scroll, or Shift + wheel in the popup | Switch pages |
| Drag the thin music progress bar | Seek within the track |

Control tiles show only an icon and title. Left-click opens a system panel; right-click toggles output audio mute, Bluetooth power, Wi-Fi, or an authorized Tailscale connection. Their LEDs light when sound or the connection is enabled; clicking an LED toggles that state directly. LEDs also accept Enter or Space when focused. Quick toggles accept either mouse button; their LEDs show the active mode. The Monitors tile has no toggle. Island settings are available from **Overview → Settings**.

Click the arrow tile beside the favorites in the main window and use the gear on the opposite side of the header from Back to edit the tiles in place. The editor marks grid-cell corners with subtle dots; only selection and drop targets have an outline. Drag any part of a tile to place it freely on any cell of the four-column grid (including empty cells or a new row below) with a floating preview and highlighted destination; dropping onto an occupied tile swaps or relocates conflicting tiles without compacting empty space. Drag a tile's bottom-right corner to resize it with a live size outline. Double-click a tile or heading (or press F2) to rename it, or click its icon to enter a symbol or emoji; the edit popover opens beside the tile without covering it and previews changes live on the tile. Enter saves, Escape cancels, and empty fields restore defaults. Choose **Section** in the add menu beside the gear to insert a heading before the selected tile and immediately edit its name. Right-click or open **⋯** on the selected tile for secondary actions; section spacing can be adjusted there from zero to four blank rows. Headings can be moved vertically like tiles and removed without deleting their tiles. The four-column grid supports quarter-, half-, three-quarter-, and full-row widths and heights of one to four rows. Quarter-width tiles show only the icon and state LED; wider tiles keep the normal typography. The context menu hides tiles or stars them for the Overview favorites grid. **Position and size** changes tile column, row, width and height with individual clicks. Adding a favorite opens its position control and shows how many slots fit in the current Overview layout. Enter, Space, or the Menu key opens actions on a focused tile; Shift+arrow keys resize it and Ctrl+arrow keys move it freely across the grid. Reset lists the affected settings and focuses **Cancel** before applying the defaults. While editing, the **+** beside the gear opens a menu for adding sections and a searchable list of installed external controls and hidden tiles that can be restored. The gear or Escape exits editing; Escape closes the dropdown first. Opening a panel hides the outer Controls heading and its duplicate Back button. Changes are shared across monitors and saved immediately in `~/.local/state/omarchy/island/controls.json` (directory `0700`, file `0600`), independently of Island settings. Existing layouts without saved coordinates keep their original order and visibility. Hover previews also keep the settings gear and favorite controls clickable: quick toggles execute immediately, and opening a panel or all controls pins the popup.

External controls are discovered through Omarchy's installed-plugin catalog when the editor opens. Controls accepts an `entryPoints.panel` or `entryPoints.barWidget` that implements the existing standard `qs.Ui.Panel` contract with exactly one `KeyboardPanel`, its `open` bound to the panel's `opened`, and a `focusTarget`. Extra Wayland windows are unsupported. Incompatible entries are omitted; a removed or subsequently incompatible plugin keeps its placement and shows an error when opened, so it can still be hidden or restored. Plugins execute trusted QML in the shell process. Controls does not enable plugins globally or change their bar placements.

For a custom control, install a regular Omarchy plugin with a manifest such as:

```json
{
  "schemaVersion": 1,
  "id": "example.control",
  "name": "Example control",
  "version": "1.0.0",
  "kinds": ["panel"],
  "entryPoints": {"panel": "Panel.qml"}
}
```

Its minimal `Panel.qml` can be:

```qml
import QtQuick
import qs.Ui

Panel {
  id: root
  moduleName: "example.control"
  KeyboardPanel {
    id: panel
    open: root.opened
    focusTarget: panel.loadedContent
    content: Item {
      implicitHeight: 100
      // Add the control's UI and actions here.
    }
  }
}
```

The existing adapter validates and caches a private copy, disables duplicate IPC and bar buttons, and releases the panel when leaving Controls. External control processes belong to that panel's lifecycle. The editor, layout model, storage, and discovery helpers live in `plugin/controls/`; no new shell-wide registry or settings fields are required.

Cards and control tiles use a subtle fill without permanent outlines; nested action buttons stay transparent until interaction. Transparent page wrappers and grouped notification rows do not introduce additional spotlight boundaries.

The cursor spotlight becomes tighter inside cards and adds a brighter cluster of dots over hovered buttons. A light bloom surrounds the braille dots. Holding the left mouse button draws the light into a smaller, brighter spot. On click, individual dots scatter outward at different speeds and fade within the clicked surface. Moving far enough to start a drag releases the held spotlight. Crossing into a surface or approaching its rim from inside scatters a few pixels along the edge. The fading cursor trail stays inside the hovered surface, including its corners. Nearby elements catch a soft glow on their facing inner rims. Reduced motion keeps the spotlight and dot bloom static and disables the hold, click, trail, and edge animations.

The popup follows the clock on top, bottom, left, and right panels, staying inside the current monitor. It opens inward from the panel and keeps its cross-axis center stable during expansion, including near screen corners. Side panels stack clock indicators above and below the time and show a compact OSD; notification summaries use a popup card even when the horizontal bar style is selected. Horizontal clock slots at the start or end of the bar use a compact width.

### Customize Overview

Select the gear beside the date and weather, then choose **Overview layout** in the settings window. The actual modules remain visible as read-only previews, with size and eye controls in a compact row above each module. Drag a module by its contents or heading; an accent-colored insertion line marks the destination, and the viewport scrolls at its edges. Reordering saves on release; Escape cancels a drag before leaving the editor. Click a module heading to reveal **Move up** and **Move down**, or use Ctrl+Up/Down on the focused heading. All registered blocks remain reachable, including hidden blocks and those without data. Showing a block does not enable its integration; enable optional integrations in **Modules**. Changes apply across monitors and restarts.

Media and Notifications support **Minimal**, **Compact**, **Standard**, and **Large**. Minimal media shows the title and transport controls; Compact adds the artist; Standard adds the seek bar; Large exposes the full player. Notifications show only their heading in Minimal, one recent item in Compact, three in Standard, and up to six in Large; the heading still opens the full list. Battery supports Minimal (status and profile) and Standard (with charge gauge). Controls supports Minimal (up to three horizontal favorites), Standard (up to five in one row), and Large (up to ten in two rows of five). The arrow tile sits beside the grid and does not consume a favorite slot. Smaller sizes show the first saved favorites without discarding the rest. Agent Limits supports Compact (without a heading; click a quota row to open the full center) and Standard (with heading navigation). Other modules currently support Standard. Blocks still appear only when their normal availability conditions are met.

Visibility and order affect the Overview summary and hover preview. Notification and activity toasts, bar indicators, and background integrations retain their behavior. Preferences are stored in `overviewLayout` as an ordered array of `{id, visible, size}` records in the Island shell entry. Missing modules retain their saved preferences; newly registered blocks are appended in catalog order. Without saved preferences, the existing order and appearance are used.

### Clock widget builder

Open **Settings → Panel** to edit the clock directly in its preview. Drag the large labeled tiles between the two sides or within a side. Each tile pairs its indicator icon with a drag handle. In narrow windows the two lists stack vertically. An accent line shows the insertion point. Release to save, or press Escape to cancel. Arrow actions are also available. **+ Add element** offers module indicators, separators and fixed spaces. Remove an element with **×** or Delete; Ctrl+arrow keys reorder the selection. Select the time to choose a format by its rendered example; **…** opens the custom format field (`\n` inserts a line break). The orientation button previews horizontal or vertical panels. On side panels, the two sides stack above and below the clock. Reset restores the default composition, including existing legacy visibility preferences.

Clock indicators open the corresponding module details (Battery, Agent Limits, T3 Code, Herdr, OpenBot), Calendar for reminders, or Controls for remote activity. DND opens Notifications, and the microphone opens Audio. Recording, night light and stay awake open Controls with the corresponding tile focused when visible. Right-click any of these five indicators for its previous quick action. The update indicator opens the Omarchy updater. Indicator buttons accept Enter or Space when focused.

The optional Weather indicator shows the current condition and temperature, opens Weather on click, follows the selected temperature unit, and marks stale readings with a dot. Add it through the builder; it reuses the shared weather service. Calendar and Weather enable switches live under **Settings → Modules**.

The preview uses the real indicator components. Inactive indicators have muted placeholders so they remain selectable; editing never invokes their system actions. Module enable switches and activity conditions still control when an indicator appears on the bar. Changes save immediately in `clockLayout` and apply across monitors. This composition controls placement and visibility without changing system state. Missing modules keep their placement; new modules are offered in the add menu. Without a saved composition, the original order and legacy `indicator*` switches remain in effect. Time stays in the center and retains its existing popup, hover, mouse and OSD behavior.

**Now** is an optional item in the clock widget builder. Add it to either side of the clock. It shows one activity in priority order: a connected T3 session that needs input, a running time tool (timer, Pomodoro, then stopwatch), or the oldest active download (with its actual byte count). **+N** opens the list of current activities, with a row for each request, running instrument and active file. Now hides when there are no activities. Music uses the track-change alert. On vertical bars the main activity shows its icon and the count sits below it.

Hover over Now for a read-only preview of the request, timer, or file. The preview keeps the same activity until you leave it. Click the indicator or preview to pin the corresponding details. Enter or Space activates the focused indicator, count or list row. A T3 request opens its form, a running timer opens its instrument, and a download opens its file card and stays on that file through completion or cancellation. Back or Escape from a row's details returns to the activity list. Drag the name of a finished download into another application that accepts file drops to pass it a copy.

### Time tools

Click the time at the start of the Overview header, before the date and weather, or run `omarchy-shell island timers`. Select a tab to switch instruments.

- **Timer** — Type six digits into the `hh:mm:ss` field. It inserts the colons as you type, so `020000` sets two hours and `000030` sets thirty seconds (up to 24 hours). Enter or ▶ starts the countdown. A band of Braille dots recedes as time runs out.
- **Pomodoro** — Open the gear to set the number of rounds and the lengths of focus sessions, short breaks and long breaks. The initial cycle has four 25-minute focus sessions, 5-minute short breaks and a final 15-minute break. A wave travels across the dot grid during focus and slows down on breaks. Edits made during a cycle apply to the next cycle, including after a reset. Start each new phase when ready.
- **Stopwatch** — A bright sweep crosses the dot grid every ten seconds. The digits show tenths of a second.
- **World clock** — The fourth tab embeds the installed Omarchy Elsewhen panel, including city search and its globe. Island starts with the cities configured in the Elsewhen bar entry, when available, and remembers subsequent edits in Island.

The timer, Pomodoro and stopwatch run independently and survive shell restarts. **Now** opens the running tool. Finished countdowns send a desktop notification.

### System actions

Select the power icon in the Overview header or run `omarchy-shell island system`. Hover over an action or move keyboard focus to preview its animated Braille illustration. The menu uses Omarchy's system commands and shows Sleep and Hibernate when allowed by Omarchy.

Use Tab, the arrow keys, or H/J/K/L to navigate. Enter, Space, or the number beside an action selects it. Log out, Restart, and Shut down ask for confirmation and focus **Cancel** first. Escape cancels confirmation or goes back. Opening via IPC lets Escape close the popup. Bind that command to a shortcut if desired.

### Themes

Run `omarchy-shell island themes` to open the wallpaper and palette gallery. The theme name sits above its circular color swatches inside each preview. The active theme appears first, followed by recently used themes. Themes without usage history follow in alphabetical order. Island combines Omarchy's remembered background timestamps with the themes it has seen active.

Type a name to filter. **Ctrl+F** returns focus to search. Up and Down browse from the search field. Tab into the gallery for Left and Right. Page Up and Page Down jump five items, and Home and End go to either end of the gallery. Swipe horizontally or click a neighboring preview to select it. Enter or **Apply** changes the desktop theme using Omarchy. Escape clears the search before closing.

Paste a public HTTPS Git repository URL into the search field with **Ctrl+V** or **Shift+Insert** to start installing an Omarchy theme. The gallery shows download activity and selects the installed theme when it finishes. You can close the gallery while it installs. Use **Apply** beside search or press Enter to switch to the installed theme. If the name already exists, Island selects the existing theme. Enter also retries a failed download.

To remove a user theme, select it and use the trash button, **Delete** in the gallery, or **Alt+Delete** from search. The prompt focuses **Cancel**. Press Tab to reach **Delete**, then Enter to confirm, or Escape to cancel. Choose another theme before removing the active one. Built-in themes and linked working copies are protected.

To use the gallery from Omarchy's theme shortcuts, add this to your Hyprland user bindings:

```lua
hl.unbind("SUPER + CTRL + T")
hl.unbind("SUPER + SHIFT + CTRL + SPACE")
o.bind("SUPER + CTRL + T", "Island themes", "omarchy-shell island themes")
o.bind("SUPER + SHIFT + CTRL + SPACE", "Island themes", "omarchy-shell island themes")
```

For the **Appearance → Theme** menu entry, override its action in `~/.config/omarchy/extensions/omarchy-menu.jsonc`:

```jsonc
{
  "appearance.theme": {
    "icon": "󰸌",
    "label": "Theme",
    "aliases": ["theme", "themes"],
    "action": "omarchy-shell island themes"
  }
}
```

### Wallpapers

Run `omarchy-shell island wallpapers` to browse the active theme's wallpapers and its user backgrounds. The horizontal gallery opens on the current wallpaper. Video backgrounds use Omarchy's still previews. Both galleries stack straight-edged cards with the centered image in front. Images emerge through a diagonal wave of braille dots, and a dithered grid shades neighboring images. With reduced motion, images appear and the shade changes immediately. The Qt software renderer uses a fade and a flat shade.

Search by filename, use **Ctrl+F** to focus search, or browse with arrows, Page Up / Page Down, or a swipe. Use **Apply** beside search or press Enter to switch via Omarchy. Escape clears search or closes the popup.

To use the gallery from Omarchy's wallpaper shortcuts, add this to your Hyprland user bindings:

```lua
hl.unbind("SUPER + CTRL + SPACE")
hl.unbind("SUPER + CTRL + W")
o.bind("SUPER + CTRL + SPACE", "Island wallpapers", "omarchy-shell island wallpapers")
o.bind("SUPER + CTRL + W", "Island wallpapers", "omarchy-shell island wallpapers")
```

For the **Appearance → Background** menu entry, add this row to `~/.config/omarchy/extensions/omarchy-menu.jsonc`:

```jsonc
"appearance.background": {
  "icon": "",
  "label": "Background",
  "aliases": ["background", "wallpaper"],
  "action": "omarchy-shell island wallpapers"
}
```

### Keyboard

In the pinned popup, **Alt+1** opens the full Controls view inside Overview; **Alt+2–4** opens the main summary, Calendar, or Weather. Calendar and Weather can be disabled and are skipped by wheel and swipe navigation; the remaining shortcuts keep their numbers. There is no tab strip. Click the date or current weather in the main header to open the corresponding page; Back or Escape returns to that header and restores focus. Back or Escape from a panel opened through an Overview favorite returns directly to the summary and restores the favorite focus. When opened from All controls, it returns to that list first. **Tab / Shift+Tab** moves focus; **arrow keys / H J K L** select neighboring controls; **Enter / Space** activates the focused item. Text fields retain normal typing and caret movement. Space also toggles playback in Overview when not handled by a focused control. Escape returns along the same entry route before closing the popup. Dropdowns handle their own selection keys and Escape. Focusing an icon-only button with a tooltip reveals its label after a short delay. Escape dismisses the tooltip.

In the calendar, arrows or Vim keys move the selected date, **Page Up / Page Down** moves the selection and focus by a month, clamping the day to the end of a shorter month, and **Home** returns to today. Sliders use **Left / Right** or **H / L**. On a tile with a separate quick toggle, Tab reaches the tile and then its toggle. Enter or Space opens the focused volume control and moves focus to the slider. Escape closes it and restores button focus. Embedded system panels retain their native navigation.

No global shortcut is assigned. Bind `omarchy-shell island toggle` to one if desired.

### Calendar and reminders

Click the month name below the grid to switch to a year overview. Choose one of the twelve months to return to its daily grid. Previous/next moves by a year in this mode; Page Up / Page Down on a focused month does the same. Home returns to today. Week order, date labels and numbers follow the selected week-start and Omarchy locale.

The calendar includes the full native reminder flow: enter a positive number of minutes, optionally add a message, create the reminder, view active reminders with a countdown, or clear all. Before clearing reminders, Island shows how many will be deleted and focuses **Cancel**. Times are relative to **now**, not the selected calendar date. Days with reminders have a marker in the month view and bold dates in the year view; the selected day's reminder rows are highlighted.

A compact reminder badge appears to the right of the clock while reminders are active. It shows their count, offers the nearest reminder and time in its tooltip, and opens Calendar on click. Island reads `omarchy-reminder show --json` every ten seconds and after its own changes. Existing reminders and native CLI commands remain compatible. The installed `omarchy-reminder` command owns systemd timers, messages and notification delivery; Island creates no second reminder store. Reminders survive an Island restart, with the native backend's existing runtime lifetime rather than guaranteed persistence across a reboot. The stock reminder overlay can remain installed.

#### ICS subscriptions

Open **Settings → Modules → Calendar → Calendar subscriptions**, enter a name and an HTTPS or `webcal://` ICS address, then select **Subscribe**. Up to six sources can be enabled, disabled, removed or refreshed manually. This works with public calendars and secret Google iCal URLs that are available without an interactive login. Use the calendar’s iCal export address, not its browser/embed link. `webcal://` is converted to HTTPS.

Events mark dates in the month and year grids. Selecting a date shows all-day and timed events with their source and location. Recurrences, exclusions, moved/cancelled occurrences, time zones and multi-day events are supported. Timed events use the machine’s local time zone; all-day dates stay on their calendar dates. ICS alarms are not scheduled and remote events cannot be edited.

After Calendar or its subscription editor is first opened, enabled sources refresh every 15 minutes, including while the popup is closed. Opening it also checks the cache. Disabling the Calendar section stops this integration; disabling a source stops its requests and hides its events. HTTP conditional requests reuse unchanged feeds. A failed update keeps the last successful feed and shows its stale status; retry manually or wait for the next interval.

URLs and feed caches live in `$XDG_STATE_HOME/omarchy/island/calendars/` (default `~/.local/state/omarchy/island/calendars/`), separate from `shell.json`. The directory is private (`0700`), files are `0600`, and URLs are passed over stdin rather than command arguments. The UI never displays a saved URL. This is local file protection, not encryption; treat backups of this directory as private. Removing a source also removes its cache.

The downloader accepts public-network HTTPS endpoints on port 443, validates redirects and TLS certificates, and rejects local/private addresses and embedded login credentials. Each source is limited to 2 MiB and 2,000 occurrences for the viewed year plus adjacent week cells, with bounded worker time and memory. The day list displays up to 100 occurrences and indicates additional ones. Very large or excessively dense calendars show a limit error. Python 3.11+ is required; the pinned pure-Python parser libraries are bundled with the plugin, so there is no extra package installation.

Google OAuth/account selection and event editing are not included. [Integration notes](docs/calendar-integrations.md) describe the remaining options.

### IPC

```text
omarchy-shell island open|close|toggle|controls|system|themes|wallpapers|timers|calendar|weather|settings|status
omarchy-shell notifications probe|toggleDnd|dismissAll
omarchy-shell island-update refresh|clear
```

## Settings

Settings belong to the `gshulga.island` entry in `~/.config/omarchy/shell.json`.

The gear in Overview or `omarchy-shell island settings` opens a separate, resizable settings window. It has five sections: **General** (opening and animations), **Panel** (clock widget builder), **Alerts** (notifications and system events), **Modules** (Calendar, Weather, Media, T3 Code, Herdr, OpenBot, and Agent limits), and **Overview layout**. Changes apply and save immediately. Wide windows show the sections in a sidebar. Escape or the close button dismisses the window. Category tabs stay on one horizontally scrollable row on narrow panels; keyboard focus reveals the selected control. Longer categories scroll internally. Related settings are grouped, and choices move below their labels when space is limited. Overview always remains available so Controls and settings cannot become inaccessible. Disabling Weather also stops weather requests.

To open the settings window floating and centered by default, add this rule to `~/.config/hypr/hyprland.lua` and reopen the window. It matches the English and Russian window titles.

```lua
hl.window_rule({
  name = "omarchy-island-settings",
  match = { initial_class = "^org[.]quickshell$", initial_title = "^(Island settings|Настройки острова)$" },
  float = true,
  center = true,
})
```

| Menu setting | Configuration and default |
|---|---|
| Preview on hover | `hoverPreview: true`; `hoverDelay: 140` ms, range `0`–`1000` |
| Opening page | `openingPage: "overview"`; also `last` (last page during this shell session); a disabled destination falls back to Overview |
| Bar animations | `panelAnimation: true`; controls bar artwork, beacon waves, and bar transitions |
| Interface animations | `animationsEnabled: true`; system reduced motion always takes precedence; embedded system panels retain native Omarchy behavior |
| Cursor effects | `cursorEffectsEnabled: true`; controls hover spotlights, the cursor trail, held spotlight, and click and edge particles under General → Animations |
| Sections | `calendarEnabled`, `weatherEnabled`: both `true`; Overview is always available |
| Track announcements | `trackAlerts: true` |
| Media visualization | `musicVisualization: "visible"`; also `open` (popup only) or `off`; audio analysis stops when no animated visualization is visible |
| Visualization style | `musicVisualizationStyle: "default"` (Shimmer); also `ripple`, `flow`, `embers`, `constellations`, `echo`, `bayer` (Dither print), `printTones`, `asciiInk`, or `engraving`; choose under Modules → Music, applied immediately to the bar and popup |
| Visualization background | `musicVisualizationBackground: "artwork"`; also `aurora`, `tide`, or `plasma`: animated gradients from the live system palette, independently combined with any visualization style |
| Notification style on the stock bar | `notificationStyle: "card"`; `bar` shows the summary in the bar without opening a card |
| T3 Code sessions | `t3Enabled: false`; opt in under Modules → T3 Code to connect to the local T3 server |
| Answer T3 questions from Island | `t3Responses: true`; when disabled, the T3 connection is read-only |
| OpenBot agents | `openbotEnabled: false`; opt in under Modules → OpenBot for read-only local monitoring |
| OpenBot unread counts | `openbotShowUnread: true`; include unread agent messages in Overview summary and bar indicator |
| Legacy indicators | `indicatorDnd`, `indicatorMicrophone`, `indicatorRecording`, `indicatorRemote`, `indicatorNightLight`, `indicatorStayAwake`, `indicatorUpdate`: all `true`; used until a custom `clockLayout` is saved |
| System events | `osdVolume`, `osdBrightness`, `osdKeyboard`, `osdLayout`, `osdMicrophone`, `osdModes`: all `true`; disabled events are suppressed without invoking the native OSD fallback |

Other settings and existing contextual controls:

| Setting | Behavior |
|---|---|
| `format` | Clock format, inherited from the original clock |
| `musicApps` | Optional MPRIS player filter by identity, desktop entry, or D-Bus name (case-insensitive substring); unset or `[]` accepts all sources, including browsers, video players, podcasts, and music apps |
| `notificationDuration` | Notification toast duration; default `5000` ms |
| `radialBraille` | Adaptive spotlight dots; default `true` |
| `calendarWeekStart` | `sunday` or `monday`; `locale` (default) follows the Omarchy locale |
| `weatherEnabled` | Show weather and allow requests; default `true` |
| `weatherUnit` | `metric`, `imperial`, or empty to follow native weather settings, then country/locale |
| `weatherTemperatureUnit` | `celsius`, `fahrenheit`, `kelvin`, or empty to follow `weatherUnit` |
| `weatherRefreshMinutes` | `1`–`120`; `0` follows native weather settings or defaults to 15 minutes |

```bash
omarchy bar set gshulga.island weatherUnit metric
omarchy bar set gshulga.island weatherEnabled false --json
```

Click the weather city to search or choose automatic location; Enter confirms a single match. When several cities match, Enter focuses the list. Activate the city with the matching region to save it, or press Escape to cancel. The editor distinguishes an empty result from a failed lookup and keeps the query for a retry. The location is shared with the native weather widget through `~/.local/state/omarchy/settings/weather.json`. Click the temperature unit, or focus it and press Enter / Space, to cycle °C → °F → K. The calendar gear opens the Calendar section of the settings window, where you can set the first day of the week and manage subscriptions.

Weather uses a summary layout: current temperature and conditions beside a theme-colored braille illustration, followed by feels-like temperature, wind, and humidity. On short screens the page scrolls vertically to the forecast and solar times. The next seven days share one temperature-range scale, with highs above and lows below each bar. In a short popup, scroll or use Page Up / Page Down to read the full forecast. Sunrise and sunset use the selected city's local time; unavailable solar times show a dash. Only the current-condition illustration animates; forecast illustrations remain still, and reduced motion stops animation.

Visualization style controls the dot motion; background controls its colors. Shimmer preserves the original effect. Ripples expand from audio attacks, Flow lights curved streams, Embers retain local heat, Constellations assemble and dissolve groups of stars along slowly turning arcs, and Echo holds fading impressions. Aurora, Tide and Plasma replace the cover colors with flowing system-theme gradients while keeping the dot grid. Dither print uses a fine Bayer grid. A slow band passes through the image, bass fills in the midtones, and the theme ink picks up a little of the cover color. The tint is softer on the bar. Palette print, Tonal ASCII and Contour engraving use the same shader and glyph atlas as Omarchy Ambient. All three are static and release the audio sampler. Both choices save immediately and work together. Reduced motion freezes the field; hiding all visualizations stops audio analysis. If the playback monitor fails, visible visualizations retry automatically with a delay increasing from 1 to 30 seconds; a successful audio frame clears the error. Retries stop while hidden, paused, or reduced motion is active.

### Dictation

Island detects running [Hex](https://github.com/anomalyco/hex), Voxtype and [Superwhisper for Linux](https://superwhisper.com/linux) automatically. The first active source keeps the indicator through transcription. Choose your default dictation app in Omarchy under **Setup → Defaults → Dictation**. Hex detection follows `hex status --json`, independent of shortcuts. Island observes Superwhisper's session D-Bus indicator and requires `python-gobject` for that integration.

The one-line OSD stays on the monitor where dictation began. On a crisp braille grid, two straight, softly lit lines brighten quickly with speech and settle gently after it. The filled wave expands and closes around its center line. A moving highlight marks transcription. Reduced motion uses a static shape for each state and switches immediately. Right-click hides the indicator for the current dictation.

For a single dictation OSD, disable the native overlay through the app you use:

| App | Command |
|---|---|
| Hex | `hex settings set indicator_position hidden` |
| Voxtype | `voxtype config set osd.enabled false` |
| Superwhisper | `superwhisper audio set showRecordingIndicator false` |

### Agent limits

Enable **Overview → Settings → Modules → Agent limits → Agent limits integration**. The integration is off by default and stops its collector when disabled . It bundles the collector from [Agent Limits](https://github.com/grigoryshulga/omarchy-agent-limits); the standalone widget does not need to be installed.

Overview shows **Automatic + pinned** windows by default. A window appears automatically at 20% remaining or less and stays until it exceeds 25% (five points of hysteresis). The warning threshold is configurable. The critical threshold defaults to 5%; its effective value cannot exceed the warning threshold. You can also choose automatic-only or pinned-only mode.

Click the Agent limits heading in the pinned popup to expand the center in place of the other Overview blocks; the back arrow restores them. Choose Compact in the visual editor to hide the heading and make each summary quota row, including its gauge, open the center. Enter or Space activates a focused row. Back or Escape restores its focus. An empty or failed compact summary also offers **Open all limits**. Hover previews remain read-only. Summary quota rows retain their compact layout directly on the popup background: remaining percentage, provider/window name and relative reset countdown above a thin braille gauge. The full Limits view groups windows under provider headings with plan and balance information. Each detailed window shows a larger remaining percentage, an explicit remaining/exhausted label, a braille gauge, a wrapping reset countdown and a textual freshness state. The countdown tooltip exposes the exact localized reset time, also available in the pin button’s accessibility description. Unknown measurement times are never presented as fresh. Providers with local usage only are distinguished from unavailable quotas. The detail list uses the full Overview scroll area. A dot after the remaining percentage marks last-known data. Escape returns to the summary before closing the popup. Summary rows show the remaining percentage, provider and window, and relative reset countdown above a full-width braille gauge. The gauge uses the configured warning and critical thresholds for warning and danger colors. A dot marks cached data, and an unconfirmed reset stays unavailable. Editing controls are in the full center. The pin button there saves a specific provider/window pair; **Edit** beside Back enables inline provider editing and quota pin controls. Drag a provider block to reorder it; an insertion line marks the target and the host scrolls at its edges. Ctrl+Up/Down on a provider’s settings button provides keyboard reordering. The **+** button in the same header opens the remaining catalog providers; choose one to configure and enable it. Back or Escape cancels a drag, closes provider settings/the add picker, or leaves editing before returning to Overview. **Done** hides editing controls. Provider and window delegates retain their identity during refreshes and reordering so focus does not jump. Monochrome SVG provider logos use the live text color in both the list and connection editor. Pins survive restarts and provider disable/re-enable. Hidden or unavailable windows retain their saved identity. Surviving summary rows keep their order and keyboard focus during measurements; an explicitly changed pin order applies when returning from the center. Hover previews show the summary without editing controls. The optional clock indicator is off by default; choose low-quota-only or always show the tightest known window. A dot after its percentage marks last-known data. Click it to open Overview.

The center includes **Limits** and **Usage**. Provider management lives in the Limits edit mode. Usage combines Tokens / Cost with a shared provider filter and Today / 7 days / 30 days selector. A compact total sits above a chart with scale labels, provider segments and exact values in tooltips. Selecting a day or hour filters both the total and model breakdown; clearing it restores the whole period. The headline tooltip exposes the exact total. Provider logos identify the legend; unavailable sources use a compact status row rather than an empty section. Models are ranked within the same selected period and show their share. The collector retains aggregate-only model buckets for the last 30 calendar days and hours of the current day. Older snapshots and sources without attribution show an explicit unattributed remainder, never all-time models under a period filter. Missing hourly coverage and unpriced traffic remain visible. Detail headers stay outside the main scroll area; Usage filters stay above its bounded inner scroll area. Cost is an API-equivalent estimate, not subscription charges or an account-wide bill; mixed unpriced traffic is marked. Balance-only accounts retain currency amounts, and local-only providers do not gain invented quota percentages.

The inline provider editor enables/disables all eleven catalog providers and connects existing credentials through Bitwarden secret **names** and regional endpoints. Claude and Codex use their existing CLI login; OpenAI API and Gemini use local usage logs. The existing Agent Limits connection precedence and custom pricing remain intact.

Configuration is shared at `$XDG_CONFIG_HOME/omarchy/agent-limits.json`; only Island presentation settings and pins belong to the `gshulga.island` shell entry. Aggregate data is shared at `$XDG_STATE_HOME/omarchy/agent-limits/data.json`, with a private directory (`0700`) and file (`0600`). The collector reuses Agent Limits' runtime probe cache and sync lock. Refresh runs every five minutes; manual refresh still respects provider cache TTLs and rate-limit backoff. A failed provider retains its last-known values, explicitly marked; missing data is not zero. An elapsed or provisionally rolled quota window shows **Awaiting confirmed reset** instead of asserting a full allowance. Credentials, prompts, and session text are never written to the aggregate cache or Island notification history.

Presentation keys: `agentLimitsEnabled: false`, `agentLimitsMode: "combined"` (`auto` / `pinned`), `agentLimitsPins: []`, `agentLimitsIndicator: "off"` (`warning` / `always`), `agentLimitsWarning: 20`, and `agentLimitsCritical: 5`. Thresholds describe **remaining**, rather than consumed, percentages.

### T3 Code session cards

Requires a running **local T3 Code server**, a matching local CLI (in T3's version cache or on the shell's `PATH`), and orchestration protocol **2**. Tested against `0.1.9-nightly.20261111.4515`. The bridge uses Python's standard library; Node.js and extra Python packages are not required.

Enable **Overview → Settings → Modules → T3 Code → T3 Code sessions**. Sessions appear in a dedicated **T3 Code** section in **Overview**, above Notifications and History. Click the T3 Code heading or any status counter to open the full session list. The summary shows pending requests, failures, and the two most recently completed threads. A quiet counter shows how many threads are working. Open a completed thread by clicking its title. The heading opens that list in place of the other Overview blocks; Back or Escape restores the summary. Full cards show the title, project, status, and elapsed time, with inline question forms. Permission requests show a preview and an **Open request in T3** action. Sessions are grouped under localized subheadings in the full list, with requests first, followed by failures, completed threads (newest result first), inactive threads, and working threads. Empty groups are hidden; the compact summary and hover preview omit subheadings. Hover previews show one request, failure, or recent result in that order. The T3 page fits the visible cards and scrolls when it reaches the available height; returning to the summary preserves drafts. Project icons from the API support emoji, monograms, and bundled Lucide geometry, with a folder fallback. Named project colors retain the T3 palette with light/dark variants; icons without a color use the live theme accent. Status icons occupy a fixed-width slot aligned with the session title, so status changes do not shift titles or project icons. Failed sessions show a full-size red circle-cross icon. Status labels and icons use the live Omarchy blue (working), green (completed), yellow (input needed), and red (failed) palette roles, with readability adjustment. Named colors fall back to ANSI color1–4 and then native theme roles. The bar shows a request icon and count, an error icon and count, or a checkmark and count for completed threads, in that order of priority. Click it to open the full T3 list. Hover previews are read-only; pin the popup to answer. New requests, failures, and completions show a single thread card for four seconds on the focused monitor without taking keyboard focus. The toast has no extra outer container or section heading; its own border and translucent background follow the system popup theme, and a brief braille pulse originates at its status icon. Starting work, updating metadata, and connecting or reconnecting stay quiet. DND, an open Island panel, and notification toasts suppress these popups. Simultaneous changes prioritize input requests and failures.

- Options use equal-width columns with complete, wrapping labels and descriptions; narrow cards use one column. Choose a single option, select several when permitted, or expand **Custom answer**. The send button shares the custom-answer row instead of taking its own row. Complete required questions, then choose **Send answer**. Tab / Shift+Tab navigates the form; typing and caret keys stay in the text field.
- Session updates preserve drafts, focus, and card order within each status group. A replacement question resets its draft. Questions answered in another T3 client disappear after synchronization.
- The chevron expands the latest message or request context. Click the session title to open T3 directly in the desktop app using `t3code://threads/<environment>/<thread>`. T3 must be registered as the system handler for `t3code` links and have access to the environment.
- Permission approvals, secrets/authentication, non-resumable requests, and forms outside the supported bounds are handled in T3. Island never interprets request text as a command.
- Braille spinners advance in discrete frames and stop on hidden pages, outside the visible list, and when reduced motion is enabled.
- When T3 is disconnected or has no sessions, its entire section is hidden. Drafts stay in memory for reconnection, and responses remain disabled while disconnected. If no result arrives within 20 seconds, the card marks the send as unconfirmed instead of waiting indefinitely. An unconfirmed send is never retried automatically; check it in T3. Reconnection is automatic.
- Up to 30 top-level sessions are shown, prioritizing pending requests, failures, and completed results across local and linked environments. Recently finished sessions remain for 30 minutes. Archived, explicitly settled, and child-agent threads are excluded. Overview hosts the cards.

Activity popups are suppressed while a T3 Code desktop window is focused. Focusing T3 Code also closes an existing activity popup. Session cards and the bar indicator keep updating; suppressed popups are not replayed when focus moves elsewhere.

Discovery reads `$T3CODE_HOME/userdata/server-runtime.json`, defaulting to `~/.t3/userdata/server-runtime.json`. `T3CODE_HOME`, if set, must be available in the Omarchy shell environment. Only literal loopback HTTP origins are accepted. Sessions from **Linked environments** are also included automatically when that T3 feature is enabled. Island reads them through the local MCP gateway, so T3 manages remote routing and enforces each link's access; Island never reads peer credentials or connects directly to remote URLs. SSH and T3 Connect connections saved only in the desktop app are not discovered.

Linked environments refresh in the background, with a ten-second pause between polling cycles. Slow sources can lengthen a cycle without blocking local updates. Monitoring is bounded to eight linked environments, up to 500 projects and 500 threads per source, and 30 eligible session details per source. The existing 30-card limit and request/working priorities apply across local and remote sessions together. Unavailable sources lose their stale cards; initial and recovered source snapshots stay quiet. Each remote card opens its own environment in T3. Remote pending requests contribute to the attention counter and are answered in T3; inline answers remain available for local questions.

At every connection, Island reads the server version and first checks `$T3CODE_HOME/runtime/versions/<serverVersion>/t3`. Cached executables must be owned by the current user, must not be group/other-writable, and must not resolve outside that exact cache path. Island verifies `--version` before use. If the cache is missing or unusable, it checks `t3` on the shell's `PATH`; this must report the same version as the server before Island requests credentials. CLI selection is repeated after reconnects, and token revocation uses the CLI selected for that connection. Island does not download runtimes, migrate the database, or restart the server automatically.

**Settings → Modules → T3 Code** shows connection status even when the Overview section is hidden, with a **Details** disclosure for the failure reason and stage, server and CLI versions, selected CLI path, and last successful connection time. **Reconnect** retries without changing settings; unanswered drafts remain in memory. CLI timeouts, missing or mismatched versions, and database ownership errors have distinct messages. Repeated identical failures produce one structured diagnostic in the Quickshell log until the failure changes or a connection succeeds. Diagnostics contain fixed error codes and CLI metadata, never raw command output, credentials, or session text.

When enabled, the bridge uses `t3 auth session issue` to obtain a one-hour token with `orchestration:read` and, if answers are enabled, `orchestration:operate`. The latter is T3's general orchestration permission; Island exposes only validated answers to pending questions. A separate one-hour `mcp-client` token with only `orchestration:read` reads Linked environments through the local MCP gateway. Tokens are held in memory, rotated before expiry, and revoked on normal disconnect or shutdown. Turning off the integration stops the bridge. Session text and drafts are never added to notification history or written to disk by Island.

The integration follows T3's client protocol, rather than a version-independent SDK. Unsupported protocol versions show an error and do not obtain a token. See the upstream [HTTP contract](https://github.com/pingdotgg/t3code/blob/d2c25950b4d9183ea342d5d5fc14c326b9e0172a/packages/contracts/src/environmentHttp.ts) and [orchestration contract](https://github.com/pingdotgg/t3code/blob/d2c25950b4d9183ea342d5d5fc14c326b9e0172a/packages/contracts/src/orchestrationV2.ts).

### Herdr sessions

Enable **Overview → Settings → Modules → Herdr → Herdr sessions** (`herdrEnabled: false` by default). Island polls running local Herdr sessions every five seconds and shows each recognized agent's name, pane, source and lifecycle state. Cards share T3's compact summary and full detail layout: a fixed status-icon slot, bold elided title, and a source/status metadata row in details and activity toasts. Working agents use the same braille spinner, blocked agents a question icon, and completed agents a checkmark. Spinners stop when hidden, outside the viewport, or reduced motion is enabled. Polling and switching between summary and details retain card instances and keyboard focus. The heading or a compact card opens the full list. Each source shows up to three agents, with those waiting for input first. The clock indicator counts agents needing input, or working agents when none need input. It opens Overview.

**Monitor saved SSH machines** (`herdrRemote: false`) also polls enabled profiles from `herdr machine list --json`. This requires a local CLI and remote server supporting `--machine`; older installations can still use local monitoring. Configure machines and complete SSH authentication in Herdr first. Island never installs or starts servers, prompts for credentials, reads terminal contents, or sends input to agents. Each source is queried independently with a six-second timeout and up to eight concurrent requests. Slow sources can lengthen the refresh cycle; unavailable sources are shown explicitly and their stale agents are removed. Monitoring is limited to 32 local sessions and 32 saved machines, with 256 agents per source.

A transition to blocked, done, or working → idle shows a four-second activity card on the focused monitor. Initial snapshots, reconnections, unknown states and metadata-only updates are quiet. DND, open Island panels and notification toasts suppress activity cards. Session metadata stays in memory and is never added to notification history. Disabling the module stops its polling and clears its state. Hover previews remain read-only; use Herdr to answer or control an agent.

The collector follows the upstream [Herdr CLI contract](https://github.com/herdrdev/herdr/blob/ee5bfb5041bb3e4a49d591c72308aae3c81ecdde/docs/next/website/src/content/docs/cli-reference.mdx), using argument arrays and explicit source selectors. CLI fixture tests cover both local and remote routing without contacting live sessions.

### OpenBot agents

Enable **Overview → Settings → Modules → OpenBot → OpenBot agents** (`openbotEnabled: false` by default). Island polls OpenBot's local SQLite projection database (`~/.config/OpenBot/openbot.db`, or `$XDG_CONFIG_HOME/OpenBot`) in strict read-only mode every five seconds and reads `openbot-run-marker-v1.json` for app status and version. Message bodies, prompts, routine instructions, and credentials are never read or persisted.

Overview shows status counters (awaiting attention, failed, working, unread) and up to three prioritized agent or workflow cards. Clicking the heading or any card opens the grouped detail view (Needs attention, Failed, Working, Recent & unread, Idle); activating an item in details opens OpenBot via `openbot://`. The clock indicator prioritizes attention, failures, active work (with a braille spinner), and unread counts (`openbotShowUnread: true` by default). Agents waiting for input and workflows awaiting approval also appear in **Now**. Transitions to attention, failure, or working → done show a four-second activity toast on the focused monitor, suppressed while DND is active or the OpenBot window is focused. Disabling the module stops polling and clears all state.

### Optional Hyprland blur

Copy the included [layer rule](hyprland/island.lua):

```bash
cp ~/.config/omarchy/plugins/gshulga.island/hyprland/island.lua ~/.config/hypr/omarchy-island.lua
```

Add this outside managed blocks in `~/.config/hypr/looknfeel.lua`:

```lua
require("hypr.omarchy-island")
```

Apply with `hyprctl reload` and check `hyprctl configerrors`. All detached Island popups, including T3 activity, notifications, Now Playing and dictation, share this layer namespace. Blur strength follows Hyprland's `decoration.blur` settings. Popup transparency follows `[popups] background-alpha` in the theme or `~/.config/omarchy/shell.toml`; at `1.0`, the background is opaque and blur is not visible.

## Data and privacy

- Notification history, mute, and DND state live in `~/.local/state/omarchy/island/notifications.json`, limited to 100 notifications and 24 hours. Downloads independently stores up to 30 completed items for 30 minutes in `downloads.json` in the same directory. Directory permissions are `0700`; file permissions are `0600`.
- Each module imports its own data from the old `state.json` once, when its new store is absent. After a successful save, migration removes that module's legacy fields; the file disappears when no pending data remains. Unmigrated history and downloads still expire under their retention limits. Clearing a new store does not import old entries again; a corrupt new store recovers empty.
- Expired notifications enter history; sender withdrawal removes them from both lists while Island retains the sender reference. After restart, saved entries are history only. Transient notifications are not saved.
- Verification-code notifications are redacted before persistence. Copied codes use a sensitive clipboard selection and are cleared after one minute unless the clipboard has changed.
- Playback audio is read through `parec` and processed in memory without saving PCM. For dictation, Island uses Voxtype's audio bridge or Superwhisper's D-Bus meter. For Hex and for Superwhisper with its overlay hidden, Island measures the peaks of the PipeWire input routed to that app while Island's recording animation is visible. Island saves neither dictation audio nor recognized text.
- T3 integration is off by default. When enabled, session data, draft answers, and the scoped access token stay in memory. Opening a session uses T3's desktop deep link. See [T3 Code session cards](#t3-code-session-cards) for permissions and lifecycle.
- Weather requests begin on first opening or hovering, with no requests beforehand. Automatic location uses `geo.omarchy.org`; search and forecasts use [Open-Meteo](https://open-meteo.com/). Requests use HTTPS, timeouts, and response limits. On failure, the last forecast remains marked stale; the cache is `~/.local/state/omarchy/island/weather.json`.

## Design system

Island uses one live design system across Overview, notifications, downloads, T3, media, Calendar, Weather, Controls and settings. [Design specification](design/DESIGN.md) documents typography, spacing, surfaces, color sources, interaction states and component APIs.

The [UI/UX audit](docs/ui-ux-audit.md) records verified interaction and accessibility findings with acceptance checks.

Module authors can use the **[public UI SDK 1.0](docs/ui-sdk.md)**: live read-only design tokens, styled components, host click feedback and motion policy. Start with the [copyable module template](templates/module/README.md) or run `bin/design-gallery --sdk` for the [component example](examples/ui-sdk/Components.qml). The SDK documents the supported API separately from internal implementation details.

Run `bin/design-gallery --patterns --language ru` for interactive ListRow, DataState and FormField examples alongside the existing controls. The playground includes data states, validation, selection, themes, larger text, square corners and reduced motion; `--capture-dir` exports the state matrix from real QML. These components are also used in Calendar Sources and Agent Limits.

- `plugin/DesignTokens.js` holds primitives and contrast calculations; `plugin/Design.qml` maps them to live Omarchy `Color` and `Style` values.
- `PlainText` uses named roles (`caption`, `label`, `body`, `title`, `section`, `page`, `metric`, `hero`, `bar`). Buttons, choices, inputs and surfaces share geometry and focus treatment. System scaling and square corners remain supported.
- Popup frame width follows Hyprland `general:border_size` in layout pixels, including `0` to hide the frame, and updates on config reload. Theme popup colors, alpha and gradients are preserved; `[popups] border-width` and per-side width overrides are ignored. If Hyprland is unavailable, Island retains the last known width (initially 2 px).
- Container corners follow Hyprland `decoration:rounding` and `decoration:rounding_power`, refreshed on config reload. Power `2` uses circular corners; `4` uses a squircle. The contour radius follows Hyprland’s perceived-roundness normalization (`rounding × rounding_power / 2`), then is capped at half the container dimensions. Zero radius stays square, and unavailable power defaults to `2`. Buttons and native system controls retain Omarchy geometry.
- Sections use spacing and typography instead of decorative dividers. Data cards have opaque, quiet surfaces; artwork stays behind them. Theme colors are corrected only when necessary for legibility.
- Native system panels receive the same typography and adapted controls in the generated cache. Their device logic, keyboard behavior and installed source files are preserved.

Open the isolated, interactive **native QML gallery** without installing or restarting Island:

```bash
bin/design-gallery
```

It supports system/dark/light/monochrome palettes, larger text, square corners, reduced motion and narrow question cards. The sample T3 form uses a local stub and sends nothing to T3. Preview settings affect only the gallery process. For offscreen screenshots:

```bash
bin/design-gallery --capture-dir /tmp/island-design
```

## Development

Sources live in `plugin/`. Register new top-level QML types in `plugin/qmldir`, which also declares the shared Preferences singleton. The root `manifest.json` serves the native plugin manager; `plugin/manifest.json` serves legacy flat installations. Keep shared metadata consistent and preserve their different entry point paths.

Built-in features and integrations are registered in `plugin/ModuleCatalog.mjs`. Each module contributes its state, settings and views; shared hosts own Overview navigation, indicators and existing popup pages. See [the module contract and test harness](docs/modules.md) and [the glossary](GLOSSARY.md). New registrations take effect after a shell restart.

After editing fragment shaders, run `bin/build-shaders` with Qt `qsb` installed. Include the generated vertex shaders and `.qsb` files in the change.

### Verification

```bash
bin/test
```

The suite covers JS models, module registration and lifecycle, redaction and URL policy, notification and weather services, installation, and QML interactions. It requires Node.js 22.12 or newer, Python, `dbus-run-session`, `qs`, and Omarchy shell modules at `/usr/share/omarchy/shell`. The Superwhisper fixture uses `python-gobject`. Native accessibility checks also use a C++ compiler, `pkg-config`, Qt 6 development headers and `moc`.

`bin/test` runs through `bin/test-session`: disposable HOME, temporary files and runtime directory, a private D-Bus session, and offscreen Qt rendering. Desktop display/IPC variables are not inherited. Python checks also enter this session when invoked directly. The runner cleans up its process group and temporary files on exit. This separates tests from the desktop; it is not a filesystem or network security sandbox.

Wayland checks automatically start a private headless Sway compositor (requires `sway`, with its pixman renderer). If it cannot start, checks fail without connecting to the user's compositor. For an explicit session command:

```bash
bin/test-session -- python3 tests/overview.py
bin/test-session --wayland -- python3 tests/keyboard.py
```

The same commands are intended for CI images containing the dependencies above; a CI workflow/image is not included yet. See [test isolation and module requirements](docs/test-isolation.md).

The [test audit](docs/test-audit.md) records removed implementation checks and their behavioral replacements. QML runners share `tests/qml_result.py`: success requires a zero exit status, the complete scenario marker, and no failure, timeout, or QML runtime diagnostics on either output stream. Test public results, focus, drafts, rendered content and external actions; avoid assertions about source spelling, private timers, delegate identity or the sequence of internal helper calls. Await observable asynchronous results with a deadline; retain bounded observation periods for assertions that no event occurs.

Additional checks for the affected feature:

```bash
python3 tests/live-notifications.py --live-session # Explicitly changes the running Island instance
python3 tests/popup-motion.py              # Wayland popup geometry and animation
python3 tests/hover.py                     # Offscreen clock hover, dismissal and re-entry
python3 tests/panel-layout.py              # Wayland panel orientation, edge slots, indicators and compact OSD
bin/test-session --wayland -- python3 tests/native-install.py # Standalone panel placement, settings and popup
python3 tests/popup-theme.py               # Wayland popup alpha/borders; no windows opened or input sent
python3 tests/clock-layout.py              # Offscreen clock builder, dragging, focus and indicator lifecycle
python3 tests/settings.py                  # Wayland settings, persistence and presentation with a fake shell
python3 tests/agent-limits-qml.py          # Isolated limits collector, pins, focus, center and failure policy
python3 tests/modules.py                   # Shared fake host, registration, navigation and collector lifecycle
python3 tests/module-storage.py            # Independent stores, legacy migration, restart and private permissions
python3 tests/t3-bridge.py                 # QML → real bridge → fake HTTP/WebSocket server; no live T3 changes
python3 tests/herdr-qml.py                 # Offscreen Herdr views and disabled-state cleanup
python3 tests/herdr-collector.py           # Local/remote CLI fixtures; no live sessions
python3 tests/openbot-qml.py               # Offscreen OpenBot views, focus, spinner and cleanup
python3 tests/openbot-collector.py         # Read-only SQLite fixture; no live OpenBot access
python3 tests/t3-qml.py                    # Offscreen forms, keyboard, drafts and connection state
python3 tests/controls-adapter.py          # Panel generation, cache refresh, source integrity
python3 tests/calendar-reminders.py        # Native reminder CLI fixture, calendar forms and year navigation
python3 tests/calendar-ics.py              # ICS recurrence, DST, network policy, private cache and failures
python3 tests/calendar-subscriptions.py    # QML subscription form → helper → real parser/storage (HTTP fixture)
bin/vendor-calendars                      # Verify bundled calendar dependency hashes and licenses
python3 tests/keyboard.py                  # Keyboard input and focus
QT_QPA_PLATFORM=offscreen python3 tests/keyboard.py # Keyboard checks without Wayland focus
python3 tests/indicators.py                # Wayland indicators and native OSD
ISLAND_T3_ONLY=1 python3 tests/indicators.py # T3 count, spinner, reduced motion and clock alignment
python3 tests/dictation.py                 # Dictation states and reduced motion
ISLAND_TEST_GPU=1 python3 tests/dictation.py # Dictation with GPU shaders
python3 tests/audio-recovery.py            # Private MPRIS, audio recovery, backoff and suspended retries
python3 tests/music-visualization.py       # Offscreen style/background combinations and audio-consumer lifecycle
python3 tests/artwork-render.py            # GPU artwork frames, styles, backgrounds and reduced motion
ISLAND_SPOTLIGHT_ONLY=1 python3 tests/artwork-render.py # Braille bloom, edge entry, hold and click particles
python3 tests/music-shader.py              # Surfaceless EGL: visible constellation motion in popup and bar
python3 tests/performance.py               # QML timings, delegate reuse, focus and inactive-page work
ISLAND_TEST_GPU=1 python3 tests/weather-summary.py # Weather GPU, themes, layout and reduced motion
```

Read scripts before running them. Only the explicit `--live-session` notification check intentionally uses the desktop. Artwork rendering requires OpenGL 3.3, a C++ compiler, and Qt6Gui. The separate `music-shader.py` check renders the fragment shader through surfaceless EGL without a window or X server; it requires PyOpenGL and an EGL driver supporting OpenGL 4.4. It verifies visible changes in dot brightness, including silent audio, rather than accepting any unequal pixels as motion. GPU checks need a separately provisioned virtual graphics environment; the default offscreen session does not provide an X server or hardware-GPU validation. Headless Sway support still needs verification on a machine with Sway installed.

The [performance audit](docs/performance-audit.md) records measured bottlenecks and verification. Compare committed sources with `python3 tests/performance.py --baseline-ref <commit>` and the working tree with `--measure-only`; both use an isolated offscreen process. These timings measure synchronous QML work rather than GPU frame time.

## License

[MIT](LICENSE). Notification handling is adapted from Omarchy / [Omapager](https://github.com/omacom/omapager). See [THIRD_PARTY.md](plugin/THIRD_PARTY.md) for attribution and component licenses.
