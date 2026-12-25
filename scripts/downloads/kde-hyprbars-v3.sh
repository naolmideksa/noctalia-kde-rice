#!/usr/bin/env bash
# KDE Plasma 6 port of the windowized-hyprland titlebar. Run as your user, NOT with sudo.
set -euo pipefail

NAME=WindowizedBars
DIR="$HOME/.local/share/aurorae/themes/$NAME"

pacman -Q aurorae >/dev/null 2>&1 || sudo pacman -S --needed aurorae
mkdir -p "$DIR"

cat > "$DIR/metadata.desktop" <<EOF
[Desktop Entry]
Name=$NAME
X-KDE-PluginInfo-Name=$NAME
EOF

cat > "$DIR/${NAME}rc" <<EOF
[General]
ActiveTextColor=0,0,0,0
InactiveTextColor=0,0,0,0

[Layout]
BorderLeft=0
BorderRight=0
BorderBottom=0
TitleHeight=28
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=11
TitleEdgeRight=11
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=11
TitleEdgeRightMaximized=11
ButtonWidth=14
ButtonHeight=14
ButtonSpacing=6
ButtonMarginTop=7
PaddingTop=0
PaddingBottom=0
PaddingLeft=0
PaddingRight=0
EOF

# bar background (#181825, alpha ee)
{
  echo '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200">'
  y=0
  for prefix in decoration decoration-inactive decoration-maximized decoration-maximized-inactive; do
    x=0
    for part in topleft:0:0 top:10:0 topright:20:0 left:0:10 center:10:10 right:20:10 \
                bottomleft:0:20 bottom:10:20 bottomright:20:20; do
      IFS=: read -r id dx dy <<< "$part"
      d=""
      if [[ $prefix != *maximized* ]]; then
        [[ $id == topleft ]] && d="M$x $((y+10)) A10 10 0 0 1 $((x+10)) $y V$((y+10)) Z"
        [[ $id == topright ]] && d="M$((x+20)) $y A10 10 0 0 1 $((x+30)) $((y+10)) H$((x+20)) Z"
      fi
      if [[ -n $d ]]; then
        echo "<path id=\"$prefix-$id\" d=\"$d\" fill=\"#181825\" fill-opacity=\"0.933\"/>"
        continue
      fi
      echo "<rect id=\"$prefix-$id\" x=\"$((x+dx))\" y=\"$((y+dy))\" width=\"10\" height=\"10\" fill=\"#181825\" fill-opacity=\"0.933\"/>"
    done
    y=$((y+40))
  done
  echo '</svg>'
} > "$DIR/decoration.svg"

# button <file> <color> <radius> <hover symbol path>
button() {
  {
    echo '<svg xmlns="http://www.w3.org/2000/svg" width="14" height="100">'
    y=0
    for state in active inactive hover pressed deactivated; do
      echo "<g id=\"$state-center\" transform=\"translate(0 $y)\">"
      echo "<rect width=\"14\" height=\"14\" fill=\"#000\" fill-opacity=\"0\"/><circle cx=\"7\" cy=\"7\" r=\"$3\" fill=\"$2\"/>"
      case $state in hover|pressed)
        echo "<path d=\"$4\" stroke=\"#fff\" stroke-width=\"1.4\" fill=\"none\"/>" ;;
      esac
      echo '</g>'
      y=$((y+20))
    done
    echo '</svg>'
  } > "$DIR/$1.svg"
}

button close     '#ed5454' 6 'M4.5 4.5 L9.5 9.5 M9.5 4.5 L4.5 9.5'
button maximize  '#38cd56' 6 'M4.5 4.5 H9.5 V9.5 H4.5 Z'
button restore   '#38cd56' 6 'M4.5 4.5 H9.5 V9.5 H4.5 Z'
button minimize  '#fdbb2d' 6 'M4 7 H10'
button keepabove '#3b82f6' 7 'M4 8.5 L7 5 L10 8.5'

# undo the Klassy version's colors
if [[ $(kreadconfig6 --file kdeglobals --group WM --key activeBackground) == 24,24,37 ]]; then
  for k in activeBackground activeForeground inactiveBackground inactiveForeground; do
    kwriteconfig6 --file kdeglobals --group WM --key $k --delete
  done
  scheme=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)
  scheme=${scheme:-BreezeLight}
  other=BreezeDark; [[ $scheme == BreezeDark ]] && other=BreezeLight
  plasma-apply-colorscheme $other >/dev/null && plasma-apply-colorscheme $scheme >/dev/null
fi

# apply theme + button order: keep-on-top, minimize, maximize, close
kw() { kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key "$1" "$2"; }
kw library org.kde.kwin.aurorae.v2
kw theme "__aurorae__svg__$NAME"
kw ButtonsOnLeft ""
kw ButtonsOnRight FIAX
kw BorderSize None
kw BorderSizeAuto false

# KWin rule: force titlebars on normal windows and dialogs
rule() { kwriteconfig6 --file kwinrulesrc --group "$1" --key "$2" "$3"; }
ID=windowized-bars
rules=$(kreadconfig6 --file kwinrulesrc --group General --key rules)
if [[ ",$rules," != *",$ID,"* ]]; then
  rules=${rules:+$rules,}$ID
  rule General rules "$rules"
  rule General count "$(tr ',' '\n' <<< "$rules" | wc -l)"
fi
rule $ID Description "Titlebars on every window"
rule $ID noborder false
rule $ID noborderrule 2
rule $ID types 33
rule $ID wmclass '.*'
rule $ID wmclassmatch 3

qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || qdbus-qt6 org.kde.KWin /KWin reconfigure
echo "Done. If the bars look unchanged, log out and back in."
