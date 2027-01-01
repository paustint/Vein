# Vendored Blood `ui`

The eight `ui*` packages of https://github.com/anomalyco/blood, tag `v0.0.26`
(commit `5e39bf1df33b6f948a10ad29dc8060682bf0233d`), MIT, see `LICENSE`.
They are vendored to patch the macOS host, which has no API for menus or an About panel, and
one rule of how a press is drawn.

## Changes from upstream

- Manifests: `source: .Blood` added to the `abi`, `color`, `gpu`, `motion`, `verify` deps.
- `*_tests.blood` and nested packages removed.
- `patches/0001-vein-native-menu.patch`: marked lines in `ui/mac/shell_mac.m` and two new files.
  `ui/mac/vein_menu.inc` is the menu bar, the About panel, the traffic lights centred in a
  38 pt row, window cycling and the log items of the Help menu; commands are disabled when the
  key window is not the app's own, and a held Cmd+S is not passed on. `ui/mac/vein_keys.h` is
  plain C: it says which Command chords go to macOS instead of the app
  (`scripts/vein-keys-test.sh` checks it against the bindings in `pkg/app`).
- `patches/0002-vein-inherited-press.patch`: in `ui/routing/projection.blood`, a control with
  `inherit_hover` in a pressed row is drawn as hovered, not as pressed, so that a press on the
  row does not outline each button on it.
- `patches/0003-vein-open-files.patch`: `ui/mac/vein_open.inc`, included by `vein_menu.inc`: files opened from
  Finder or the Dock and files dropped on a window are listed in `open-request` beside the log.

## Upgrading the toolkit

    scripts/vendor-ui.sh /path/to/blood-checkout-of-the-new-tag
    rm package.lock && blood pkg lock && blood check

If a patch no longer applies, redo the lines marked `VEIN PATCH` by hand: `#include
"vein_menu.inc"` before `ensure_app_initialized`, `vein_install();` after
`build_native_menus(...)` in it, `vein_takes_key(e)` where a key event is offered to the menu
before it goes to the app, and `HOVER` for a press in `inherit_hover_bits`.
`vein_menu.inc` expects the four menus App, Edit, View, Window, `g_close_menu_item`,
`borrow_shell_for_nswindow`, `inbox_push` and `UiWinDelegate`. Then update the tag above.

Menu items post the key chord of their shortcut, so each must stay bound in `pkg/app/draw.blood`.
