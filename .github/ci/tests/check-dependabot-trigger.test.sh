#!/usr/bin/env bash
# Tests for .github/ci/check-dependabot-trigger.sh, which the Checks run on the Dependabot auto-merge workflow (#490).
# Each case writes a workflow fixture and checks the script's exit status and message.
# Usage: .github/ci/tests/check-dependabot-trigger.test.sh
set -uo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/check-dependabot-trigger.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PASSED=0
FAILED=0

# check <description> <expected exit> <expected output fragment> <workflow path>
check() {
	local description="$1" want_status="$2" want_output="$3" workflow="$4" output status
	output="$(/bin/bash "$SCRIPT" "$workflow" 2>&1)"
	status=$?
	if [[ $status -eq $want_status && "$output" == *"$want_output"* ]]; then
		PASSED=$((PASSED + 1))
		echo "ok   - $description"
	else
		FAILED=$((FAILED + 1))
		echo "FAIL - $description: exit $status (want $want_status), output lacks '$want_output'"
		while IFS= read -r line; do echo "       | $line"; done <<<"$output"
	fi
}

# workflow <name> <on block> <if expression>: a fixture shaped like dependabot-auto-merge.yml.
workflow() {
	local file="$WORK/$1.yml"
	cat >"$file" <<EOF
name: Dependabot Auto-Merge

# pull_request, not pull_request_target: GitHub blocks pull_request_target here.
$2

permissions:
  contents: write

jobs:
  enable-auto-merge:
    if: $3
    runs-on: ubuntu-latest
    steps:
      - run: echo merge
EOF
	echo "$file"
}

valid_on=$'"on":\n  pull_request:\n    branches: [main]\n  workflow_dispatch:'
valid_if="github.event_name == 'pull_request' && github.event.pull_request.user.login == 'dependabot[bot]'"

check "the fixed workflow passes" 0 "runs on pull_request" \
	"$(workflow valid "$valid_on" "$valid_if")"
check "the event clause may come last, with double quotes and no spaces" 0 "runs on pull_request" \
	"$(workflow reordered "$valid_on" "github.event.pull_request.user.login == 'dependabot[bot]' && github.event_name==\"pull_request\"")"
check "a block-style pull_request_target key fails" 1 "pull_request_target" \
	"$(workflow block-target $'"on":\n  pull_request_target:\n    branches: [main]' "$valid_if")"
check "a flow-style pull_request_target trigger fails" 1 "pull_request_target" \
	"$(workflow flow-target $'on: [pull_request_target, workflow_dispatch]' "$valid_if")"
check "a scalar pull_request_target trigger fails" 1 "pull_request_target" \
	"$(workflow scalar-target 'on: pull_request_target' "$valid_if")"
check "a quoted pull_request_target key fails" 1 "pull_request_target" \
	"$(workflow quoted-target $'"on":\n  "pull_request_target":\n    branches: [main]' "$valid_if")"
check "an if: that checks pull_request_target fails" 1 "pull_request_target" \
	"$(workflow if-target "$valid_on" "github.event_name == 'pull_request_target'")"
check "an if: that names another event fails" 1 "github.event_name" \
	"$(workflow if-push "$valid_on" "github.event_name == 'push'")"
check "the event clause only in a comment fails" 1 "github.event_name" \
	"$(workflow if-comment "$valid_on" "github.actor == 'dependabot[bot]' # github.event_name == 'pull_request'")"
check "a workflow without a pull_request trigger fails" 1 "no pull_request trigger" \
	"$(workflow no-trigger $'"on":\n  workflow_dispatch:' "$valid_if")"
check "a flow-style pull_request trigger passes" 0 "runs on pull_request" \
	"$(workflow flow-trigger $'on: [pull_request, workflow_dispatch]' "$valid_if")"
check "a scalar pull_request trigger passes" 0 "runs on pull_request" \
	"$(workflow scalar-trigger 'on: pull_request' "$valid_if")"
check "a pull_request list item under on: passes" 0 "runs on pull_request" \
	"$(workflow list-trigger $'"on":\n  - pull_request\n  - workflow_dispatch' "$valid_if")"
check "a quoted pull_request key passes" 0 "runs on pull_request" \
	"$(workflow quoted-trigger $'"on":\n  "pull_request":\n    branches: [main]' "$valid_if")"
check "a flow list spread over lines passes" 0 "runs on pull_request" \
	"$(workflow multiline-flow $'"on": [\n  pull_request,\n  workflow_dispatch,\n]' "$valid_if")"
check "a flow list spread over lines holding pull_request_review isn't a pull_request trigger" 1 "no pull_request trigger" \
	"$(workflow multiline-review $'"on": [\n  pull_request_review,\n  workflow_dispatch,\n]' "$valid_if")"
check "a pull_request_review key isn't a pull_request trigger" 1 "no pull_request trigger" \
	"$(workflow review-key $'"on":\n  pull_request_review:\n    types: [submitted]' "$valid_if")"
check "a pull_request_review flow trigger isn't a pull_request trigger" 1 "no pull_request trigger" \
	"$(workflow review-flow 'on: [pull_request_review]' "$valid_if")"
check "an if: without the Dependabot actor clause fails" 1 "dependabot[bot]" \
	"$(workflow no-actor "$valid_on" "github.event_name == 'pull_request'")"
check "the actor clause only in a comment fails" 1 "dependabot[bot]" \
	"$(workflow actor-comment "$valid_on" "github.event_name == 'pull_request' # github.event.pull_request.user.login == 'dependabot[bot]'")"
check "the actor clause may use double quotes and no spaces" 0 "runs on pull_request" \
	"$(workflow actor-quotes "$valid_on" "github.event.pull_request.user.login==\"dependabot[bot]\" && github.event_name == 'pull_request'")"
# The if: clauses are matched anywhere in the file. The comment stripper
# doesn't track quotes, so a # inside a quoted string ends the line there and
# the rest isn't checked. Here the rest holds the event clause, so the check
# fails for want of it.
check "a # inside a quoted string before the event clause fails loudly" 1 "github.event_name" \
	"$(workflow hash-in-quotes "$valid_on" "github.event.pull_request.user.login == 'dependabot[bot]' && github.head_ref != 'x #y' && github.event_name == 'pull_request'")"
check "a deleted workflow has nothing to check" 0 "nothing to check" "$WORK/missing.yml"

echo
echo "$PASSED passed, $FAILED failed"
[[ $FAILED -eq 0 ]]
