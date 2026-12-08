# grid-lib.sh — shared bits, sourced (not executed) by the grid scripts.
#
# Written to the POSIX subset on purpose: start-grid.sh runs under zsh while
# the helpers run under bash, and zsh's 1-based arrays vs bash's 0-based ones
# make a shared array a portability trap. A space-separated string plus awk
# indexing behaves identically in both.

GRID_CONFIG="${GRID_CONFIG:-$HOME/.config/claude-code-grid}"
GRID_PALETTE="colour45 colour141 colour214 colour114 colour203 colour81 colour178 colour135"

# grid_color <n> — the nth border color, wrapping around the palette.
grid_color() {
  echo "$GRID_PALETTE" | awk -v n="$1" '{ print $(n % NF + 1) }'
}

# grid_label <repo-rel-path> — pane label: nested paths flatten to a-b-c so
# the label survives being used in tmux formats and option values.
grid_label() {
  printf '%s' "$1" | tr '/' '-'
}

# ── Resuming from resurrect saves ────────────────────────────────────────────
# Continuum still auto-saves every 10 minutes, but nothing restores
# automatically any more. start-grid.sh reads the saves to decide which panes
# of the grid being launched resume their conversation. See the comment there.

# grid_resurrect_dir — where resurrect keeps its saves, from @resurrect-dir
# when a server is up to ask, otherwise resurrect's default.
grid_resurrect_dir() {
  _d=$(tmux show-options -gqv @resurrect-dir 2>/dev/null)
  [ -n "$_d" ] || _d="$HOME/.tmux/resurrect"
  printf '%s\n' "$_d" | sed "s,^~,$HOME,; s,\$HOME,$HOME,g"
}

# grid_saved_file <session> — the newest save that has <session> in it, or
# nothing. A save older than <session>.stopped doesn't count: that grid was
# stopped on purpose afterwards (_grid_stop, grid-menu's shutdown), so the
# next launch starts fresh instead of resuming what was deliberately ended.
# Save names carry a sortable timestamp, so a reverse sort is newest
# first, and once one save is older than the marker, all the rest are too.
grid_saved_file() {
  _stop="$GRID_CONFIG/$1.stopped"
  # find, not a glob: start-grid.sh runs under zsh, where a glob that matches
  # nothing (no saves yet) is an error rather than an empty list.
  find "$(grid_resurrect_dir)" -maxdepth 1 -name 'tmux_resurrect_*.txt' 2>/dev/null | sort -r |
  while IFS= read -r _f; do
    if [ -e "$_stop" ] && ! [ "$_f" -nt "$_stop" ]; then break; fi
    if awk -F'\t' -v s="$1" '$1 == "pane" && $2 == s { found = 1; exit } END { exit !found }' "$_f"; then
      printf '%s\n' "$_f"
      break
    fi
  done
}

# grid_saved_dirs <save-file> <session> — the grid window's pane directories,
# one per line in pane order. Worktree paths are cut back to their repo, the
# same way grid-restore.sh does it. The repo is what start-grid.sh compares
# against, and the worktree may have been pruned since the save. Lines are
# deduplicated by pane index, because overlapping autosaves have written
# every line twice before (see grid-save.sh).
grid_saved_dirs() {
  awk -F'\t' -v s="$2" '$1 == "pane" && $2 == s && $3 == "0" && !seen[$6]++ {
    d = substr($8, 2); sub(/\/\.claude\/worktrees\/.*/, "", d); print $6 "\t" d
  }' "$1" | sort -n | cut -f2-
}

# grid_saved_layout <save-file> <session> — the grid window's tmux layout
# string (the exact pane geometry), for select-layout.
grid_saved_layout() {
  awk -F'\t' -v s="$2" '$1 == "window" && $2 == s && $3 == "0" { print $7; exit }' "$1"
}

# ── Pane arrangement ─────────────────────────────────────────────────────────
# The grid is tiled by default, but a two-pane grid tiles into stacked rows —
# fine for reading one long reply, wrong when you want two conversations side
# by side. @grid_layout (session-scoped, saved to $GRID_CONFIG/layout.<session>)
# is the choice, and every place that reshapes the window applies it instead of
# hardcoding `tiled`.
#
# The names are tmux's, and they are a trap worth naming: "even-horizontal"
# arranges panes ALONG a horizontal axis — side-by-side columns, which is what
# everyone else calls a *vertical* split. The friendly labels below exist so
# nothing in the UI has to say "horizontal" and mean the opposite.
GRID_LAYOUTS="tiled even-horizontal even-vertical main-vertical main-horizontal"

# grid_layout_label <tmux-layout> — what the menus and options screen call it.
grid_layout_label() {
  case "$1" in
    even-horizontal) printf 'columns' ;;
    even-vertical)   printf 'rows' ;;
    main-vertical)   printf 'main-left' ;;
    main-horizontal) printf 'main-top' ;;
    *)               printf '%s' "$1" ;;
  esac
}

