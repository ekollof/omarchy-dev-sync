---
name: omarchy-daily
description: Daily read-only triage of ekollof's GitHub PRs, issues, notifications, and Omarchy source/dev-sync state. Use when asked for a daily check, PR triage, notification review, or what needs attention.
---

# Omarchy Daily

Read-only daily triage for ekollof's Omarchy work. Load the omarchy-dev and omarchy skills first; this playbook assumes both are available.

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

## Scope

- GitHub: authored pull requests and issues, review requests, mentions, unread notifications.
- Omarchy repositories: omacom/omarchy, omacom/omarchy-pkgs, omacom/omarchy-plugin-marketplace, plus external repositories where ekollof has authored PRs or issues.
- Local source state: the dev-linked checkout, PR worktrees, the integration branch, and MEMORY.md / AGENTS.md.
- This playbook is read-only by default. Never change code, push, comment, close, merge, mark notifications read, run dev-sync, or restart the shell without explicit approval.

## Read first

- /home/ekollof/Work/omarchy/MEMORY.md and AGENTS.md.
- /home/ekollof/src/omarchy/AGENTS.md.
- Use the omarchy-dev skill for PR ownership, remotes, worktrees, dev-sync behavior, and the rule against posting PR comments without approval.
- Use the omarchy skill to separate end-user configuration from source work and to check the local Omarchy state when it affects a PR or the integration build.

## Procedure

1. Confirm the GitHub account and read unread notifications.

    gh auth status
    gh api notifications --paginate --jq '.[] | select(.reason != "ci_activity") | [.repository.full_name, .subject.type, .subject.title, .reason, .updated_at, .subject.url] | @tsv'

2. List open authored PRs in the Omarchy repositories.

    gh pr list -R omacom/omarchy --author @me --state open --limit 50 --json number,title,isDraft,headRefOid,updatedAt,reviewDecision,mergeable,mergeStateStatus
    gh pr list -R omacom/omarchy-pkgs --author @me --state open --limit 50 --json number,title,isDraft,headRefOid,updatedAt,reviewDecision,mergeable,mergeStateStatus
    gh search prs --author @me --state open --limit 50 --json repository,number,title,isDraft,updatedAt
    gh search prs --review-requested @me --state open --limit 50 --json repository,number,title,isDraft,updatedAt

3. For PRs updated since the last check, or with a review request or maintainer comment, read the current head and discussion.

    gh pr view NUMBER -R OWNER/REPO --json comments,reviews,reviewDecision,mergeable,mergeStateStatus,isDraft,headRefOid,statusCheckRollup,updatedAt
    gh pr checks NUMBER -R OWNER/REPO
    gh api repos/OWNER/REPO/pulls/NUMBER/comments
    gh api graphql -f query='query { repository(owner:"OWNER", name:"REPO") { pullRequest(number:NUMBER) { reviewThreads(last:30) { nodes { isResolved path comments(first:1){nodes{author{login} createdAt body}} } } } } }'

4. Report Greptile's confidence and unresolved threads against the exact head. Treat action_required workflow runs as fork-approval gates, not failing tests. Check the run conclusion and job status before calling a check red.

5. List authored, assigned and mentioned issues.

    gh search issues --author @me --state open --limit 50 --json repository,number,title,updatedAt
    gh search issues --assignee @me --state open --limit 50 --json repository,number,title,updatedAt
    gh search issues --mentions @me --state open --limit 50 --json repository,number,title,updatedAt
    gh issue list -R omacom/omarchy-plugin-marketplace --author @me --state open --json number,title,state,labels,updatedAt

6. Check the local source state against the remote heads.

    git -C /home/ekollof/src/omarchy status --short --branch
    git -C /home/ekollof/src/omarchy worktree list
    git -C /home/ekollof/src/omarchy log --oneline -3

    Verify that each active PR head in MEMORY.md matches the remote. Do not assume a worktree matches its remote branch. Do not run omarchy-dev-sync or restart the shell unless asked.

7. Cross-check the integration branch with the omarchy-dev skill: is it behind upstream, does it contain every open PR, and is the dev-linked checkout clean.

## Noise filtering

- Do not report GitHub `mergeStateStatus: UNKNOWN`; it is recompute lag, not a conflict. Report `DIRTY`/`CONFLICTING` and real failing checks only.
- Treat `action_required` fork workflows as maintainer approval gates, not failures. Mention them once only when nothing else changed.
- Treat Omarchybot, Greptile and CI comments/pushes as bot activity. Surface them only when they change the PR head, leave unresolved threads, fail a required check, or ask a direct maintainer question.
- Ignore `ci_activity` notifications and unread notifications whose only content is a bot comment or bot push. Report human mentions, review requests, assignments and comments.
- Do not repeat unchanged PRs with full SHA/title every run. Group them as "waiting, unchanged" and list SHA/title only when state changed.
- Omit the Noise section when there is nothing actionable.

## Classification

- Needs action now: a real failing check, unresolved review comments on the current head, a merge conflict, a maintainer question, a broken integration branch, or a new actionable issue.
- Waiting on others: maintainer scope or build approval, marketplace publication, external review, or action_required fork workflows that only a maintainer can approve.
- Noise: stale check runs, fork approval notifications, bot comments with no action, and notifications already reflected in a PR or issue.
- Include the PR number, link, exact head SHA, Greptile confidence/unresolved count, and failing check names where relevant.

## Output

Use this shape, keeping it short enough to scan:

    ## Omarchy daily - DATE

    ### Needs action
    - ...

    ### Waiting on others
    - ...

    ### Notifications
    - ...

    ### Local / dev-sync
    - ...

    ### Noise
    - ...

Finish with at most three recommended actions. Ask before executing any of them.

## Hard rules

- Read-only by default. Never post a PR or issue comment without explicit approval.
- Never force-push, close, merge, mark notifications read, or run dev-sync as part of a routine check.
- Do not treat action_required fork workflows as test failures; verify the conclusion and run first.
- Do not rely on MEMORY.md as current. Refresh the state that the answer depends on.
- If nothing needs attention, say so plainly and stop.
