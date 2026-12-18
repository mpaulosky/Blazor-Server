#!/usr/bin/env bash
# Turns a copy of the Template ("Use this template" on GitHub) into a Generated App on the Workshop, following
# docs/plans/workshop-adoption.md, section 4:
#   1. runs the Workshop's doctor with --fix, then sets the GitHub settings the doctor misses;
#   2. renames the Template's text to the app's slug and title (text only: no namespace, project or folder changes),
#      and writes README.md afresh from bootstrap/README.app.md, filling its {{TITLE}}, {{OWNER}} and {{SLUG}} in one
#      literal pass, so it describes the app rather than the Template;
#   3. resets the Releases tables and the blog posts;
#   4. gives the app its own Workshop ports and launch ports, and prints the Auth0 callback and logout URLs;
#   5. deletes factory/review.md's "Template only" subsection, and marks CONTEXT.md and factory/review.md as seeds;
#   6. commits on chore/bootstrap and opens one pull request.
# It can be run again: a second run changes nothing. With --dry-run it prints each change and makes none, and runs
# neither gh nor dotnet.
# Usage: bootstrap/bootstrap.sh --slug <slug> --title-file <path> [--dry-run]
#        bootstrap/bootstrap.sh --slug <slug> --title-stdin [--dry-run], with the title on standard input
#   <slug>   the repository's name, such as Acme-Portal
#   title    the app's name as people read it, such as "Acme Portal", read as data from the file <path> or from
#            standard input, so no shell quoting stands between the person and the script; one line break at its end
#            is dropped; a <path> that is a symbolic link, or a file with more than one hard link, is refused
# Run it from the copy's root.
set -euo pipefail

BRANCH="chore/bootstrap"
MARKER="<!-- Seeded by bootstrap -->"
TEMPLATE_SOLUTION="Blazor-Server.slnx"
UI_SETTINGS="src/UI/Properties/launchSettings.json"
HOST_SETTINGS="src/AppHost/Properties/launchSettings.json"
# The Template's launch ports: the UI's http and https, then the AppHost's six.
TEMPLATE_PORTS=(5112 7161 15112 17161 19112 20112 21161 22161)
# The folders the rename leaves alone: the Workshop, this script, CI, the agents' files and the Template's history.
RENAME_PATHS=(. ':!factory' ':!bootstrap' ':!.github' ':!.claude' ':!docs/adr' ':!docs/plans')

die() {
	echo "bootstrap: $*" >&2
	exit 1
}

usage() {
	echo "Usage: bootstrap/bootstrap.sh --slug <slug> (--title-file <path> | --title-stdin) [--dry-run]" >&2
	exit 2
}

# --- Input.

