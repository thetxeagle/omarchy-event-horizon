# Changelog

## [1.5.1] - 2026-12-10

### Changed

- Refresh the marketplace preview and README gallery for the current landscape and portrait layouts, password rejection, fingerprint feedback, and profile crop dialog.
- Clarify when the optional IK-1 helper can show a fingerprint retry message.

## [1.5.0] - 2026-12-10

### Added

- Show when fingerprint authentication is waiting, needs another scan, or has accepted a scan. IK-1 rejection feedback requires the updated optional helper.

### Fixed

- Use the theme accent for enabled primary buttons in Settings and the profile crop dialog.

## [1.4.0] - 2026-12-10

### Changed

- Restore the circular profile picture and theme-accented border.

### Added

- Preview, pan, and zoom a circular crop when selecting a profile image, or use the original image.

## [1.3.2] - 2026-12-10

### Fixed

- Preserve transparent profile image corners by removing the square background and border.

## [1.3.1] - 2026-12-10

### Changed

- Put the square profile picture beside the display name and password field, and scale long names to fit the available width.
- Center the keyboard and fingerprint hints below the sign-in fields with space between them.

## [1.3.0] - 2026-12-10

### Changed

- Center a larger Omarchy logo above the profile and remove the Session Locked label.
- Use a square profile picture and miniature Omarchy marks for hidden password characters.

## [1.2.1] - 2026-12-06

### Fixed

- Keep Save and Close responsive when settings are saved twice, and allow the launcher to reopen Settings after the window is closed.

## [1.2.0] - 2026-12-06

### Added

- Open Event Horizon Settings to choose a display name and local profile image, set the display timeout, and configure weather.

### Fixed

- Keep weather requests off until the user opts in. The settings panel names the providers and explains IP-based location.

## [1.1.2] - 2026-12-06

### Fixed

- Follow the built-in Omarchy Weather panel’s location and providers so conditions appear on stock Omarchy installs.

## [1.1.1] - 2026-12-06

### Changed

- Use a dedicated Event Horizon service for the optional Immurok IK-1.
- Verify the released fingerprint helper and systemd units in root-owned staging before installation. Existing IK-1 users can install the new service before updating the plugin.

## [1.1.0] - 2026-12-06

### Added

- Show the temperature and current conditions beside the clock using Daily Hub’s local weather cache. Hide the weather when the cache is missing or stale.

### Changed

- Name the plugin Omarchy Event Horizon and show the clock in 12-hour format with AM or PM.
- Add a marketplace preview and gallery with landscape, portrait, and rejected-password screenshots.
- Document fingerprint compatibility through fprintd and Immurok IK-1, with an issue link for reader problems and support requests.
- Rename the public repository to `omarchy-event-horizon` and update the installation URL.

- Experiment with a wallpaper-first layout. A large clock, date, and rotating tagline sit on the left, with the frosted sign-in panel on the right.
- Stack the clock and sign-in panel on portrait outputs. Use the theme accent for the Omarchy mark, panel outline, and password entry.

## [1.0.1] - 2026-12-05

### Changed

- Show the live date and time alongside `SESSION LOCKED` and place the rotating tagline directly beneath it in the frosted card.
- Restore the `enter unlocks • esc clears` hint below the password field.

## [1.0.0] - 2026-12-05

### Added

- Center a large theme-accented Omarchy mark and place the rotating Oligarchy taglines above its lower edge.
- Center a frosted sign-in card with a live clock, account avatar and name, accent-colored password field, and fingerprint availability.
- Show a red card outline and glow when password authentication fails.

### Changed

- Use the new `thetxeagle.frosted-lock` plugin ID. The original Oligarchy plugin is a separate install.

## Oligarchy [1.2.0] - 2026-12-05

### Added

- Add optional Immurok IK-1 fingerprint unlock through a local authentication service installed with `integrations/immurok/install.sh`. Password unlock and enrolled USB fingerprint readers remain available.

## Oligarchy [1.1.3] - 2026-10-18

### Changed

- Replaced the optional runtime Omarchy Font lookup with a packaged, theme-colored SVG wordmark built from outlined glyphs.
- Removed ImageMagick, JetBrains Mono Nerd Font, and the Omarchy Font from end-user requirements for the heading.

## Oligarchy [1.1.2] - 2026-10-13

### Fixed

- Explicitly wake displays on activity while the lockscreen is blanked, including systems with native keyboard/mouse DPMS wake disabled.
- Keep the fixed display countdown after the first wake; further activity does not extend it.

## Oligarchy [1.1.1] - 2026-09-25

### Changed

- Increased the wallpaper dimming overlay from 46% to 56%.
- Enlarged the `OLIGARCHY` heading to a responsive 56-pixel target, reduced the tagline slightly, and added a dark theme-native identity backdrop for improved legibility.
- Consolidated the brand and authentication modules into one equal-height command panel, moved session status above the heading, centered the display-name identity row, gave its text a responsive 56-pixel target that shrinks to fit long names on one line, and centered the keyboard hints.

### Fixed

