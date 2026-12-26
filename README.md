# Omarchy Mouse Lab

![Mouse Lab showing the three assignable buttons on a G PRO Wireless](docs/images/assignments-en.png)

[简体中文](README.zh-CN.md) · [Releases](https://github.com/ZhaoPuEE/omarchy-mouse-lab/releases) · [Test evidence](research/evidence.md)

**Switch mice and keep your shortcuts on Omarchy Linux.** Mouse Lab is a small Qt 6 editor for Hyprland. Share button mappings, macros, desktop speed stages and scrolling across models. Each mouse keeps its own sensor baseline.

Close the window when you're done. Hyprland runs the saved mappings, including macros, without a separate Mouse Lab daemon. Settings stay on this computer. The app never writes to onboard memory.

## Try it

The first public preview targets **Omarchy 4.5 with Hyprland 0.56 and the Lua configuration**. The setup script expects the standard Omarchy loader. It backs up affected files under `~/.local/state/omarchy-mouse-lab/backups/` and checks for configuration errors after reloading Hyprland.

Run these commands as your regular user inside Omarchy. Choose one installation method.

**Prebuilt package for x86_64.** Download the package and `SHA256SUMS` together from [v0.1.1](https://github.com/ZhaoPuEE/omarchy-mouse-lab/releases/tag/v0.1.1), then run the following in the download directory.

```sh
sha256sum -c SHA256SUMS
sudo pacman -U ./omarchy-mouse-lab-0.1.1-1-x86_64.pkg.tar.zst
omarchy-mouse-lab-setup install
omarchy-mouse-lab bar show
omarchy-mouse-lab
```

**Arch package from a checkout**

```sh
sudo pacman -S --needed base-devel git qt6-base qt6-declarative qt6-svg qt6-wayland lua python
git clone https://github.com/ZhaoPuEE/omarchy-mouse-lab.git
cd omarchy-mouse-lab
bin/install
omarchy-mouse-lab
```

**User-only install** from the same checkout with the same build dependencies

```sh
bin/install-user
omarchy-mouse-lab
```

This puts the launcher and tools under `~/.local`. Make sure `~/.local/bin` is on your desktop session's PATH. To preview the editor without changing desktop settings, run `bin/build` followed by `build/omarchy-mouse-lab demo`. Screenshots here use the built-in sample profiles.

## Appearance

Open the gear in the top right and select **System**, **Light** or **Dark**. System follows Omarchy as the desktop theme changes. A fixed choice takes effect immediately and survives restarts. Mouse Lab keeps this preference in `~/.config/omarchy-mouse-lab/appearance`, separate from mouse profiles. The accent adapts for contrast in either mode.

![Light mode with the Catppuccin Latte desktop palette](docs/images/light-en.png)

## Set up a second mouse

1. Select the first mouse at the top. Click a dot or its label. Choose a preset, press a key combination, or build one with the modifier buttons. New installations start with native button behavior.
2. Open **Sensitivity**. Enter the current hardware DPI if no sensor reading is available. Select a colored stage to enable linear speed. Edit the large number to change that stage.
3. Open the profile menu at the bottom and choose **Share these settings**. Select another mouse, enter its own baseline, then choose **Use shared settings**. Future edits affect every linked mouse. **Keep a separate copy** detaches a mouse at its current values.
4. On **Wheel**, adjust speed and direction. Test scrolling in the numbered strip. Optionally flip the direction while a HopToDesk window has focus.

| Assignments | Sensitivity | Wheel |
| --- | --- | --- |
| [![Shortcut picker](docs/images/shortcuts-en.png)](docs/images/shortcuts-en.png) | [![Colored speed stages](docs/images/sensitivity-en.png)](docs/images/sensitivity-en.png) | [![Wheel preview](docs/images/wheel-en.png)](docs/images/wheel-en.png) |

### Keys and macros

- **G5 / Forward**, **G4 / Back** and **G3 / Middle click** correspond to standard mouse buttons 276, 275 and 274. On other mice, the picture is illustrative.
- Pick a single key, F1–F12, media key or chord. Omarchy shortcuts such as Super+C and Super+V can use the active desktop's registered actions. Use the picker for shortcuts the compositor intercepts. A hardware Fn key can only be captured when the keyboard exposes a supported key event.
- In **Macros**, name a sequence, record or add steps, adjust delays and choose **Save & assign**. Saved macros can be edited or deleted. A macro plays once with up to 100 keystrokes and 65–10000 ms between steps. Input goes to the focused window. Avoid recording secrets or changing focus during playback.
- **Space** switches mice, **Ctrl+Z** undoes an edit, **Ctrl+Shift+Z** redoes it, **?** shows shortcuts and **Q** exits. Undo history lasts for the current session.

### What the DPI number means

Linear mode uses a Hyprland desktop gain of `target / sensor baseline`. A target of 600 with an 800 DPI baseline requests 0.75× speed. Choose one to five stages, each adjustable from 50 to 50000. The supported ratio is 0.05× to 10× for every linked mouse. Adaptive mode restores the adaptive curve.

The baseline defaults to 800 when unknown. Recheck it if you use a hardware DPI button. This changes desktop pointer movement only. Raw-input games and other computers may feel different. Physical travel across models still needs [measurement](research/gain.md).

## Compatibility

| Mouse | Current evidence |
| --- | --- |
| Logitech G PRO Wireless | 2.4 GHz detection, battery and configuration loading checked on Omarchy 4.5.0-3 with Hyprland 0.56.2. A live DPI read was unavailable during this check. |
| Logitech G304 X | Dedicated layout and profile migration tested. 2.4 GHz button behavior awaits physical verification. |
| MCHOSE A7 Pro | Dedicated layout and profile migration tested. Bluetooth and receiver behavior await physical verification. |
| Other USB and Bluetooth mice | Experimental. Requires a matching Linux relative pointer and a Hyprland device name. Cable and receiver may both appear as USB. |

The app groups identical devices by model. Two copies of the same model cannot be configured independently. A new transport can expose a different name. Open the app once after switching connections to check the selection. No pairing service or custom kernel driver is installed. Existing Linux drivers must already expose the mouse. Optional Logitech HID++ sensor queries are limited to recognized devices with existing access. No broad USB permissions are requested.

## Management

```sh
omarchy-mouse-lab devices --json
omarchy-mouse-lab check --json
omarchy-mouse-lab bar show
omarchy-mouse-lab bar hide
OML_LANGUAGE=zh-CN omarchy-mouse-lab
```

The optional Omarchy Shell icon opens the editor on left click and hides itself on right click. The editor can restore it. UI language follows Omarchy with English fallback and Simplified Chinese support. A local `~/.config/omarchy-mouse-lab/language` file can override the desktop language.

- `~/.config/omarchy-mouse-lab/lab.json` holds editable local profiles. `lab.lua` is generated from them. The initial setup imports the previous three-mouse prototype's profiles when present.
- `~/.config/hypr/oml*.lua` and marked entries in `hyprland.lua` load the runtime. A legacy installation reuses its existing submap hooks. Old system key remaps remain the responsibility of that installation.
- If setup reports a nonstandard Lua layout, inspect [the installer](bin/omarchy-mouse-lab-setup) and your existing `hyprland.lua`. Run `hyprctl configerrors` to diagnose configuration errors. A custom compositor or submap may intercept shortcuts.
- Run `omarchy-mouse-lab-setup remove` **before** removing the installed files. For package installs, follow with `sudo pacman -R omarchy-mouse-lab`. For a user install, remove the two Mouse Lab executables under `~/.local/bin`, its desktop file, icon, license and integration files under `~/.local/share`. Profiles and backups are retained.

## Development

`bin/test` builds the app, drives the real Qt Quick editor offscreen, checks profile compilation, replays simulated Hyprland events, tests installer rollback and runs the offline measurement tests. See the [research plan](research/README.md) and [experiment template](research/record.md) for the hardware validation protocol. Report model, connection, Omarchy and Hyprland versions, expected behavior and a minimal reproduction. Omit serial numbers, macros and private configuration files.

Independent project. Product names identify compatible hardware. The illustrations are original representations. Theme and translation helpers are adapted from the Omarchy app templates. [MIT license](LICENSE).
