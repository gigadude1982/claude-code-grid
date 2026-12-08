#!/bin/bash
# grid-save.sh [args for save.sh] — continuum's autosave, one at a time.
#
# tmux/grid.tmux.conf points @resurrect-save-script-path here, so continuum
# calls this instead of resurrect's save.sh. Continuum's trigger lives in
# status-right, and the grid's second status line expands status-right more
# than once. Its "has the interval passed?" check isn't atomic either. So
# two saves sometimes started together, and two saves in the same second
# collide in resurrect:
#   - both write the same timestamped file (`>` then `>>`), so every line
#     appears twice
#   - the second one finds the file identical to `last`, which now points at
#     that same file, and deletes it, leaving `last` pointing at nothing
#
# A lock lets one save through at a time, and a save is skipped if `last`
# changed in the last 30 seconds. That's far more often than the 10-minute
# interval would ever save, so a skip only ever drops a duplicate.
# prefix+Ctrl-s still runs save.sh directly.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/grid-lib.sh"

save="$HOME/.tmux/plugins/tmux-resurrect/scripts/save.sh"
[ -x "$save" ] || exit 0

mkdir -p "$GRID_CONFIG"
lock="$GRID_CONFIG/resurrect-save.lock"
# A save that died holding the lock (killed server, reboot) shouldn't block
# autosaves forever. A real save takes seconds, so two minutes is stale.
if [ -n "$(find "$lock" -maxdepth 0 -mmin +2 2>/dev/null)" ]; then
  rmdir "$lock" 2>/dev/null
fi
mkdir "$lock" 2>/dev/null || exit 0
trap 'rmdir "$lock" 2>/dev/null' EXIT

last="$(grid_resurrect_dir)/last"
if [ -e "$last" ]; then
  # GNU form first: on Linux `stat -f` means filesystem status, so trying the
  # BSD form first could "succeed" there with the wrong number.
  m=$(stat -L -c %Y "$last" 2>/dev/null || stat -L -f %m "$last" 2>/dev/null || echo 0)
  [ $(( $(date +%s) - m )) -lt 30 ] && exit 0
fi

"$save" "$@"
