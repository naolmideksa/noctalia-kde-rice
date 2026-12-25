#!/usr/bin/env bash
# Klassy version of the windowized-hyprland titlebar. Run as your user, NOT with sudo.
set -euo pipefail

RADIUS=12   # corner roundness, 0-24
MARGIN=6    # bar height: space above and below the dots
SIZE=Small  # dot size: Tiny VerySmall Small SmallMedium Medium

# 1. remove the old force-titlebar rule (it caused the Chrome overlap)
ID=windowized-bars
rules=$(kreadconfig6 --file kwinrulesrc --group General --key rules)
if [[ ",$rules," == *",$ID,"* ]]; then
  rules=$(tr ',' '\n' <<< "$rules" | grep -vx "$ID" | paste -sd, - || true)
  kwriteconfig6 --file kwinrulesrc --group General --key rules "$rules"
  kwriteconfig6 --file kwinrulesrc --group General --key count "$(tr ',' '\n' <<< "$rules" | grep -c . || true)"
  for k in Description noborder noborderrule types wmclassmatch; do
    kwriteconfig6 --file kwinrulesrc --group $ID --key $k --delete
  done
fi

# 2. install Klassy (compiles from the AUR)
pacman -Qq klassy >/dev/null 2>&1 || pacman -Qq klassy-git >/dev/null 2>&1 || paru -S --needed klassy

# 3. Klassy settings
CFG="${XDG_CONFIG_HOME:-$HOME/.config}/klassy"
mkdir -p "$CFG"
[[ -f $CFG/klassyrc ]] && cp "$CFG/klassyrc" "$CFG/klassyrc.bak"

colors() { echo "{\"BackgroundNormal\":[$1],\"BackgroundHover\":[$1],\"BackgroundPress\":[$1],\"IconHover\":[255,255,255],\"IconPress\":[255,255,255]}"; }

{
  cat <<EOF
[Windeco]
ButtonShape=SmallCircle
IconSize=$SIZE
WindowCornerRadius=$RADIUS
DrawTitleBarSeparator=false
MatchTitleBarToApplicationColor=false

[ButtonSizing]
ButtonSpacingRight=6

[TitleBarSpacing]
TitleBarTopMargin=$MARGIN
TitleBarBottomMargin=$MARGIN
TitleBarLeftMargin=10
TitleBarRightMargin=10

[TitleBarOpacity]
TitleBarOpacityActive=93
TitleBarOpacityInactive=93

[ButtonBehaviour]
ShowBackgroundNormallyActive=true
ShowBackgroundNormallyInactive=true
ShowCloseBackgroundNormallyActive=true
ShowCloseBackgroundNormallyInactive=true
ShowIconNormallyActive=false
ShowIconNormallyInactive=false
ShowCloseIconNormallyActive=false
ShowCloseIconNormallyInactive=false

[ButtonColors]
EOF
  for s in Active Inactive; do
    echo "ButtonOverrideColors${s}Close=$(colors 237,84,84)"
    echo "ButtonOverrideColors${s}Maximize=$(colors 56,205,86)"
    echo "ButtonOverrideColors${s}Minimize=$(colors 253,187,45)"
    echo "ButtonOverrideColors${s}KeepAbove=$(colors 59,130,246)"
  done
} > "$CFG/klassyrc"

# 4. bar color #181825, title text the same color so it is invisible
for k in activeBackground activeForeground inactiveBackground inactiveForeground; do
  kwriteconfig6 --file kdeglobals --group WM --key $k 24,24,37
done

# 5. apply: blue, yellow, green, red
kw() { kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key "$1" "$2"; }
kw library org.kde.klassy
kw theme Klassy
kw ButtonsOnLeft ""
kw ButtonsOnRight FIAX
kw BorderSize None
kw BorderSizeAuto false

rm -rf "$HOME/.local/share/aurorae/themes/WindowizedBars"
qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || qdbus-qt6 org.kde.KWin /KWin reconfigure
echo "Done. Log out and back in."
