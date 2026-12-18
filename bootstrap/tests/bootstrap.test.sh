#!/usr/bin/env bash
# Tests for bootstrap/bootstrap.sh, which turns a copy of the Template into a Generated App.
# Each case runs the copy's own script in a scratch copy of this repository, with a stub gh and a stub dotnet first on
# PATH and pushes going to a local bare repository, so nothing reaches the network, GitHub or the Workshop's doctor.
# Usage: bootstrap/tests/bootstrap.test.sh
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# A Generated App keeps this file, and its Checks run it. The cases below need the Template as it was before
# bootstrap.sh renamed it, and the script takes the Template's solution file as the sign of that, as this does.
if [[ ! -f "$REPO/Blazor-Server.slnx" ]]; then
	echo "skipped: already bootstrapped"
	echo "0 passed, 0 failed"
	exit 0
fi

WORK="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$WORK"' EXIT

# Under a git hook, git sets GIT_DIR, and the scratch repositories would change this one instead.
# shellcheck disable=SC2046 # one variable name per word, on purpose
unset $(git rev-parse --local-env-vars)
# The person's own git settings (signing, URL rewrites, hooks) never reach the scratch repositories.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
# No case reaches the network, even one whose push URL names GitHub: git may only use local folders.
export GIT_ALLOW_PROTOCOL=file

# bootstrap.sh reads the title from a file (--title-file) or from standard input (--title-stdin). A --title-stdin run
# may not wait on a terminal, and a --title-file run must not read standard input at all, so a run reads nothing there
# unless its case feeds it the title.
exec </dev/null

PASSED=0
FAILED=0
ERRORS=()

SLUG="Acme-Portal"
TITLE="Acme Portal"
SUBJECT="chore(bootstrap): Turn the Template into Acme Portal"
SETTINGS=(delete-branch-on-merge update-branch merge-commits-off rebase-off squash-title-and-body actions-sha-pinning
	actions-approve-prs)
# The folders the rename leaves alone.
OUTSIDE=(. ':!factory' ':!bootstrap' ':!.github' ':!.claude' ':!docs/adr' ':!docs/plans')
PROBES=(factory/probe.md bootstrap/probe.md .github/probe.md .claude/probe.md docs/adr/probe.md docs/plans/probe.md)
TEMPLATE_PORTS=(5112 7161 15112 17161 19112 20112 21161 22161)

# expect <what should hold> <command...>: notes <what should hold> against the current case when the command fails.
expect() {
	local message="$1"
	shift
	"$@" >/dev/null 2>&1 || ERRORS+=("$message")
}

# finish <description>: closes the current case, which passes when no expectation failed.
finish() {
	local error
	if ((${#ERRORS[@]} == 0)); then
		PASSED=$((PASSED + 1))
		echo "ok   - $1"
	else
		FAILED=$((FAILED + 1))
		echo "FAIL - $1"
		for error in "${ERRORS[@]}"; do echo "       | $error"; done
	fi
	ERRORS=()
}

same() { [[ "$1" == "$2" ]]; }
differ() { [[ "$1" != "$2" ]]; }
empty() { [[ -z "$1" ]]; }
holds() { grep -qF -- "$2" "$1"; }
lacks() { ! grep -qF -- "$2" "$1"; }
has_line() { grep -qxF -- "$2" "$1"; }
no_line() { ! grep -qxF -- "$2" "$1"; }
line_is() { [[ "$(sed -n "${2}p" "$1")" == "$3" ]]; }
# count <file> <line>: how many lines of the file are exactly <line>.
count() { grep -cxF -- "$2" "$1" || true; }
# between <file> <start line> <end line>: the file's lines from one marker to the other, both included.
between() { awk -v from="$2" -v to="$3" '$0 == from { on = 1 } on { print } $0 == to { on = 0 }' "$1"; }
# git_in <copy> <git arguments...>
git_in() {
	local copy="$1"
	shift
	git -C "$copy" "$@"
}

# The scratch copy every case starts from: this tree's tracked and untracked-but-not-ignored files, as one commit.
PRISTINE="$WORK/pristine"
build_pristine() {
	local file
	mkdir -p "$PRISTINE"
	# Only the files that are there: a tracked file deleted from the tree, or anything that isn't a file, is left out.
	(cd "$REPO" && git ls-files -z --cached --others --exclude-standard) |
		while IFS= read -r -d '' file; do
			if [[ -L "$REPO/$file" || -f "$REPO/$file" ]]; then printf '%s\0' "$file"; fi
		done >"$WORK/files"
	tar -C "$REPO" --null -T "$WORK/files" -cf - | tar -C "$PRISTINE" -xf -
	# Each folder the rename leaves alone holds a file with every text it looks for, so walking one always shows.
	for file in "${PROBES[@]}"; do
		mkdir -p "$PRISTINE/$(dirname "$file")"
		printf '%s\n' "# Blazor Server Template" "// Solution Name : Blazor-Server" \
			"https://github.com/mpaulosky/Blazor-Server" "dotnet build Blazor-Server.slnx" >"$PRISTINE/$file"
	done
	# A text file with no final newline, which the rename must leave without one.
	printf '%s' "See https://github.com/mpaulosky/Blazor-Server" >"$PRISTINE/docs/no-final-newline.txt"
	git_in "$PRISTINE" init -q -b main
	git_in "$PRISTINE" config user.name "Bootstrap Test"
	git_in "$PRISTINE" config user.email "bootstrap-test@example.com"
	git_in "$PRISTINE" add -A
	git_in "$PRISTINE" commit -q -m "Initial commit"
}

# sibling <clones folder> <name> <text of factory/config.json>
sibling() {
	mkdir -p "$1/$2/factory"
	printf '%s\n' "$3" >"$1/$2/factory/config.json"
}

# select_copy <name>: makes that scratch copy the one bootstrap runs in. Sets COPY, BARE, BIN and the logs.
select_copy() {
	local dir="$WORK/$1"
	COPY="$dir/clones/$SLUG"
	BARE="$dir/origin.git"
	BIN="$dir/bin"
	GH_LOG="$dir/gh.log"
	DOTNET_LOG="$dir/dotnet.log"
	CALLS_LOG="$dir/calls.log"
}

# new_copy <name>: a fresh scratch copy with its siblings, its origin and its stubs, selected.
new_copy() {
	local dir="$WORK/$1"
	select_copy "$1"
	mkdir -p "$dir/clones" "$BIN"
	cp -R "$PRISTINE" "$COPY"
	: >"$GH_LOG"
	: >"$DOTNET_LOG"
	: >"$CALLS_LOG"

	sibling "$dir/clones" Alpha $'{\n\t"browser": {\n\t\t"portBase": 5100\n\t},\n\t"dashboard": {\n\t\t"port": 5090\n\t}\n}'
	sibling "$dir/clones" Beta $'{\n\t"browser": {\n\t\t"portBase": 5300\n\t},\n\t"dashboard": {\n\t\t"port": 5092\n\t}\n}'
	sibling "$dir/clones" Gamma $'{\n\t"concurrency": 1\n}'

	# origin reads as the app's GitHub repository, while pushes go to a local bare one that holds main.
	git init -q --bare -b main "$BARE"
	git_in "$COPY" remote add origin "https://github.com/acme/$SLUG.git"
	git_in "$COPY" remote set-url --push origin "$BARE"
	git_in "$COPY" push -q origin main

	# gh: logs each call. "pr list" answers with a PR's number once the log shows "pr create" made one, an "api" call
	# that holds GH_API_FAILS's text fails, and reading the Actions permissions answers what GitHub would.
	cat >"$BIN/gh" <<'STUB'
#!/bin/sh
case "$*" in
"pr list"*) if grep -q '^pr create' "$GH_LOG"; then echo 1; fi ;;
esac
printf '%s\n' "$*" >>"$GH_LOG"
printf 'gh %s\n' "$*" >>"$CALLS_LOG"
case "$*" in
"api "*)
	case "$*" in
	*"${GH_API_FAILS:-no call fails}"*)
		echo "gh: Not Found (HTTP 404)" >&2
		exit 1
		;;
	esac
	;;
esac
case "$*" in
"api "*"/actions/permissions --jq"*) echo "true selected" ;;
"pr create"*) echo "https://github.com/acme/Acme-Portal/pull/1" ;;
esac
exit 0
STUB
	# dotnet: logs each call and exits 1, as the doctor does while anything is MISSING.
	cat >"$BIN/dotnet" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$DOTNET_LOG"
printf 'dotnet %s\n' "$*" >>"$CALLS_LOG"
echo "MISSING  secret TEST_ENV"
exit 1
STUB
	chmod +x "$BIN/gh" "$BIN/dotnet"
}

# bootstrap <arguments...>: runs the copy's script from the copy's root, on the caller's standard input, which carries
# the title. Sets OUTPUT and STATUS.
bootstrap() {
	OUTPUT="$(cd "$COPY" && PATH="$BIN:$PATH" GH_LOG="$GH_LOG" DOTNET_LOG="$DOTNET_LOG" CALLS_LOG="$CALLS_LOG" \
		GH_API_FAILS="${GH_API_FAILS:-}" bash bootstrap/bootstrap.sh "$@" 2>&1)"
	STATUS=$?
}

# state <copy>: what a refused or dry run must leave as it was.
state() {
	git_in "$1" status --porcelain
	git_in "$1" rev-parse HEAD
	git_in "$1" symbolic-ref --short HEAD
	git_in "$1" for-each-ref --format='%(refname) %(objectname)'
	git --git-dir="$BARE" for-each-ref --format='%(refname) %(objectname)'
}