# grid_layout_desc <tmux-layout> — the one-line "what this will look like".
grid_layout_desc() {
  case "$1" in
    tiled)           printf 'an even grid' ;;
    even-horizontal) printf 'side by side' ;;
    even-vertical)   printf 'stacked top to bottom' ;;
    main-vertical)   printf 'one big pane left, the rest stacked right' ;;
    main-horizontal) printf 'one big pane on top, the rest in a row below' ;;
    *)               printf '' ;;
  esac
}

# grid_layout_name <word> — friendly label OR tmux name → tmux name. Fails on
# anything else, so a typo in a saved file or a --layout flag falls back to
# tiled instead of handing tmux a layout string it will reject.
grid_layout_name() {
  case "$1" in
    tiled)                    printf 'tiled' ;;
    columns|even-horizontal)  printf 'even-horizontal' ;;
    rows|even-vertical)       printf 'even-vertical' ;;
    main-left|main-vertical)  printf 'main-vertical' ;;
    main-top|main-horizontal) printf 'main-horizontal' ;;
    *) return 1 ;;
  esac
}

# grid_layout <session> — the session's layout, as tmux spells it.
#
# The option is the fast path; the file behind it is what carries the choice
# across a server restart, and reading it here is why no load hook is needed —
# whatever asks first gets the saved answer.
grid_layout() {
  _l=$(tmux show-options -v -t "$1" @grid_layout 2>/dev/null)
  [ -n "$_l" ] || _l=$(cat "$GRID_CONFIG/layout.$1" 2>/dev/null)
  grid_layout_name "${_l:-tiled}" || printf 'tiled'
}

# grid_apply_layout <session> — re-arrange the grid's window to that layout.
grid_apply_layout() {
  tmux select-layout -t "$1:0" "$(grid_layout "$1")" 2>/dev/null
}

# grid_current_session — which grid are we acting on?
#
# Order matters. $GRID_SESSION is set explicitly by the key bindings, because
# a display-popup is not a pane: a script running inside one can't reliably
# ask "what pane am I in", and falling through to the attached client would
# make a popup opened over one grid act on whichever session the client
# happens to be showing. $TMUX_PANE covers scripts invoked from inside a pane
# (a shell, or a Claude session's Bash tool). The client is the last resort.
grid_current_session() {
  if [ -n "${GRID_SESSION:-}" ]; then
    printf '%s' "$GRID_SESSION"
  elif [ -n "${TMUX_PANE:-}" ]; then
    tmux display-message -p -t "$TMUX_PANE" '#{session_name}' 2>/dev/null
  else
    tmux display-message -p '#{session_name}' 2>/dev/null
  fi
}

# grid_current_pane — same reasoning, for the pane a command should act on.
grid_current_pane() {
  if [ -n "${GRID_PANE:-}" ]; then
    printf '%s' "$GRID_PANE"
  elif [ -n "${TMUX_PANE:-}" ]; then
    printf '%s' "$TMUX_PANE"
  else
    tmux display-message -p '#{pane_id}' 2>/dev/null
  fi
}

# grid_session_opt <session> <option> — read a session-scoped user option,
# empty if unset. start-grid.sh stashes the grid's root/profile/state file
# there so later commands (grid-add, grid-restore) can rebuild a pane without
# being told the configuration again.
grid_session_opt() {
  tmux show-options -v -t "$1" "$2" 2>/dev/null
}

# grid_has_conversation <repo-dir> <profile> — true when Claude has a stored
# conversation for this directory, i.e. `claude --continue` will work rather
# than erroring out. Claude encodes a project dir by replacing every
# non-alphanumeric run with '-', so /Users/x/dev/foo → -Users-x-dev-foo.
grid_has_conversation() {
  _dir=$(printf '%s' "$1" | sed 's/[^a-zA-Z0-9]/-/g')
  [ -d "$HOME/.claude-$2/projects/$_dir" ]
}

# grid_repo_list <root> — everything the pickers can offer, one relative path
# per line: every git repo under <root>, plus any parent folder holding two or
# more of them, marked with a trailing '/'.
#
# The parent entries exist because a repo isn't always the unit of work. A
# folder like shipvane/ holding capstan, bridge and engine is one system worth
# one conversation's context; picking the three separately gives you three
# Claudes that each see a third of it. Selecting `shipvane/` puts a single
# pane at the parent instead, and everything downstream already copes — a
# non-repo pane just reports "(not a git repo)" in the prefix+g rollup and
# never grows a tracked worktree.
#
# Two is the threshold on purpose: a folder wrapping one repo is that repo
# with a directory in the way, and offering it would near-double the picker
# for nothing. A parent that is itself a repo is already listed as one, so
# it's never re-offered.
#
# Callers strip the trailing '/' before using the path — it's a display
# marker, and it would otherwise ride into the pane's @repo label as a dash.
grid_repo_list() {
  find "$1" -maxdepth 3 -name .git -not -path '*/worktrees/*' 2>/dev/null \
    | sed 's|/\.git$||' | sed "s|^$1/||" \
    | awk '
        { repo[++n] = $0; isrepo[$0] = 1
          p = $0
          while (sub("/[^/]+$", "", p)) kids[p]++ }
        END {
          for (i = 1; i <= n; i++) print repo[i]
          for (p in kids) if (kids[p] >= 2 && !(p in isrepo)) print p "/"
        }' \
    | sort
}

