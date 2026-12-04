#!/bin/bash

# `gh auth status` validates the token against the GitHub API. A DNS or
# connectivity failure is therefore reported exactly like a bad credential
# ("The token in keyring is invalid"), which sends users to `gh auth login`
# for an outage they cannot fix that way.
github_auth_network_error() {
  local output=$1
  case $output in
    *'Could not resolve host'* | *'no such host'* | *'Temporary failure in name resolution'* | \
      *'dial tcp'* | *'proxyconnect'* | *'connection refused'* | *'connection reset'* | \
      *'network is unreachable'* | *'i/o timeout'* | *'TLS handshake timeout'* | \
      *'context deadline exceeded'*)
      return 0
      ;;
  esac
  return 1
}

require_github_auth() {
  local output
  if ! command -v gh >/dev/null; then
    terminal_error 'Error: GitHub CLI (gh) is not installed. Install it, then run: gh auth login --hostname github.com' >&2
    return 1
  fi
  # gh auth token reads the active account's token from local storage and does
  # not contact GitHub, so it catches "not logged in" without requiring
  # connectivity. The API validation below still rejects an expired token.
  if ! gh auth token --hostname github.com >/dev/null 2>&1; then
    terminal_error 'Error: GitHub CLI could not authenticate the active github.com account.' >&2
    echo 'Run: gh auth login --hostname github.com' >&2
    echo 'If already logged in, inspect: gh auth status --active --hostname github.com' >&2
    echo 'Check token validity and network access; use gh auth switch to select another account.' >&2
    return 1
  fi
  # Check only the active account used by --author @me. An expired token on an
  # inactive account or a different host should not block this workflow.
  if ! output=$(gh auth status --active --hostname github.com 2>&1); then
    if github_auth_network_error "$output"; then
      # The fetch and PR queries that follow fail with their own network error
      # if GitHub is still unreachable; do not turn a blip into a login prompt.
      terminal_warning 'Warning: GitHub is unreachable; could not validate the active token. Continuing.' >&2
      return 0
    fi
    terminal_error 'Error: GitHub CLI could not authenticate the active github.com account.' >&2
    echo 'Run: gh auth login --hostname github.com' >&2
    echo 'If already logged in, inspect: gh auth status --active --hostname github.com' >&2
    echo 'Check token validity and network access; use gh auth switch to select another account.' >&2
    return 1
  fi
}
