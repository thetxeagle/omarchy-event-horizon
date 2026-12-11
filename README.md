# Omarchy Event Horizon

A Quickshell lock screen forked from [Oligarchy](https://github.com/thetxeagle/omarchy-oligarchy-quickshell-lockscreen). A 12-hour clock, date, and rotating tagline sit on the left, with a frosted sign-in panel on the right. The temperature and current conditions sit level with the clock beside the sign-in panel. On portrait outputs, the sign-in panel moves below the clock and the weather stays beside the time. A large, theme-accented Omarchy mark sits above the sign-in area. The circular profile image has a theme-accented border and sits beside the display name and password field. Unlock and fingerprint hints are centered below. Hidden password characters appear as miniature Omarchy marks. A rejected password lights the field and panel outline red.

![Event Horizon landscape lock screen with a clock, weather, and fingerprint prompt](preview.png)

[Portrait layout](screenshots/portrait.webp) · [Password rejection](screenshots/password-rejected.webp) · [Fingerprint feedback](screenshots/fingerprint-feedback.webp) · [Profile crop dialog](screenshots/crop-settings.webp)

The screenshots show the Quickshell plugin with a sample profile, simulated weather and authentication states, and a space-themed sample wallpaper. Event Horizon uses your active wallpaper.

## Install

Requires Omarchy’s Quickshell shell, the Qt 5 compatibility graphical effects module (`qt6-5compat`), and `shuf` from Coreutils. Disable any other third-party lock plugin before enabling Event Horizon.

```sh
omarchy plugin add https://github.com/thetxeagle/omarchy-event-horizon.git --enable
```

Run `omarchy-shell lock preview` to inspect the layout. Either mouse button dismisses the preview.

## Remove

```sh
omarchy plugin remove thetxeagle.frosted-lock
omarchy plugin enable omarchy.lock
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/applications/event-horizon-settings.desktop"
```

## Settings

Open **Event Horizon Settings** with:

```sh
omarchy-shell shell summon thetxeagle.frosted-lock '{}'
```

To add it to your application menu, run:

```sh
install -Dm644 ~/.config/omarchy/plugins/thetxeagle.frosted-lock/event-horizon-settings.desktop \
  "${XDG_DATA_HOME:-$HOME/.local/share}/applications/event-horizon-settings.desktop"
```

Choose a local image to open a circular preview. Drag to reposition it, adjust **Zoom**, and choose **Use crop**. Choose **Use original** to fit the full image into the circular avatar without adjusting its framing. Click **Save** to apply the selection. Event Horizon stores your crop settings and leaves the image file intact.

The panel saves your display name, local profile image and crop settings, display timeout, and weather settings in `~/.config/omarchy/event-horizon.json` (or under `$XDG_CONFIG_HOME`). Blank settings fall back to `~/.displayName`, `~/.face`, and `~/.locktimer`. The default timeout is 120 seconds. Set it to `0` to keep the display on while the session stays locked.

Weather is off by default. Select **Show weather on the lock screen**, then click **Save** to enable it. Enter a city or latitude and longitude to use a separate location. Leave it blank to follow Omarchy’s built-in Weather location. While the lock screen or preview is visible, Event Horizon may send the location to Open-Meteo or wttr.in using Python 3 and curl. Automatic location may use your IP address with geo.omarchy.org or wttr.in. The display follows the shell’s locale for temperature units and hides weather when a valid reading is unavailable.

## Personalization and unlock

- Change the Omarchy theme to update the logo, card border, and password field accent. The backdrop uses the current wallpaper with a light blur and extra shading behind the clock.
- Press **Enter** to submit the password. **Esc** or **Ctrl+U** clears the field. The eye button toggles visibility. Password masking returns when the view deactivates.

## Fingerprint readers

Fingerprint unlock is enabled when Event Horizon detects an enrolled fprintd reader or the configured Immurok service. The lockscreen shows when it is waiting, asks you to retry when the reader rejects a scan, and briefly confirms a match before unlocking.

- **fprintd-compatible readers** use Omarchy’s fingerprint PAM configuration after enrollment. For specific models, see the [libfprint device list](https://fprint.freedesktop.org/supported-devices.html). Driver availability depends on the installed libfprint version.
- **Immurok IK-1** uses the Immurok Linux companion and Event Horizon’s own fingerprint service.

To report a fingerprint problem or request support for a new reader, [open an issue](https://github.com/thetxeagle/omarchy-event-horizon/issues/new) with the reader model and your Omarchy version.

### Optional Immurok IK-1 unlock

Event Horizon installs and runs independently of Oligarchy. The IK-1 setup is optional and uses the Immurok Linux companion. Password and fprintd unlock are part of the regular installation. Existing IK-1 users can update the helper below for rejection feedback. The retry message appears when the Immurok daemon reports a denial, which can take several seconds.

1. Pair the IK-1, enroll a fingerprint, and enable **Screen unlock** in the Immurok Linux companion.
2. Download `event-horizon-immurok-v1.5.0.tar.gz` from the [v1.5.0 release](https://github.com/thetxeagle/omarchy-event-horizon/releases/tag/v1.5.0) into your Downloads folder.
3. Run the following in a desktop terminal. It checks the release checksum in root-owned staging before installing the service.

```bash
sudo /usr/bin/bash -s -- "$HOME/Downloads/event-horizon-immurok-v1.5.0.tar.gz" <<'INSTALL_IMMUROK'
set -euo pipefail
umask 077
stage=$(/usr/bin/mktemp -d /run/event-horizon-immurok.XXXXXXXX)
trap '/usr/bin/rm -rf -- "$stage"' EXIT
/usr/bin/install -m 0600 -- "$1" "$stage/release.tar.gz"
printf '%s  %s\n' '8ef02ecd728a8b0130f32db9ecaf5a7221859c3b4ad028264dfb63ce27cfa07b' "$stage/release.tar.gz" | /usr/bin/sha256sum --check --status || {
  printf '%s\n' 'The Event Horizon release checksum did not match.' >&2
  exit 1
}
for payload in install.sh auth.py event-horizon-immurok-auth.socket event-horizon-immurok-auth@.service; do
  /usr/bin/tar -xOzf "$stage/release.tar.gz" -- "$payload" >"$stage/$payload"
done
/usr/bin/bash "$stage/install.sh"
INSTALL_IMMUROK
```

Check that `systemctl is-active event-horizon-immurok-auth.socket` reports `active`, then update or enable Event Horizon.

## Development

```sh
omarchy plugin validate .
python -m unittest discover -s tests
```

Inspect focus, the fallback avatar, the red failure state, and a subsequent correct unlock after any change to the password view. The stock lock command is `omarchy system lock`.

The Omarchy mark comes from the [official Omarchy brand assets](https://omarchy.org/brand/). The plugin is MIT-licensed. See [LICENSE](LICENSE).