# ui_port <copy> <http|https>: the UI's launch port for that scheme.
ui_port() {
	grep -o "$2://localhost:[0-9]*" "$1/src/UI/Properties/launchSettings.json" | head -n 1 | sed 's/.*://'
}

build_pristine

# --- 1. A dry run changes nothing.
new_copy dry
before="$(state "$COPY")"
bootstrap --slug "$SLUG" --title-stdin --dry-run <<<"$TITLE"
DRY_OUTPUT="$OUTPUT"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "the first line is the Generated App's name" same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"$TITLE\""
expect "git status --porcelain is empty" empty "$(git_in "$COPY" status --porcelain)"
expect "HEAD, the branch and the refs here and on origin are unchanged" same "$(state "$COPY")" "$before"
expect "the branch is still main" same "$(git_in "$COPY" symbolic-ref --short HEAD)" main
expect "no local chore/bootstrap" empty "$(git_in "$COPY" for-each-ref refs/heads/chore/bootstrap)"
expect "no chore/bootstrap on origin" empty "$(git --git-dir="$BARE" for-each-ref refs/heads/chore/bootstrap)"
expect "gh isn't called: $(cat "$GH_LOG")" empty "$(cat "$GH_LOG")"
expect "dotnet isn't called: $(cat "$DOTNET_LOG")" empty "$(cat "$DOTNET_LOG")"
expect "docs/blogs/ keeps its posts" differ "$(ls -A "$COPY/docs/blogs")" "README.md"
finish "a dry run changes nothing"

# --- The real run that cases 2 to 10 look at.
new_copy real
REAL="$COPY"
bootstrap --slug "$SLUG" --title-stdin <<<"$TITLE"
REAL_OUTPUT="$OUTPUT"
REAL_STATUS="$STATUS"

# --- 2. A dry run names every change the real run makes.
dry_paths="$({
	sed -n -e 's/^would edit //p' -e 's/^would delete //p' <<<"$DRY_OUTPUT"
	sed -n 's/^would rename \(.*\) to .*$/\1/p' <<<"$DRY_OUTPUT"
	sed -n 's/^would rename .* to \(.*\)$/\1/p' <<<"$DRY_OUTPUT"
} | sort -u)"
real_paths="$(git_in "$REAL" diff --no-renames --name-only main chore/bootstrap 2>&1 | sort -u)"
expect "the real run exits 0, not $REAL_STATUS: $REAL_OUTPUT" same "$REAL_STATUS" 0
expect "the real run changes files" differ "$real_paths" ""
expect "the dry run's paths are the real run's: $(diff <(echo "$dry_paths") <(echo "$real_paths") | head -n 20)" \
	same "$dry_paths" "$real_paths"
expect "the dry run names the .slnx rename" has_line <(echo "$DRY_OUTPUT") "would rename Blazor-Server.slnx to $SLUG.slnx"
for path in src/UI/Properties/launchSettings.json src/AppHost/Properties/launchSettings.json factory/config.json README.md; do
	expect "the dry run names $path" has_line <(echo "$DRY_OUTPUT") "would edit $path"
done
expect "the dry run names the doctor" has_line <(echo "$DRY_OUTPUT") "would run doctor --fix"
for setting in "${SETTINGS[@]}"; do
	expect "the dry run names the setting $setting" has_line <(echo "$DRY_OUTPUT") "would set $setting"
done
expect "the dry run names the commit and the pull request" \
	has_line <(echo "$DRY_OUTPUT") "would commit on chore/bootstrap and open a pull request"
# The Template's README.md holds release rows and its ports, so the reset and the port steps stage it whatever the
# fill does. A README.md they leave as it is shows the app README itself is staged, not copied in at apply time.
new_copy dry-fill
printf '%s\n' "# Notes" >"$COPY/README.md"
git_in "$COPY" commit -q -a -m "A README.md the reset and the ports leave alone"
bootstrap --slug "$SLUG" --title-stdin --dry-run <<<"$TITLE"
expect "a dry run on a copy whose README.md the reset and ports leave alone exits 0, not $STATUS: $OUTPUT" \
	same "$STATUS" 0
expect "a dry run on a copy whose README.md the reset and ports leave alone still names README.md" \
	has_line <(echo "$OUTPUT") "would edit README.md"
select_copy real
finish "a dry run names every change the real run makes"

# --- 3. The rename.
for text in "Solution Name : Blazor-Server" "https://github.com/mpaulosky/Blazor-Server" "Blazor-Server.slnx"; do
	left="$(git_in "$REAL" grep -I -l -F -e "$text" -- "${OUTSIDE[@]}" 2>&1 | head -n 5)"
	expect "no file still holds '$text': $left" empty "$left"
done
left="$(git_in "$REAL" grep -I -l -e '^# Blazor Server Template$' -- "${OUTSIDE[@]}" 2>&1 | head -n 5)"
expect "no file still holds the line '# Blazor Server Template': $left" empty "$left"
expect "AppHost.cs's header names the app" line_is "$REAL/src/AppHost/AppHost.cs" 6 "// Solution Name : $SLUG"
expect "PaletteMenu.razor's header names the app" \
	line_is "$REAL/src/UI/Components/Features/Palettes/PaletteMenu.razor" 6 "   Solution Name : $SLUG"
for file in README.md docs/README.md CONTEXT.md; do
	expect "$file's first line is the title" line_is "$REAL/$file" 1 "# $TITLE"
done
expect "docs/index.html's <title> is the title" holds "$REAL/docs/index.html" "<title>$TITLE</title>"
expect "docs/index.html's <h1> is the title" holds "$REAL/docs/index.html" "<h1>$TITLE</h1>"
expect "$SLUG.slnx exists" test -f "$REAL/$SLUG.slnx"
expect "Blazor-Server.slnx is gone" test ! -e "$REAL/Blazor-Server.slnx"
expect "CLAUDE.md builds the renamed solution" \
	has_line "$REAL/CLAUDE.md" "dotnet build $SLUG.slnx                         # quick build while iterating"
expect "the Home page links to the app's repository" \
	holds "$REAL/src/UI/Components/Features/Home/HomePage.razor" "Href=\"https://github.com/acme/$SLUG\""
# Not in the spec: a rewritten file keeps its missing final newline.
printf '%s' "See https://github.com/acme/$SLUG" >"$WORK/no-final-newline.txt"
expect "a file with no final newline is renamed and still has none: $(od -c "$REAL/docs/no-final-newline.txt" | tail -n 3)" \
	cmp "$WORK/no-final-newline.txt" "$REAL/docs/no-final-newline.txt"
finish "the rename changes the headers, titles, URLs and the solution's name"

# --- 4. What the rename leaves alone.
secrets_id="<UserSecretsId>94491f6e-auth0-values-3ff40da38702</UserSecretsId>"
expect "UI.csproj keeps its UserSecretsId" holds "$REAL/src/UI/UI.csproj" "$secrets_id"
expect "AppHost.csproj keeps its UserSecretsId" holds "$REAL/src/AppHost/AppHost.csproj" "$secrets_id"
expect "the role claim's namespace stays" holds "$REAL/src/UI/Components/Features/Authentication/Auth0Options.cs" \
	'public const string DefaultRoleClaimType = "https://blazor-server-template/roles";'
for file in "${PROBES[@]}"; do
	expect "$file is there to show a walked folder" has_line "$REAL/$file" "// Solution Name : Blazor-Server"
done
expect "UI.csproj keeps its issue reference" holds "$REAL/src/UI/UI.csproj" "mpaulosky/Blazor-Server#409"
expect "the solution keeps its projects" holds "$REAL/$SLUG.slnx" '<Project Path="src/UI/UI.csproj" />'
kept=(bootstrap .github .claude docs/adr docs/plans factory ':!factory/config.json' ':!factory/review.md')
expect "the Workshop, the bootstrap, .github, .claude, the ADRs and the plans are unchanged: $(
	git_in "$REAL" diff --name-only main chore/bootstrap -- "${kept[@]}" 2>&1 | head -n 5
)" git_in "$REAL" diff --quiet main chore/bootstrap -- "${kept[@]}"
moved="$(git_in "$REAL" diff --name-status main chore/bootstrap -- src tests preview 2>&1 | grep -v '^M' | head -n 5)"
expect "no path under src/, tests/ or preview/ is added, deleted or renamed: $moved" empty "$moved"
finish "the rename leaves namespaces, projects, UserSecretsId, the role claim and the Workshop alone"

# --- 5. The Releases tables and the blog.
releases=$'<!-- RELEASES_START -->\n\n| Version | Date | Title | Blog post |\n'
releases+=$'| ------- | ---- | ----- | --------- |\n\n<!-- RELEASES_END -->'
for file in README.md docs/README.md; do
	expect "$file's Releases table holds only its header" \
		same "$(between "$REAL/$file" "<!-- RELEASES_START -->" "<!-- RELEASES_END -->")" "$releases"
done
expect "docs/blogs/ holds only README.md: $(find "$REAL/docs/blogs" -mindepth 1 2>/dev/null | head -n 3)" \
	same "$(ls -A "$REAL/docs/blogs")" "README.md"