slug=""
title_stdin=false
title_file=""
title_file_given=false
dry_run=false
while (($# > 0)); do
	case "$1" in
	--slug)
		(($# >= 2)) || usage
		slug="$2"
		shift 2
		;;
	--title-stdin)
		title_stdin=true
		shift
		;;
	--title-file)
		(($# >= 2)) || usage
		title_file="$2"
		title_file_given=true
		shift 2
		;;
	--dry-run)
		dry_run=true
		shift
		;;
	*) usage ;;
	esac
done

[[ -n "$slug" ]] || die "--slug is missing: the repository's name, such as Acme-Portal."
if $title_stdin && $title_file_given; then
	die "give the title once: --title-file or --title-stdin, not both."
fi
$title_stdin || $title_file_given ||
	die "the title is missing: give the app's name, such as \"Acme Portal\", with --title-file <path> or --title-stdin."
# Every character is kept, a line break at the end too, since $(...) would drop them all: the "x" holds them up. Then
# exactly one line break at the end goes, the one a heredoc or a file brings. The file is read as data, never sourced
# or evaluated, so nothing in the title runs.
if $title_file_given; then
	# A link planted at the path would make the title another file's first line, so a link is refused, even a broken one.
	[[ ! -L "$title_file" ]] || die "--title-file names a symbolic link, which this won't follow: $title_file"
	[[ -f "$title_file" && -r "$title_file" ]] || die "--title-file names no file this can read: $title_file"
	# A hard link planted at the path shares another file's content just as a link does, so the file must have one name.
	# find stands in for stat, whose options differ between GNU and BSD; the "./" keeps a path starting "-" a path.
	case "$title_file" in
	/*) title_path="$title_file" ;;
	*) title_path="./$title_file" ;;
	esac
	[[ -n "$(find "$title_path" -maxdepth 0 -type f -links 1)" ]] ||
		die "--title-file names a file with more than one hard link, which this won't read: $title_file"
	title="$(cat -- "$title_file" && printf x)"
else
	title="$(cat && printf x)"
fi
title="${title%x}"
title="${title%$'\n'}"
[[ -n "$title" ]] || die "the title is missing: give the app's name, such as \"Acme Portal\", in the file or on" \
	"standard input."
[[ "$slug" =~ ^[A-Za-z0-9._-]+$ ]] || die "the slug '$slug' isn't a repository name: use letters, digits, '.', '_' and '-'."
# The title becomes a heading and a commit subject, so it stays on one line.
[[ "$title" != *[[:cntrl:]]* ]] || die "the title holds a line break or another control character."

top="$(git rev-parse --show-toplevel 2>/dev/null)" || die "run this from the root of the copy's clone."
[[ "$top" == "$(pwd -P)" ]] || die "run this from the root of the copy's clone, $top."

# github_repository <url>: prints <owner>/<repository> for a GitHub URL in one of the two forms, or fails.
github_repository() {
	if [[ "$1" =~ ^https://github\.com/([A-Za-z0-9_-]+)/([A-Za-z0-9._-]+)$ ]] ||
		[[ "$1" =~ ^git@github\.com:([A-Za-z0-9_-]+)/([A-Za-z0-9._-]+)$ ]]; then
		echo "${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
	else
		return 1
	fi
}

# A URL can hold a token (https://<user>:<token>@github.com/...), so no message prints a URL that was refused.
URL_FORMS="https://github.com/<owner>/<repo> or git@github.com:<owner>/<repo>, with no user name or token in it"

origin="$(git remote get-url origin 2>/dev/null)" || die "the clone has no origin remote."
origin_name="$(github_repository "$origin")" ||
	die "origin isn't a GitHub repository this script can read: expected $URL_FORMS. See \`git remote -v\`."
owner="${origin_name%%/*}"
repository="${origin_name#*/}"

# git pushes to origin's push URLs, which can differ from the URL just checked. Each one must name the same
# repository, whose name GitHub reads without regard to case, or be a folder on this machine.
while IFS= read -r push_url; do
	if push_name="$(github_repository "$push_url")"; then
		[[ "$(tr '[:upper:]' '[:lower:]' <<<"$push_name")" == "$(tr '[:upper:]' '[:lower:]' <<<"$origin_name")" ]] ||
			die "origin's push URL names $push_name, not $origin_name: pushes must go to the repository that's set up."
	elif [[ ! -d "$push_url" ]]; then
		die "origin's push URL isn't $origin_name on GitHub: expected $URL_FORMS. See \`git remote -v\`."
	fi
done < <(git remote get-url --push --all origin 2>/dev/null)

# Every gh call names the origin that was just checked. Left to itself, gh fills {owner}/{repo} and picks a pull
# request's repository from GH_REPO, its own default or an upstream remote, and the host from GH_HOST.
GITHUB_HOST="github.com"
api_repository="repos/$owner/$repository"
pr_repository="$GITHUB_HOST/$owner/$repository"

echo "Generated App: $owner/$slug \"$title\""
if [[ "$repository" != "$slug" ]]; then
	echo "bootstrap: warning: origin's repository is '$repository', not '$slug'; the app's links will name '$slug'." >&2
fi

