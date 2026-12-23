---
name: omarchy-dev
description: Use when working on Omarchy source contributions from a dev-linked checkout — integration branch rebuilds with omarchy-dev-sync (source integration-prs and packaging integration-pkgs), PR branches, gh PR checks. Triggers on omarchy dev, dev link, omarchy-dev-sync, integration branch, integration-pkgs, package integration, PR updates or comments.
license: MIT
---

# Omarchy Dev Setup

This machine contributes to Omarchy from a dev-linked fork checkout. The live
desktop runs the checkout, and all open source PRs are tested together on one
integration branch; open packaging PRs are tested together on a second,
packaging integration branch.

## Before anything

Re-read the agent instructions before starting any task. They are the
contract for how work happens on this machine and they change over time:

- `~/.agents/AGENTS.md` — instructions for every coding agent.
- `~/Work/omarchy/AGENTS.md` (staging area), plus the current-state
  summary in `~/Work/omarchy/MEMORY.md`.
- `AGENTS.md` in the checkout you will touch (usually `~/src/omarchy`),
  plus the matching guide under its `agents/skills/` for the area of
  the change.

Do not rely on remembered copies from earlier sessions; read the files
as they are now, then proceed.

## Layout

- Checkout: the Omarchy clone (default `~/src/omarchy`), dev-linked via
  `omarchy dev link`, so the session `OMARCHY_PATH` points here.
- Remotes inside the checkout: one remote for upstream (`omacom/omarchy`,
  default name `origin`) and one for your fork (default name `fork`).