index=$'## Release review posts\n\nThis directory contains concise release-review posts for merged PR releases.\n\n'
index+=$'| Date | Title | Tags |\n| ---- | ----- | ---- |'
expect "docs/blogs/README.md keeps its heading, intro and table header" same "$(cat "$REAL/docs/blogs/README.md")" "$index"
blogs=$'        <!-- BLOGS_HTML_START -->\n        <p class="post-empty">No blog posts yet.</p>\n'
blogs+=$'        <!-- BLOGS_HTML_END -->'
expect "docs/index.html shows no blog posts" \
	same "$(between "$REAL/docs/index.html" "        <!-- BLOGS_HTML_START -->" "        <!-- BLOGS_HTML_END -->")" "$blogs"
table="$WORK/releases.html"
between "$REAL/docs/index.html" "        <!-- RELEASES_HTML_START -->" "        <!-- RELEASES_HTML_END -->" >"$table"
expect "docs/index.html's Releases table has one 'No releases yet.' row" \
	same "$(count "$table" '              <tr><td colspan="4">No releases yet.</td></tr>')" 1
expect "that row is the table's only cell" same "$(grep -c '<td' "$table")" 1
expect "the row sits in the table's body" same "$(between "$table" "            <tbody>" "            </tbody>" | wc -l | tr -d ' ')" 3
for header in Version Date Title "Blog post"; do
	expect "the Releases table keeps its '$header' header" has_line "$table" "                <th>$header</th>"
done
expect "the Releases table has four headers" same "$(grep -c '<th>' "$table")" 4
finish "the Releases tables and the blog are reset"

# --- 6. The Workshop's ports.
config_diff="$(git_in "$REAL" diff main chore/bootstrap -- factory/config.json 2>&1 | grep '^[+-][^+-]')"
expect "the dashboard's port is 5093" has_line "$REAL/factory/config.json" $'\t\t"port": 5093'
expect "the browser's port base is 5500" has_line "$REAL/factory/config.json" $'\t\t"portBase": 5500,'
expect "the port sits under dashboard" \
	same "$(grep -A 1 '^	"dashboard": {$' "$REAL/factory/config.json" | tail -n 1)" $'\t\t"port": 5093'
expect "the port base sits under browser" \
	same "$(grep -A 1 '^	"browser": {$' "$REAL/factory/config.json" | tail -n 1)" $'\t\t"portBase": 5500,'
expect "factory/config.json changes in exactly those two lines: $config_diff" same "$(grep -c '' <<<"$config_diff")" 4
expect "the diff adds the port" has_line <(echo "$config_diff") $'+\t\t"port": 5093'
expect "the diff adds the port base" has_line <(echo "$config_diff") $'+\t\t"portBase": 5500,'
# The copy isn't its own sibling: its values, higher here than any sibling's, don't count.
new_copy own
own_config="$COPY/factory/config.json"
sed -e $'s/^\t\t"port": [0-9]*$/\t\t"port": 5200/' -e $'s/^\t\t"portBase": [0-9]*,$/\t\t"portBase": 6000,/' \
	"$own_config" >"$WORK/own-config.json"
cat "$WORK/own-config.json" >"$own_config"
expect "the copy starts with the dashboard's port 5200" has_line "$own_config" $'\t\t"port": 5200'
expect "the copy starts with the browser's port base 6000" has_line "$own_config" $'\t\t"portBase": 6000,'
git_in "$COPY" commit -q -a -m "Take ports above every sibling's"
bootstrap --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "the copy's own port doesn't count: the dashboard's port is 5093" has_line "$own_config" $'\t\t"port": 5093'
expect "the copy's own port base doesn't count: it is 5500" has_line "$own_config" $'\t\t"portBase": 5500,'
select_copy real
finish "the Workshop's ports come after the sibling clones' highest"

# --- 7. The app's launch ports.
ui_settings="$REAL/src/UI/Properties/launchSettings.json"
host_settings="$REAL/src/AppHost/Properties/launchSettings.json"
ports="$(grep -o 'localhost:[0-9]*' "$ui_settings" "$host_settings" | sed 's/.*://' | sort -u)"
http="$(ui_port "$REAL" http)"
https="$(ui_port "$REAL" https)"
expect "the two launchSettings.json files hold eight distinct ports: $(tr '\n' ' ' <<<"$ports")" \
	same "$(grep -c '' <<<"$ports")" 8
for port in $ports; do
	expect "port $port is in 10000-32767" test "$port" -ge 10000 -a "$port" -le 32767
	for old in "${TEMPLATE_PORTS[@]}"; do
		expect "port $port isn't the Template's $old" differ "$port" "$old"
	done
done
expect "the UI has one http port in both profiles" \
	same "$(grep -o 'http://localhost:[0-9]*' "$ui_settings" | sort -u | grep -c '')" 1
expect "the UI's http port is in both profiles" same "$(grep -c "http://localhost:$http\"" "$ui_settings")" 2
expect "the AppHost has one http port in both profiles" \
	same "$(grep '"applicationUrl"' "$host_settings" | grep -o 'http://localhost:[0-9]*' | sort -u | grep -c '')" 1
expect "the AppHost's http port is in both profiles" \
	same "$(grep '"applicationUrl"' "$host_settings" | grep -c 'http://localhost:[0-9]*"')" 2
callback="Allowed Callback URLs: http://localhost:$http/callback, https://localhost:$https/callback"
logout="Allowed Logout URLs: http://localhost:$http/, https://localhost:$https/"
for file in README.md docs/README.md; do
	expect "$file no longer names localhost:5112" lacks "$REAL/$file" "localhost:5112"
	expect "$file no longer names localhost:7161" lacks "$REAL/$file" "localhost:7161"
done
# The app README has no Auth0 setup: only docs/README.md, the Template's text until the first Release, holds the URLs.
expect "docs/README.md names the app's callback URLs" holds "$REAL/docs/README.md" \
	"- **Allowed Callback URLs:** \`http://localhost:$http/callback, https://localhost:$https/callback\`"
expect "the output holds the callback URLs once: $REAL_OUTPUT" same "$(count <(echo "$REAL_OUTPUT") "$callback")" 1
expect "the output holds the logout URLs once" same "$(count <(echo "$REAL_OUTPUT") "$logout")" 1
expect "the output holds no other Auth0 URL line" same "$(grep -c '^Allowed .* URLs:' <<<"$REAL_OUTPUT")" 2
finish "the app gets its own launch ports and prints its Auth0 URLs"

# --- 8. The Template-only rules.
MARKER="<!-- Seeded by bootstrap -->"
expect "factory/review.md has no Template only subsection" no_line "$REAL/factory/review.md" "### Template only"
expect "factory/review.md has no mediator rule" empty "$(grep '^- a mediator library' "$REAL/factory/review.md")"
expect "## Security follows ## Out of scope" same \
	"$(awk 'seen && NF { print; exit } $0 == "## Out of scope" { seen = 1 }' "$REAL/factory/review.md")" "## Security"
for file in factory/review.md CONTEXT.md; do
	expect "$file's line 3 is the marker" line_is "$REAL/$file" 3 "$MARKER"
	expect "$file's line 4 is empty" line_is "$REAL/$file" 4 ""
	expect "$file's line 2 is empty" line_is "$REAL/$file" 2 ""
	expect "$file holds the marker once" same "$(count "$REAL/$file" "$MARKER")" 1
done
finish "the Template-only rules go and the seeds are marked"

# --- 9. GitHub's settings, the commit and the pull request.
api="api --hostname github.com --silent --method"
target="repos/acme/$SLUG"
expect "the real run exits 0 although the doctor exits 1: $REAL_OUTPUT" same "$REAL_STATUS" 0
expect "the doctor runs once, with --fix: $(cat "$DOTNET_LOG")" \
	same "$(cat "$DOTNET_LOG")" "run factory/bin/doctor.cs -- --fix"
expect "the doctor runs before any gh call" same "$(head -n 1 "$CALLS_LOG")" "dotnet run factory/bin/doctor.cs -- --fix"
expect "the output holds the doctor's exit code" holds <(echo "$REAL_OUTPUT") "doctor --fix exited with 1"
for field in delete_branch_on_merge=true allow_update_branch=true allow_merge_commit=false allow_rebase_merge=false; do
	expect "gh sets $field" has_line "$GH_LOG" "$api PATCH $target -F $field"
done
expect "gh makes squash commits take the PR title and body" has_line "$GH_LOG" \
	"$api PATCH $target -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY"
expect "gh requires SHA pinning, keeping enabled and allowed_actions as GitHub answered them" has_line "$GH_LOG" \
	"$api PUT $target/actions/permissions -F enabled=true -f allowed_actions=selected -F sha_pinning_required=true"
expect "gh lets Actions approve pull requests" has_line "$GH_LOG" \
	"$api PUT $target/actions/permissions/workflow -F can_approve_pull_request_reviews=true"
expect "chore/bootstrap is checked out" same "$(git_in "$REAL" symbolic-ref --short HEAD)" chore/bootstrap
expect "chore/bootstrap is one commit ahead of main" same "$(git_in "$REAL" rev-list --count main..chore/bootstrap 2>&1)" 1
expect "main is where it was" same "$(git_in "$REAL" rev-parse main)" "$(git_in "$PRISTINE" rev-parse main)"
expect "the commit's subject" same "$(git_in "$REAL" log -1 --format=%s chore/bootstrap 2>&1)" "$SUBJECT"
expect "origin's chore/bootstrap is that commit" \
	same "$(git --git-dir="$BARE" rev-parse refs/heads/chore/bootstrap 2>&1)" "$(git_in "$REAL" rev-parse chore/bootstrap 2>&1)"
