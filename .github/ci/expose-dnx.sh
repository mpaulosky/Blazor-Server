#!/usr/bin/env bash
# Makes sure the AppHost's build can find the Aspire CLI bundle (the dashboard and DCP), run by prepare.sh.
#
# Aspire 17's C# AppHost builds only with the bundle: its build targets use the `aspire` CLI on PATH, or set up the
# CLI that matches Aspire.Hosting.AppHost with `dnx aspire.cli@<version>` (from nuget.org, like every other package)
# when `dnx` is on PATH, and otherwise fail with ASPIRE009. `dnx` lives in the .NET SDK's folder, which isn't always on
# PATH (a runner or image may link only `dotnet` into a bin folder), so this puts that folder on PATH for the steps after
# prepare.sh, through "$GITHUB_PATH", and fails here with a clear message when there's no SDK folder with `dnx` in it.
set -euo pipefail

if command -v aspire >/dev/null || command -v dnx >/dev/null; then
  exit 0
fi

root="${DOTNET_ROOT:-}"
if [[ -z "$root" ]] && command -v dotnet >/dev/null; then
  root="$(dirname "$(readlink -f "$(command -v dotnet)")")"
fi

if [[ -z "$root" || ! -x "$root/dnx" ]]; then
  echo "expose-dnx.sh: no aspire CLI or dnx found, and no .NET SDK folder with dnx in it (DOTNET_ROOT='${DOTNET_ROOT:-}')." >&2
  echo "The AppHost's build needs one: install the Aspire CLI (https://get.aspire.dev) or a .NET 10+ SDK with dnx." >&2
  exit 1
fi

if [[ -n "${GITHUB_PATH:-}" ]]; then
  echo "$root" >> "$GITHUB_PATH"
fi
echo "expose-dnx.sh: put $root on PATH, so the AppHost's build can set up the Aspire CLI bundle with dnx."
