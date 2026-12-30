# Vendored Blood `ui`

The eight `ui*` packages of https://github.com/anomalyco/blood, tag `v0.0.26`
(commit `5e39bf1df33b6f948a10ad29dc8060682bf0233d`), MIT, see `LICENSE`.
They are vendored only to patch the macOS host: it has no API for menus or an About panel.

## Changes from upstream

- Manifests: `source: .Blood` added to the `abi`, `color`, `gpu`, `motion`, `verify` deps.
- `*_tests.blood` and nested packages removed.
- `patches/0001-vein-native-menu.patch`: two marked lines in `ui/mac/shell_mac.m` and one new
  file, `ui/mac/vein_menu.inc` (menu bar, About panel, traffic lights centred in a 38 pt row; commands are disabled when the
  key window is not the app's own, and a held Cmd+S is not passed on).

## Upgrading the toolkit

    scripts/vendor-ui.sh /path/to/blood-checkout-of-the-new-tag
    rm package.lock && blood pkg lock && blood check

If the patch no longer applies, redo the two lines by hand: `#include "vein_menu.inc"` before
`ensure_app_initialized`, and `vein_install();` after `build_native_menus(...)` in it.
`vein_menu.inc` expects the four menus App, Edit, View, Window, `g_close_menu_item`,
`borrow_shell_for_nswindow`, `inbox_push` and `UiWinDelegate`. Then update the tag above.

Menu items post the key chord of their shortcut, so each must stay bound in `pkg/app/draw.blood`.