expect "origin's main is where it was" \
	same "$(git --git-dir="$BARE" rev-parse refs/heads/main)" "$(git_in "$PRISTINE" rev-parse main)"
expect "the tree is clean" empty "$(git_in "$REAL" status --porcelain)"
expect "gh opens one pull request" same "$(grep -c '^pr create' "$GH_LOG")" 1
created="$(grep '^pr create' "$GH_LOG")"
expect "the pull request targets main: $created" holds <(echo "$created") "--base main"
expect "the pull request comes from chore/bootstrap" holds <(echo "$created") "--head chore/bootstrap"
expect "the pull request has the commit's title" holds <(echo "$created") "--title $SUBJECT"
expect "gh looks for an open pull request first, in the app's repository" has_line "$GH_LOG" \
	"pr list --repo github.com/acme/$SLUG --head chore/bootstrap --base main --state open --json number --jq .[].number"
expect "the pull request is opened in the app's repository: $created" \
	holds <(echo "$created") "pr create --repo github.com/acme/$SLUG "
finish "a real run sets the settings, commits on chore/bootstrap and opens one pull request"

# --- 10. A second real run.
before="$(state "$REAL")"
cp -R "$REAL" "$WORK/after-first"
bootstrap --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "git status --porcelain is empty" empty "$(git_in "$REAL" status --porcelain)"
expect "HEAD, chore/bootstrap and origin's chore/bootstrap are the same commits" same "$(state "$REAL")" "$before"
expect "the files are the same, byte for byte: $(diff -r -q -x .git "$WORK/after-first" "$REAL" 2>&1 | head -n 5)" \
	diff -r -q -x .git "$WORK/after-first" "$REAL"
expect "no second pull request is opened" same "$(grep -c '^pr create' "$GH_LOG")" 1
expect "the output holds the same callback URLs: $OUTPUT" same "$(count <(echo "$OUTPUT") "$callback")" 1
expect "the output holds the same logout URLs" same "$(count <(echo "$OUTPUT") "$logout")" 1
expect "the dashboard's port is still 5093" has_line "$REAL/factory/config.json" $'\t\t"port": 5093'
finish "a second real run changes nothing"

# --- 11. Refusals.
new_copy refused
# refused <what> <arguments...>: the run must exit non-zero and leave the copy as it was.
refused() {
	local what="$1" before
	shift
	before="$(state "$COPY")"
	bootstrap "$@"
	expect "$what exits non-zero" differ "$STATUS" 0
	expect "$what changes nothing: $OUTPUT" same "$(state "$COPY")" "$before"
}
refused "no --slug" --title-stdin <<<"$TITLE"
refused "no title" --slug "$SLUG" --title-stdin </dev/null
refused "the slug Acme/Portal" --slug "Acme/Portal" --title-stdin <<<"$TITLE"
git_in "$COPY" remote set-url origin "https://gitlab.com/acme/$SLUG.git"
refused "an origin on GitLab" --slug "$SLUG" --title-stdin <<<"$TITLE"
# Not in the spec's list (security review, round 2): an origin that holds a token is refused without printing it.
token="ghp_bootstrapTestToken0123456789"
git_in "$COPY" remote set-url origin "https://someone:$token@github.com/acme/$SLUG.git"
refused "an origin that holds a token" --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "the refusal doesn't print the origin's token: $OUTPUT" lacks <(echo "$OUTPUT") "$token"
expect "the refusal doesn't print the origin's user name either" lacks <(echo "$OUTPUT") "someone"
git_in "$COPY" remote set-url origin "https://github.com/acme/$SLUG.git"
# Not in the spec's list (security review, round 2): git pushes to origin's push URL, which the origin check doesn't
# read. One that names another repository is refused, and one that names the same repository isn't.
git_in "$COPY" remote set-url --push origin "https://github.com/other/Elsewhere.git"
refused "a push URL for another GitHub repository" --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "the refusal names the push URL: $OUTPUT" holds <(echo "$OUTPUT") "push URL"
git_in "$COPY" remote set-url --push origin "https://someone:$token@github.com/acme/$SLUG.git"
refused "a push URL that holds a token" --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "the refusal doesn't print the push URL's token: $OUTPUT" lacks <(echo "$OUTPUT") "$token"
git_in "$COPY" remote set-url --push origin "https://gitlab.com/acme/$SLUG.git"
refused "a push URL on GitLab" --slug "$SLUG" --title-stdin <<<"$TITLE"
git_in "$COPY" remote set-url --push origin "git@github.com:Acme/$SLUG.git"
bootstrap --slug "$SLUG" --title-stdin --dry-run <<<"$TITLE"
expect "a push URL for the same repository over SSH is accepted, not exit $STATUS: $OUTPUT" same "$STATUS" 0
git_in "$COPY" remote set-url --push origin "$BARE"
echo "stray" >"$COPY/untracked.txt"
refused "an untracked file" --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "a refused run calls neither gh nor dotnet: $(cat "$CALLS_LOG")" empty "$(cat "$CALLS_LOG")"
rm "$COPY/untracked.txt"
GH_API_FAILS="repos/" refused "GitHub refusing every api call" --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "an api call was tried" holds "$GH_LOG" "api "
# One refused setting is enough, even the last one, after GitHub answered every call before it.
GH_API_FAILS="can_approve_pull_request_reviews" refused "GitHub refusing the last setting" \
	--slug "$SLUG" --title-stdin <<<"$TITLE"
expect "the last setting was tried" holds "$GH_LOG" "can_approve_pull_request_reviews=true"
expect "no pull request is opened after a failed settings call" lacks "$GH_LOG" "pr create"
finish "bad input or a failed settings call changes nothing"

# --- 12. The owner's URL forms and a title full of sed's special characters.
new_copy literal
git_in "$COPY" remote set-url origin "git@github.com:acme/$SLUG.git"
bootstrap --slug "$SLUG" --title-stdin --dry-run <<<"$TITLE"
expect "the owner comes from the SSH form: $OUTPUT" same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"$TITLE\""
git_in "$COPY" remote set-url origin "https://github.com/acme/$SLUG"
bootstrap --slug "$SLUG" --title-stdin --dry-run <<<"$TITLE"
expect "the owner comes from the https form without .git: $OUTPUT" \
	same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"$TITLE\""
odd='A&B \1 /Portal|'
bootstrap --slug "$SLUG" --title-stdin <<<"$odd"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "README.md's first line is the title, letter for letter: $(head -n 1 "$COPY/README.md")" \
	line_is "$COPY/README.md" 1 "# $odd"
expect "the commit's subject holds the title, letter for letter" \
	same "$(git_in "$COPY" log -1 --format=%s)" "chore(bootstrap): Turn the Template into $odd"
# Not in the spec: HTML needs & escaped, so the page shows the title as the person typed it.
expect "docs/index.html's <title> escapes the title's &" holds "$COPY/docs/index.html" '<title>A&amp;B \1 /Portal|</title>'
finish "the owner comes from either GitHub URL form and the title is written literally"

# --- 13. Not in the spec's list (review, round 1): a later run doesn't pick the launch ports again.
# The copy is the one case 12 bootstrapped. The Template's two UI ports come back in a README line, as text a person
# might add, and a run that picked ports again would move them.
ports_before="$(cat "$COPY/src/UI/Properties/launchSettings.json" "$COPY/src/AppHost/Properties/launchSettings.json")"
echo "The Template itself runs on http://localhost:5112 and https://localhost:7161." >>"$COPY/README.md"
git_in "$COPY" commit -q -a -m "Name the Template's ports"
before="$(git_in "$COPY" rev-parse HEAD)"
bootstrap --slug "$SLUG" --title-stdin <<<"$odd"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "the line that names the Template's ports stays" \
	has_line "$COPY/README.md" "The Template itself runs on http://localhost:5112 and https://localhost:7161."
expect "both launchSettings.json files are as they were" same "$ports_before" \
	"$(cat "$COPY/src/UI/Properties/launchSettings.json" "$COPY/src/AppHost/Properties/launchSettings.json")"
expect "no commit is added: $OUTPUT" same "$(git_in "$COPY" rev-parse HEAD)" "$before"
expect "the tree is clean" empty "$(git_in "$COPY" status --porcelain)"
finish "a later run keeps the app's launch ports"

# --- 14. Not in the spec's list (security review, round 1): gh fills {owner}/{repo} and picks a pull request's
# repository from GH_REPO, its default or an upstream remote. None of those is the origin the script checked.
new_copy elsewhere
git_in "$COPY" remote add upstream "https://github.com/mpaulosky/Blazor-Server.git"
GH_REPO="mpaulosky/Blazor-Server" GH_HOST="github.example.com" bootstrap --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
api_calls="$(grep '^api ' "$GH_LOG")"
pr_calls="$(grep '^pr ' "$GH_LOG")"
expect "gh makes its eight api calls: $api_calls" same "$(grep -c '' <<<"$api_calls")" 8
to_origin="^api --hostname github\.com (.* )?repos/acme/${SLUG}[/ ]"
expect "every api call names github.com and the checked origin's repository: $(
	grep -E -v "$to_origin" <<<"$api_calls" | head -n 3
)" empty "$(grep -E -v "$to_origin" <<<"$api_calls")"
expect "no call leaves the repository for gh to fill in" lacks "$GH_LOG" "{owner}"
expect "gh lists and opens the pull request: $pr_calls" same "$(grep -c '' <<<"$pr_calls")" 2
expect "both pull request calls name the checked origin's repository: $pr_calls" \
	empty "$(grep -v "^pr [a-z]* --repo github\.com/acme/$SLUG " <<<"$pr_calls")"