if [[ "$dry_run" == false ]]; then
	[[ -z "$(git status --porcelain)" ]] || die "the clone has uncommitted or untracked changes: commit or remove them first."
	for tool in gh dotnet; do
		command -v "$tool" >/dev/null || die "$tool isn't on PATH."
	done
fi

# --- 1. Settings: the doctor's own fixes, then the settings it doesn't cover yet.

# setting <name> <gh api arguments...>: one GitHub setting. A refusal stops the script, before any file changes.
setting() {
	local name="$1"
	shift
	if [[ "$dry_run" == true ]]; then
		echo "would set $name"
		return
	fi
	gh api --hostname "$GITHUB_HOST" --silent "$@" || die "GitHub refused the setting $name. No file was changed."
	echo "set $name"
}

if [[ "$dry_run" == true ]]; then
	echo "would run doctor --fix"
else
	# A fresh copy always has something MISSING, such as its secrets, so the doctor's exit code is only reported.
	doctor_status=0
	dotnet run factory/bin/doctor.cs -- --fix || doctor_status=$?
	echo "doctor --fix exited with $doctor_status"
fi

# Setting the Actions permissions needs "enabled" and replaces the policy, so both go back as GitHub holds them.
actions_policy=(-F enabled=true)
if [[ "$dry_run" == false ]]; then
	policy="$(gh api --hostname "$GITHUB_HOST" "$api_repository/actions/permissions" --jq '"\(.enabled) \(.allowed_actions // "")"')" ||
		die "GitHub didn't answer the repository's Actions permissions. No file was changed."
	read -r actions_enabled allowed_actions <<<"$policy" || true
	[[ "$actions_enabled" == true || "$actions_enabled" == false ]] ||
		die "GitHub's Actions permissions don't say whether Actions is enabled. No file was changed."
	actions_policy=(-F "enabled=$actions_enabled")
	case "${allowed_actions:-}" in
	all | local_only | selected) actions_policy+=(-f "allowed_actions=$allowed_actions") ;;
	"") ;;
	*) die "GitHub's Actions permissions name an unknown policy. No file was changed." ;;
	esac
fi

setting delete-branch-on-merge --method PATCH "$api_repository" -F delete_branch_on_merge=true
setting update-branch --method PATCH "$api_repository" -F allow_update_branch=true
setting merge-commits-off --method PATCH "$api_repository" -F allow_merge_commit=false
setting rebase-off --method PATCH "$api_repository" -F allow_rebase_merge=false
setting squash-title-and-body --method PATCH "$api_repository" \
	-f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY
setting actions-sha-pinning --method PUT "$api_repository/actions/permissions" \
	"${actions_policy[@]}" -F sha_pinning_required=true
setting actions-approve-prs --method PUT "$api_repository/actions/permissions/workflow" \
	-F can_approve_pull_request_reviews=true

# The one setting that widens what a workflow may do, so the person is told here and in the pull request.
APPROVES_NOTICE="GitHub Actions can now create and approve pull requests in $owner/$repository (the setting \
actions-approve-prs). The Workshop turns it on because the release workflow opens each Release's blog pull request with \
the workflow's own token when the RELEASE_PR_PAT secret isn't set, and GitHub refuses that without this setting. A \
workflow can then approve a pull request too, so revisit the setting before main requires an approving review."
if [[ "$dry_run" == false ]]; then echo "$APPROVES_NOTICE"; fi

# --- The branch. A real run works on chore/bootstrap from here on, so a second run reads what the first one wrote.

# Until the changes are written into the clone, a run that fails goes back to where it started, and takes the branch
# with it if this run made it: a run that stops early changes nothing.
STAGE=""
start_branch=""
start_commit=""
created_branch=false
applying=false
finish() {
	local status=$?
	if [[ -n "$STAGE" ]]; then rm -rf "$STAGE"; fi
	if ((status == 0)) || [[ -z "$start_commit" || "$applying" == true ]]; then return; fi
	if [[ -n "$start_branch" ]]; then
		git switch -q "$start_branch" || return
	else
		git switch -q --detach "$start_commit" || return
	fi
	if [[ "$created_branch" == true ]]; then git branch -q -D "$BRANCH"; fi
}
trap finish EXIT

