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
# text. The trigger checks read it with its comments removed and are an
# approximation: a pull_request key counts wherever it sits. The if: check reads
# the raw file and only the enable-auto-merge job's own if:, the key directly
# under that job, as a one-line value or a block scalar (#541). It must be an
# AND chain that holds both clauses as whole parts: a # anywhere in it, an ||,
# a !, a parenthesis, a $, a brace, a comma or a quoted scalar is refused, since
# each could widen the chain or hide what does, and any other part only narrows
# it. The chain is split at each && outside a single-quoted string, and an &&
# inside one, or a string left open, is refused.
#
# The path to that if: must be plain block style, so GitHub reads the same if:
# as the check does. In a flow mapping a value ends at the first comma, and a
# quoted string or a flow collection may run over lines that look like keys.
# So the top-level keys and the job keys must be plain, nothing may follow
# jobs: or enable-auto-merge: on its line, and the if: must be the job's first
# key, where no value above it can hold it. The job's own keys must be plain
# too (#562): a second if: spelled "if":, 'if':, if : or ? if would go
# uncounted otherwise. A - item under one of them may sit at their indent.
#
# The workflow's permissions: are every job's, so enable-auto-merge must be the
# only job (#562): another one would hold the write token with no if: this
# check reads.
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

# The file's lines, raw: a # in the job's if: must be seen, not stripped.
lines=()
while IFS= read -r line || [[ -n "$line" ]]; do
	lines+=("$line")