expect "no call names the other repository" lacks "$GH_LOG" "mpaulosky"
select_copy real
finish "every GitHub call goes to the origin that was checked"

# --- 15. Not in the spec's list (security review, round 1): the person is told that Actions may now approve pull
# requests, and why, where they read it: the run's output and the pull request's body.
approves="GitHub Actions can now create and approve pull requests"
why="RELEASE_PR_PAT"
revisit="before main requires an approving review"
expect "the output says Actions can approve pull requests: $REAL_OUTPUT" holds <(echo "$REAL_OUTPUT") "$approves"
expect "the output says why the Workshop needs it" holds <(echo "$REAL_OUTPUT") "$why"
expect "the output says when to revisit it" holds <(echo "$REAL_OUTPUT") "$revisit"
body="$(sed -n '/^pr create/,$p' "$GH_LOG")"
expect "the pull request's body says Actions can approve pull requests" holds <(echo "$body") "$approves"
expect "the pull request's body says why the Workshop needs it" holds <(echo "$body") "$why"
expect "the pull request's body says when to revisit it" holds <(echo "$body") "$revisit"
expect "the pull request's body names the setting" holds <(echo "$body") "actions-approve-prs"
expect "a dry run doesn't say it, since it sets nothing" lacks <(echo "$DRY_OUTPUT") "$approves"
finish "the run and the pull request say that Actions can now approve pull requests"

# --- 16. Not in the spec's list (review, round 1): a run that fails after the settings, while it works out the
# changes, leaves the clone on the branch it started on.
new_copy staging
printf '%s\n' '#!/bin/sh' 'exit 1' >"$BIN/awk"
chmod +x "$BIN/awk"
before="$(state "$COPY")"
bootstrap --slug "$SLUG" --title-stdin <<<"$TITLE"
expect "a run whose awk fails exits non-zero" differ "$STATUS" 0
expect "the settings were set first, so the failure came after them" holds "$GH_LOG" "can_approve_pull_request_reviews=true"
expect "the branch, HEAD and the refs are as they were: $OUTPUT" same "$(state "$COPY")" "$before"
expect "the branch is still main" same "$(git_in "$COPY" symbolic-ref --short HEAD)" main
expect "no chore/bootstrap is left behind" empty "$(git_in "$COPY" for-each-ref refs/heads/chore/bootstrap)"
rm "$BIN/awk"
finish "a run that fails while working out the changes leaves the branch as it was"

# --- 17. Not in the spec's list (review, round 1): a Generated App keeps this file, and its Checks run it on a tree
# that's already renamed. There it skips, or the bootstrap pull request's own Checks could never pass.
# The inner run is of the bootstrapped copy's own file; it doesn't run this case again.
if [[ -z "${BOOTSTRAP_TEST_INNER:-}" ]]; then
	inner="$(cd "$REAL" && BOOTSTRAP_TEST_INNER=1 bash bootstrap/tests/bootstrap.test.sh 2>&1)"
	inner_status=$?
	expect "the bootstrapped copy has no Blazor-Server.slnx" test ! -e "$REAL/Blazor-Server.slnx"
	expect "in the bootstrapped copy the tests exit 0, not $inner_status: $(tail -n 5 <<<"$inner")" same "$inner_status" 0
	expect "they say why they ran nothing" has_line <(echo "$inner") "skipped: already bootstrapped"
	expect "they run no case" empty "$(grep -E '^(ok  |FAIL) - ' <<<"$inner")"
	finish "an already bootstrapped copy skips these tests"
fi

# --- 18 to 26 read the Template's own files, not a scratch copy: the /bootstrap skill, the person's guide and the
# README's section for a new app. They only say what to do, so each case pins the text an agent or a person follows.
SKILL="$REPO/.claude/skills/bootstrap/SKILL.md"
GUIDE="$REPO/docs/BOOTSTRAP.md"
SKIP_LINE="Skip \`ANTHROPIC_API_KEY\` and the Sandcastle token."
SKILL_STEPS=(
	'## Before the bootstrap pull request merges'
	'### 1. Ask for the slug and title'
	'### 2. Run the bootstrap script'
	'### 3. Add the Auth0 URLs'
	'### 4. Add the secrets'
	'### 5. Check the secrets and sign in'
	'### 6. Merge the bootstrap pull request'
	'## After the bootstrap pull request merges'
	'### 7. Start the first Release'
	'### 8. Recreate Dependabot'"'"'s pull requests'
	'### 9. Run the smoke test'
	'### 10. Remove the bootstrap'
)
GUIDE_STEPS=(
	'## 1. Add the Auth0 URLs'
	'## 2. Add the secrets'
	'## 3. Sign in once'
	'## 4. Merge the bootstrap pull request'
)

# section <file> <heading>: the file's lines from that heading up to the next line that starts with "#".
section() {
	[[ -f "$1" ]] || return 0
	awk -v from="$2" '$0 == from { on = 1; print; next } on && /^#/ { on = 0 } on { print }' "$1"
}
# section_file <name> <file> <heading>: that section, saved as a file for holds, lacks and has_line. Prints its path.
section_file() {
	section "$2" "$3" >"$WORK/section-$1"
	echo "$WORK/section-$1"
}
# front_matter <file>: the lines between the opening "---" on line 1 and the closing one.
front_matter() {
	[[ -f "$1" ]] || return 0
	awk 'NR == 1 { if ($0 != "---") { exit } next } $0 == "---" { exit } { print }' "$1"
}
# line_of <file> <line>: the number of the first line that is exactly <line>, or nothing.
line_of() { grep -nxF -- "$2" "$1" 2>/dev/null | head -n 1 | cut -d: -f1; }
# expect_in_order <file> <heading>...: each heading is one whole line of the file, once, and they come in this order.
expect_in_order() {
	local file="$1" heading at last=0
	shift
	for heading in "$@"; do
		expect "'$heading' is there exactly once" same "$(count "$file" "$heading" 2>/dev/null)" 1
		at="$(line_of "$file" "$heading")"
		expect "'$heading' comes after the step before it (line ${at:-none}, after line $last)" test "${at:-0}" -gt "$last"
		last="${at:-$last}"
	done
}

# --- 18. Criterion 1: the skill is named bootstrap and runs only when a person types /bootstrap, as /triage does.
front_matter "$SKILL" >"$WORK/front-matter"
expect "the skill's file is there" test -f "$SKILL"
expect "the front matter names the skill bootstrap" has_line "$WORK/front-matter" "name: bootstrap"
expect "the front matter has a description" grep -q '^description: .' "$WORK/front-matter"
expect "the front matter keeps the model from calling the skill" \
	has_line "$WORK/front-matter" "disable-model-invocation: true"
finish "the /bootstrap skill runs only when a person calls it"

# --- 19. Criterion 2: every step of the plan's "The person's steps" and "After the bootstrap PR merges", in order.
expect_in_order "$SKILL" "${SKILL_STEPS[@]}"
finish "the /bootstrap skill names every step in the plan's order"

# --- 20. Criterion 3: the skill runs bootstrap.sh, a dry run first, and does none of the script's work itself.
step="$(section_file run "$SKILL" '### 2. Run the bootstrap script')"
expect "step 2 runs the script with the slug" holds "$step" "bootstrap/bootstrap.sh --slug"
expect "step 2 runs a dry run" holds "$step" "--dry-run"
expect "step 2's dry run comes before the real run" \
	same "$(grep -F -- 'bootstrap/bootstrap.sh --slug' "$step" | head -n 1 | grep -cF -- '--dry-run')" 1
expect "step 2 has a real run too" \
	differ "$(grep -F -- 'bootstrap/bootstrap.sh --slug' "$step" | grep -cvF -- '--dry-run')" 0
expect "step 2 waits for the person's go-ahead on the dry run's output" \
	has_line "$step" "Run it for real only after the person's go-ahead on the dry run's output:"
expect "step 2 points at the guide for the steps that follow" holds "$step" "docs/BOOTSTRAP.md"
for own in "doctor.cs -- --fix" "delete_branch_on_merge" "RELEASES_START" "launchSettings.json" "### Template only"; do
	expect "the skill doesn't repeat the script's own work: $own" lacks "$SKILL" "$own"
done
finish "the /bootstrap skill runs bootstrap.sh and doesn't repeat it"

# --- 21. Criterion 4: the secrets are set by /add-secrets, checked by the doctor's plain run, and proven by a sign-in.
step="$(section_file secrets "$SKILL" '### 4. Add the secrets')"
expect "step 4 has the person run /add-secrets" holds "$step" "/add-secrets"
expect "step 4 skips the two secrets the app doesn't need" has_line "$step" "$SKIP_LINE"
expect "step 4 names TEST_ENV" holds "$step" "TEST_ENV"
expect "step 4 names RELEASE_PR_PAT" holds "$step" "RELEASE_PR_PAT"
step="$(section_file check "$SKILL" '### 5. Check the secrets and sign in')"
expect "step 5 runs the doctor" holds "$step" "dotnet run factory/bin/doctor.cs"
expect "step 5 only checks: it never runs the doctor's fix" lacks "$step" "--fix"
expect "step 5 reads TEST_ENV's line" holds "$step" "TEST_ENV"
expect "step 5 reads RELEASE_PR_PAT's line" holds "$step" "RELEASE_PR_PAT"
expect "step 5 has the person sign in once" holds "$step" "sign in once"
expect "step 5 signs in at the https URL" holds "$step" "\`https\` URL"
expect "step 5 takes that URL from what bootstrap.sh printed" holds "$step" "\`bootstrap.sh\` printed"
finish "the /bootstrap skill sets the secrets and checks them"

