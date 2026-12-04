#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
temporary=$(mktemp -d)
trap 'rm -rf "$temporary"' EXIT
mkdir -p "$temporary/bin"
export PATH="$temporary/bin:$PATH" TEST_CALLS="$temporary/calls"

cat > "$temporary/bin/gh" <<'MOCK'
#!/bin/bash
echo "$*" >> "$TEST_CALLS"
[[ ${1:-} == auth ]] || exit 99
case ${2:-} in
  token)
    [[ ${TEST_TOKEN:-present} == present ]] || exit 1
    echo 'test-token'
    ;;
  status)
    case ${TEST_STATUS:-success} in
      success) echo 'Logged in to github.com account test' ;;
      network)
        echo 'Error: Get "https://api.github.com/": dial tcp: lookup api.github.com: no such host' >&2
        exit 1
        ;;
      invalid)
        echo 'The token in keyring is invalid.' >&2
        exit 1
        ;;
      *) exit 99 ;;
    esac
    ;;
  *) exit 99 ;;
esac
MOCK
chmod +x "$temporary/bin/gh"

source "$root/lib/terminal.sh"
terminal_init
source "$root/lib/github-auth.sh"

: > "$TEST_CALLS"
TEST_STATUS=success require_github_auth
grep -qx 'auth token --hostname github.com' "$TEST_CALLS"
grep -qx 'auth status --active --hostname github.com' "$TEST_CALLS"
echo 'ok - a stored token validated by the API passes'

: > "$TEST_CALLS"
status=0
output=$(TEST_TOKEN=missing require_github_auth 2>&1) || status=$?
[[ $status == 1 ]]
[[ $output == *'gh auth login --hostname github.com'* ]]
[[ $(wc -l < "$TEST_CALLS") == 1 ]]
grep -qx 'auth token --hostname github.com' "$TEST_CALLS"
echo 'ok - a missing stored token stops before the API check'

: > "$TEST_CALLS"
status=0
output=$(TEST_STATUS=invalid require_github_auth 2>&1) || status=$?
[[ $status == 1 ]]
[[ $output == *'gh auth login --hostname github.com'* ]]
grep -qx 'auth status --active --hostname github.com' "$TEST_CALLS"
echo 'ok - invalid credentials still stop the sync'

: > "$TEST_CALLS"
status=0
output=$(TEST_STATUS=network require_github_auth 2>&1) || status=$?
[[ $status == 0 ]]
[[ $output == *'GitHub is unreachable'* ]]
[[ $output != *'gh auth login'* ]]
grep -qx 'auth status --active --hostname github.com' "$TEST_CALLS"
echo 'ok - a GitHub outage warns instead of asking for a login'
