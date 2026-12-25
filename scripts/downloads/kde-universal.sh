#!/usr/bin/env bash
# KWin itself strips shadows and rounds corners, whatever toolkit the app uses.
# Run as your user, NOT with sudo.
set -euo pipefail
RADIUS=10   # same as your Hyprland config

pacman -Qq kwin-effect-rounded-corners-git >/dev/null 2>&1 ||
  paru -S --needed kwin-effect-rounded-corners-git

set_() { kwriteconfig6 --file kwinrc --group Round-Corners --key "$1" "$2"; }
set_ Size $RADIUS
set_ InactiveCornerRadius $RADIUS
# no shadows
set_ UseNativeDecorationShadows false
for k in ShadowSize InactiveShadowSize ActiveShadowAlpha InactiveShadowAlpha; do set_ $k 0; done
# no outlines
for k in OutlineThickness InactiveOutlineThickness SecondOutlineThickness \
         InactiveSecondOutlineThickness OuterOutlineThickness InactiveOuterOutlineThickness; do
  set_ $k 0
done
set_ IncludeNormalWindows true
set_ IncludeDialogs true
set_ DisableRoundTile false

kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true
echo "Done. Log out and back in."