# --- 22. Criterion 5: the label that makes the first Release v0.1.0, the Release, Dependabot and the removal.
step="$(section_file merge "$SKILL" '### 6. Merge the bootstrap pull request')"
expect "step 6 adds the semver:minor label" holds "$step" "semver:minor"
step="$(section_file release "$SKILL" '### 7. Start the first Release')"
expect "step 7 starts release.yml" holds "$step" "release.yml"
expect "step 7 starts it on main" holds "$step" "--ref main"
expect "step 7 passes the bootstrap pull request's number" holds "$step" "pr_number="
expect "step 7 names v0.1.0" holds "$step" "v0.1.0"
step="$(section_file dependabot "$SKILL" '### 8. Recreate Dependabot'"'"'s pull requests')"
expect "step 8 comments @dependabot recreate" holds "$step" "@dependabot recreate"
expect "step 8 comments on each of Dependabot's open pull requests" holds "$step" "each of Dependabot's open pull requests"
step="$(section_file remove "$SKILL" '### 10. Remove the bootstrap')"
expect "step 10 waits for the smoke test" has_line "$step" "Do this only once step 9's smoke test passes."
expect "step 10 opens one pull request" holds "$step" "one pull request"
for gone in 'bootstrap/' 'docs/BOOTSTRAP.md' '.claude/skills/bootstrap/' \
	'factory/tests/Workshop.Tests.Repository/Bootstrap/'; do
	expect "step 10 deletes $gone" has_line "$step" "- \`$gone\`"
done
finish "the /bootstrap skill releases v0.1.0, recreates Dependabot's pull requests and removes the bootstrap"

# --- 23. Criterion 6: the two rules the skill never bends.
expect "the skill asks before each change on GitHub" has_line "$SKILL" \
	"Ask the person before each change this skill makes on GitHub: the bootstrap run, a label, the Release, each comment and each pull request."
expect "the skill never handles a secret's value" has_line "$SKILL" \
	"Never ask the person to paste a secret's value into this conversation, and never print one."
finish "the /bootstrap skill asks before changing GitHub and never handles a secret's value"

# --- 24. Criterion 7: the guide opens with the rule against deploying, before any step.
expect "the guide is there" test -f "$GUIDE"
expect "line 1 is the title" line_is "$GUIDE" 1 "# Bootstrap"
expect "line 2 is empty" line_is "$GUIDE" 2 ""
expect "line 3 is the rule against deploying" line_is "$GUIDE" 3 \
	"**Don't deploy this app anywhere but your machine and CI until it has its own Auth0 tenant and secrets.**"
finish "docs/BOOTSTRAP.md starts with the rule against deploying"

# --- 25. Criterion 8: the guide lists each step a person does by hand, in order.
expect_in_order "$GUIDE" "${GUIDE_STEPS[@]}"
step="$(section_file guide-urls "$GUIDE" '## 1. Add the Auth0 URLs')"
expect "step 1 names the callback URLs" holds "$step" "Allowed Callback URLs"
expect "step 1 names the logout URLs" holds "$step" "Allowed Logout URLs"
expect "step 1 takes them from what bootstrap.sh printed" holds "$step" "\`bootstrap.sh\` printed"
expect "step 1 adds them to the shared Auth0 app" holds "$step" "shared Auth0 app"
expect "step 1 is done by hand" holds "$step" "by hand"
step="$(section_file guide-secrets "$GUIDE" '## 2. Add the secrets')"
expect "step 2 has the person run /add-secrets" holds "$step" "/add-secrets"
expect "step 2 skips the two secrets the app doesn't need" has_line "$step" "$SKIP_LINE"
for port in "${TEMPLATE_PORTS[@]}"; do
	expect "the guide doesn't hard-code the Template's port $port" lacks "$GUIDE" "$port"
done
finish "docs/BOOTSTRAP.md lists the person's steps in order"

# --- 26. Criterion 9: the README's section for a new app, and only that section.
awk '$0 == "## After generating your app" { on = 1; print; next } on && /^## / { on = 0 } on { print }' \
	"$REPO/README.md" >"$WORK/section-readme"
step="$WORK/section-readme"
expect "the section warns against Include all branches" \
	grep -q '^- Leave \*\*Include all branches\*\* off when you select \*\*Use this template\*\*' "$step"
expect "the section says to run /bootstrap" holds "$step" "/bootstrap"
expect "the section links the guide" holds "$step" "[docs/BOOTSTRAP.md](docs/BOOTSTRAP.md)"
expect "the section keeps the rule that improvements go into the Workshop" has_line "$step" \
	"- Improvements to tooling, checks and settings go into the Workshop (\`mpaulosky/workshop\`), and reach every app through"
finish "the README's Use this template section links docs/BOOTSTRAP.md and warns against Include all branches"

# --- 27. #577, criterion 3, and #658, criterion 7: step 2's commands, with the title written to bootstrap/title.txt as
# typed, pass the title through the file and run none of it.
# The title as typed: a double quote, a single quote, $(...), a backtick and $HOME, none of which the shell may touch.
# shellcheck disable=SC2016 # the $(...), backtick and $HOME are the point: they must stay unexpanded
ODD_TITLE='Acme "Q" it'\''s $(touch ran-subst) `touch ran-tick` $HOME'
step="$(section_file run-title "$SKILL" '### 2. Run the bootstrap script')"
# Each fenced bash block in step 2 whose first line runs bootstrap.sh, whole, one block to an element.
skill_runs=()
while IFS= read -r -d '' block; do
	skill_runs+=("$block")
done < <(awk '
	/^```bash$/ { on = 1; first = 1; block = ""; next }
	on && /^```$/ { if (keep) { printf "%s%c", block, 0 } on = 0; keep = 0; next }
	on {
		if (first) { keep = index($0, "bootstrap/bootstrap.sh") == 1; first = 0 }
		block = block (block == "" ? "" : "\n") $0
	}
' "$step")
# skill_run <block>: runs one of step 2's blocks in the selected copy, with the slug put in, after writing the title as
# typed to bootstrap/title.txt, as the Write tool would.
skill_run() {
	local block="${1//'<slug>'/"$SLUG"}"
	printf '%s\n' "$ODD_TITLE" >"$COPY/bootstrap/title.txt"
	OUTPUT="$(cd "$COPY" && PATH="$BIN:$PATH" GH_LOG="$GH_LOG" DOTNET_LOG="$DOTNET_LOG" CALLS_LOG="$CALLS_LOG" \
		GH_API_FAILS="" bash -c "$block" 2>&1)"
	STATUS=$?
}
expect "step 2 has a dry run and a real run: ${skill_runs[*]}" same "${#skill_runs[@]}" 2
new_copy odd-dry
skill_run "${skill_runs[0]:-}"
expect "the dry run exits 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "the dry run names the title as typed: $(head -n 1 <<<"$OUTPUT")" \
	same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"$ODD_TITLE\""
expect "the dry run ran nothing in the title" test ! -e "$COPY/ran-subst" -a ! -e "$COPY/ran-tick"
new_copy odd-real
skill_run "${skill_runs[1]:-}"
expect "the real run exits 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "README.md's first line is the title as typed: $(sed -n 1p "$COPY/README.md")" \
	line_is "$COPY/README.md" 1 "# $ODD_TITLE"
expect "CONTEXT.md's first line is the title as typed" line_is "$COPY/CONTEXT.md" 1 "# $ODD_TITLE"
expect "the commit's subject holds the title as typed" \
	same "$(git_in "$COPY" log -1 --format=%s chore/bootstrap 2>&1)" "chore(bootstrap): Turn the Template into $ODD_TITLE"
expect "docs/index.html's <title> is the title as typed" holds "$COPY/docs/index.html" "<title>$ODD_TITLE</title>"
expect "the pull request's title holds the title as typed" \
	holds <(grep '^pr create' "$GH_LOG") "--title chore(bootstrap): Turn the Template into $ODD_TITLE"
expect "the real run ran nothing in the title" test ! -e "$COPY/ran-subst" -a ! -e "$COPY/ran-tick"
expect "nothing ran where the case started either" test ! -e "$PWD/ran-subst" -a ! -e "$PWD/ran-tick"
case_name="the skill's step 2 commands pass a title with quotes, \$(...), a backtick and \$HOME as typed,"
finish "$case_name through the title file"

# --- 28. #577, criterion 4, and #658, criterion 8: step 2 checks the slug and the title, writes the title to
# bootstrap/title.txt with the Write tool, and removes that file after the real run.
# shellcheck disable=SC2016 # the $ is the pattern's, written as the skill shows it
SLUG_CHECK='Check that the slug matches `^[A-Za-z0-9._-]+$` before running either command; if it doesn'\''t, ask the'
SLUG_CHECK+=' person for another.'
expect "step 2 checks the slug first" has_line "$step" "$SLUG_CHECK"
TITLE_CHECK='Check that the title is one line and has no control character; if not, ask for another.'
expect "step 2 checks the title: $(grep -n -i 'check that the title' "$step")" has_line "$step" "$TITLE_CHECK"
expect "no line of step 2 names BOOTSTRAP_TITLE: $(grep -n BOOTSTRAP_TITLE "$step")" lacks "$step" "BOOTSTRAP_TITLE"
expect "step 2 writes the title with the Write tool" holds "$step" "Write tool"
# shellcheck disable=SC2016 # the backticks are the skill's Markdown
expect "step 2 names \`bootstrap/title.txt\`" holds "$step" '`bootstrap/title.txt`'
# A redirect into the file, or tee writing it, would put the title in the shell's hands again.
SHELL_WRITE='>[[:space:]]*["'\'']?(\./)?bootstrap/title\.txt|tee .*bootstrap/title\.txt'
expect "no line of step 2 writes the title file from the shell: $(grep -n -E "$SHELL_WRITE" "$step")" \
	empty "$(grep -E "$SHELL_WRITE" "$step")"
