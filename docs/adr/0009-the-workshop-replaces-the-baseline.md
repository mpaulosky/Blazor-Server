# The Workshop replaces the Baseline, Sandcastle and the GitHub review flow

Until now three things decided what reached `main`. The repo-ci-baseline Template owned the CI, hooks, release tooling
and `scripts/gate.sh`. Sandcastle
(`.sandcastle/`, [ADR 0002](0002-unattended-sandcastle-on-a-hosted-runner.md)) built issues unattended. Copilot and
Claude reviewed each PR on GitHub, and `pr-automerge.yml`
merged it once their threads were resolved ([ADR 0003](0003-copilot-review-cap.md), [ADR
0004](0004-claude-review-shares-the-review-cap.md)).

The Workshop (`mpaulosky/workshop`, applied into `factory/`) replaces all three. A job takes an issue labelled
`workshop` through intake, build, review and approve on the
person's own machine, with its own reviewer agents and `factory/checks.sh` as the only check. The `main` ruleset
requires only `Checks` on an up-to-date branch, with no
approvals and no Copilot review. A person's own change goes through the Workshop too (`/workshop manual`).

Two decisions ride along, since every Generated App inherits them from this one:

- **One shared Auth0 tenant.** Every Generated App uses the same Auth0 test tenant, Action and role-claim namespace
  (`https://blazor-server-template/roles`), and the same `UserSecretsId`, until it is published. A new app only adds its
  callback and logout URLs to the shared application.
- **No Generated App is deployed until it has its own tenant.** Publishing an app gives it its own Auth0 tenant and
  secrets, and renames the role-claim namespace with its
  Action at that point.

## Considered Options

- **Keep the Baseline and add the Workshop beside it.** Two gates and two review flows would judge the same branch, and
  the Baseline's Apply would overwrite the Workshop's
  hook and release workflow.
- **Keep Sandcastle for unattended work.** It needs its own runner, tokens and labels. Since 2026-12-02 GitHub blocks
  `pull_request_target` in public repositories by
  default, which `sandcastle.yml` and `pr-automerge.yml` rely on (mpaulosky/Application_Factory#235).
- **Keep Copilot's review as a required step.** Its quota runs out, and the Workshop's own reviewers already read the
  branch before it's pushed.

## Consequences

- ADRs 0002, 0003 and 0004 are superseded: their workflows are deleted.
- The Workshop's files are Owned by it: a change to them is made in `mpaulosky/workshop` and arrives through
  `workshop-update.yml`, never by hand here.
- Jobs run one at a time: `concurrency` stays 1 until `/workshop retro` has looked at the first three jobs.
- Going back to the Baseline means reapplying it and restoring the deleted workflows, labels and secrets, so this is a
  hard door to walk back through.
