# Hot Corner Overview

Push the pointer into a screen corner to see every window as a floating card
over your live, blurred desktop. Each display shows its own windows, grouped by
app. Push into the corner again to put it away. An
[Omarchy](https://omarchy.org) shell plugin.

![Hot Corner Overview: everything open, one flick away](preview.png)

![The overview: window cards grouped by app, a search field above, the workspace strip below and the bar on top](docs/overview.png)

## Features

**Finding windows**

- **Every window**, including minimized and scratchpad ones.
- **Per display.** The corner can be on every display or just one.
- **Grouped by app**, with the window you used last marked and preselected.
- **Type to search** by app, title, workspace or "minimized".
- **Live previews.** Videos and animations keep playing, in the cards and in the
  strip, even for windows on other workspaces.

**Arranging them**

- **Workspace strip** showing each workspace in miniature, with its windows
  where they really are. Click one to go there.
- **Drag a window** onto a workspace, or across to another display.
- **Drag a workspace** from the strip to another display. It takes the next free
  number there, following Omarchy's workspaces per display.
- **Close** a window from its card, or with a middle click.

**Looks**

- **One live blur**, drawn by Hyprland from what is really on screen. Nothing is
  copied or captured for the background.
- **Bar stays visible** and usable, over that same blur. The **dock** is kept
  clear too, and the workspace strip sits above it.
- **Hide windows** to blur only your wallpaper. Animated wallpapers keep moving.
- **Follows your theme**, with adjustable brightness, tint, card size and corner
  rounding.
- **Instant.** No compositor fade, and the corner is ready again as soon as you
  leave it.
- **Reduced motion** switch, and no drifting when Omarchy animations are off.

## Install

    omarchy plugin add https://github.com/addaui/omarchy-hot-corner-overview --enable

Then push the pointer into the top left corner.

### Hyprland blur

Hyprland draws the blur, and Omarchy ships with it off. If it is off when you
open the overview, the plugin asks once:

> **Turn on Hyprland blur?** [Turn on] [No thanks]

- **Turn on** switches it on, and the plugin sets it again whenever Hyprland
  reloads its config. Turning **Blur** off in the settings later turns it off
  again. It also blurs behind your own see-through windows.
- **No thanks** turns the plugin's **Blur** setting off, so it does not ask
  again; the overview is then just tinted.

The Glassy windows, bar and dock toggles turn Hyprland blur on as well, and so
does this in `~/.config/hypr/looknfeel.lua`. `size` and `passes` set how strong
the blur is, here and everywhere else:

    hl.config({ decoration = { blur = { enabled = true, size = 4, passes = 2 } } })

Update or remove it with:

    omarchy plugin update addaui.overview
    omarchy plugin remove addaui.overview

## Requirements

Omarchy 4.6 or later. No extra packages: it uses the Hyprland and Quickshell
that Omarchy ships. Tested on Omarchy 4.6.0, Hyprland 0.57.2 and Quickshell
0.3.2.

## Use

| Action                              | Result                                     |
|-------------------------------------|--------------------------------------------|
| Push into the corner                | Open, and again to close                   |
| Click a card                        | Switch to that window                      |
| Type                                | Search                                     |
| Arrows, Tab, Enter                  | Move between windows, between apps, switch |
| Rest the pointer on a card          | Show its title and workspace               |
| Drag a card                         | Move it to a workspace or another display  |
| Click a workspace in the strip      | Go to it                                   |
| Drag a workspace from the strip     | Move it to another display                 |
| Hover a card, then the cross        | Close the window                           |
| Middle click a card                 | Close the window                           |
| Escape, background click, or corner | Leave (Escape clears a search first)       |

To open it from a key binding or a script:

    omarchy-shell addaui.overview toggle

`open`, `close` and `settings` work the same way.

## Settings

Open them from the gear in the bottom right corner of the overview, or with
`omarchy-shell addaui.overview settings`. Changes show as you make them.

- **Basic:** display, corner, what picking a window does, card size, bar,
  workspace strip, blur, hide windows (shown while blur is on), tint and reduced
  motion.
- **Advanced:** trigger delay, hot area size, fullscreen apps, space under the
  workspace strip, corner rounding, brightness and floating motion.

| Basic | Advanced |
|---|---|
| ![The basic settings beside the overview](docs/settings.png) | ![The advanced settings beside the overview](docs/settings-advanced.png) |

They are saved in this plugin's entry under `plugins` in
`~/.config/omarchy/shell.json`, which you can also edit by hand:

| Key             | Default      | Meaning                                                                 |
|-----------------|--------------|-------------------------------------------------------------------------|
| `corner`        | `"top-left"` | `top-left`, `top-right`, `bottom-left`, `bottom-right`; prefix a display name (`DP-1.top-left`, see `hyprctl monitors`) to use only that one |
| `delay`         | `120`        | Milliseconds the pointer must rest in the corner, 0 to 2000             |
| `size`          | `4`          | Size of the hot area in pixels, 1 to 40                                 |
| `fullscreen`    | `false`      | Whether the corner works over a fullscreen window                       |
| `action`        | `"focus"`    | `focus` switches to the window; `maximize` also maximizes it            |
| `cardSize`      | `0.42`       | Largest card height as a share of the screen, 0.2 to 0.7                |
| `radius`        | `-1`         | Corner rounding in pixels, 0 to 32; -1 follows the theme                |
| `strip`         | `true`       | Whether the workspace strip is always shown (it still appears when you drag) |
| `belowBar`      | `true`       | Leaves the bar visible, except over a fullscreen window                  |
| `stripGap`      | `40`         | Pixels between the workspace strip and the screen edge, or the dock when one is out, 0 to 300 |
| `blur`          | `true`       | Whether Hyprland blurs what is behind the overview                       |
| `hideWindows`   | `false`      | With `blur`, shows the wallpaper alone rather than the windows on screen |
| `hyprBlur`      | `false`      | Set when you agree to the plugin turning Hyprland blur on; turning `blur` off clears it |
| `brightness`    | `0`          | Background brightness, -0.5 to 0.5                                      |
| `dim`           | `0.35`       | Theme color tint over the background, 0 to 1                            |
| `float`         | `true`       | Whether the cards drift gently                                          |
| `reducedMotion` | `false`      | Turns off drifting and every transition                                 |

## Resource use

Measured on 1.0.0 with default settings, on a Ryzen 5 5600X (12 threads) with an
RTX 2080, two 1920×1080 displays at 120 Hz and 8 open windows, one of them
animating. Figures are differences, averaged over two runs of 20 seconds each.
CPU is given as a share of **one** core.

| State                          | Shell CPU    | Shell memory | GPU memory | Hyprland CPU | Whole-GPU load and power |
|--------------------------------|--------------|--------------|------------|--------------|--------------------------|
| Installed, overview closed     | no change    | +24 MB       | no change  | no change    | no change                |
| Overview open, cards drifting  | about +43%   | +83 MB       | +106 MB    | +27%         | +27 points, +21 W        |
| Overview open, reduced motion  | about +38%   | +85 MB       | +108 MB    | +27%         | +28 points, +22 W        |

- "Closed" is compared with the shell without the plugin; "open" is compared with
  "closed".
- Most of the open cost is the **live previews and the live blur**, so turning
  off motion saves little. It ends when you close the overview.

Your numbers will differ with resolution, refresh rate, window count and how
much the windows are changing.

## Privacy

No network access. It reads the window list from Hyprland, draws previews on
screen only, and writes nothing except its own settings entry in `shell.json`.
It runs two commands: `hyprctl getoption`, to see whether Hyprland's blur is on,
and `hyprctl eval`, to change Hyprland, for three things:

- A Hyprland layer rule that blurs behind the overview, places it under the bar
  and stops the compositor fading it. It matches only the overview, lasts until
  Hyprland reloads (when it is set again), and edits no file.
- Turning Hyprland blur on, only after you agree, and off again if you turn
  **Blur** off.
- Moving a workspace you drag to another display, followed by Omarchy's own
  step that renumbers workspaces per display.

## Known limitations

- Lists windows, not the tabs inside them.
- English only. Translations are welcome as `i18n/<language>.json`.
- The workspace strip shows each display's own numbered workspaces; scratchpad
  and minimized windows appear as cards only.
- The blur needs Hyprland blur on (see above), and its strength is Hyprland's.
- A dock that is set to hide until the pointer reaches its edge is not
  accounted for; the strip may sit behind it for a moment while it is out.
- Tested with a dark theme on two NVIDIA-driven displays. Reports from light
  themes, single displays, other GPUs and display scaling are welcome.

## Development

    git clone https://github.com/addaui/omarchy-hot-corner-overview
    cd omarchy-hot-corner-overview
    ln -s "$PWD" ~/.config/omarchy/plugins/addaui.overview
    omarchy plugin enable addaui.overview
    omarchy restart shell          # after each change to the code

    omarchy plugin validate .
    node --test tests/*.test.js    # needs Node.js

| Path                    | Holds                                    |
|-------------------------|------------------------------------------|
| `Service.qml`           | Hot corners, window list, window actions |
| `ui/`                   | The overlay, cards, strip and settings   |
| `lib/OverviewModel.js`  | Settings, grouping, layout and search    |
| `i18n/`                 | Strings                                  |
| `tests/`                | Tests for the model                      |

## License

[MIT](LICENSE)