if [[ "$dry_run" == false && "$(git symbolic-ref -q --short HEAD || true)" != "$BRANCH" ]]; then
	start_branch="$(git symbolic-ref -q --short HEAD || true)"
	start_commit="$(git rev-parse HEAD)"
	if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
		git switch -q "$BRANCH"
	else
		git switch -q -c "$BRANCH"
		created_branch=true
	fi
fi

# --- Staging. Steps 2 to 5 write each file's new text to a folder outside the clone. A dry run reports what is staged
# and a real run copies it in, so both come from the same steps and the dry run can't name anything else.

STAGE="$(mktemp -d)"
mkdir "$STAGE/files"
deleted=()
renamed_from=""
renamed_to=""

# latest <path>: where the path's text is now: staged, or else in the clone.
latest() {
	if [[ -f "$STAGE/files/$1" ]]; then
		echo "$STAGE/files/$1"
	else
		echo "$1"
	fi
}

# rewrite <path> <command...>: stages the path's text as the command writes it, reading the latest text on stdin.
# awk ends its last line with a line break, so a text that had none there gets it taken off again.
rewrite() {
	local path="$1" source
	shift
	source="$(latest "$path")"
	"$@" <"$source" >"$STAGE/next"
	if [[ -s "$source" && -n "$(tail -c 1 "$source")" ]]; then
		awk 'NR > 1 { print previous } { previous = $0 } END { printf "%s", previous }' "$STAGE/next" >"$STAGE/trimmed"
		mv "$STAGE/trimmed" "$STAGE/next"
	fi
	mkdir -p "$(dirname "$STAGE/files/$path")"
	mv "$STAGE/next" "$STAGE/files/$path"
}

# replace(text, from, to): every <from> in the text becomes <to>, letter for letter, with no pattern or escape read
# from either. With <stop>, a <from> followed by one of <stop>'s characters is part of a longer name and stays.
# shellcheck disable=SC2016 # awk's own $0 and variables, not the shell's
REPLACE='
function replace(text, from, to, stop,    out, at, after) {
	out = ""
	while ((at = index(text, from)) > 0) {
		after = substr(text, at + length(from), 1)
		if (stop != "" && after != "" && index(stop, after) > 0) {
			out = out substr(text, 1, at + length(from) - 1)
		} else {
			out = out substr(text, 1, at - 1) to
		}
		text = substr(text, at + length(from))
	}
	return out text
}'
NAME_CHARACTERS="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"

# --- 3 (the posts). They go first, so the rename doesn't rewrite files that are deleted anyway.

while IFS= read -r -d '' path; do
	[[ "$path" == "docs/blogs/README.md" ]] || deleted+=("$path")
done < <(git ls-files -z -- docs/blogs)

is_deleted() {
	local candidate
	for candidate in ${deleted[@]+"${deleted[@]}"}; do
		[[ "$candidate" != "$1" ]] || return 0
	done
	return 1
}

# --- 2. Rename, text only. It runs while the Template's solution file is still there: afterwards the text already
# names the app, and a slug that starts with the Template's would be renamed twice.

