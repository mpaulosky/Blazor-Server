#!/usr/bin/env bash
# Repo-specific checks for the local gate, called by scripts/gate.sh after its
# lints and before it builds, so they run in pre-push, in the Sandcastle
# sandbox, and by hand.
#
#   gate-checks.sh <merge-base>
#
# <merge-base> is where this branch left origin/main, or empty when there is
# no origin/main; then every check runs. Exit non-zero to fail the gate.
#
# scripts/gate.sh is Owned by the repo-ci-baseline Template and is overwritten
# on every Apply; this file is Seed, so it belongs to the repo.
set -euo pipefail

base="${1-}"

GREEN='\033[0;32m'; CYAN='\033[0;36m'; RESET='\033[0m'

# changed <pathspec>...: true when any matching path changed since <base>.
# Deletions count: deleting a module, or the generated review file, is a
# change these checks must see.
changed() {
  [[ -z "$base" ]] && return 0
  ! git diff --quiet --no-renames "$base" HEAD -- "$@"
}

# Hooks run with GIT_DIR and friends set, which confuse git calls made by
# pnpm tooling in a worktree.
run_clean() {
  env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_PREFIX "$@"
}

# .github/copilot-instructions.md is generated from the code-review skill, so
# GitHub's Copilot review and Claude Code review against the same rules.
if changed .claude/skills/code-review/SKILL.md .github/copilot-instructions.md scripts/sync-copilot-review.sh; then
  echo -e "${CYAN}🔁 Copilot review instructions sync...${RESET}"
  scripts/sync-copilot-review.sh --check
else
  echo -e "${GREEN}✅ No Copilot review sync changes to check.${RESET}"
fi

# expose-dnx.sh, which prepare.sh runs in CI so the AppHost's build finds the
# Aspire CLI bundle: its tests, when it or they changed.
if changed .github/ci/expose-dnx.sh .github/ci/tests/expose-dnx.test.sh; then
  echo -e "${CYAN}🔁 expose-dnx.sh tests...${RESET}"
  bash .github/ci/tests/expose-dnx.test.sh
else
  echo -e "${GREEN}✅ No expose-dnx.sh changes to test.${RESET}"
fi

# Dependabot auto-merge: GitHub blocks pull_request_target on public
# repositories by default, so a run on it never starts (#490). The job's if:
# must name the same event, or every run is skipped.
if changed .github/workflows/dependabot-auto-merge.yml .github/ci/gate-checks.sh; then
  echo -e "${CYAN}🔁 Dependabot auto-merge trigger...${RESET}"
  workflow=.github/workflows/dependabot-auto-merge.yml
  if grep -nE '^[[:space:]]*pull_request_target[[:space:]]*:' "$workflow"; then
    echo "❌ $workflow uses pull_request_target, which GitHub blocks on public repositories." >&2
    exit 1
  fi
  if ! grep -qE "github\.event_name == 'pull_request' &&" "$workflow"; then
    echo "❌ $workflow's job if: doesn't check github.event_name == 'pull_request', so its runs are skipped." >&2
    exit 1
  fi
  echo -e "${GREEN}✅ Dependabot auto-merge runs on pull_request.${RESET}"
else
  echo -e "${GREEN}✅ No Dependabot auto-merge changes to check.${RESET}"
fi

# Sandcastle's type-check and tests. .sandcastle/check.sh decides, from the
# paths it lists, whether the change needs them.
if [[ -x .sandcastle/check.sh ]]; then run_clean .sandcastle/check.sh "$base"; fi