- Kept the session-locked timestamp and hidden clock/date labels synchronized with a shared one-second clock instead of freezing at view creation.

## Oligarchy [1.1.0] - 2026-09-24

### Added

- Added an optional Tinker Omarchy Font treatment for the `OLIGARCHY` heading and documented installation with automatic shell-font fallback.
- Added the official Omarchy brand SVG as a packaged asset with a split cyan/red/white mask treatment.
- Added a rounded right-side login card with circular face identity, display name, password field, and eye toggle.

### Changed

- Kept the current desktop wallpaper visible through the lockscreen with reduced blur and a balanced 46% dark overlay.
- Reworked the lockscreen into one compact, centered identity-and-authentication composition with responsive 1080p-to-4K scaling.
- Loaded the full ASCII Tinker Omarchy Font only for the Oligarchy title while retaining the default shell font for every other label and field.
- Moved session status into the identity card, restored rotating taglines beneath the title, and moved keyboard hints beneath the password field.
- Routed every non-logo, non-error surface and foreground through Omarchy's current `Color.lock` theme roles.
- Replaced `preview.png` with the cursor-free 4K landscape capture of the final theme-native v1.1.0 design.

### Fixed

- Login card, avatar ring, and password field now share the authentication error state and turn red after an incorrect password.
- Hid the legacy oversized landscape clock so it cannot overlap the new identity panel.
- Corrected the undersized, edge-separated 4K layout and restored the complete `OLIGARCHY` title.
- Left-aligned password content and replaced masked dots with miniature masked copies of the official Omarchy SVG.
- Replaced the inverted icon-font rendering that colored the logo's background field instead of its positive outline.
- Aligned the masked-password cursor to the rendered SVG row and forced authentication failures to a dedicated red instead of inheriting a theme-defined green error color.
- Collapsed the native text caret while SVG password masking is active, preventing the caret from rendering twice.
- Positioned the portrait login card from the composition's measured identity height with a responsive gap, preventing overlap on vertical monitors.
- Scaled portrait layouts against a 1080×1920 reference instead of the landscape canvas, restoring readable sizing on vertical monitors.

### Removed

- Removed the `~/.lockcolor` override, bundled palette, and three-color capture helper now that the interface follows the active Omarchy theme directly.

## Oligarchy [1.0.0] - 2026-09-20

### Added

- Standardized the initial Gitea development package and public GitHub export boundary.
- Set the plugin manifest version to `1.0.0`.

## Unreleased

- Fixed intermittent locked-display wakes that could remain illuminated when
  the compositor did not emit a fresh idle-state transition; a bounded watchdog
  now reasserts standby at the configured lock timer interval.
- Replaced the marketplace preview with the corrected 4K Electric Cyan capture and added three verified color screenshots to the README gallery.
- Reduced the centered lockscreen composition from 80% to 75% for additional room on 1080p, 1440p, and portrait outputs, aligned landscape modules in an explicit three-column row, and added a repeatable three-color screenshot helper that restores the user's existing lock-color selection.
- Added `~/.lockcolor` palette selection with 20 bundled high-contrast choices and safe fallback to the current Omarchy accent for missing, invalid, or ambiguous configuration.
- Added `~/.locktimer` support with fixed, non-sliding display windows: `0` keeps the rendered lockscreen visible indefinitely, while a positive whole number selects the DPMS standby delay in seconds; invalid or missing values use the 120-second default. Activity cannot postpone an active countdown, and the first wake after standby starts one fresh window.
- Restored the stock Omarchy blurred-current-wallpaper treatment behind the Oligarchy lockscreen composition.
- Replaced the lockscreen wordmark with the companion vector Oligarchy banner and added a restrained green phosphor glow treatment.
- Corrected the wordmark rendering to use the active accent color with layered face, extrusion, and glow depth.
- Added an eye control to show or hide the password entry while preserving masked-by-default behavior.
- Rebalanced the lockscreen into a centered identity layout with side clock and session-module zones.
- Increased the display name size for clearer identity confirmation.
- Lowered the centered identity composition to align visually with the side information zones.
- Shifted the central identity composition farther down after screenshot review.
- Uses the repository's canonical plugin identity for the installed lockscreen instead of the historical `soulshocker.lock` clone alias.
- Declares `omarchy.lock` as the canonical replacement source so enabling the plugin disables the stock lock and preserves trusted authentication capabilities.
- Rebases lock, DPMS, wake, and stranded-lock handling on Omarchy's stock service while retaining configurable lockscreen display blanking.
- Shrinks the centered lockscreen composition to 75% while preserving centered anchors on portrait and smaller outputs.
- Adds a portrait layout that centers the clock above the wordmark and hides the landscape-only side module to prevent overlap.
- Added a root-level `preview.png` marketplace preview image.
- Prepared the Oligarchy-only public plugin package.
- Bundled local taglines and deterministic wordmark generation.
- Preserved Omarchy password and fingerprint authentication behavior.
- Selects a fresh, different tagline whenever the lock view becomes active.
- Added real lockscreen screenshots to the README gallery.