# The values come through the environment, since awk -v would read the title's backslashes as escapes.
rename_text() {
	BOOTSTRAP_SLUG="$slug" BOOTSTRAP_TITLE="$title" BOOTSTRAP_OWNER="$owner" awk -v html="$1" -v stop="$NAME_CHARACTERS" "$REPLACE"'
	BEGIN {
		slug = ENVIRON["BOOTSTRAP_SLUG"]
		title = ENVIRON["BOOTSTRAP_TITLE"]
		owner = ENVIRON["BOOTSTRAP_OWNER"]
		escaped = replace(title, "&", "&amp;")
		escaped = replace(escaped, "<", "&lt;")
		escaped = replace(escaped, ">", "&gt;")
	}
	{
		line = $0
		if (line == "# Blazor Server Template") {
			line = "# " title
		}
		line = replace(line, "Solution Name : Blazor-Server", "Solution Name : " slug, stop ".")
		line = replace(line, "https://github.com/mpaulosky/Blazor-Server", "https://github.com/" owner "/" slug, stop)
		line = replace(line, "Blazor-Server.slnx", slug ".slnx", stop)
		if (html == 1) {
			line = replace(line, "<title>Blazor Server Template</title>", "<title>" escaped "</title>")
			line = replace(line, "<h1>Blazor Server Template</h1>", "<h1>" escaped "</h1>")
		}
		print line
	}'
}

APP_README="bootstrap/README.app.md"

# fill_app_readme: the app README's text on stdin with each placeholder filled. One pass over each line, letter for
# letter: a value is never read for a pattern, an escape or another placeholder, so a title holding {{SLUG}} keeps it.
fill_app_readme() {
	BOOTSTRAP_SLUG="$slug" BOOTSTRAP_TITLE="$title" BOOTSTRAP_OWNER="$owner" awk '
	BEGIN {
		names[1] = "{{TITLE}}"
		values[1] = ENVIRON["BOOTSTRAP_TITLE"]
		names[2] = "{{OWNER}}"
		values[2] = ENVIRON["BOOTSTRAP_OWNER"]
		names[3] = "{{SLUG}}"
		values[3] = ENVIRON["BOOTSTRAP_SLUG"]
	}
	{
		line = $0
		out = ""
		while ((at = index(line, "{{")) > 0) {
			out = out substr(line, 1, at - 1)
			line = substr(line, at)
			filled = 0
			for (i = 1; i <= 3; i++) {
				if (substr(line, 1, length(names[i])) == names[i]) {
					out = out values[i]
					line = substr(line, length(names[i]) + 1)
					filled = 1
					break
				}
			}
			if (!filled) {
				out = out "{{"
				line = substr(line, 3)
			}
		}
		print out line
	}'
}

if [[ -f "$TEMPLATE_SOLUTION" ]]; then
	[[ -f "$APP_README" ]] || die "$APP_README is missing: it's the README the app gets."
	while IFS= read -r -d '' path; do
		# A link's text is its target, not a file's text. README.md is written afresh below, not renamed.
		if [[ -L "$path" ]] || is_deleted "$path" || [[ "$path" == "README.md" ]]; then continue; fi
		if [[ "$path" == "docs/index.html" ]]; then
			rewrite "$path" rename_text 1
		else
			rewrite "$path" rename_text 0
		fi
	done < <(git grep -I -l -z -F -e "Solution Name : Blazor-Server" -e "Blazor Server Template" \
		-e "https://github.com/mpaulosky/Blazor-Server" -e "$TEMPLATE_SOLUTION" -- "${RENAME_PATHS[@]}" || true)
	# The app README replaces the Template's. Its credit line names the Template, so it never goes through the rename.
	fill_app_readme <"$APP_README" >"$STAGE/files/README.md"
	# An app that keeps the Template's own name keeps the file's too.
	if [[ "$slug.slnx" != "$TEMPLATE_SOLUTION" ]]; then
		renamed_from="$TEMPLATE_SOLUTION"
		renamed_to="$slug.slnx"
	fi
fi

# --- 3. Releases and blog reset.

# The Releases table keeps its header and separator rows.
reset_releases() {
	awk '
	$0 == "<!-- RELEASES_START -->" { print; print ""; inside = 1; rows = 0; next }
	$0 == "<!-- RELEASES_END -->" { if (inside) { print "" }; inside = 0 }
	inside { if (substr($0, 1, 1) == "|" && rows < 2) { print; rows++ }; next }
	{ print }'
}

# The index of posts keeps its heading, intro and table header.
reset_blog_index() {
	awk 'substr($0, 1, 1) == "|" { if (++rows > 2) { next } } { print }'
}