- Base branch: `quattro` (upstream's dev branch). Override with
  `OMARCHY_DEV_SYNC_HEAD` or `head=` in the config file.
- Sync script: `omarchy-dev-sync` (this repo's `omarchy-dev-sync`
  executable, typically symlinked onto PATH as `omarchy-dev-sync`).
  Config lives in `~/.config/omarchy-dev-sync/config`
  (`repo`, `upstream`, `fork`, `head`, `integration`, `self_update`, `package_sources`, `pkgs_repo`,
  `pkgs_prs`, `pkgs_update`, `pkgs_integration`, `pkgs_push`, `runtime_packages`) and optional `extra-branches` / `extra-prs` (override the directory with
  `OMARCHY_DEV_SYNC_CONFIG`; environment variables win over the file).
  Defaults: `repo=~/src/omarchy`, `upstream=origin`, `fork=fork`,
  `head=quattro`, `integration=integration-prs`,
  `pkgs_repo=~/Work/omarchy/omarchy-pkgs`, `pkgs_prs=1`, `pkgs_update=1`,
  `pkgs_integration=integration-pkgs`, `pkgs_push=1`.
- `integration-prs` (or your configured `integration` name): disposable
  integration branch = `$upstream/$head` plus a merge of every open PR. It
  is the normally-active checkout so the live desktop runs all PRs together.
  **Never edit it directly** — it is rebuilt by the script and force-pushed
  to the fork with `--force-with-lease`.
- Packaging checkout: omarchy-pkgs (default `~/Work/omarchy/omarchy-pkgs`),
  fast-forwarded on its default branch when clean. A persistent
  `integration-pkgs` branch is rebuilt from that base plus your open
  omarchy-pkgs PRs and checked out for the package build, so the checkout
  ends on `integration-pkgs`, not its default branch — that is expected, not
  a diverged master. **Never edit `integration-pkgs` directly**; like
  `integration-prs` it is a disposable rebuild force-pushed to the fork with
  `--force-with-lease` (unless `pkgs_push=0`), and local and fork copies can
  diverge between syncs. A dirty checkout or one with `integration-pkgs`
  checked out elsewhere falls back to a disposable worktree and leaves the
  persistent branch stale for that run; check the sync log before claiming
  it current. The branch is pushed to the packaging `fork` remote when
  present. Set `pkgs_update=0` to leave the checkout untouched,
  `pkgs_push=0` to keep the branch local, or point `OMARCHY_PKGBUILDS_DIR`
  at a directory to use those PKGBUILDs as-is and skip the checkout update,
  branch rebuild and PR merge. Set `pkgs_prs=0` (or
  `OMARCHY_DEV_SYNC_PKGS_PRS=0`) to build only the upstream default branch.

## Workflow

1. Do feature/fix work on the individual PR branch (`fix/...`,
   `feature/...`), never on either integration branch (`integration-prs`,
   `integration-pkgs`).
2. Commits are atomic with succinct messages (e.g. `fix(bar): ...` plus a
   matching `test(bar): ...` commit, following the branch's existing style).
3. Push the PR branch (use `--force-with-lease` if local history was
   rewritten; these are personal fork branches).
4. The script checks its own remote tracking branch first, fast-forwards a clean checkout, and restarts with the original arguments when updated. Local changes or ahead/diverged history are preserved; fetch failures warn and continue. Use `--no-self-update`, config `self_update=0`, or `OMARCHY_DEV_SYNC_SELF_UPDATE=0` to opt out.
   Startup installs missing omarchy-dev skills as symlinks in standard Agents, Claude, OpenCode and Codex skill directories, creating parents as needed. Existing copied skills refresh with backups; symlinks into this checkout follow updates, and unrelated symlinks are preserved. This runs even with self-update disabled; --help does not install skills.
   Before restarting, the persistent dev link is checked against the synced repo. Known Omarchy stable/rc package and Arch mirror URLs are aligned with edge with backups, retaining custom config. After this check, sync runs the integrated checkout’s full system updater before rebuilding dev/runtime packages. It also runs with --no-pkg; opt out with --no-package-sources, package_sources=0, or OMARCHY_DEV_SYNC_PACKAGE_SOURCES=0.
   Run `omarchy-dev-sync` from anywhere to rebuild and push the integration
   branch, refresh stale dev packages, and restart the live shell. It ends
   back on the integration branch. A secure session lock defers the shell
   restart with guidance instead of failing the sync; the build loads at the
   next login or after `omarchy restart shell`. Flags: `--no-restart` skips the shell
   restart, `--no-pkg` skips the package rebuild. The package refresh
   includes your open omarchy-pkgs PRs (merged into `integration-pkgs`, or a
   throwaway worktree when the checkout is dirty or that branch is checked
   out elsewhere), so verify packaging changes by running the sync and checking the
   installed packages, not just the checkout. Report both integration heads
   and push results (`integration-prs` plus `integration-pkgs`) when a sync
   is part of the answer; a pushed branch alone does not prove the packages
   installed.
   `extra-prs` can include reviewed upstream PRs by other authors, one number
   per line. No duplicate fork PR is needed.
   Closed/merged and deleted PR selections are removed automatically from
   extra-prs. Deleted PRs require a successful repository access check;
   status/authentication/network errors preserve the file and stop the sync.
   Runtime packages (default `quickshell`) rebuild when their recipe/patch, declared Qt dependencies, or
   installed version changes, independently of privileged-helper skew. The
   merged packaging tree takes priority over bundled recipes. Dev packaging-only
   changes also trigger a refresh. `--no-pkg` skips both paths.
   Qt 6.12 automatically selects compatibility PR14511 until upstream provides ShellColor or qualified Commons.Color. The qualified replacement suppresses obsolete PR14511 even in extra-prs. Verified mechanical rename/qualification conflicts preserve local behavior without a per-machine rerere cache. User plugin palette references migrate with backups before restart, including previous ShellColor migrations; broader conflicts still stop the sync.
   Compatibility workarounds live in independently removable quirks/<id> directories with phase hooks and retirement conditions (quirks/README.md). Config disabled_quirks or OMARCHY_DEV_SYNC_DISABLED_QUIRKS can disable named quirks; retire a fix by removing its directory.
5. Verify with focused suites first (`bash test/shell.d/<area>-test.sh`),
   then `./test/shell` and/or `./test/cli` as appropriate.

## Repo conventions (in the Omarchy checkout)

- Read `AGENTS.md` and the matching guide under `agents/skills/` before
  editing: `shell-dev.md` for Quickshell UI under `shell/`,
  `visual-verification.md` for UI changes, `acceptance-tests.md` for
  `test/acceptance.d/`.
- Never rewrite `shell/plugins/bar/widgets/` files wholesale (Nerd Font
  glyphs get stripped); use targeted edits.
- QML changes take effect via `omarchy-restart-shell`.

## Checking PRs

PR ownership follows GitHub CLI's active account through `--author @me`, for both source and packaging repositories. Use `gh auth switch` to change accounts; Git remotes determine repository/fork URLs independently of the active account.

- List your open PRs: `gh pr list --repo <upstream-slug> --author @me --state open`
  (the script derives `<upstream-slug>` from the upstream remote URL).
  Packaging PRs live in a different repo: `gh pr list --repo
  omacom/omarchy-pkgs --author @me --state open`.
- Details, comments, reviews: `gh pr view <n> --repo <upstream-slug> --json
  comments,reviews,mergeable,mergeStateStatus`, `gh pr checks <n> --repo
  <upstream-slug>`.
- `mergeable=UNKNOWN` right after upstream moves is usually GitHub
  recompute lag; a clean local `omarchy-dev-sync` rebuild means no real
  conflict.
- Cross-check both integrations before reporting state: every open source
  PR head is an ancestor of the live `integration-prs`, and every open
  omarchy-pkgs PR head is an ancestor of `integration-pkgs` (locally and,
  after a push, on the packaging fork). The omarchy-pkgs checkout sitting on
  `integration-pkgs` is the normal post-sync state. If that sync fell back
  to a worktree, used `OMARCHY_PKGBUILDS_DIR`, or did not push
  (`pkgs_push=0` or no fork remote), say `integration-pkgs` is stale or
  local-only instead of current, and verify the installed dev package
  versions (`pacman -Q omarchy-dev omarchy-settings-dev`) as the ground
  truth for what was built.
- **Never post PR comments without explicit user approval** — draft the
  reply and confirm first.
- Closing a PR drops it from the next integration rebuild, which is what
  the live desktop runs. Never close a PR whose fix is load-bearing for the
  live session until its replacement has actually merged — not when a
  canonical alternative is merely identified (closing a working menu-plugin
  fix in favor of a not-yet-merged competing PR emptied the live menu
  clone's Apps list). Closing an omarchy-pkgs PR likewise drops it from the
  next package build and the next `integration-pkgs` rebuild.

## Known environment quirks

- The script auto-resolves conflicts in
  `test/shell.d/theme-staging-test.sh` (`colour_only` / `denied` arrays) by
  merging each array against the merge base: additions from either side
  survive, while a template either side retired stays retired. Adjacent
  arrays may arrive in one conflict block. Any other conflict aborts the
  rebuild and restores the previous integration branch. Packaging fetch failures or unresolved merge conflicts stop the refresh; an unresolved
  omarchy-pkgs PR conflict also aborts the package refresh and restores the
  previous `integration-pkgs`;
  rerere can reuse a verified manual resolution, but the script does not invent
  packaging logic resolutions. Independent upstream pkgver changes and PR
  pkgrel increases in the two dev PKGBUILDs are combined automatically only
  when all remaining content merges cleanly; this also works on fresh machines
  without a local rerere cache.
- `config-test.sh`, `snapper-test.sh`, `unowned-system-paths-test.sh` fail
  without an `omarchy-pkgs` checkout — environmental, unrelated to PR work.
- Environment-specific pre-existing failures exist (e.g.
  `test/shell.d/runtime-smoke-test.sh` IPC-handler count with multi-screen
  setups). If a failure looks unrelated, verify it fails without your change
  too before chasing it.
- Never install helpers into `/usr/lib/systemd/system-sleep/` (or anywhere
  outside the repo and home) without timeout guards: a prior agent session
  put an unbinding hook there that wedged in D-state and deadlocked every
  suspend. Sleep hooks must fail open (`timeout`, tolerate errors), never
  block the transaction.

Sync now runs the integrated checkout’s `bin/omarchy-update -y` after integration and mirror alignment, before package builds and shell restart. This includes system packages and migrations. Skip with `--no-system-update`, config `system_update=0`, or `OMARCHY_DEV_SYNC_SYSTEM_UPDATE=0`. `--no-pkg` and `--no-restart` only skip their respective steps.

Failures launch Omarchy’s default agent with a private transcript under `${XDG_STATE_HOME:-~/.local/state}/omarchy-dev-sync/logs`, the failed phase, and checkout paths. Cleanup and build-lock release happen first. The original failure exit status is preserved; interruptions do not launch an agent. Skip with `--no-agent`, config `agent_on_failure=0`, or `OMARCHY_DEV_SYNC_AGENT_ON_FAILURE=0`. Agent retries inherit `OMARCHY_DEV_SYNC_TROUBLESHOOTING=1` to prevent recursive launches. A configured default agent and `omarchy-agent` are required.