# ── Screensavers ─────────────────────────────────────────────────────────────
# The lock-command (grid-saver.sh) is a host: it resolves the client's session,
# accent and size, then sources scripts/savers/<name>.sh and calls the animate()
# it defines. Adding a screensaver is adding a file there plus a word below.
#
# `random` picks a fresh effect each time the lock fires. The two status
# screens are left out of that roll on purpose — they're wanted deliberately
# (or forced by the blocked-pane gate), not as a surprise in a rotation.
GRID_SAVERS="matrix starfield life pipes fire bounce rain snow volley bricks invasion serpent standby heartbeat random"
GRID_SAVERS_RANDOM="matrix starfield life pipes fire bounce rain snow volley bricks invasion serpent"

# Effects that can run UNDERNEATH the standby panel (@grid_saver_backdrop), so
# that the blocked-pane gate costs you the status screen instead of costing you
# the screensaver. Three things disqualify an effect:
#
#   fire, life  — their real worker is an awk process, so they can't be driven
#                 a frame at a time from the host's loop.
#   bounce      — composable, but a logo sweeping behind a ledger is a second
#                 thing to read rather than a texture.
#   heartbeat   — it is the other status screen; it has no free ground.
#   the arcade  — volley, bricks, invasion, serpent: composable, but a game is
#                 a thing to watch, and it would play out under the panel.
#
# `random` works here too and rolls from this list.
GRID_SAVERS_BACKDROP="matrix starfield pipes rain snow"

# grid_saver_desc <name> — the one-liner the options screen shows.
grid_saver_desc() {
  case "$1" in
    matrix)    printf 'half-width katakana falling in the theme accent' ;;
    starfield) printf 'warp-speed stars streaming out of the centre' ;;
    life)      printf "Conway's game of life, cells aging white to accent" ;;
    pipes)     printf 'box-drawing pipes wandering in the grid palette' ;;
    fire)      printf 'a fire burning up the screen in the theme accent' ;;
    bounce)    printf 'the CLAUDE logo bouncing — watch for the corner hit' ;;
    rain)      printf 'weather: rain on the wind, splashing where it lands' ;;
    snow)      printf 'weather: snow drifting down and settling in drifts' ;;
    volley)    printf 'arcade: two machines play paddle tennis, first to 11' ;;
    bricks)    printf 'arcade: a paddle breaks down a wall, faster every level' ;;
    invasion)  printf 'arcade: a marching formation vs. one cannon — turn the sound on' ;;
    serpent)   printf 'arcade: a snake hunts food until it ties itself in a knot' ;;
    standby)   printf 'status screen: clock, rollup, every pane and how long it has waited' ;;
    heartbeat) printf "status screen: the last hour as a timeline — where the day went" ;;
    random)    printf 'a different effect each time the lock fires' ;;
    *)         printf '' ;;
  esac
}

# grid_saver_step <1|-1> <current> — the neighbour in GRID_SAVERS, wrapping.
grid_saver_step() {
  echo "$GRID_SAVERS" | awk -v cur="$2" -v d="$1" '{
    for (i = 1; i <= NF; i++) if ($i == cur) {
      n = i + d; if (n < 1) n = NF; if (n > NF) n = 1; print $n; exit
    }
    print $1
  }'
}

# What the backdrop picker cycles through. Kept separate from
# GRID_SAVERS_BACKDROP because "off" and "random" are resolved by the host
# rather than looked up as files, and the eligibility check must not see them.
GRID_BACKDROP_CHOICES="off $GRID_SAVERS_BACKDROP random"

# grid_backdrop_step <1|-1> <current> — the neighbour, wrapping.
grid_backdrop_step() {
  echo "$GRID_BACKDROP_CHOICES" | awk -v cur="$2" -v d="$1" '{
    for (i = 1; i <= NF; i++) if ($i == cur) {
      n = i + d; if (n < 1) n = NF; if (n > NF) n = 1; print $n; exit
    }
    print $1
  }'
}

# grid_backdrop_desc <name> — the one-liner the options screen shows.
grid_backdrop_desc() {
  case "$1" in
    ''|off|none) printf 'nothing behind the status screen — a plain ground, as before' ;;
    random)      printf 'a different effect behind the status screen each time it appears' ;;
    *)           printf '%s running behind the status screen, dimmed to the opacity below' "$1" ;;
  esac
}

# The opacity picker's stops. "auto" is the absence of the option, which the
# host reads as full strength alone and dimmed under a backdrop — a single
# value could not say both.
GRID_OPACITY_STEPS="auto 0 15 25 35 50 75 100"

# grid_opacity_step <1|-1> <current> — the neighbour, wrapping.
grid_opacity_step() {
  echo "$GRID_OPACITY_STEPS" | awk -v cur="$2" -v d="$1" '{
    for (i = 1; i <= NF; i++) if ($i == cur) {
      n = i + d; if (n < 1) n = NF; if (n > NF) n = 1; print $n; exit
    }
    print $1
  }'
}