# What .github/scripts/ReleasePost.cs renders for no entries (RenderReleasesHtml and RenderBlogsHtml), indented as
# its ReplaceBetween indents a block: by the start marker's own indent.
NO_RELEASES='<div class="table-wrap">
  <table>
    <thead>
      <tr>
        <th>Version</th>
        <th>Date</th>
        <th>Title</th>
        <th>Blog post</th>
      </tr>
    </thead>
    <tbody>
      <tr><td colspan="4">No releases yet.</td></tr>
    </tbody>
  </table>
</div>'
NO_BLOGS='<p class="post-empty">No blog posts yet.</p>'

reset_site() {
	BOOTSTRAP_RELEASES="$NO_RELEASES" BOOTSTRAP_BLOGS="$NO_BLOGS" awk '
	function block(name, text,    indent, lines, count, i) {
		indent = $0
		sub(/<!--.*$/, "", indent)
		print
		count = split(text, lines, "\n")
		for (i = 1; i <= count; i++) {
			print indent lines[i]
		}
		skip = name
	}
	skip == "" && /^[ \t]*<!-- RELEASES_HTML_START -->$/ { block("RELEASES_HTML", ENVIRON["BOOTSTRAP_RELEASES"]); next }
	skip == "" && /^[ \t]*<!-- BLOGS_HTML_START -->$/ { block("BLOGS_HTML", ENVIRON["BOOTSTRAP_BLOGS"]); next }
	skip != "" && index($0, "<!-- " skip "_END -->") > 0 { skip = "" }
	skip == "" { print }'
}

for path in README.md docs/README.md; do
	if [[ -f "$path" ]]; then rewrite "$path" reset_releases; fi
done
if [[ -f docs/blogs/README.md ]]; then rewrite docs/blogs/README.md reset_blog_index; fi
if [[ -f docs/index.html ]]; then rewrite docs/index.html reset_site; fi

# --- 4. Ports.

