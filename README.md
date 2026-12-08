# claude-code-grid

One command to launch a tiled tmux grid of [Claude Code](https://claude.com/claude-code)
sessions — one pane per repo — that reads as a **dashboard**: every border
shows what that session is doing and how long it's been doing it, so four
concurrent agents become a queue you work through instead of four scrollbacks
you keep re-scanning.

![The grid: four Claude Code sessions, one per repo, with each pane's state on its border](docs/images/grid.png)

Four panes, four states, read off the frames alone: `▶` shipvane-engine is
mid-turn, `▲` lazy-creator-engine is blocked on a question, `✔` punch-pwa
finished and is waiting for review, `·` pitchvault is idle. The status bar
carries the rollup (`▲1 ✔1 ▶1`) and the account's plan usage; the title bar
above it is a mouse toolbar. (These sessions ran with Claude Code's own
worktree isolation on, which is why each border shows a `worktree-…`
branch — see worktree auto-cleanup below.)

| marker | meaning                                             |
| ------ | --------------------------------------------------- |
| `▲`    | blocked on you — needs input or a permission answer |
| `▶`    | working                                             |
| `✔`    | finished its turn, ready for review                 |
| `·`    | idle                                                |
| `⦿`    | marked for targeted broadcast (`prefix+m`)          |
| `●/✓`  | uncommitted changes / clean                         |
| `3m`   | how long it's been in that state                    |

Borders also carry the branch, and — when
[claude-status-line](https://github.com/gigadude1982/claude-status-line)'s
`statusline.sh` is the script your `statusLine` setting actually runs — a
`◆model` badge and the session's running `$cost`, which it stamps onto each
pane as `@cl_*` options. (Not showing up? Check that the statusline being
executed is a recent copy of that script and not an older one; the pairing is
what feeds the `Σ` spend chip and the low-context dots too.)

## Commands

Two grids out of the box, each tied to a repo root and a Claude account
profile (`CLAUDE_CONFIG_DIR=~/.claude-<profile>`):

| command                     | what it does                                                                                             |
| --------------------------- | -------------------------------------------------------------------------------------------------------- |
| `pdev` / `wdev`             | launch (or reattach) the personal / work grid with your last-picked repos; opens the picker on first run |
| `pdev-pick` / `wdev-pick`   | fzf multi-select which repos get panes (tab = toggle, enter = launch); remembered for next time. With the grid already running it adds the new picks as panes instead of relaunching |
| `pdev-stop` / `wdev-stop`   | tear down + safe-prune the worktrees this grid created                                                   |
| `pdev-sweep` / `wdev-sweep` | safe-prune **every** worktree on disk for the grid's repos, tracked or not — runs with the session up, down, or never launched |
| `grid-remote`               | check this Mac is reachable from a phone/iPad and print the connect command — see [From a phone or iPad](#from-a-phone-or-ipad) |
| `grid-add [repo]`           | give another repo a pane without rebuilding the grid                                                     |
| `grid-drop`                 | close the current pane's repo                                                                            |
| `grid-layout [name]`        | how the panes sit: `tiled` (default), `columns` (side by side), `rows` (stacked), `main-left`, `main-top`; bare cycles. Per session, remembered, also `prefix+Space` and the `▦` chip |
| `grid-note "<text>"`        | leave a note the other panes' sessions will read                                                         |
| `grid-board`                | show the shared cross-repo board                                                                         |

Both pickers list every git repo under the grid's root **plus any folder
holding two or more of them**, shown with a trailing slash:

```
shipvane/          ← one pane at the parent, one Claude across all six
shipvane/bridge    ← or just this repo, as before
shipvane/capstan
shipvane/engine
```

A pick against a grid that's already up doesn't relaunch it: the new choices
arrive as panes (via the same code path as `prefix+a`), and the conversations
already on screen are left alone. Deselecting never closes a pane — that's
`prefix+X`, deliberately.

Pick the parent when the repos are one system and the work crosses them —
a change in `engine` that `bridge` has to follow is one conversation, not
two half-informed ones. A folder wrapping a single repo isn't offered (it's
that repo with a directory in the way), and a parent that is itself a repo
is already in the list as one. Panes rooted at a non-repo folder behave
normally; the `prefix+g` rollup just reports `(not a git repo)` for them.

## Keys

`prefix` is tmux's default `Ctrl-b` unless you've remapped it. **`prefix+?`
shows this table in a popup**, so it's one keypress away rather than a
README lookup.

![The prefix+? cheatsheet popup](docs/images/cheatsheet.png)

| key                               | what it does                                                                     |
| --------------------------------- | -------------------------------------------------------------------------------- |
| `prefix+?`                        | cheatsheet popup — every key below, plus what the border glyphs mean             |
| `prefix+Esc` / `F1`               | **the main menu** — a btop-style overlay: OPTIONS / HELP / QUIT in block glyphs under the logo. Arrows or click to choose. Quit confirms first, then shuts down **every** session — the whole tmux server — safe-pruning each grid's worktrees on the way out; `t` at the confirm narrows it to just this grid, the `pdev-stop` behavior. `F1` is the no-prefix door to the same menu (on a Mac laptop that's `fn+F1`, unless standard function keys are on) |
| `prefix+n`                        | **jump to the pane that most wants you** — blocked first, longest-waiting first; repeat to cycle |
| `prefix+m`                        | mark/unmark this pane for targeted broadcast (`⦿` in its border)                 |
| `prefix+p` / `prefix+P`           | pick a saved prompt → send to this pane / to the marked panes (all, if none marked) |
| `prefix+b`                        | broadcast mode — type into ALL panes at once (status bar shows a red banner)      |
| `prefix+g`                        | popup: every repo's branch, ahead/behind, dirty state, last commit                |
| `prefix+B`                        | popup: the shared cross-repo board                                                |
| `prefix+L`                        | popup: the worktree prune log — what was kept, and why                            |
| `prefix+a` / `prefix+X`           | add a repo's pane / drop this one (drop asks first). A new pane lands **last**, unless exactly one pane is marked (`⦿`), which places it right after that one |
| `prefix+Space`                    | **cycle the pane layout** — tiled → columns (side by side) → rows (stacked) → main-left → main-top. Per session, remembered, and re-applied every time the grid changes shape |
| `prefix+z`                        | zoom a pane full-screen and back (tmux built-in)                                 |
| `Ctrl-\`                          | screensaver on demand, in this terminal only (no prefix — after 10 idle minutes it takes every terminal) |
| `prefix+Ctrl-s` / `prefix+Ctrl-r` | manual layout save / restore (tmux-resurrect)                                     |

![The main menu: OPTIONS / HELP / QUIT under the block-letter logo](docs/images/menu.png)

## The mouse layer

The top line is a toolbar, and everything on it is clickable. Most chips have
a keyboard equivalent in the table above; the spend readout, mute, party mode
and the theme menu are mouse-only. The `Σ` chip stays hidden until some pane
has a cost stamped on it.

![The grid's title bar: chips on the left and right, pane dots in the middle](docs/images/toolbar.png)

| where                | click                                                    | also                                          |
| -------------------- | -------------------------------------------------------- | --------------------------------------------- |
| `✚ ⎇ ▤ ✎ Σ` (left)   | add a repo · git across the grid · board · saved prompt · spend | `⎇` grows a `●` when any repo is dirty  |
| the title (centre)   | rename this grid (stored per session, so `pdev` and `wdev` can differ) | right-click = theme menu · scroll = cycle themes |
| the dots (centre)    | jump to that pane — colored like the border glyphs       | amber + blinking = that pane is low on context |
| `▲ ▼` (right)        | page the active pane up / down — half a screen in Claude's fullscreen renderer, tmux copy mode in a plain shell | the wheel over either chip does the same; built for touch clients, see the gotchas |
| `⛶ ▦ 🔔 ☔ 🐇 🎉 ⇄` (right) | zoom · pane layout · mute notifications 1h · screensaver now (this terminal only) · jump to the neediest pane · party mode · broadcast | `🔕` while muted; the chip flips back on its own |
| `▦`                  | the layout menu — tiled / columns / rows / main-left / main-top | scroll it to cycle, same as `prefix+Space` |
| `theme: <name>`      | the theme menu                                           |                                               |
| `≡`                  | the main menu — options / help / quit                    | options gathers theme, title, pane layout, mute, party, broadcast, screensaver + its delay and sound in one place; `p` previews the saver |
| `?`                  | the cheatsheet                                           |                                               |
| a pane               | right-click for every grid action on that pane           |                                               |
| a pane's border      | right-click to recolor that repo (remembered across launches) |                                          |

## Popups instead of pane-stealing

Cross-repo git status, the shared board, the prune log and the prompt picker
are all one keypress or one click away, without spending grid real estate on
a control shell.

![Cross-repo git status in a popup: branch, ahead/behind, dirty count and last commit for every repo in the grid](docs/images/repo-status.png)

Four sessions in four repos can't see each other, so the one that just
changed an API contract can't warn the one that consumes it. `grid-note "…"`
appends to a per-grid markdown file, and a `SessionStart` hook injects it
into every pane's context at startup — no per-repo `CLAUDE.md` wiring needed.

![The shared cross-repo board, with a note from each pane](docs/images/board.png)

Saved prompts live in `~/.config/claude-code-grid/prompts/`; the filename is
what you pick, the contents are what gets sent, as a bracketed paste so a
multi-line prompt arrives as one message.

![The saved-prompt picker, with a preview of the selected prompt](docs/images/prompts.png)

## Themes

Fourteen of them, **per session** — so the work grid and the personal grid
can look nothing alike on the same machine, and you always know which one
you're typing into. Right-click the title (or click the `theme:` chip) for
the menu, scroll the title to cycle, or click `🎉` to let it cycle on its
own. The choice is remembered per session and survives a restart.

![The theme menu: fourteen session-scoped themes with colour swatches](docs/images/themes.png)

Themes restyle the chrome *and* the body — title accent, the `?` button, the
status ground, pane backgrounds (the active pane a shade apart), the
copy-mode highlight, the menus. The semantic colours stay fixed: blocked-red
and done-green mean the same thing in every theme.

![The grid in the synthwave theme](docs/images/theme-synthwave.png)

Ten idle minutes and every client dissolves into a screensaver, drawn in the
active theme's accent. Any key or click wakes it; `Ctrl-\`, the `☔` chip, or
the pane right-click menu run it on demand — in that terminal only, so a
tap in one window doesn't black out the others.

Which one is per session, on the options screen under **screensaver**:

| | |
|---|---|
| `matrix`    | half-width katakana falling in the accent — the original |
| `starfield` | warp-speed stars streaming out of the centre |
| `life`      | Conway's game of life, cells aging from white to accent, reseeding when it settles |
| `pipes`     | box-drawing pipes wandering in the grid's border palette |
| `fire`      | a fire burning up the screen, its palette derived from the accent — the matrix grid burns green, nosferatu burns red |
| `bounce`    | the CLAUDE logo, recolouring on every wall, with a running tally of exact corner hits |
| `rain`      | weather: drops leaning on a wind that swings, splashing where they land |
| `snow`      | weather: flakes that drift, settle into drifts, slump when a drift gets too steep, and eventually thaw |
| `volley`    | arcade: two machines play paddle tennis to 11, big score digits, the rally quickening every fourth return |
| `bricks`    | arcade: a paddle knocks down a wall of palette-coloured bricks, each row its own note; three lives, faster every level |
| `invasion`  | arcade: a formation marches down on one cannon over crumbling bunkers, to a four-note bass line that speeds up as it thins; a saucer crosses now and then |
| `serpent`   | arcade: a snake hunts food until it ties itself in a knot, flashes, and starts over |
| `standby`   | the status screen — see below |
| `heartbeat` | the last hour as a timeline — see below |
| `random`    | a different effect each lock; rolls the twelve above, never the two status screens |

`p` on the options screen previews the selected saver right there in the
popup; any key comes back.

### The arcade

The four arcade savers play themselves, and play *imperfectly* on purpose — a
paddle that never misses rallies forever, and a screensaver that never changes
is a still image. So each machine picks where on itself it means to meet the
ball, and now and then picks wrong; the cannon dodges bombs but only ever has
one shot in the air; the snake is greedy with one cell of lookahead and
eventually traps itself. High scores are kept in `$GRID_CONFIG/hiscore.<game>`.

They make noise if you ask. **screensaver sound** on the options screen
(`@grid_saver_sound`) is `off` by default — a terminal that starts beeping ten
minutes after you leave your desk is not a surprise anyone wants — and the 🔔
mute chip silences it like everything else:

| | |
|---|---|
| `low` `med` `high` | chiptune — square waves, sweeps and noise, synthesised once by `scripts/grid-sound.sh` into `$GRID_CONFIG/sounds` (needs `perl`; played with `afplay`, or `paplay`/`aplay` on Linux) |
| `bell` | a terminal bell on points, lives and levels only |

The chiptune plays on **the machine running tmux**. From an iPad through the
VS Code tunnel, that's the Mac on the other end — use `bell` there: the lock
command writes straight to the client's tty, so the bell rings on the screen
in front of you. `scripts/grid-sound.sh test` plays the whole bank.

### The two that earn their keep

Every other saver hides the dashboard. These enlarge it.

**`standby`** is the room-readable now: a block clock, the rollup counts at
size, and every pane with its state, how long it has been in it, and a context
meter. `@cl_ctx` is percent *remaining*, so the bar empties as a pane fills up
and turns amber then red — a pane about to compact is visible from the doorway,
which a two-digit number never was.

**`heartbeat`** is the hour behind you, which the grid could never answer
before: pane options hold the current state and forget every stretch before it.
`pane-state.sh` now appends each transition to
`$GRID_CONFIG/ledger/<session>.log`, and `heartbeat` replays it as one row per
pane, a cell per time bucket, coloured in the same language as the borders — so
a red band *is* the twenty minutes that pane spent blocked while you were at
lunch. Totals underneath say where the hour went. A fresh ledger still draws
truthfully: the live `@state_since` covers the current stretch.

### The gate, and the wake

A grid that went idle with a pane sitting on `▲` used to dissolve into rain
anyway, painting over the one thing the dashboard exists to surface. Now the
lock still fires, but whenever a pane is blocked on you it renders `standby`
instead of whatever you picked — the blocked pane gets bigger, not hidden. Set
`@grid_saver_gate` to `off` to always get the effect you chose.

Coming back, the screensaver says what you missed. It knows how long it held the
screen and what every pane was doing when it took over, so on the way out it
toasts the difference — `away 14m · ✔ 2 finished · ▲ smoothieking-ui blocked
6m`. Silent when nothing changed, silent for a lock under a minute, and
`@grid_saver_summary off` disables it.

![The matrix-rain screensaver](docs/images/screensaver.png)

### Rain behind the clock

The gate above has an obvious cost: a blocked pane takes away the screensaver
you actually picked. `@grid_saver_backdrop` gives it back. Name an effect —
`matrix`, `starfield`, `pipes`, `rain`, `snow`, or `random` — and it runs
*underneath* the standby panel, which floats on it. `off` is the default, and
it applies to `standby` only; `heartbeat` fills the width with data and has no
ground to show anything through.

`@grid_saver_opacity` is what makes that readable. There is no alpha on a
terminal — a cell holds one glyph in one colour and whatever was under it is
gone — so what it really does is fade the effect toward the session's own
`@theme_bg`: `100` is exactly how the savers have always looked, `0` is the
background, and the ocean grid fades into navy while the nosferatu grid fades
into black. Left unset it means *full strength alone, dimmed under the panel*,
because a single number could not say both. It works on any effect, so it is
also just a dimmer for a dark room. Both settings sit in the options screen
under the saver row, and both survive a server restart.

Blending happens in RGB and comes out as truecolor where the terminal admits to
it, and as the nearest cell of the xterm 6×6×6 cube otherwise — the lock command
writes straight to the client's tty, so tmux's `RGB` override is not the thing
that decides. On the cube path neighbouring brightness levels can quantize onto
the same colour below about 50%, which is why each level also carries the faint
or bold attribute the savers used to spell by hand.

### Adding one

A saver is a file — `scripts/savers/<name>.sh` — plus the name in
`GRID_SAVERS` (`scripts/grid-lib.sh`). The host, `scripts/grid-saver.sh`, is
what tmux runs as its `lock-command`, and it has already worked out the
session, its accent and background, the real terminal size, the alternate
screen and the wake-on-any-key before it sources yours.

Define either `animate()` — your own loop, which is what an effect whose real
worker is an awk process has to do — or the composable contract: `SAVER_DELAY`
plus `saver_begin` and `saver_frame`, where `saver_frame` appends one frame's
escapes to `$frame` and the host owns the loop. Only the second kind can be a
backdrop, because a composite has to be one process: two loops writing to one
tty interleave mid-escape-sequence and paint garbage. Draw with `${SAV_SGR[0]}`
through `[3]` (faint, body, near, hot) so opacity reaches you for free, guard
each write with `sav_hidden <y> <x>` so you keep out of the panel, and add the
name to `GRID_SAVERS_BACKDROP`.

For noise, call `sav_sound <name>` with a name from the bank in
`scripts/grid-sound.sh` (or add one there — a sound is a line of segments, and
bumping `GRID_SOUND_VERSION` re-renders the bank). It costs one comparison when
sound is off, so call it freely. `sav_hiscore <game>` and
`sav_hiscore_save <game> <score>` keep a best score on disk.

## From a phone or iPad

The grid is already built for touch (chips, the `≡` menu, `▲▼` page chips),
so the remote story is just a transport: **Tailscale** to reach the Mac
without opening ports, and **mosh** so the session survives wifi drops and
wifi↔cellular handoffs, which plain SSH doesn't. Connect from Blink Shell or
Termius, type `pdev`, and you're attached to the same grid the Mac shows.

Every link in that chain fails silently from the phone ("connection refused",
or a spinner), so `grid-remote` checks them on the Mac and names the broken
one:

```
▸ grid-remote  checking my-mac

  ✓ Tailscale     connected as my-mac.tail1234.ts.net (100.101.102.103)
  ✓ Remote Login  sshd is listening on :22
  ✓ mosh          /opt/homebrew/bin/mosh-server (1.4.0)
  ✗ Firewall      on, and mosh-server has no allow rule (UDP will be dropped)
      → sudo …/socketfilterfw --add …/mosh-server && sudo …/socketfilterfw --unblockapp …
  ! Power         on battery; it will sleep, and with the lid closed it's unreachable
```

It changes nothing itself. Every fix needs sudo or a GUI click, and on a
managed machine some of them are policy calls. Once everything passes it prints
the exact `mosh --server=… user@host` line to put in the phone's client.

Three things it catches that cost the most time:

- **The firewall.** Homebrew's `mosh-server` is only ad-hoc signed, so
  "allow signed software" doesn't cover it. The Mac pops an allow/deny prompt
  nobody is there to click, and the phone sits on *Nothing received from
  server*. The rule is keyed on the Cellar path, so `brew upgrade mosh` needs it
  re-added.
- **PATH.** A non-interactive SSH login doesn't have `/opt/homebrew/bin`, so
  the client has to be told where `mosh-server` lives (`--server=`, or Blink's
  per-host *Mosh Server* field).
- **Sleep.** No tunnel reaches a sleeping Mac. On a laptop that means on the
  charger and awake (`caffeinate -s`); closing the lid ends it.

Two clients on one grid is fine: `window-size latest` (tmux's default) sizes
the grid to whichever client typed last, so the phone doesn't pin the Mac's
grid at phone size.

### When the Mac can't take incoming connections

On a managed Mac where Remote Login is locked, a **VS Code tunnel** works
instead: the Mac connects out (`code tunnel service install`), and the phone
opens it in a browser at vscode.dev. Out of the box that's an editor with a
terminal hidden in a menu. Open `remote/vscode-tunnel/` instead and it goes
straight to the grid:

```
https://vscode.dev/tunnel/<tunnel-name>/Users/<you>/dev/claude-code-grid/remote/vscode-tunnel
```

That folder's `.vscode/` has a task that runs on open (`tmux attach`, or
`pdev` if no grid is up) and settings that maximize the terminal panel and skip
the welcome page. They're workspace settings, so they apply on any device. A
workspace can't hide the activity bar, command center, or layout buttons
(vscode.dev ignores those at folder level), so set them in your own user
settings if you want that chrome gone too.

First open, once per browser:

- **Trust the folder.** Until you do, it opens in Restricted Mode and the task
  silently never runs. If no prompt appears, click the *Restricted Mode* chip
  bottom-left. Allow automatic tasks too if it asks.
- **Close the Explorer and Chat** (the layout buttons top-right, or Cmd+B /
  Cmd+Option+B). VS Code saves panel layout per folder per browser and that
  saved layout beats settings, so this can't be done from `settings.json`.
  It sticks after the first time.

Then bookmark the URL, or add it to the phone's home screen.

## Install

The repo has to live at `~/dev/claude-code-grid` — the tmux config and the
Claude hooks reference that path directly, and the installer warns if it
doesn't find itself there.

```sh
git clone https://github.com/gigadude1982/claude-code-grid ~/dev/claude-code-grid
~/dev/claude-code-grid/install.sh
```

The installer: brew-installs missing deps (`tmux`, `fzf`, `jq`,
`terminal-notifier`); creates `~/.config/claude-code-grid/` with a fresh
random ntfy topic; seeds a starter prompt library; clones **pinned**
tmux-resurrect/continuum; adds one `source` line each to `~/.zshrc` and
`~/.tmux.conf`; and merges the grid's hooks into each profile's
`settings.json` with `jq` — idempotently, backing the file up first and
leaving every other hook untouched. Re-run it any time.

Configure roots/profiles in `~/.zshrc` _before_ the source line:

```zsh
export GRID_PERSONAL_ROOT=~/dev        # default
export GRID_WORK_ROOT=~/bounteous      # default ~/work
source ~/dev/claude-code-grid/zsh/grid.zsh
```

## Features

- **The grid is a dashboard.** Claude Code hooks report each session's state
  into tmux pane options (`scripts/pane-state.sh`), and the border renders it:
  glyph, elapsed time, and a frame that turns red the moment a pane blocks on
  you — the focused pane included, which tmux makes awkward: that one border
  comes from the window-scoped `pane-active-border-style`, so it gets
  re-derived on every focus change and on any state change in the pane you're
  in. A focused pane in a neutral state wears the theme's accent rather than
  the frame tint, so "you are here" still reads at a glance.
  The status bar carries the rollup (`▲1 ✔1 ▶1`). With four sessions the
  scarce resource is your attention, not screen space — `prefix+n` (and the
  `🐇` chip) turns that into a work queue.
- **Pane borders that stay put** — repo name (per-repo color), current branch,
  live git dirty/clean indicator. Claude Code overwrites tmux's `pane_title`
  via terminal escapes, so labels ride on `@repo` pane user-options instead.
- **A title bar you can click** — one status line above tmux's own, carrying
  the grid's name, a dot per pane in that pane's state colour, and chips for
  every common action. One `MouseDown1Status` binding funnels all of them
  through `scripts/grid-click.sh` keyed on the range name, and the prefix
  keys route through the same dispatcher, so a key and its chip can't drift
  apart.
- **Reshape a running grid** — `grid-add` / `grid-drop` add and remove repo
  panes in place, instead of killing the session and re-picking (which threw
  away three healthy conversations to change the fourth). A new pane lands at
  the end, in the order `<session>.repos` already recorded, so the grid comes
  back after a restart looking the way you left it; mark one pane (`prefix+m`)
  and the next add goes right beside it instead.
- **Pick how the panes sit** — tiled is the right default at four panes and
  the wrong one at two, where tmux stacks them into rows and gives each
  conversation half the height and none of the width. `prefix+Space` (or the
  `▦` chip, or `grid-layout columns`) switches to side-by-side columns, rows,
  or one main pane with the rest beside/below it. The choice is per session,
  saved across restarts, and re-applied every time the grid changes shape —
  so `grid-add` extends the arrangement you chose instead of quietly tiling
  it back.
- **Targeted broadcast** — `prefix+b` still types into every pane, but
  `prefix+m` marks a subset first, because "commit and push" is usually right
  for three panes and actively wrong for the one mid-refactor. Saved prompts
  go to either.
- **Shared cross-repo board** — `grid-note "…"` appends to a per-grid
  markdown file that a `SessionStart` hook injects into every pane's context.
- **Per-session themes** — fourteen, chosen from a menu or cycled with the
  scroll wheel, remembered per session across restarts, with a party mode
  that walks them. A ten-minute idle timer (or `Ctrl-\`) drops every client
  into one of fourteen screensavers in the active accent — matrix rain,
  starfield, life, pipes, fire, a bouncing logo, rain, snow, four self-playing
  arcade games with optional chiptune sound — or the two that show the
  grid's state at size instead of hiding it, and toast what you missed on the
  way back out.
- **Account usage in the status bar** — 5-hour and 7-day plan windows with
  reset time and a 12-sample burn sparkline, colored by threshold, switching
  automatically between your personal/work accounts based on the attached
  session. Reads the cache maintained by
  [claude-status-line](https://github.com/gigadude1982/claude-status-line)
  — zero extra API calls. That pairing also stamps each pane with its model,
  cost, burn rate and remaining context, which is what the borders' `◆model
  $cost`, the `Σ` spend chip and its per-repo breakdown popup are drawn from.
- **Notifications** — a macOS banner (and optional [ntfy](https://ntfy.sh)
  phone push) for every session, tagged with the repo and classified by what
  actually happened: ✅ finished normally (silent, with a one-line summary of
  the last reply), 💬/⚠️/❓ waiting on you (sound — permission prompt, plain
  input, or an interactive dialog get distinct icons), ❌ the turn died on an
  API error (sound). The phone push only fires once the Mac's been idle a
  while (`ioreg` HID idle time), so you're only pinged when you've actually
  walked away. Click a banner (or tap the push, if you've set
  `NTFY_CLICK_URL`) to jump straight back to the pane that sent it. The `🔔`
  chip mutes everything for an hour and un-mutes itself.
- **ASCII art splash screens** — each pane opens on a full-pane art piece
  (rocket, skull, storm cloud, block-letter CLAUDE, …) tinted to match its
  border color. The piece is chosen by **hashing the repo name**, so a repo
  keeps the same art forever and becomes recognisable before you've read the
  label. `GRID_SPLASH_ART=<name>` pins one; panes too small for art get just
  the repo/branch line. Claude Code runs on the alternate screen, so the
  splash is also what you land back on whenever it exits.
- **Worktree auto-cleanup** — if you run Claude through a `--worktree` wrapper,
  each pane's auto-created worktree is tracked the moment it appears and
  removed at teardown **only if** it has no uncommitted changes and no commits
  unreachable from other branches; everything else is kept and logged
  (`prefix+L`). Sweeps run at stop, on tmux session close, and at next launch —
  so kill-server and reboots can't leak worktrees. `pdev-sweep` catches the
  ones that were never tracked in the first place.
- **Reboot persistence that actually resumes, one grid at a time.** Continuum
  auto-saves every 10 minutes. When you launch a grid, `start-grid.sh` reads
  that grid's latest save and starts Claude with `--continue` in every repo
  that was running and has a stored conversation. If the repos are the same,
  hand-dragged pane sizes come back too. Only the grid you open is resumed, so
  `wdev` after a reboot doesn't wake up `personal`. `pdev-stop`/`wdev-stop`
  (and the menu's quit) mark a grid as stopped on purpose, so it starts fresh
  next time.

## Repo layout

```
scripts/         the engine + helpers (all standalone, no state in-repo)
  start-grid.sh    builds the session; grid-pane.sh dresses each pane
  grid-lib.sh      shared helpers (sourced, POSIX subset — see gotchas)
  splash.sh        the per-repo ASCII art splash

  pane-state.sh    Claude hook → per-pane @state (the dashboard's input)
  pane-border.sh   border label; grid-rollup.sh → status-bar rollup
  grid-dirty.sh    the ⎇ chip's dirty dot; tmux-usage.sh → plan usage
  grid-cost.sh     the Σ spend chip + its per-repo breakdown popup

  grid-click.sh    the dispatcher every chip AND every popup key routes through
  grid-theme.sh    the 14 themes: apply / load / cycle / party / menu
  grid-layout.sh   pane arrangement: tiled / columns / rows / main-*, per session
  grid-color.sh    per-repo border colour menu, persisted per session
  grid-saver.sh    the screensaver host (tmux lock-command); grid-rain.sh is an alias
  savers/*.sh      one file per effect: matrix, starfield, life, pipes, fire,
                   bounce, rain, snow, the arcade (volley, bricks, invasion,
                   serpent), plus standby + heartbeat, the status screens
  grid-sound.sh    chiptune bank for the arcade savers: synth, cache, play
  grid-next.sh     prefix+n / 🐇 attention queue
  grid-mark.sh     ⦿ mark a pane for targeted broadcast
  grid-add/drop.sh reshape a live grid
  grid-prompt.sh   saved-prompt picker → current pane or marked panes
  grid-board.sh    shared cross-repo board (note / show / SessionStart inject)
  grid-git.sh      cross-repo git popup; grid-log.sh → the prune log popup
  grid-help.sh     prefix+? cheatsheet
  grid-menu.sh     prefix+Esc / F1 / ≡ main menu — OPTIONS / HELP / QUIT, btop-style
  grid-options.sh  the options screen: theme, title, layout, mute, party, broadcast, rain
  grid-restore.sh  relaunch with --continue after a manual prefix+Ctrl-r restore
  grid-save.sh     continuum autosave wrapper: one save at a time, no duplicates
  grid-remote.sh   remote-access doctor: Tailscale / sshd / mosh / firewall / sleep

  claude-notify.sh      Claude hook → macOS banner + ntfy push, classified by
                        event (Stop/StopFailure/Notification type)
  grid-notify-click.sh  "click for more details" — jump to the pane that
                        fired a banner (invoked by claude-notify.sh's -execute)

  track-worktree.sh     records a pane's auto-created worktree as it appears
  prune-worktrees.sh    the safe-prune itself
  prune-dispatch.sh     session-closed hook → prune the right grid
  grid-sweep.sh         pdev-sweep: prune untracked worktrees too
zsh/grid.zsh     pdev/wdev command families, claude_tracked launcher
tmux/grid.tmux.conf
config/ntfy.conf.template
remote/vscode-tunnel/  open this over a VS Code tunnel → straight into the grid, full screen
docs/images/     the screenshots in this README
install.sh
```

Runtime state lives in `~/.config/claude-code-grid/`: `<session>.repos` (last
picker selection), `<session>.env` (root/profile, for restore),
`<session>.worktrees` (tracked worktrees), `<session>.colors` (hand-picked
repo colours), `theme.<session>` (chosen theme), `saver.<session>` (chosen
screensaver — a file as well as an option, because tmux options don't survive a
server restart), `sound.<session>` (screensaver sound level), `sounds/`
(the synthesised chiptune bank), `hiscore.<game>` (arcade high scores),
`layout.<session>` (chosen pane arrangement),
`ledger/<session>.log` (every pane state transition, appended by
`pane-state.sh`, read by the `heartbeat` screensaver, trimmed when it passes
5000 lines), `<session>.board.md` (shared board), `<session>.log` (prune
decisions), `prompts/` (prompt library), `ntfy.conf` (your topic — keep
private).

## Hard-won gotchas encoded here

- **`display-popup -e` does not expand formats.** `-e "GRID_SESSION=#{session_name}"`
  hands the script inside the popup the literal string `#{session_name}`, so
  it resolves to no grid and the popup comes up empty — silently, because
  there's nothing wrong with the syntax. `run-shell` *does* expand its
  command, so every popup key goes through `grid-click.sh` with the values
  already substituted. (Verified on tmux 3.7b, both from a key binding and
  from the command line.)
- **macOS's awk rejects a literal newline in a `-v` assignment.** `awk -v
  pres="$(one\nper\nline)"` dies with `newline in string` on BWK awk 20200816
  (the system awk), which is how `grid-add`'s "hide repos that already have a
  pane" filter came to empty the whole picker as soon as a grid had two panes
  to exclude — and it looked like "no repos left to add", not like an error.
  Multi-line data goes in as a first input file (`NR == FNR`) instead.
- `tmux set-option -p` without `-t` targets the window's _active_ pane, not
  the pane running the command — always pass `-t "$TMUX_PANE"`.
- **tmux's `even-horizontal` is the layout everyone else calls a vertical
  split.** The name describes the axis panes are arranged *along*, not the
  orientation of the divider, so `even-horizontal` puts them side by side in
  columns and `even-vertical` stacks them in rows. Nothing in the grid's UI
  says "horizontal" for that reason — the layout menu, `grid-layout` and the
  cheatsheet all say `columns` and `rows`, and `grid_layout_name()` maps both
  spellings onto tmux's.
- **`resize-pane -Z` is a toggle, not an unzoom**, so "unzoom before you
  re-arrange" fired blind will *zoom* an unzoomed window and hide the new
  layout behind one pane. `grid-layout.sh` asks `#{window_zoomed_flag}` first.
- **`pane-border-style` is per-pane but `pane-active-border-style` is
  per-window**, so the pane you are focused on does not wear the style its
  own state set — it wears one option shared by the whole window, which
  defaults to green and therefore said "finished its turn" about whatever
  pane you happened to be in. There is no per-pane version of it: it has to
  be re-derived from the active pane, both when focus moves
  (`after-select-pane`) and when that pane changes state.
- **`#()` in a format is cached** and only re-runs on `status-interval`, so a
  state glyph rendered by a shell script lags the actual transition by up to
  15s. The glyph is drawn with native `#{?...}` conditionals on `@state`
  (instant); only git and elapsed time go through the script.
- **A comma inside `#{?...}` is the argument separator**, so styles in a
  conditional must be written `#[fg=colour203]#[bold]`, never
  `#[fg=colour203,bold]` — the latter splits the conditional in the wrong place.
- **An unquoted `#{...}` in a tmux command argument starts a comment.**
  `-e GRID_SESSION=#{session_name}` is a syntax error that swallows the rest
  of the line; it must be quoted.
- **A `display-popup` is not a pane** — a script running in one can't ask tmux
  which pane it's in, and falling back to "the current client's session" makes
  a popup act on the wrong grid. The bindings capture `#{pane_id}` /
  `#{session_name}` / `#{client_name}` at press time and pass them in as
  arguments.
- **Killing the last session takes the server, and the server takes its
  hooks with it.** `session-closed` fires `prune-dispatch.sh` per session,
  which is enough while the server lives — but the menu's "quit everything"
  kills the final session too, and a hook's `run-shell` can go down with the
  server before it finishes. `grid-menu.sh` spawns the follow-up prune under
  `nohup` *before* the kills, so it outlives the SIGHUP that takes the popup.
  Pruning twice is fine and already the shipped behavior (`pdev-stop` prunes
  directly while the hook fires for the same session): `prune-worktrees.sh`
  rewrites its state file and skips worktrees that are already gone, and the
  sleep keeps the two staggered rather than concurrent.
- **A popup sized from a percentage will clip its own content.** The
  cheatsheet is a fixed 45 lines by 89 columns and a popup only gets
  `height - 2` usable rows, so it's sized absolutely — undersize it and the
  sheet's own title scrolls off the top before you can read it.
- **A finger scroll on an iPad never reaches tmux.** Through a VS Code
  tunnel the terminal is xterm.js, which reports a tap as a click but (until
  its March 2026 touch work ships in the client you're holding) answers a
  finger scroll by scrolling its own viewport — empty, because tmux draws
  full-screen. Neither the grid's mouse mode nor Claude's own mouse tracking
  is at fault: no wheel event is ever generated. The `▲ ▼` chips are the
  workaround — a tap survives the trip, so they send PageUp/PageDown to the
  active pane (or page tmux copy mode in a plain shell). PageUp/PageDown on
  an attached keyboard, or an SSH client that does translate touch (Blink),
  work too.
- **The plan-usage cache holds floats.** `28.999999999999996` doesn't fit the
  status bar, and worse, `[ 28.99 -ge 85 ]` errors and takes the else branch —
  so a maxed-out window would have been painted green. `tmux-usage.sh` rounds
  on the way in.
- `$TMUX_PANE` is inherited all the way down tmux → shell → claude → hook (and
  → Claude's Bash tool), which is what lets a hook address its own pane. But a
  hook that fires for *every* Claude session must verify it landed on a pane
  with `@repo` set — otherwise a session started in an ordinary terminal
  resolves to the most-recently-used tmux session and gets another grid's
  context injected as fact.
- **A locked client is hidden from `list-clients`**, so anything that wants to
  find the client currently showing the screensaver has to go through
  `session_attached_list` instead.
- Claude encodes a project directory by replacing every non-alphanumeric
  character with `-` (`/Users/x/dev/foo` → `-Users-x-dev-foo`). Checking for
  that directory is how `grid-restore.sh` knows whether `--continue` will work;
  bare `--continue` errors out when there's no stored conversation.
- `git branch --contains` prefixes branches checked out in other worktrees with
  `+` (not `*`) — strip both or a worktree's own branch looks like "reachable
  elsewhere" and safe-prune isn't safe.
- tmux-continuum must load _after_ `status-right` is set (it injects its
  autosave trigger into it), and its master branch has shipped broken — stay on
  the pinned tags.
- Continuum's auto-restore is off on purpose. It restores _every_ saved
  session about a second after _whatever_ starts the tmux server, so `wdev`
  woke up `personal` too. Because it ran in the background, it also raced
  `start-grid.sh`: saved panes got merged into the grid being built, and
  `grid-restore.sh` typed a second `claude` into panes that already had one.
  Resuming lives in `start-grid.sh` instead (`grid_saved_file` in
  `grid-lib.sh`).
- Two continuum autosaves can start together, because its trigger sits in
  `status-right` and the second status line expands that more than once. In
  the same second they write every line twice and can leave resurrect's `last`
  pointing at a deleted file. `scripts/grid-save.sh` sits in front of
  `save.sh` with a lock and a 30-second floor. It is set as
  `@resurrect-save-script-path` _after_ resurrect loads, because loading
  resurrect sets that option to its own `save.sh`.
- zsh expands aliases inside function bodies at _definition_ time; the grid
  launches Claude via `CLAUDE_CONFIG_DIR=... claude` rather than profile
  aliases for exactly that reason.
- zsh arrays are 1-indexed and bash's are 0-indexed, so `grid-lib.sh` — sourced
  by both — keeps to a space-separated string plus `awk` indexing.

## Requirements

macOS, zsh, Homebrew, and tmux 3.3 or newer — that's the floor the title line
implies, since it is built on `fill=` styles and `range=user|` status ranges.
Developed and tested on tmux 3.7, which is the only version any of this has
actually been run against.
Notifications need `terminal-notifier`; the usage readout, the `Σ` spend chip
and the borders' model/cost need claude-status-line's statusline (all
optional — each degrades to nothing). Remote access from a phone needs
Tailscale and `mosh` (also optional; `grid-remote` says what's missing). Linux would need light porting
(`ioreg`, `terminal-notifier`, `getconf DARWIN_USER_TEMP_DIR`).

## License

MIT
