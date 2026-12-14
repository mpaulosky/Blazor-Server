#!/usr/bin/env bash
# Checks that the Dependabot auto-merge workflow runs on pull_request (#490).
# GitHub blocks pull_request_target on public repositories by default, so a run
# on it never starts, and the job's if: must name the pull_request event, or
# every run is skipped.
#
#   check-dependabot-trigger.sh [<workflow>]
#
# The workflow defaults to .github/workflows/dependabot-auto-merge.yml. A
# missing workflow passes, so retiring it doesn't fail the Checks. The job runs
# with a write token, so its if: must also keep it to Dependabot's PRs.
#
# There's no YAML parser the Checks can count on, so the checks read the file as
# text with its comments removed. They're an approximation: a pull_request key
# counts wherever it sits, and the if: clauses are matched anywhere in the file.
# A # inside a quoted string is read as a comment, so the text after it isn't
# checked: the check fails only when that text held a clause it needs.
# .github/ci/tests/check-dependabot-trigger.test.sh covers the spellings they
# accept and refuse.
set -euo pipefail

workflow="${1:-.github/workflows/dependabot-auto-merge.yml}"

if [[ ! -f "$workflow" ]]; then
	echo "✅ $workflow is gone: nothing to check."
	exit 0
fi

# YAML comments start at a # that opens the line or follows whitespace.
content="$(sed -E 's/(^|[[:space:]])#.*$//' "$workflow")"

# pull_request, optionally quoted; as a word, it isn't followed by more of a
# name (pull_request_target, pull_request_review).
name="[\"']?pull_request[\"']?"
word="${name}([^[:alnum:]_\"']|\$)"

if grep -nE '(^|[^[:alnum:]_])pull_request_target([^[:alnum:]_]|$)' <<<"$content"; then
	echo "❌ $workflow names pull_request_target, which GitHub blocks on public repositories: use pull_request." >&2
	exit 1
fi

# A trigger: a pull_request key or list item on a line of its own (anywhere in
# the file, not only under on:), a pull_request item of a flow list spread over
# lines, or pull_request in the value of an on: line.
if ! grep -qE "^[[:space:]]*(-[[:space:]]*)?${name}[[:space:]]*(:|\$)|^[[:space:]]*${name}[[:space:]]*[],}]|^[\"']?on[\"']?[[:space:]]*:.*(^|[[:space:][,{])${word}" <<<"$content"; then
	echo "❌ $workflow has no pull_request trigger." >&2
	exit 1
fi

if ! grep -qE "github\.event_name[[:space:]]*==[[:space:]]*['\"]pull_request['\"]" <<<"$content"; then
	echo "❌ $workflow's job if: doesn't check github.event_name == 'pull_request', so every run is skipped." >&2
	exit 1
fi

if ! grep -qE "github\.event\.pull_request\.user\.login[[:space:]]*==[[:space:]]*['\"]dependabot\[bot\]['\"]" <<<"$content"; then
	echo "❌ $workflow's job if: doesn't check github.event.pull_request.user.login == 'dependabot[bot]', so its write token would enable auto-merge on any PR." >&2
	exit 1
fi

echo "✅ $workflow runs on pull_request."