done <"$workflow"
count=${#lines[@]}

# indent <line>: sets $indent to the line's leading spaces, or to -1 for a
# blank line. Comment lines count: inside a scalar they're part of the value.
indent() {
	local rest="${1#"${1%%[! ]*}"}"
	if [[ "$rest" =~ ^[[:space:]]*$ ]]; then
		indent=-1
	else
		indent=$((${#1} - ${#rest}))
	fi
}

# block_end <first line> <indent>: sets $block_end to the first line from
# <first line> on that is indented <indent> or less and isn't blank or a comment.
block_end() {
	local i
	for ((i = $1; i < count; i++)); do
		indent "${lines[i]}"
		if [[ $indent -ge 0 && $indent -le $2 && ! "${lines[i]}" =~ ^[[:space:]]*# ]]; then
			break
		fi
	done
	block_end=$i
}

# children <first line> <end line> <key> [<other lines>]: sets $child_indent to
# the indent of the block's keys (-1 for an empty block), $child_first to the
# first of them, $child_count to how many of them are <key> and $child_line to
# the last of those. $child_odd is the number of the first line at the keys'
# indent that isn't a plain key (letters, digits, _ and -) and doesn't match
# <other lines>, or 0. Such a line is a key GitHub may read and this check
# can't, or the inside of a quoted string or a flow collection. $child_other is
# the name of the first plain key that isn't <key>, or empty.
children() {
	local i text
	child_indent=-1 child_first=-1 child_count=0 child_line=-1 child_odd=0 child_other=""
	for ((i = $1; i < $2; i++)); do
		indent "${lines[i]}"
		if [[ $indent -lt 0 || "${lines[i]}" =~ ^[[:space:]]*# ]]; then
			continue
		fi
		if [[ $child_indent -lt 0 ]]; then
			child_indent=$indent
			child_first=$i
		fi
		if [[ $indent -ne $child_indent ]]; then
			continue
		fi
		text="${lines[i]:indent}"
		if [[ "$text" =~ ^$3:([[:space:]]|$) ]]; then
			child_count=$((child_count + 1))
			child_line=$i
		elif [[ "$text" =~ ^[A-Za-z0-9_-]+:([[:space:]]|$) ]]; then
			if [[ -z "$child_other" ]]; then
				child_other="${text%%:*}"
			fi
		elif [[ $child_odd -eq 0 ]]; then
			if [[ -z "${4:-}" || ! "$text" =~ $4 ]]; then
				child_odd=$((i + 1))
			fi
		fi
	done
}

# The document may open with a --- line of its own. Its first key then decides
# where the top-level keys sit, and they must start their lines: under an
# indented first key, a line that starts at the margin is the inside of a
# quoted string.
top_start=0
for ((i = 0; i < count; i++)); do
	indent "${lines[i]}"
	if [[ $indent -ge 0 && ! "${lines[i]}" =~ ^[[:space:]]*# ]]; then
		if [[ "${lines[i]}" =~ ^---[[:space:]]*$ ]]; then
			top_start=$((i + 1))
		fi
		break
	fi
done

# At the top level, a quoted on: key and the line that closes a flow list
# spread over lines are read too. YAML doesn't say which of two equal keys
# wins, so no check picks one.
children "$top_start" "$count" jobs "^([\"']on[\"']:([[:space:]]|\$)|[]}][[:space:]]*\$)"
if [[ $child_indent -gt 0 ]]; then
	echo "❌ $workflow has no enable-auto-merge job this check can read: its top-level keys must start their lines." >&2
	exit 1
fi
if [[ $child_odd -gt 0 ]]; then
	echo "❌ $workflow has no enable-auto-merge job this check can read: line $child_odd at the top level isn't a plain key." >&2
	exit 1
fi
if [[ $child_count -eq 0 ]]; then
	echo "❌ $workflow has no enable-auto-merge job: it has no jobs: key." >&2
	exit 1
fi
if [[ $child_count -gt 1 ]]; then
	echo "❌ $workflow has more than one jobs: key, so the enable-auto-merge job can't be told apart." >&2
	exit 1
fi
if [[ ! "${lines[child_line]}" =~ ^jobs:[[:space:]]*$ ]]; then
	echo "❌ $workflow has no enable-auto-merge job this check can read: nothing may follow jobs: on its line." >&2
	exit 1
fi

jobs_start=$((child_line + 1))
block_end "$jobs_start" 0
children "$jobs_start" "$block_end" enable-auto-merge
if [[ $child_count -eq 0 ]]; then
	echo "❌ $workflow has no enable-auto-merge job under jobs:, so nothing keeps the write token to Dependabot's PRs." >&2
	exit 1
fi
if [[ $child_count -gt 1 ]]; then
	echo "❌ $workflow has more than one enable-auto-merge job." >&2
	exit 1
fi
if [[ ! "${lines[child_line]:child_indent}" =~ ^enable-auto-merge:[[:space:]]*$ ]]; then
	echo "❌ $workflow has no enable-auto-merge job this check can read: nothing may follow enable-auto-merge: on its line." >&2
	exit 1
fi
if [[ $child_odd -gt 0 ]]; then
	echo "❌ $workflow has no enable-auto-merge job this check can read: line $child_odd under jobs: isn't a plain key." >&2
	exit 1
fi

# The next children call overwrites what this one found.
other_job="$child_other"

# A block sequence under a key, such as steps:, may sit at the keys' indent.
job_start=$((child_line + 1))
block_end "$job_start" "$child_indent"
children "$job_start" "$block_end" if "^-([[:space:]]|\$)"
if [[ $child_odd -gt 0 ]]; then
	echo "❌ $workflow has no enable-auto-merge job this check can read: line $child_odd under the enable-auto-merge job isn't a plain key." >&2
	exit 1
fi
if [[ $child_count -gt 1 ]]; then
	echo "❌ $workflow's enable-auto-merge job has more than one if:." >&2
	exit 1
fi
# Right under the job's own line, the if: can only be the job's key. Below
# another key it could be a line of that key's quoted value.
if [[ $child_count -eq 1 && $child_line -ne $child_first ]]; then
	echo "❌ $workflow's enable-auto-merge job has no if: as its first key, so a value above it could hold it: move the if: to the top of the job." >&2
	exit 1
fi

# The value: the rest of the if: line, unless that only opens a block scalar,
# joined with every line indented under the key. A plain scalar carries on over
# such lines too.
condition=""
if [[ $child_count -eq 1 ]]; then
	condition="${lines[child_line]:child_indent+3}"
	if [[ "$condition" =~ ^[[:space:]]*[\>\|]-?[[:space:]]*$ ]]; then
		condition=""
	fi
	for ((i = child_line + 1; i < count; i++)); do
		indent "${lines[i]}"
		if [[ $indent -ge 0 && $indent -le $child_indent ]]; then
			break
		fi
		condition+=" ${lines[i]}"
	done
fi

# trim <text>: sets $trimmed to the text without the whitespace around it.
trim() {
	trimmed="${1#"${1%%[![:space:]]*}"}"
	trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
}

trim "$condition"
condition="$trimmed"
if [[ -z "$condition" ]]; then
	echo "❌ $workflow's enable-auto-merge job has no if: of its own, so its write token would enable auto-merge on any PR." >&2
	exit 1
fi

# Telling a comment from a # inside a string takes a YAML parser, and either
# reading could hide an operator from the checks below.
if [[ "$condition" == *"#"* ]]; then
	echo "❌ $workflow has a # in the enable-auto-merge job's if:, which could hide part of it: move the comment out of the if:." >&2
	exit 1
fi

# An ||, a ! or a group can widen or negate the chain (always() needs its
# parentheses), and YAML decodes escapes in a quoted scalar, so "\x7c\x7c"
# would reach GitHub as ||.
if [[ "$condition" == *"||"* || "$condition" == *"!"* || "$condition" == *"("* || "$condition" == *")"* || "$condition" == [\"\']* ]]; then
	echo "❌ $workflow's enable-auto-merge job's if: must be an AND chain: no ||, no !, no parentheses and no quotes around the whole of it." >&2
	exit 1
fi

# In a flow mapping the value ends at the first comma, and the rest of the
# line is another key, so a clause after it wouldn't be part of the if:.
if [[ "$condition" == *","* ]]; then
	echo "❌ $workflow's enable-auto-merge job's if: must be an AND chain: no comma, since a flow mapping's value ends at one." >&2
	exit 1
fi

# With ${{ }} beside other text, GitHub reads the if: as a string with the
# expression's result put in, and a string that isn't empty is true.
if [[ "$condition" == *"\$"* || "$condition" == *"{"* || "$condition" == *"}"* ]]; then
	echo "❌ $workflow's enable-auto-merge job's if: must be an AND chain: no \$, { or }, since \${{ }} beside other text is always true." >&2
	exit 1
fi

# The chain's parts: split at each && outside a string. GitHub's strings are
# single-quoted, with '' for a quote inside one, so every quote opens or closes
# one, and a double quote is an ordinary character. An && inside a string is
# text to GitHub: splitting there would count a clause that is only part of a
# string.
parts=()
part=""
in_string=false
for ((i = 0; i < ${#condition}; i++)); do
	if [[ "${condition:i:1}" == "'" ]]; then
		if [[ $in_string == true ]]; then
			in_string=false
		else
			in_string=true
		fi
	fi
	if [[ "${condition:i:2}" == "&&" ]]; then
		if [[ $in_string == true ]]; then
			echo "❌ $workflow's enable-auto-merge job's if: must be an AND chain: it has an && inside a quoted string." >&2
			exit 1
		fi
		parts+=("$part")
		part=""
		i=$((i + 1))
	else
		part+="${condition:i:1}"
	fi
done
if [[ $in_string == true ]]; then
	echo "❌ $workflow's enable-auto-merge job's if: must be an AND chain: a quoted string in it is never closed." >&2
	exit 1
fi
parts+=("$part")

# A clause counts only as one whole part of the chain: inside a longer part,
# such as <clause> == false, it means something else.
has_event=false
has_actor=false
for part in "${parts[@]}"; do
	trim "$part"
	if [[ "$trimmed" =~ ^github\.event_name[[:space:]]*==[[:space:]]*[\'\"]pull_request[\'\"]$ ]]; then
		has_event=true
	fi
	if [[ "$trimmed" =~ ^github\.event\.pull_request\.user\.login[[:space:]]*==[[:space:]]*[\'\"]dependabot\[bot\][\'\"]$ ]]; then
		has_actor=true
	fi
done

if [[ $has_event != true ]]; then
	echo "❌ $workflow's enable-auto-merge job's if: doesn't hold github.event_name == 'pull_request' as a whole && part, so every run is skipped." >&2
	exit 1
fi

if [[ $has_actor != true ]]; then
	echo "❌ $workflow's enable-auto-merge job's if: doesn't hold github.event.pull_request.user.login == 'dependabot[bot]' as a whole && part, so its write token would enable auto-merge on any PR." >&2
	exit 1
fi

# Last, so a workflow that fails another check still gets that check's message.
if [[ -n "$other_job" ]]; then
	echo "❌ $workflow has a job other than enable-auto-merge: $other_job. The workflow's permissions: are every job's, so no other job may hold its write token." >&2
	exit 1
fi

echo "✅ $workflow runs on pull_request."