# config_port <section> <key> [<new value>]: reads factory/config.json's text on stdin. Without a new value it prints
# the number at <section>.<key>, or nothing; with one it prints the text with only that number changed. It reads the
# file as the Workshop writes it, a key to a line, and counts braces to tell a section's own keys from deeper ones.
config_port() {
	awk -v section="$1" -v key="$2" -v value="${3:-}" '
	{
		line = $0
		if (depth == 1 && line ~ /^[ \t]*"[^"]+"[ \t]*:[ \t]*[{]/) {
			name = line
			sub(/^[ \t]*"/, "", name)
			sub(/".*$/, "", name)
		}
		if (depth == 2 && name == section && !found && line ~ ("^[ \t]*\"" key "\"[ \t]*:[ \t]*[0-9]+[ \t]*,?[ \t]*$")) {
			found = 1
			if (value == "") {
				sub(/^[^:]*:[ \t]*/, "", line)
				sub(/[^0-9].*$/, "", line)
				print line
				exit
			}
			sub(/[0-9]+/, value)
		}
		depth += gsub(/[{]/, "{", line) - gsub(/[}]/, "}", line)
		if (depth < 2) {
			name = ""
		}
		if (value != "") {
			print
		}
	}'
}

# next_port <section> <key> <step>: <step> past the highest value among the sibling clones, the folders next to this
# one, or nothing when none has a value. This clone isn't its own sibling, so a second run finds the same number.
next_port() {
	local config sibling value highest=""
	for config in ../*/factory/config.json; do
		[[ -f "$config" ]] || continue
		sibling="$(cd "$(dirname "$config")/.." && pwd -P)"
		[[ "$sibling" != "$top" ]] || continue
		value="$(config_port "$1" "$2" <"$config")"
		# Only a real port counts: anything else in a sibling's file is skipped.
		[[ "$value" =~ ^[0-9]{1,5}$ ]] || continue
		((10#$value <= 65535)) || continue
		if [[ -z "$highest" ]] || ((10#$value > highest)); then highest=$((10#$value)); fi
	done
	if [[ -n "$highest" ]] && ((highest + $3 <= 65535)); then echo $((highest + $3)); fi
}

if [[ -f factory/config.json ]]; then
	dashboard_port="$(next_port dashboard port 1)"
	browser_base="$(next_port browser portBase 200)"
	if [[ -n "$dashboard_port" ]]; then rewrite factory/config.json config_port dashboard port "$dashboard_port"; fi
	if [[ -n "$browser_base" ]]; then rewrite factory/config.json config_port browser portBase "$browser_base"; fi
fi

# A port is free when nothing answers on it here.
port_is_free() {
	! (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

# pick_ports: fills new_ports with eight distinct free ports in 10000-32767, none of them one of the Template's.
new_ports=()
pick_ports() {
	local candidate taken tries=0
	while ((${#new_ports[@]} < ${#TEMPLATE_PORTS[@]})); do
		((++tries <= 1000)) || die "found no eight free ports in 10000-32767."
		candidate=$((10000 + (RANDOM % 22768)))
		for taken in "${TEMPLATE_PORTS[@]}" ${new_ports[@]+"${new_ports[@]}"}; do
			[[ "$taken" != "$candidate" ]] || continue 2
		done
		if port_is_free "$candidate"; then new_ports+=("$candidate"); fi
	done
}

# move_ports <old=new>...: every localhost:<old> in the text becomes localhost:<new>. No new port is one of the old
# ones, and a longer number that starts with an old one stays, so one replacement never feeds the next.
move_ports() {
	awk -v pairs="$*" "$REPLACE"'
	BEGIN { count = split(pairs, pair, " ") }
	{
		line = $0
		for (i = 1; i <= count; i++) {
			split(pair[i], port, "=")
			line = replace(line, "localhost:" port[1], "localhost:" port[2], "0123456789")
		}
		print line
	}'
}

# The app's ports are picked once: while the UI still has the Template's. After that they're the app's own.
if [[ -f "$UI_SETTINGS" ]] && grep -qF "localhost:${TEMPLATE_PORTS[0]}" "$UI_SETTINGS" &&
	grep -qF "localhost:${TEMPLATE_PORTS[1]}" "$UI_SETTINGS"; then
	pick_ports
	pairs=()
	for i in "${!TEMPLATE_PORTS[@]}"; do
		pairs+=("${TEMPLATE_PORTS[$i]}=${new_ports[$i]}")
	done
	rewrite "$UI_SETTINGS" move_ports "${pairs[@]}"
	if [[ -f "$HOST_SETTINGS" ]]; then rewrite "$HOST_SETTINGS" move_ports "${pairs[@]}"; fi
	for path in README.md docs/README.md; do
		if [[ -f "$path" ]]; then rewrite "$path" move_ports "${pairs[0]}" "${pairs[1]}"; fi
	done
fi

# --- 5. Template-only rules.

# The subsection runs from its heading to the line before the next heading of its level or above (## Security).
drop_template_only() {
	awk '
	$0 == "### Template only" { skip = 1; next }
	skip && /^(#|##|###) / { skip = 0 }
	!skip { print }'
}

# The marker and an empty line go right after the first heading's empty line. The doctor reports a file that still
# holds it, until a person rewrites the file for the app.
mark_seed() {
	awk -v marker="$MARKER" '
	pending {
		pending = 0
		print ""
		print marker
		print ""
		if ($0 == "") { next }
	}
	!marked && /^# / { marked = 1; pending = 1 }
	{ print }
	END { if (pending) { print ""; print marker } }'
}

if [[ -f factory/review.md ]]; then rewrite factory/review.md drop_template_only; fi
for path in CONTEXT.md factory/review.md; do
	if [[ -f "$path" ]] && ! grep -qxF -- "$MARKER" "$(latest "$path")"; then rewrite "$path" mark_seed; fi
done

# --- What changed: the staged files that differ from the clone's, the deleted posts and the solution's new name.

edited=()
while IFS= read -r -d '' path; do
	path="${path#./}"
	cmp -s "$STAGE/files/$path" "$path" || edited+=("$path")
done < <(cd "$STAGE/files" && find . -type f -print0 | sort -z)
changes=$((${#edited[@]} + ${#deleted[@]}))
if [[ -n "$renamed_from" ]]; then changes=$((changes + 1)); fi

if [[ "$dry_run" == true ]]; then
	for path in ${edited[@]+"${edited[@]}"}; do echo "would edit $path"; done
	for path in ${deleted[@]+"${deleted[@]}"}; do echo "would delete $path"; done
	if [[ -n "$renamed_from" ]]; then echo "would rename $renamed_from to $renamed_to"; fi
	if ((changes > 0)); then
		echo "would commit on $BRANCH and open a pull request"
	else
		echo "nothing to change"
	fi
	exit 0
fi

# --- 6. Commit and pull request.

subject="chore(bootstrap): Turn the Template into $title"

if ((changes > 0)); then
	applying=true
	# cat keeps each file's mode, and only the paths this script changed are staged: anything else left in the tree,
	# by the doctor for one, stays for the person to look at.
	for path in ${edited[@]+"${edited[@]}"}; do
		cat "$STAGE/files/$path" >"$path"
		git add -- "$path"
	done
	if ((${#deleted[@]} > 0)); then git rm -q -- "${deleted[@]}"; fi
	if [[ -n "$renamed_from" ]]; then git mv -- "$renamed_from" "$renamed_to"; fi
	git commit -q -m "$subject"
	echo "Committed $changes changes on $BRANCH: ${#edited[@]} edited, ${#deleted[@]} deleted."
else
	echo "Nothing to change."
fi

# The Auth0 URLs come from the UI's ports as they are now, whether this run picked them or an earlier one did.
http_port="$(grep -o 'http://localhost:[0-9]*' "$UI_SETTINGS" | head -n 1 | sed 's/.*://')" || true
https_port="$(grep -o 'https://localhost:[0-9]*' "$UI_SETTINGS" | head -n 1 | sed 's/.*://')" || true
if [[ -n "$http_port" && -n "$https_port" ]]; then
	echo "Allowed Callback URLs: http://localhost:$http_port/callback, https://localhost:$https_port/callback"
	echo "Allowed Logout URLs: http://localhost:$http_port/, https://localhost:$https_port/"
else
	echo "bootstrap: warning: $UI_SETTINGS names no http and https port, so there are no Auth0 URLs to print." >&2
fi

# Without a commit that main lacks there's nothing to push or to open a pull request for.
base="main"
git show-ref --verify --quiet refs/heads/main || base="origin/main"
if git rev-parse -q --verify "$base^{commit}" >/dev/null && [[ "$(git rev-list --count "$base..HEAD")" == 0 ]]; then
	echo "$BRANCH holds nothing that $base lacks, so there's no pull request to open."
	exit 0
fi

if [[ "$(git rev-parse -q --verify "refs/remotes/origin/$BRANCH" || true)" != "$(git rev-parse HEAD)" ]]; then
	git push -q -u origin "$BRANCH"
fi

open_pr="$(gh pr list --repo "$pr_repository" --head "$BRANCH" --base main --state open --json number --jq '.[].number')"
if [[ -n "$open_pr" ]]; then
	echo "Pull request #$open_pr is already open."
else
	gh pr create --repo "$pr_repository" --base main --head "$BRANCH" --title "$subject" --body "Turns this copy of the Template into $title, as \`bootstrap/bootstrap.sh\` wrote it: the rename, a README for the app in place of the Template's, the Releases and blog reset, the app's own ports, and the seed markers.

\`CONTEXT.md\` and \`factory/review.md\` carry \`$MARKER\` until they're rewritten for the app.

The script also changed this repository's settings on GitHub, among them one to know about: $APPROVES_NOTICE"
fi