# Each fenced bash block in step 2, whole, one block to an element, in order.
step_blocks=()
while IFS= read -r -d '' block; do
	step_blocks+=("$block")
done < <(awk '
	/^```bash$/ { on = 1; block = ""; next }
	on && /^```$/ { printf "%s%c", block, 0; on = 0; next }
	on { block = block (block == "" ? "" : "\n") $0 }
' "$step")
real_at=""
remove_at=""
for index in "${!step_blocks[@]}"; do
	case "${step_blocks[$index]}" in
	"bootstrap/bootstrap.sh --slug '<slug>' --title-file bootstrap/title.txt") real_at="${real_at:-$index}" ;;
	"rm -f bootstrap/title.txt") remove_at="${remove_at:-$index}" ;;
	esac
done
expect "step 2 has the real run's block" test -n "$real_at"
expect "step 2 has a block that is exactly rm -f bootstrap/title.txt" test -n "$remove_at"
expect "the removal comes after the real run (block ${remove_at:-none}, real run ${real_at:-none})" \
	test "${remove_at:--1}" -gt "${real_at:-99}"
expect "no line of the skill gives the '\\'' rule" lacks "$SKILL" "'\\''"
expect "no line of the skill puts the title on the command line in single quotes" lacks "$SKILL" "--title '"
expect "no line of the skill puts the title in double quotes" lacks "$SKILL" '"<title>"'
expect "no line of the skill leaves the slug unquoted" lacks "$SKILL" "--slug <slug>"
finish "the skill's step 2 checks the slug and the title, writes the title file with the Write tool and removes it"

# --- 29. #577, criterion 1: the title comes from standard input, with or without its final line break.
new_copy stdin
bootstrap --slug "$SLUG" --title-stdin --dry-run < <(printf 'Acme Portal\n')
expect "with one line break: exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "with one line break, the title is Acme Portal: $(head -n 1 <<<"$OUTPUT")" \
	same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"Acme Portal\""
bootstrap --slug "$SLUG" --title-stdin --dry-run < <(printf 'Acme Portal')
expect "with no line break: exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "with no line break, the title is Acme Portal: $(head -n 1 <<<"$OUTPUT")" \
	same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"Acme Portal\""
finish "the title comes from standard input, with or without its final line break"

# --- 30. #577, criterion 2: refusals of the title.
new_copy title-refused
refused "an empty standard input" --slug "$SLUG" --title-stdin </dev/null
refused "no title option" --slug "$SLUG" <<<"$TITLE"
refused "the old --title" --slug "$SLUG" --title "$TITLE" </dev/null
expect "the old --title exits 2, not $STATUS" same "$STATUS" 2
expect "the old --title prints the usage: $OUTPUT" same "$OUTPUT" \
	"Usage: bootstrap/bootstrap.sh --slug <slug> (--title-file <path> | --title-stdin) [--dry-run]"
refused "a title followed by two line breaks" --slug "$SLUG" --title-stdin < <(printf 'Acme Portal\n\n')
refused "a line break inside the title" --slug "$SLUG" --title-stdin < <(printf 'Acme\nPortal\n')
refused "a tab in the title" --slug "$SLUG" --title-stdin < <(printf 'Acme\tPortal')
refused "an ESC in the title" --slug "$SLUG" --title-stdin < <(printf 'Acme\033Portal')
finish "a missing title, the old --title, and a title with a line break or another control character are refused"

# --- 31. docs/BOOTSTRAP.md links the publishing guide from its opening, relative to docs/.
publishing_link="[docs/PUBLISHING.md](PUBLISHING.md)"
expect "the publishing guide is there" test -f "$REPO/docs/PUBLISHING.md"
expect "the guide links the publishing guide" holds "$GUIDE" "$publishing_link"
link_at="$(grep -nF -- "$publishing_link" "$GUIDE" 2>/dev/null | head -n 1 | cut -d: -f1)"
first_step_at="$(line_of "$GUIDE" '## 1. Add the Auth0 URLs')"
expect "the link comes before the first step (line ${link_at:-none}, step at ${first_step_at:-none})" \
	test "${link_at:-0}" -gt 0 -a "${link_at:-0}" -lt "${first_step_at:-0}"
finish "docs/BOOTSTRAP.md links the publishing guide before its first step"

# --- 32. #637, criterion 1: the real run writes the app README in place of the Template's.
DESCRIPTION='A server-rendered Blazor Web App with Tailwind CSS theming and Auth0 authentication, made from the '
# shellcheck disable=SC2016 # the backticks are the README's Markdown
DESCRIPTION+='`mpaulosky/Blazor-Server` Template.'
CI_BADGE="[![CI](https://github.com/acme/$SLUG/actions/workflows/ci.yml/badge.svg)]"
CI_BADGE+="(https://github.com/acme/$SLUG/actions/workflows/ci.yml)"
expect "README.md's first line is the title: $(sed -n 1p "$REAL/README.md")" line_is "$REAL/README.md" 1 "# $TITLE"
expect "README.md holds the description line" has_line "$REAL/README.md" "$DESCRIPTION"
expect "README.md holds the CI badge for acme/$SLUG" has_line "$REAL/README.md" "$CI_BADGE"
expect "the only line naming mpaulosky/Blazor-Server is the description: $(grep -F 'mpaulosky/Blazor-Server' "$REAL/README.md")" \
	same "$(grep -F 'mpaulosky/Blazor-Server' "$REAL/README.md")" "$DESCRIPTION"
expect "README.md doesn't say Use this template" lacks "$REAL/README.md" "Use this template"
expect "README.md doesn't describe the Template" lacks "$REAL/README.md" "This repository is the **Template**"
expect "README.md has no placeholder left: $(grep -F '{{' "$REAL/README.md")" lacks "$REAL/README.md" "{{"
finish "the real run writes the app README in place of the Template's"

# --- 33. #637, criterion 2: the app README runs the app with the renamed solution.
# in_a_row <file> <line>...: the file holds these whole lines one after another.
in_a_row() {
	local file="$1"
	shift
	awk -v want="$(printf '%s\n' "$@")" '
	BEGIN { count = split(want, lines, "\n") }
	{ seen[NR] = $0 }
	END {
		for (start = 1; start + count - 1 <= NR; start++) {
			for (i = 1; i <= count && seen[start + i - 1] == lines[i]; i++) { }
			if (i > count) { exit 0 }
		}
		exit 1
	}' "$file"
}
expect "README.md runs pnpm install, dotnet build $SLUG.slnx and aspire run in a row: $(grep -n -e 'pnpm install' -e 'dotnet build' -e 'aspire run' "$REAL/README.md")" \
	in_a_row "$REAL/README.md" "pnpm install" "dotnet build $SLUG.slnx" "aspire run"
finish "the app README runs the app with the renamed solution"

# --- 34. #637, criterion 4: the After generating your app section holds its two bullets and nothing else.
after_section="$(awk '
	$0 == "## After generating your app" { on = 1; print; next }
	on && /^## / { on = 0 }
	on { print }' "$REAL/README.md")"
after_expected=$'## After generating your app\n\n- Finish setting up the app with [docs/BOOTSTRAP.md](docs/BOOTSTRAP.md).\n'
after_expected+='- Before you deploy it anywhere but your machine and CI, give it its own Auth0 tenant and secrets: '
after_expected+='[docs/PUBLISHING.md](docs/PUBLISHING.md).'
# $(...) drops the section's trailing empty lines.
expect "the section is exactly its heading and the two bullets: $after_section" same "$after_section" "$after_expected"
finish "the app README's After generating your app section holds the BOOTSTRAP.md and PUBLISHING.md bullets"

# --- 35. #637, criterion 8: a title with &, <, \, $ and a placeholder reaches the app README as typed.
new_copy placeholder-title
# shellcheck disable=SC2016 # $HOME is the point: it must stay unexpanded
PLACEHOLDER_TITLE='A&B <C> \1 $HOME {{SLUG}}'
bootstrap --slug "$SLUG" --title-stdin <<<"$PLACEHOLDER_TITLE"
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "README.md's first line is the title as typed: $(sed -n 1p "$COPY/README.md")" \
	line_is "$COPY/README.md" 1 "# $PLACEHOLDER_TITLE"
# The renamed Template README would show the title on line 1 too: the title must arrive through the app README's fill.
expect "README.md is the app README" has_line "$COPY/README.md" "$DESCRIPTION"
finish "the app README holds a title with &, <, \\, \$ and a placeholder as typed"

