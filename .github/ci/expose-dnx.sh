#!/usr/bin/env bash
# Makes sure the AppHost's build can find the Aspire CLI bundle (the dashboard and DCP), run by CI before
# factory/checks.sh.
#
# Aspire 17's C# AppHost builds only with the bundle: its build targets use the `aspire` CLI on PATH, or set up the
# CLI that matches Aspire.Hosting.AppHost with `dnx aspire.cli@<version>` (from nuget.org, like every other package)
# when `dnx` is on PATH, and otherwise fail with ASPIRE009. `dnx` lives in the .NET SDK's folder, which isn't always on
# PATH (a runner or image may link only `dotnet` into a bin folder), so this puts that folder on PATH for the steps after
# CI's later steps, through "$GITHUB_PATH", and fails here with a clear message when there's no SDK folder with `dnx` in it.
set -euo pipefail

if command -v aspire >/dev/null || command -v dnx >/dev/null; then
  exit 0
fi

# usable <folder>: true, with the folder resolved (pwd -P) in $resolved, for a folder outside the checkout that holds an
# executable dnx and resolves to an absolute, single-line path. A folder put on PATH comes first for every later step,
# so a relative one, one that would split into several GITHUB_PATH lines or several PATH entries (a newline, a carriage
# return or a colon), or one inside the checkout (whose dnx the change under test could supply) is never used. The
# checks run on the given name and on the resolved one, since the resolved one is what goes on PATH and a symlink's own
# name says nothing about its target's. The trailing x keeps a resolved name that ends in a newline whole.
usable() {
  local folder="$1" workspace="${GITHUB_WORKSPACE:-$PWD}"
  resolved=""
  single_line_absolute "$folder" || return 1
  [[ -x "$folder/dnx" ]] || return 1
  folder="$(cd "$folder" && pwd -P && printf x)" || return 1
  folder="${folder%$'\n'x}"
  single_line_absolute "$folder" || return 1
  workspace="$(cd "$workspace" 2>/dev/null && pwd -P || printf '%s' "$workspace")"
  [[ "$folder" != "$workspace" && "$folder" != "$workspace"/* ]] || return 1
  resolved="$folder"
}

# single_line_absolute <path>: true for an absolute path with no newline, carriage return or colon in it.
single_line_absolute() {
  [[ "$1" == /* && "$1" != *$'\n'* && "$1" != *$'\r'* && "$1" != *:* ]]
}

# The folder of the dotnet on PATH first, then DOTNET_ROOT. The folder chosen comes first on PATH for the later steps,
# so its own dotnet shadows the one they ran before: the dotnet on PATH's folder keeps that dotnet, while a DOTNET_ROOT
# can name another install, or a runtime-only one with no dnx.
candidates=()
if command -v dotnet >/dev/null; then
  candidates+=("$(dirname "$(readlink -f "$(command -v dotnet)")")")
fi
if [[ -n "${DOTNET_ROOT:-}" ]]; then
  candidates+=("$DOTNET_ROOT")
fi

root=""
# The guarded expansion keeps an empty list from failing under set -u in bash before 4.4, such as macOS's /bin/bash.
for candidate in ${candidates[@]+"${candidates[@]}"}; do
  if usable "$candidate"; then
    root="$resolved"
    break
  fi
done

if [[ -z "$root" ]]; then
  echo "expose-dnx.sh: no aspire CLI or dnx found, and no .NET SDK folder with dnx in it (DOTNET_ROOT='${DOTNET_ROOT:-}')." >&2
  echo "The AppHost's build needs one: install the Aspire CLI (https://get.aspire.dev) or a .NET 10+ SDK with dnx." >&2
  exit 1
fi

if [[ -n "${GITHUB_PATH:-}" ]]; then
  echo "$root" >> "$GITHUB_PATH"
  echo "expose-dnx.sh: put $root on PATH, so the AppHost's build can set up the Aspire CLI bundle with dnx."
else
  echo "expose-dnx.sh: found dnx in $root, but GITHUB_PATH is unset, so PATH is unchanged: add $root to PATH yourself."
fi
