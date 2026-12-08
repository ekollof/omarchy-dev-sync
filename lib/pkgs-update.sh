#!/bin/bash

# Fast-forward the omarchy-pkgs checkout when it is clean and on its default
# branch. Package builds still use a disposable worktree; this only keeps the
# user's checkout current. Never stashes, resets or merges local work.
update_pkgs_checkout() {
  local repo=$1 remote=${2:-origin} enabled=${3:-1}
  local base current target merge_output
  (( enabled )) || return 0
  [[ -d $repo/.git ]] || return 0

  if ! git -C "$repo" fetch --quiet "$remote" --prune 2>/dev/null; then
    echo "Warning: could not fetch $remote for $repo; packaging checkout not updated." >&2
    return 0
  fi
  base=$(git -C "$repo" symbolic-ref --quiet --short "refs/remotes/$remote/HEAD" 2>/dev/null) || base=""
  if [[ -z $base || $base != "$remote/"* ]]; then
    echo "Warning: could not resolve the $remote default branch for $repo; packaging checkout not updated." >&2
    return 0
  fi
  base=${base#"$remote/"}
  target=$(git -C "$repo" rev-parse --verify "$remote/$base" 2>/dev/null) || return 0
  [[ $(git -C "$repo" rev-parse HEAD) != "$target" ]] || return 0
  current=$(git -C "$repo" symbolic-ref --quiet --short HEAD 2>/dev/null) || current=""
  if [[ -z $current ]]; then
    echo "Warning: packaging checkout is detached; not updated." >&2
    return 0
  fi
  if [[ $current != "$base" ]]; then
    # Keep the local default branch current behind a packaging integration
    # checkout. Ignore refs checked out in another worktree.
    git -C "$repo" fetch --quiet "$remote" "$base:$base" 2>/dev/null || true
    return 0
  fi
  if ! git -C "$repo" diff --quiet || ! git -C "$repo" diff --cached --quiet; then
    echo "Warning: packaging checkout has local changes; not updated." >&2
    return 0
  fi
  if ! git -C "$repo" merge-base --is-ancestor HEAD "$target"; then
    echo "Warning: packaging checkout $base has diverged from $remote/$base; not updated." >&2
    return 0
  fi
  if ! merge_output=$(git -C "$repo" merge --ff-only --quiet "$target" 2>&1); then
    echo "Warning: could not fast-forward packaging checkout $base; not updated." >&2
    [[ -z $merge_output ]] || printf '%s\n' "$merge_output" | sed 's/^/  /' >&2
    return 0
  fi
  echo "Updated omarchy-pkgs $base to $(git -C "$repo" rev-parse --short HEAD)."
}
