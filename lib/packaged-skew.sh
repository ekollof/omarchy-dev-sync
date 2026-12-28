#!/bin/bash

# Commands, sourced setup helpers and the shell tree must match the checkout
# before migrations run and before the dev package can claim this checkout's
# version. Checking only commands with privileged_copy_matches misses new
# helpers, and skipping the shell tree let packaged QML drift from the
# integration build indefinitely (shell-only changes never rebuilt).
packaged_skew() {
  PACKAGED_SKEW=()
  local installed_root=${1:-/} source_file installed_file relative
  local -a source_files=()
  for source_file in "$repo"/bin/omarchy-* "$repo"/install/helpers/*; do
    [[ -f $source_file ]] || continue
    source_files+=("$source_file")
  done
  if [[ -d $repo/shell ]]; then
    while IFS= read -r -d '' source_file; do
      source_files+=("$source_file")
    done < <(find "$repo/shell" -type f -print0 2>/dev/null)
  fi
  for source_file in "${source_files[@]}"; do
    # The installer registers this external tool locally, not as a dev package.
    if [[ $source_file == "$repo/bin/omarchy-dev-sync" && -L $source_file &&
          $(readlink -f "$source_file") == "${script_dir:-}/omarchy-dev-sync" ]]; then
      continue
    fi
    # Locally built *-core binaries (gitignored) are build artifacts, not
    # packaged commands; their packaged copies come from the recipes.
    case $source_file in
      "$repo"/bin/omarchy-*-core) continue ;;
    esac
    relative=${source_file#"$repo"/}
    if [[ $relative == bin/* ]]; then
      installed_file="$installed_root/usr/bin/${source_file##*/}"
    else
      installed_file="$installed_root/usr/share/omarchy/$relative"
    fi
    if [[ ! -f $installed_file ]] || ! cmp -s "$source_file" "$installed_file"; then
      PACKAGED_SKEW+=("$relative")
    fi
  done
  return 0
}
