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

# document <name> <top-level block> <jobs block>: a fixture whose jobs are spelled out, for a workflow with more than
# one job, an env: block or a step's if:. The top-level block may be empty.
document() {
	local file="$WORK/$1.yml"
	cat >"$file" <<EOF
name: Dependabot Auto-Merge

$valid_on

permissions:
  contents: write
$2
jobs:
$3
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
check "the event clause only in a comment fails" 1 "has a # in the enable-auto-merge job's if:" \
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
check "the actor clause only in a comment fails" 1 "has a # in the enable-auto-merge job's if:" \
	"$(workflow actor-comment "$valid_on" "github.event_name == 'pull_request' # github.event.pull_request.user.login == 'dependabot[bot]'")"
check "the actor clause may use double quotes and no spaces" 0 "runs on pull_request" \
	"$(workflow actor-quotes "$valid_on" "github.event.pull_request.user.login==\"dependabot[bot]\" && github.event_name == 'pull_request'")"
# A # anywhere in the job's if: is refused, not stripped as a comment: telling a comment from a # inside a quoted
# string takes a YAML parser, and a stripped tail could hide an operator.
check "a # inside a quoted string in the if: is refused" 1 "has a # in the enable-auto-merge job's if:" \
	"$(workflow hash-in-quotes "$valid_on" "github.event.pull_request.user.login == 'dependabot[bot]' && github.head_ref != 'x #y' && github.event_name == 'pull_request'")"
check "a deleted workflow has nothing to check" 0 "nothing to check" "$WORK/missing.yml"

# The job's if: must be an AND chain (#541): no ||, no !, and no parentheses.
check "an if: ORed with true fails" 1 "must be an AND chain" \
	"$(workflow or-true "$valid_on" "$valid_if || true")"
check "an if: ORed with always() fails" 1 "must be an AND chain" \
	"$(workflow or-always "$valid_on" "$valid_if || always()")"
check "an if: ANDed with always() fails" 1 "must be an AND chain" \
	"$(workflow and-always "$valid_on" "always() && $valid_if")"
check "a negated term in the if: fails" 1 "must be an AND chain" \
	"$(workflow negated "$valid_on" "!github.event.pull_request.draft && $valid_if")"
check "a parenthesised group compared to false fails" 1 "must be an AND chain" \
	"$(workflow group-false "$valid_on" "(github.head_ref == 'x' && $valid_if) == false")"
# A quoted scalar is refused whole: YAML decodes escapes in it, so "\x7c\x7c" would reach GitHub as ||.
check "a double-quoted if: that escapes an OR fails" 1 "must be an AND chain" \
	"$(workflow quoted-escape "$valid_on" "\"github.head_ref == 'x' && $valid_if && github.head_ref == 'y' \\x7c\\x7c true\"")"
# No && inside it, so only the refusal of a leading quote can answer with the AND-chain message.
check "a single-quoted if: fails" 1 "must be an AND chain" \
	"$(workflow quoted-single "$valid_on" "'github.event_name == \"pull_request\"'")"
# A plain scalar carries on over more-indented lines, so they belong to the if: too.
check "an OR on a continuation line of a plain if: fails" 1 "must be an AND chain" \
	"$(workflow continued-or "$valid_on" "$valid_if"$'\n      || true')"

# GitHub reads an && inside a single-quoted string as text, so splitting there would count a clause that is only
# part of a string, which is true for any PR author.
check "an && inside a string literal fails" 1 "must be an AND chain" \
	"$(workflow literal-and "$valid_on" "github.event_name == 'pull_request' && 'x && github.event.pull_request.user.login == \"dependabot[bot]\" && y'")"
check "an && inside a string literal with an escaped quote fails" 1 "must be an AND chain" \
	"$(workflow literal-escape "$valid_on" "github.event_name == 'pull_request' && 'x'' && github.event.pull_request.user.login == \"dependabot[bot]\" && y'")"
check "an unclosed string literal fails" 1 "must be an AND chain" \
	"$(workflow literal-open "$valid_on" "$valid_if && github.head_ref == 'x")"
# An if: with \${{ }} beside other text is string interpolation, and a string that isn't empty is true.
check "a trailing \${{ false }} part fails" 1 "must be an AND chain" \
	"$(workflow interpolated "$valid_on" "$valid_if && \${{ false }}")"
check "a \$ in the if: fails" 1 "must be an AND chain" \
	"$(workflow dollar "$valid_on" "$valid_if && github.head_ref == 'a\$b'")"
