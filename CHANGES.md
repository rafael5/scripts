# CHANGES

## What this file is

A human-readable log of *why* things changed — intent, decisions, and context
that git diffs and commit messages can't capture on their own. Git records
what changed; this file records why it mattered.

It is not a substitute for commit messages, and not a changelog for end-users.
It is a personal maintenance journal for this repository.

## When to write an entry

- **After a meaningful work session** — one entry per session is enough, even
  if you made a dozen commits. Summarise what you were trying to do and what
  you decided.
- **When you make a non-obvious decision** — chose approach A over B, removed
  something intentionally, deferred something deliberately. Future you will
  not remember why.
- **When something broke and you fixed it** — what the symptom was, what
  caused it, how you resolved it.
- **Not required for** trivial edits (typo fixes, formatting), version bumps
  with no logic change, or anything fully self-explanatory from the commit
  message.

## Entry format

```
## YYYY-MM-DD — Short description of the session or change

What you were trying to accomplish, and any relevant context.

- Specific decision or action taken, and why
- What you tried that didn't work, if useful to record
- Anything left unfinished or deferred, and why

```

## Example entry

```

## 2026-11-09 — playwright-mcp pinned; file access deliberately left narrow

The wrapper started `@playwright/mcp@latest`, so every session start asked the
npm registry first and the server could change version under running
sessions. It now starts 0.0.84 from the npx cache (`--prefer-offline`), held
by `tests/playwright-mcp-test.sh`; the script is in strict mode, with nounset
off only while nvm.sh loads.

- Not done: allowing the session scratchpad and `file://` pages. In 45 days 34
  screenshots were refused for a scratchpad path and 11 `file://` pages were
  blocked, about 0.1% of input in retries. The server's only switch for either
  is `--allow-unrestricted-file-access`, which lets the browser open any local
  file, and the org's agent-code-guard keeps `esig.env` only from Bash, Read,
  Grep and Glob. Today Playwright's own `file://` block is what keeps the
  signature codes from a browser call, so it stays.

## 2026-11-09 — claude-usage: where Claude's tokens go, measured the same way every time

A one-off measurement of 45 days of Claude Code transcripts found that most
input is spent deep in long sessions (82% of input tokens sent above 200k
context) and that re-read prose files cost more than any tool. Measuring it
took two wrong passes first, so the probe became a tool instead of being
rediscovered next time.

- Two traps are built in and tested: one API response is logged once per
  content block, so calls are counted once by message id (summing lines gave
  27.6B for a true 12.0B); and a screenshot is costed as ~1,500 tokens, not as
  its base64 text (which made images look like 57% of context).
- "Context rent" — a result's size times the calls left in its session —
  ignores compaction, so it is an upper bound; compare shares between runs.
- Written in Python (stdlib only) rather than bash: it parses JSON lines.
- `tests/claude-usage-test.sh` covers both traps, the day window, and failing
  closed on an empty window or a missing folder; each trap check was red-proven
  by planting the bug.

## 2026-10-17 — data-dir-registry works from any folder

Run from certo's folder, `data-dir-registry` overwrote the registry with an
empty table, and `--check` then called the empty table current. It listed
`~/data` from inside it but tested each entry from the folder it was started
in, so every entry failed `-d`. `render` now moves into the data folder first;
the registry was regenerated in full (43 folders).

- Brought to strict mode while touched (`set -euo pipefail`, 1.0.1). That
  stopped `--check` on `~/data`: `find` and `du` exit non-zero on foia-iris's
  unreadable path, and the script is meant to count what it can and mark the
  row partial. Those measurements now tolerate the status explicitly, and the
  EXIT trap no longer trips `set -u` when `tmp` was never set.
- `tests/data-dir-registry-test.sh` holds both: rows from another folder,
  `--check` seeing a new directory, and a locked subtree counted as partial
  without stopping the write or the check.

## 2026-09-30 — RustDesk reached over Tailscale; the scripts check port 21118