# --- 36. #640, criterion 1: step 10 removes the BOOTSTRAP.md bullet and keeps the PUBLISHING.md one.
step="$(section_file remove-readme "$SKILL" '### 10. Remove the bootstrap')"
# The sentence wraps in the skill, so it's matched with the step's lines joined.
joined="$WORK/section-remove-readme-joined"
tr '\n' ' ' <"$step" | tr -s ' ' >"$joined"
# shellcheck disable=SC2016 # the backticks are Markdown, not command substitution
remove_sentence='Also take the bullet that links `docs/BOOTSTRAP.md` out of the README'"'"'s '
remove_sentence+='"After generating your app" section, '
# shellcheck disable=SC2016 # the backticks are Markdown, not command substitution
remove_sentence+='and keep the one that links `docs/PUBLISHING.md`.'
expect "step 10 says to remove the BOOTSTRAP.md bullet and keep the PUBLISHING.md one" holds "$joined" "$remove_sentence"
finish "#640: step 10 removes the BOOTSTRAP.md bullet and keeps the PUBLISHING.md one"

# --- 37. #640, criterion 2: step 10 names no /bootstrap bullet.
# shellcheck disable=SC2016 # the backticks are Markdown, not command substitution
expect "step 10 names no \`/bootstrap\` bullet" lacks "$step" '`/bootstrap`'
finish "#640: step 10 names no /bootstrap bullet"

# --- 38. #658, criterion 3: --title-file reads the title from the file, with or without its final line break.
new_copy title-file
printf 'Acme Portal\n' >"$COPY/title-with-break.txt"
printf 'Acme Portal' >"$COPY/title-without-break.txt"
bootstrap --slug "$SLUG" --title-file "$COPY/title-with-break.txt" --dry-run </dev/null
expect "with one line break: exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "with one line break, the title is Acme Portal: $(head -n 1 <<<"$OUTPUT")" \
	same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"Acme Portal\""
bootstrap --slug "$SLUG" --title-file "$COPY/title-without-break.txt" --dry-run </dev/null
expect "with no line break: exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "with no line break, the title is Acme Portal: $(head -n 1 <<<"$OUTPUT")" \
	same "$(head -n 1 <<<"$OUTPUT")" "Generated App: acme/$SLUG \"Acme Portal\""
finish "--title-file reads the title from the file, with or without its final line break"

# --- 39. #658, criterion 4: a real run reads the title from bootstrap/title.txt, which .gitignore ignores.
new_copy title-file-real
printf 'Acme Portal\n' >"$COPY/bootstrap/title.txt"
bootstrap --slug "$SLUG" --title-file bootstrap/title.txt </dev/null
expect "exit 0, not $STATUS: $OUTPUT" same "$STATUS" 0
expect "README.md's first line is the title: $(sed -n 1p "$COPY/README.md")" line_is "$COPY/README.md" 1 "# Acme Portal"
expect "the commit's subject names the title" \
	same "$(git_in "$COPY" log -1 --format=%s chore/bootstrap 2>&1)" "chore(bootstrap): Turn the Template into Acme Portal"
finish "a real run reads the title from the git-ignored bootstrap/title.txt"

# --- 40. #658, criterion 5: --title-file refuses a bad file or title, and a second title option.
new_copy title-file-refused
TITLES="$WORK/titles"
mkdir -p "$TITLES"
: >"$TITLES/empty.txt"
printf 'Acme Portal\n\n' >"$TITLES/two-breaks.txt"
printf 'Acme\nPortal\n' >"$TITLES/inner-break.txt"
printf 'Acme\tPortal' >"$TITLES/tab.txt"
printf 'Acme\033Portal' >"$TITLES/esc.txt"
printf 'Acme Portal\n' >"$TITLES/good.txt"
refused "a path to no file" --slug "$SLUG" --title-file "$TITLES/missing.txt" </dev/null
refused "an empty file" --slug "$SLUG" --title-file "$TITLES/empty.txt" </dev/null
refused "a title followed by two line breaks" --slug "$SLUG" --title-file "$TITLES/two-breaks.txt" </dev/null
refused "a line break inside the title" --slug "$SLUG" --title-file "$TITLES/inner-break.txt" </dev/null
refused "a tab in the title" --slug "$SLUG" --title-file "$TITLES/tab.txt" </dev/null
refused "an ESC in the title" --slug "$SLUG" --title-file "$TITLES/esc.txt" </dev/null
refused "--title-file with --title-stdin" --slug "$SLUG" --title-file "$TITLES/good.txt" --title-stdin </dev/null
# Not in the spec's list: with a good title on standard input too, neither option may win.
refused "--title-stdin with --title-file, a title on each" \
	--slug "$SLUG" --title-stdin --title-file "$TITLES/good.txt" <<<"$TITLE"
refused "--title-file with no path" --slug "$SLUG" --title-file </dev/null
expect "--title-file with no path exits 2, not $STATUS" same "$STATUS" 2
expect "--title-file with no path prints the usage: $OUTPUT" same "$OUTPUT" \
	"Usage: bootstrap/bootstrap.sh --slug <slug> (--title-file <path> | --title-stdin) [--dry-run]"
finish "--title-file refuses a missing file, an empty title, a line break, a control character and a second title option"

# --- 41. #660, criteria 1 and 2: --title-file refuses a symbolic link, to a file or to nothing, and changes nothing.
new_copy title-file-symlink
LINKED="$WORK/linked"
mkdir -p "$LINKED"
printf 'Acme Portal\n' >"$LINKED/title.txt"
ln -s "$LINKED/title.txt" "$COPY/bootstrap/title.txt"
link_refusal="bootstrap: --title-file names a symbolic link, which this won't follow: bootstrap/title.txt"
refused "a real run on a link to a readable file" --slug "$SLUG" --title-file bootstrap/title.txt </dev/null
expect "the real run calls no gh: $(cat "$GH_LOG")" empty "$(cat "$GH_LOG")"
expect "the real run calls no dotnet: $(cat "$DOTNET_LOG")" empty "$(cat "$DOTNET_LOG")"
expect "the real run prints only the link's refusal: $OUTPUT" same "$OUTPUT" "$link_refusal"
# Each run's logs are its own.
: >"$GH_LOG"
: >"$DOTNET_LOG"
refused "a dry run on a link to a readable file" --slug "$SLUG" --title-file bootstrap/title.txt --dry-run </dev/null
expect "the dry run calls no gh: $(cat "$GH_LOG")" empty "$(cat "$GH_LOG")"
expect "the dry run calls no dotnet: $(cat "$DOTNET_LOG")" empty "$(cat "$DOTNET_LOG")"
expect "the dry run prints only the link's refusal: $OUTPUT" same "$OUTPUT" "$link_refusal"
rm -f "$COPY/bootstrap/title.txt"
ln -s "$LINKED/missing.txt" "$COPY/bootstrap/title.txt"
bootstrap --slug "$SLUG" --title-file bootstrap/title.txt --dry-run </dev/null
expect "a broken link exits non-zero" differ "$STATUS" 0
expect "a broken link gets the link's refusal: $OUTPUT" same "$OUTPUT" "$link_refusal"
# A hard link to another file shares that file's content just as a symbolic link does, so it is refused too.
rm -f "$COPY/bootstrap/title.txt"
ln "$LINKED/title.txt" "$COPY/bootstrap/title.txt"
hard_link_refusal="bootstrap: --title-file names a file with more than one hard link, which this won't read:\
 bootstrap/title.txt"
: >"$GH_LOG"
: >"$DOTNET_LOG"
refused "a real run on a hard link" --slug "$SLUG" --title-file bootstrap/title.txt </dev/null
expect "the hard link's real run calls no gh: $(cat "$GH_LOG")" empty "$(cat "$GH_LOG")"
expect "the hard link's real run calls no dotnet: $(cat "$DOTNET_LOG")" empty "$(cat "$DOTNET_LOG")"
expect "the hard link's real run prints only its refusal: $OUTPUT" same "$OUTPUT" "$hard_link_refusal"
refused "a dry run on a hard link" --slug "$SLUG" --title-file bootstrap/title.txt --dry-run </dev/null
expect "the hard link's dry run prints only its refusal: $OUTPUT" same "$OUTPUT" "$hard_link_refusal"
finish "#660, criterion 1: --title-file refuses a symbolic link and changes nothing"

# --- 42. #660, criterion 3: step 10 takes the bootstrap/title.txt line and its comment out of .gitignore.
step="$(section_file remove-gitignore "$SKILL" '### 10. Remove the bootstrap')"
# The sentence may wrap in the skill, so it's matched with the step's lines joined, as in case 36.
joined="$WORK/section-remove-gitignore-joined"
tr '\n' ' ' <"$step" | tr -s ' ' >"$joined"
# shellcheck disable=SC2016 # the backticks are Markdown, not command substitution
gitignore_sentence='Also take the `bootstrap/title.txt` line, and the comment line above it, out of `.gitignore`.'
expect "step 10 says to take the bootstrap/title.txt line and its comment out of .gitignore" \
	holds "$joined" "$gitignore_sentence"
title_line_at="$(line_of "$REPO/.gitignore" 'bootstrap/title.txt')"
expect ".gitignore has the line bootstrap/title.txt" test -n "$title_line_at"
title_comment='# The title the /bootstrap skill writes for bootstrap/bootstrap.sh --title-file, and removes after the real run'
expect "the line above bootstrap/title.txt is its comment: $(sed -n "$((${title_line_at:-1} - 1))p" "$REPO/.gitignore")" \
	line_is "$REPO/.gitignore" "$((${title_line_at:-1} - 1))" "$title_comment"
finish "#660: step 10 takes the bootstrap/title.txt line and its comment out of .gitignore"

echo
echo "$PASSED passed, $FAILED failed"
[[ $FAILED -eq 0 ]]