check "a { in the if: fails" 1 "must be an AND chain" \
	"$(workflow brace-open "$valid_on" "$valid_if && github.head_ref == 'a{b'")"
check "a } in the if: fails" 1 "must be an AND chain" \
	"$(workflow brace-close "$valid_on" "$valid_if && github.head_ref == 'a}b'")"
check "an && part that is a whole string literal passes" 0 "runs on pull_request" \
	"$(workflow literal-part "$valid_on" "$valid_if && 'it''s' && github.head_ref == 'x'")"

# The clauses count only as whole parts of the enable-auto-merge job's own if: (#541).
event_only="github.event_name == 'pull_request'"
actor_only="github.event.pull_request.user.login == 'dependabot[bot]'"
check "the actor clause in another job's if: fails" 1 "dependabot[bot]" \
	"$(document other-job-if "" "  label:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo label
  enable-auto-merge:
    if: $event_only
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "the actor clause in an env: value fails" 1 "dependabot[bot]" \
	"$(document env-value "
env:
  IS_DEPENDABOT: $actor_only
" "  enable-auto-merge:
    if: $event_only
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "the actor clause in a step's if: fails" 1 "dependabot[bot]" \
	"$(document step-if "" "  enable-auto-merge:
    if: $event_only
    runs-on: ubuntu-latest
    steps:
      - if: $actor_only
        run: echo merge")"
check "the actor clause compared to false fails" 1 "dependabot[bot]" \
	"$(workflow actor-false "$valid_on" "$event_only && $actor_only == false")"

# A # anywhere in the job's if: is refused, not stripped (#541).
check "a quoted # in a block-scalar if: that hides an OR fails" 1 "has a # in the enable-auto-merge job's if:" \
	"$(workflow block-hash "$valid_on" ">-
      github.event_name == 'pull_request' &&
      github.event.pull_request.user.login == 'dependabot[bot]' &&
      github.head_ref == 'a #b' || true")"
check "a # with no space before it in the if: fails" 1 "has a # in the enable-auto-merge job's if:" \
	"$(workflow tight-hash "$valid_on" "$valid_if && github.head_ref == 'x#y'")"

# No job, or no if: of its own, is refused: there's no falling back to the whole file (#541).
check "a workflow whose job is renamed fails" 1 "has no enable-auto-merge job" \
	"$(document renamed-job "" "  auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "a job without an if: fails" 1 "enable-auto-merge job has no if:" \
	"$(document no-if "" "  enable-auto-merge:
    runs-on: ubuntu-latest
    steps:
      - run: echo merge
  label:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo label")"
# YAML has no rule for which of two equal keys wins, so the check doesn't pick one.
check "a second if: under the job fails" 1 "more than one if:" \
	"$(document two-ifs "" "  enable-auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    if: true
    steps:
      - run: echo merge")"
check "a second enable-auto-merge job fails" 1 "more than one enable-auto-merge job" \
	"$(document two-jobs "" "  enable-auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo merge
  enable-auto-merge:
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "a second jobs: key fails" 1 "more than one jobs: key" \
	"$(document two-jobs-keys "jobs:
  enable-auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo merge" "  enable-auto-merge:
    if: true
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
printf '%s\n\nenv:\n  GUARD: %s\n' "$valid_on" "$valid_if" >"$WORK/no-jobs.yml"
check "a workflow without a jobs: key fails" 1 "has no enable-auto-merge job" "$WORK/no-jobs.yml"

# The check reads block style only (#541). In a flow mapping a value ends at the first comma, and a quoted string may
# run over lines that look like keys, so GitHub would read another if: than the check does, or none.
# raw <name> <text>: a fixture written as given, for a workflow no other helper can spell.
raw() {
	local file="$WORK/$1.yml"
	printf '%s\n' "$2" >"$file"
	echo "$file"
}
top="name: Dependabot Auto-Merge

$valid_on

permissions:
  contents: write
"
flow_if="$event_only && true, name: \"x && $actor_only && y\""
check "a flow-style jobs: mapping fails" 1 "nothing may follow jobs:" \
	"$(raw flow-jobs "$top
jobs: {
  enable-auto-merge:
    {
    runs-on: ubuntu-latest,
    steps: [{run: echo merge}],
    if: $flow_if
    }
}")"
check "a flow-style job fails" 1 "nothing may follow enable-auto-merge:" \
	"$(document flow-job "" "  enable-auto-merge: {
    runs-on: ubuntu-latest,
    steps: [{run: echo merge}],
    if: $flow_if
  }")"