RustDesk stopped answering at 14:08: minty's `--server` lost its registration
with the public rendezvous server `rs-ny.rustdesk.com`, and fresh processes at
15:00 and 16:00 got no reply to their NAT test either, while its relay port
refused outright. So it was not the backoff `rustdesk-status.sh` assumed, and
`reset` could not have fixed it. Rather than depend on a third-party server,
minty now takes RustDesk's direct IP access on port 21118, and clients connect
by its tailnet address (the MacBook Air was the first).

- The option is set with `sudo rustdesk --option direct-server Y`. Editing
  `~/.config/rustdesk/RustDesk2.toml` does not stick: the root `--service`
  holds the options and rewrote the file when `--server` respawned.
- `rustdesk-status.sh` 1.1.0: a Direct Access section (option on, listening,
  answering on the tailnet address, live sessions) decides reachability;
  rendezvous failures are warnings, for connections by ID only. `reset` refuses
  while a session is live on 21118, because killing `--server` cuts it. Strict
  mode (`set -e`) turned `(( attempts++ ))` from 0 into an exit, fixed.
- The watchdog's `check_rustdesk` (2.3.0) was wrong twice: its 21116 TCP test
  can never pass (registration is UDP), and its `pgrep` picked the root sudo
  wrapper, the lower PID, so every run would have killed the wrapper. It now
  checks for a listener on 21118, matches the real `--server`, and never kills
  while direct access is off. Tested by running the function alone with `log`
  and `kill` stand-ins, since a real kill would have cut the live session.
- `minty-health-check.sh` 1.1.0 checks the option and the listener, and is
  strict now; its output is otherwise unchanged (diffed before and after).
- Why the watchdog's timer had been off since 2026-04-15 10:15: its log shows
  the old check killing RustDesk's `--server` on every run, 543 times from
  2026-04-13 09:35, so every session dropped within five minutes. 2.3.0 was
  deployed with `install.sh` the same evening (it replaces the one installed
  copy in place; no other copy existed) and its first run logged "RustDesk: OK
  (listening on :21118 …)" without touching the live session.
  `rustdesk-status.sh check` warns if the deployed copy is ever older than the
  source, and its "enable" hint points at `install.sh`, since starting the
  timer alone would run whatever is installed. The watchdog stays `set -uo`
  (not `-e`): it reboots the machine and cannot be run whole except as root.
