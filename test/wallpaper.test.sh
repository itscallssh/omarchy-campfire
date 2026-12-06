#!/usr/bin/env bash
# ember wallpaper apply/restore against a fake `omarchy` command.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_STATE_HOME="$tmp/home/.local/state"
mkdir -p "$tmp/bin" "$HOME/.local/state/omarchy/current" "$HOME/pics"
echo old > "$HOME/pics/old.jpg"
ln -s "$HOME/pics/old.jpg" "$HOME/.local/state/omarchy/current/background"
cat > "$tmp/bin/omarchy" <<'SH'
#!/usr/bin/env bash
[ "$1 $2 $3" = "theme bg set" ] || exit 1
ln -sfn "$4" "$HOME/.local/state/omarchy/current/background"
SH
chmod +x "$tmp/bin/omarchy"; export PATH="$tmp/bin:$PATH"
link="$HOME/.local/state/omarchy/current/background"
out=$("$here/ember" wallpaper apply); echo "$out" | grep -q '"state":"on"'
[ "$(readlink -f "$link")" = "$(readlink -f "$here/assets/lakeside.jpg")" ]
out=$("$here/ember" wallpaper apply); echo "$out" | grep -q '"state":"on"'
[ "$(cat "$XDG_STATE_HOME/omarchy/campfire/previous-background")" = "$HOME/pics/old.jpg" ]
out=$("$here/ember" wallpaper restore); echo "$out" | grep -q '"state":"off"'
[ "$(readlink -f "$link")" = "$HOME/pics/old.jpg" ]
[ ! -e "$XDG_STATE_HOME/omarchy/campfire/previous-background" ]
echo "wallpaper RESULT OK"