check "a flow-style jobs: mapping holding a flow-style job fails" 1 "has no enable-auto-merge job" \
	"$(raw flow-both "$top
jobs: {
  enable-auto-merge: {
    runs-on: ubuntu-latest,
    steps: [{run: echo merge}],
    if: $flow_if
  }
}")"
check "a , in the if: fails" 1 "must be an AND chain" \
	"$(workflow comma-tail "$valid_on" "$flow_if")"
check "an if: inside a quoted string under the job fails" 1 "has no if: as its first key" \
	"$(document quoted-if "" "  enable-auto-merge:
    name: \"x
    if: $valid_if
    y: z\"
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "a job inside a quoted string under a quoted job key fails" 1 "under jobs: isn't a plain key" \
	"$(document quoted-job "" "  \"enable-auto-merge\":
    name: \"x
  enable-auto-merge:
    if: $valid_if
    y: z\"
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "a jobs: key inside a quoted string beside a quoted jobs key fails" 1 "at the top level isn't a plain key" \
	"$(raw quoted-jobs "name: \"x
jobs:
  enable-auto-merge:
    if: $valid_if
end: y\"

$valid_on

\"jobs\":
  enable-auto-merge:
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"
check "a flow-style document fails" 1 "at the top level isn't a plain key" \
	"$(raw flow-document "--- {
name: x,
\"on\": {pull_request: {}},
jobs:
  {
  enable-auto-merge:
    {
    runs-on: ubuntu-latest,
    steps: [{run: echo merge}],
    if: $flow_if
    }
  }
}")"
check "a jobs: key inside a quoted string of an indented document fails" 1 "top-level keys must start their lines" \
	"$(raw indented-document "---
  name: \"x
jobs:
  enable-auto-merge:
    if: $valid_if
  y\"
  \"on\":
    pull_request:
  jobs:
    enable-auto-merge:
      runs-on: ubuntu-latest
      steps:
        - run: echo merge")"
check "a document start marker and a comment above the if: pass" 0 "runs on pull_request" \
	"$(raw marker "---
# The auto-merge workflow.
$top
jobs:
  enable-auto-merge:
    # Only Dependabot's PRs.

    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"

check "a folded block-scalar if: with more conditions passes" 0 "runs on pull_request" \
	"$(workflow block-valid "$valid_on" ">-
      github.event_name == 'pull_request' &&
      github.event.pull_request.user.login == 'dependabot[bot]' &&
      github.event.pull_request.base.ref == 'main' &&
      github.event.pull_request.draft == false")"

# The job's own keys must be plain too (#562): a second if: spelled another way would go uncounted, and GitHub might
# read it. The number is the odd line's place in the fixture, where enable-auto-merge: is line 12.
odd_key() {
	document "$1" "" "  enable-auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    $2
    steps:
      - run: echo merge"
}
check "a double-quoted second if: under the job fails" 1 "line 15 under the enable-auto-merge job isn't a plain key" \
	"$(odd_key odd-double '"if": true')"
check "a single-quoted second if: under the job fails" 1 "line 15 under the enable-auto-merge job isn't a plain key" \
	"$(odd_key odd-single "'if': true")"
check "a second if: with a space before its colon fails" 1 "line 15 under the enable-auto-merge job isn't a plain key" \
	"$(odd_key odd-space 'if : true')"
check "a second if: as a complex key fails" 1 "line 15 under the enable-auto-merge job isn't a plain key" \
	"$(odd_key odd-complex $'? if\n    : true')"
# A - item under a key may sit at the keys' indent, whether it holds a key (- run:) or a plain value.
check "a block sequence at the job's key indent passes" 0 "runs on pull_request" \
	"$(document compact-steps "" "  enable-auto-merge:
    if: $valid_if
    runs-on:
    - ubuntu-latest
    steps:
    - run: echo merge")"

# permissions: is set for the whole workflow, so any other job would hold the write token unchecked (#562).
check "another job after enable-auto-merge fails" 1 "has a job other than enable-auto-merge: label" \
	"$(document other-job-after "" "  enable-auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo merge
  label:
    if: true
    runs-on: ubuntu-latest
    steps:
      - run: echo label")"
check "another job without an if: before enable-auto-merge fails" 1 "has a job other than enable-auto-merge: label" \
	"$(document other-job-before "" "  label:
    runs-on: ubuntu-latest
    steps:
      - run: echo label
  enable-auto-merge:
    if: $valid_if
    runs-on: ubuntu-latest
    steps:
      - run: echo merge")"

echo
echo "$PASSED passed, $FAILED failed"
[[ $FAILED -eq 0 ]]