- Process ages (`proc_age_seconds`, the watchdog's grace timer) read the
  `/proc/<pid>` directory's mtime, which is when the entry was first looked
  up, not when the process started: 33 m reported for a process whose own log
  put its start 53 m earlier. Both now read `ps -o etimes=`. A fresh test
  process did not reproduce the gap (something on the box looked it up
  within seconds), so the red is that measurement, not a planted test. The
  old code also read a vanished process as started in 1970, past the grace
  period; it now reads 0 and is skipped. Watchdog 2.3.1, status 1.1.1.

## 2026-09-29 — The Node template typechecks its tests; two loose files kept

Found in loupe: `npm run typecheck` ran `tsc --noEmit` over the build's
config, which excludes `**/*.test.ts`, so a test importing a name that no
longer exists passed both the typecheck and the run (tsx drops an unused
import). The template had the same gap, and its guide said the opposite.
It gained `tsconfig.check.json` (88dece1). Another session then found that
the check config's `allowImportingTsExtensions` also lets a source file
import `./x.ts`, which the build rejects, and made typecheck run the build's
config first (6edec39). `@types/node` went from 22 to 24, the Node the
template pins (9b8c177). Three org repos with the same gap are the docs
repo's `proposals/test-typecheck/`.

Two files that sat untracked are kept:
- `bin/b4p-docs-open` is a link to the B4P docs helper. It pointed at
  `~/gzb/b4p-apps/workspace/`, which no longer exists; it now points at
  the helper's home in `~/gzb/b4p-vscode/b4p/tools/`.
- `install-ueberzugpp.sh` builds ueberzugpp into `~/.local` with a
  `ueberzug` shim for ranger 1.9.3. It needs sudo and the network, so it
  runs from a real terminal.

The template's toolchain was behind the repos built from it. It moved to
what the org runs: Biome 2.5, TypeScript 6, c8 11, tsx 4.23 and
simple-git-hooks 2.14. TypeScript 7 and c8 12 exist, but no org repo runs
them yet. `biome migrate` turned the old `noConsoleLog` into a `noConsole`
that allowed `log` and warned on everything else, the rule inverted. It now
allows the others, so `console.log` still warns (proved on a planted file).
`tsconfig.json` names `types: ["node"]`, which TypeScript 6 needs. On a copy
with a real install, lint, both typechecks, the tests, the build and the
audit are green, and a planted stale test import still reds the typecheck.

## 2025-11-14 — Switched package manager from pip to uv

Migrated the project tooling to uv after repeated environment reproducibility
issues with pip + venv across machines.

- Replaced requirements.txt with pyproject.toml managed by uv
- Kept requirements.txt as a lockfile export for compatibility with CI
- Decided NOT to pin transitive deps yet — too noisy, revisit if builds break
- Deferred moving to uv workspaces; overkill for now given single-package structure

```

---

<!-- CHANGES BELOW THIS LINE -->

## 2026-09-07 — Disk at 86 %: a watcher, two guards, and the `minty` verb

The root filesystem had reached 129 GB free with nothing scheduled to notice.
Measured causes: 103 GB of BuildKit cache with no GC, a 41 GB runaway log a
killed self-test left in /tmp, and Timeshift snapshotting /var/lib/docker.

- `minty-backup-watch` now measures root free space (RED < 75 GB pages,
  WARN < 150 GB rides the digest). Put here, not in `minty-health-check.sh`,
  because that script has a disk test and no caller; this one already runs at
  00:15 with the ntfy path. Thresholds in GB, env-overridable, red-proved.
- `minty-disk-guards`: one-time root script — Docker build-cache GC (20 GB),
  50 MB × 3 log rotation, Docker stores excluded from Timeshift. Applied
  2026-09-07. The dockerd restart removed `m-devbox` because its recipe is
  `docker run --rm`; the script now says so rather than reporting a failure.
- `minty status | down | up`: the operator's verb across Docker and VirtualBox.
  Deliberately NO roster — `down` records what it actually stopped in
  `~/data/minty/down.state` and `up` reads that, so `up` is the inverse of
  `down` and there is no third container list beside minty-backup's quiesce
  list and the org's engines.tsv. An `--rm` container is recorded as `rm`
  with its image; `up` names it instead of pretending to restart it.
  Self-test drives both verbs through shim `docker`/`VBoxManage` on PATH.
- Lesson recorded twice this session, so recording it here: a `trap` that
  references a `local` fires after the function returned and reads an unbound
  variable under `set -u`. Bake the path into a global before setting the trap.
- Not done: the guide's schedule table was corrected (00:00 / 00:15), but the
  cron-line comments in `minty-backup` itself were not re-read.

## 2026-08-05 — minty backup: ran it for the first time, and it is now live

Took the backup design from "written and guard-tested" to a machine that backs
itself up nightly, verifies weekly, and alarms on staleness. Layer 1 is
delivered; the tracker stays **open** for the offsite layer and a rehearsed
bare-metal restore.

The headline is not that it works — it is what running it exposed. The design
had already survived an adversarial review, and executing it still turned up
**six defects**, every one of which produced a wrong verdict rather than lost
data:

- **borg rc=1 read as failure.** A warning ("file changed while we backed it
  up") is a complete archive with a note attached. The script treated any
  non-zero as fatal, so the first run reported RED, skipped its stamp and never
  reached prune — over a good 2.9 M-file archive. Live databases guarantee that
  warning, so *every* night would have failed identically.
- **Live M/IRIS engines copied while running** — the cause of those warnings,
  and the archived database files were ones no restore could open. Fixed by
  quiescing five containers for the borg phase, restarting them under an
  EXIT/INT/TERM trap so an abort cannot leave them down.
- **`/var/lib/containerd` was never excluded.** Only `/var/lib/docker` was, so
  the containerd snapshotter's copy of the same rebuildable state was being
  archived. Found because a live `vehu.dat` warned from inside an overlayfs
  snapshot.
- **A held repo lock reported as repo corruption.** The first verification run
  collided with a by-hand `borg check`, timed out on the lock, and pushed
  *"silent bit-rot in the repo"* and *"no archives"* to the phone — about a
  healthy repo. A `2>/dev/null || true` on the archive listing had made a lock
  timeout indistinguishable from an empty repository.
- **Two restore drills that could not produce a pass/fail** — one aimed at a git
  repo being committed to all day, one pinned to an archive name that retention
  had since pruned.

The rule they share, now written into the proposal: **an operation that could
not run has learned nothing, and must not render a verdict.** Being wrong in the
"safe" direction costs exactly what a false green costs — an alarm nobody
believes next time.

Decisions and their reasons:

- **Kept the hand-rolled scripts over borgmatic**, but the argument narrowed. Six
  defects in a day is the case *for* a common tool; what kept it is that the hard
  parts here are not borg orchestration (mount sentinel, UAS/SMART rule, quiesce
  with guaranteed restart, SMR-driven weekly compact). Revisit after green nights;
  verify hook-on-failure semantics first, since the restart guarantee depends on
  it. Recorded, not dismissed.
- **Refused a bootable clone on the backup drive** — it puts the recovery system
  and the only archive on one disk, and the drive is drive-managed SMR, the wrong
  medium for a running OS.
- **`/timeshift` "35 G reclaimable" was a misread.** Timeshift snapshots are rsync
  hardlink trees sharing one ~30 G baseline, so trimming frees single-digit GB,
  not 35. `du` attributes shared inodes to whichever directory it walks first,
  which makes the oldest snapshot *look* like the thing to delete. Recorded as no
  action. `docker builder prune` was the real win: **58.32 G**, 81% → 75%.
- **Briefly marked the tracker closed and reopened it the same day.** Layer 1
  working is not the effort finished; a closed tracker quietly redefines the goal
  as whatever got built.

New tooling here: **`minty-backup-status`**, a read-only status CLI that never
takes the repo lock — because the tool you run casually mid-operation is exactly
the one that must not queue behind a borg process or invite the lock-timeout
misdiagnosis. It reads `/proc`, `df`, the stamps and the log. It also learned to
tell a stalled job from a slow one: a suspended `borg check` was misdiagnosed
twice (as slow SMR I/O, then as a passphrase prompt) before anyone read
`ps -o stat=`, which had said `T` the whole time.

Left deliberately unfinished: no offsite copy (needs decisions on provider and
which datasets are regenerable), and the bare-metal rebuild has never been
rehearsed. Both are recorded in the tracker's still-to-do table rather than
carried in anyone's head.

## 2026-08-03 — minty backup automation (steps 4 and 5 of the minty tracker)

Implemented the scriptable half of the machine backup design. Canon lives in
`~/projects/minty/docs/minty-backup-proposal.md`; only the operational guide
(`minty-backup-guide.md`) lives here, per D5 — backing up minty is a machine
concern, so it belongs on `$PATH`, not in the vista-forge org.

- `bin/minty-backup` (root, nightly 23:00) — borg to the USB drive, then a
  versioned rclone copy of the curated subset. Every guard exists because its
  absence was a measured defect: mount sentinel first, `borg info` second,
  per-phase green-only stamps, always `exit 0` on the cron path.
- `bin/minty-backup-check` (root, weekly) — the §4.3 verification calendar,
  self-scheduling from its own per-task stamp ages so a missed week self-heals.
  Treats an *unreadable* SMART as red, never as a pass; that is the whole point.
- `bin/minty-backup-watch` (rafael, daily 05:35) — reads the stamps, pushes ntfy
  on staleness. Written as a standalone script rather than a few lines inside
  the org's `local-watcher-cron.sh` as the proposal sketched: that file commits
  and pushes its STAMP with a `GH_TOKEN`, so editing it would make machine
  disaster recovery depend on a GitHub PAT. Reusing `NTFY_TOPIC` is fine;
  hosting the facility in the org is not.
- **Cron is deliberately NOT armed.** The drive is still NTFS and there is no
  repo; arming now means the nightly run aborts, never stamps, and the watcher
  alarms every morning. Three crontab lines are in the guide, to be installed
  after the first real run passes.
- Found while writing the curated subset: `~/.config` is 7.3 G, not the small
  directory the proposal assumed — 6.9 G of it is Chrome/Code/Claude/Firefox
  state. The config template ships excludes; recorded in the proposal and
  tracker.
- Bug caught by actually running the guards rather than reasoning about them:
  `die()`'s `exit` escaped `main || true`, so a cron abort would have exited
  non-zero instead of honouring the always-exit-0 rule. Fixed with a subshell,
  plus a fallback to stderr when the log is unwritable — a silent run is the
  same class of defect as everything else guarded against here.

## 2026-07-25 — Absorbed ~/claude; this repo is now the home-server repo

`~/claude` was a second home-server repo with a misleading name — it looked
like it owned Claude settings but contained none. The real Claude config is
`~/.claude/` (settings, skills, agents, hooks); the real home-server repo is
this one, which already carried `bin/`, the machine how-to guides, the hardware
report, and this journal. Two roots claiming one concern is the redundancy that
prompted the cleanup.

Absorbed here:

- `templates/{go,node,python}` — the project scaffolds `new-py-project` /
  `new-go-project` / `install-go.sh` copy from. Transferred with `git archive`
  so only tracked content moved (53 files, no build artifacts).
- `FILESYSTEM.md` — titled "Home Server Filesystem — Host: Linux Mint". It
  documents the machine, not Claude, so it belongs beside the other machine
  docs. It is now the single owner of the layout; `~/.claude/CLAUDE.md` keeps a
  short summary explicitly labelled as a projection of it. Previously both
  described the layout independently — the same two-owner shape that let
  `CLAUDE.global.md` drift 238 lines before it was deleted on 2026-07-21.
- `project-bootstrap-guide.md` — salvaged from the retired `GUIDE.md`, which
  was the only place documenting `new-py-project`, `new-go-project` and
  `claude-status`. Those three scripts have lived in `bin/` undocumented.
- The two 2026-04-26 journal entries below, carried over verbatim.

Deliberately NOT carried (the archive at `git@github.com:rafael5/claude.git`
keeps the history):

- `GUIDE.md` — a guide to the folder being retired; its subject no longer
  exists. The live parts were salvaged as above.
- `TASKS.md` — 100% stale. Every entry was marked DONE in April 2026 except one
  open item to add a remote to `~/projects/m-parser`, and that project no
  longer exists (the M-grammar work became vista-forge/tree-sitter-m).
- `memory/` — the legacy shared store, already marked "read-only, winding down,
  remove once empty" in `~/.claude/CLAUDE.md`. Its own index names
  `~/projects/README.md` as the current state of record. The two remaining
  `project_*_template.md` notes only pointed at the templates' own
  `go-dev-guide.md` / `CLAUDE.md`, which ship with the templates.
- `STATUS.md` — generated by `claude-status`, gitignored, and stale since
  2026-05-12. It should never have lived inside a repo.

Fixed while sweeping the references (a writers-sweep, not just a path rename):

- `new-py-project` / `new-go-project` symlinked every new project's
  `~/.claude/projects/<hash>/memory` to the shared `~/claude/memory`. That is
  the memory model `~/.claude/CLAUDE.md` retired — it is now "no symlinks, real
  per-project dir". The step now creates the real directory. Deleting
  `~/claude` would have left a dangling symlink in every project scaffolded
  from then on.
- `claude-status` read `~/claude/memory/project_*.md` for its focus hints and
  wrote `~/claude/STATUS.md`; `projects-index` wrote into the same dead
  directory; `gap_analysis.py` pointed at `~/claude/skills/`, which stopped
  existing some time ago.

vista-forge is untouched and stays self-contained: it ships its own
`go-cli-template`, and its only references to this repo are defensive
(`path-anchor-scan.py` treats `~/scripts/bin` as a retired path to scan for).
The personal and org Go templates must stay separate — this one ships a GitHub
Actions workflow, which the org bans under its forge-portable rule.


---

## 2026-04-26 — Synced workspace docs with actual filesystem state

The workspace docs had drifted from reality: FILESYSTEM.md and CLAUDE.md still
described a near-empty `~/projects/` (only `myapp/` + `archive/`) and a two-skill
catalog, while the machine has grown to eight active projects, ten skills, and a
second template (Go).

- **CLAUDE.md** — added the Go template to the tree; expanded the skills table to
  list all ten current skills with their `tool`/`knowledge` type; added `CHANGES.md`
  to the docs list.
- **FILESYSTEM.md** — replaced the placeholder `myapp/` project tree with the real
  list of project subdirectories (fm-web, m-parser, m-standard, music-library,
  vehu-docker-dev (archived), vista-docs, vista-docs-api, ydb), added a
  per-project status table with stack + GitHub remote, listed the ten current
  skills inline, listed actual `~/data/` subdirs, added a "Starting a New Go
  Project" section, and bumped the date.
- **GUIDE.md** — added the Go template, listed all current skills by type, and
  appended an "Active projects" section pointing back to FILESYSTEM.md.
- **TASKS.md** — closed the ydb setup tasks (GitHub repo created, install-munit.sh
  in place, Tier 1–3 dev tools landed, parser work forked to m-parser); added a
  new entry for initializing the m-parser GitHub remote once the smoke gate
  stabilizes.
- Decided to keep `CLAUDE.global.md` untouched in this pass — it was already
  accurate (its skills table matches what's in `~/claude/skills/`).

## 2026-04-26 — New-project bootstrap, workspace status, memory compaction

Three workflow improvements landed in one pass after auditing where
session-start friction was highest.

- **`~/scripts/bin/new-py-project` + `new-go-project`** — collapse the
  ~8-step "starting a new project" recipe in FILESYSTEM.md into a single
  command. Both copy the template, rename the package across source/tests/
  pyproject.toml or go.mod/Makefile, init git with the standard
  `git@github.com:rafael5/<name>.git` remote, create `~/data/<name>/{input,
  output,db}` (Python default; Go opt-in via `--data`), wire the
  auto-memory symlink at `~/.claude/projects/-home-rafael-projects-<name>/memory`
  (this was the part most often forgotten by hand because the hash isn't
  predictable), and run `make install`. Flags: `--no-install`, `--no-remote`,
  `--no-data` (py) / `--data` (go). Smoke-tested with `--no-install
  --no-remote --no-data smoketest` then deleted; everything wired correctly
  including the memory symlink.
- **`~/scripts/bin/claude-status`** — one-screen orientation across every
  project under `~/projects/` (skipping `archive/`): branch, dirty count,
  ahead/behind vs origin, last commit, and a "current focus" line pulled
  from the matching `project_<name>.md` memory file. Read-only by default
  (no `git fetch`). `--write` also dumps `~/claude/STATUS.md` (added to
  `.gitignore` — regeneratable, not a source artifact). Two design choices
  worth recording: (1) the focus matcher tries `## Status / Current focus /
  Next / Setup status / Last session` headings before falling back to the
  YAML `description:`, so legacy memory files keep working; (2) the glob
  fallback (`project_<key>_*.md`) skips files "owned" by another project,
  which prevents `vista-docs` from showing focus pulled from
  `project_vista_docs_api.md`.
- **Compacted `project_fm_web.md`** from 224 → 88 lines by splitting
  phase-by-phase narrative into a new `project_fm_web_history.md` (152
  lines, on-demand). Always-loaded version now has the headline status
  ("Phases 0–5 done, phase 6 next") instead of a phase-0 commit hash from
  several sessions ago — which is why `claude-status` was previously
  returning a stale-looking focus line for fm-web. Updated MEMORY.md to
  point at both files with a "load on demand only" note next to the
  history file.
- **`project_ydb.md`** — closed out the historical "GitHub repo not yet
  created" / "gh CLI not installed" checkboxes (both done long ago) and
  added a 2026-04-26 status block noting Tier 1–3 dev tools shipped and
  parser work forked to `m-parser`. This unsticks `claude-status`'s focus
  line, which had been showing the stale "[x] Project scaffold created"
  bullet from March.
- **Templates updated implicitly:** the bootstrap scripts also write
  per-project `GUIDE.md` and `CHANGES.md` scaffolds when the template
  doesn't ship them, so the FILESYSTEM convention ("every git repo has
  these") is enforced from day one without changing the template files.
- **Docs:** FILESYSTEM.md / CLAUDE.md / GUIDE.md updated to point at the
  new scripts; the long manual recipe is preserved in FILESYSTEM.md as a

