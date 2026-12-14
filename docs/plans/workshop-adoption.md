# Workshop Adoption

This is the spec for moving the Template onto [the Workshop](https://github.com/mpaulosky/workshop) (v0.2.47 or later), and for making every Generated App start on it.
When it's done:

- every change is built through the Workshop: an issue, `/triage`, then `/workshop run` (or `/workshop manual <n>` when a person writes the code);
- the Baseline, Sandcastle and the GitHub review flow are gone;
- the UX and UI reviewers see the pages through a preview host with fake sign-in;
- a new app made with "Use this template" runs `/bootstrap` once and passes its own smoke test with no fixes by hand.

It was charted on the map [Map: Adopt the Workshop in the Template](https://github.com/mpaulosky/Blazor-Server/issues/478).
Each section links the ticket that holds the reasoning; this document says *what* to build, and the tickets say *why*.
The work is split into the issues in [Implementation issues](#implementation-issues), in the order they land.

## Principles

- **The Workshop owns the process.** Anything generic (tooling, checks, GitHub settings) goes into the Workshop, so every Generated App gets it through `workshop-update.yml`.
  The Template's own later changes don't reach apps already made from it, and app code is expected to drift apart.
- **Every Generated App inherits the Workshop's files and this repo's configuration.** Paths, review rules and the preview host describe the Template's layout, and stay right while an app keeps it.
- **One Auth0 tenant until an app is published.** Every app shares the Template's Auth0 app, test users, `UserSecretsId` and role-claim namespace. Publishing an app is out of scope here,
  and no Generated App is deployed anywhere but a developer's machine and CI until it has its own Auth0 tenant and secrets. ADR 0009, the README and `docs/BOOTSTRAP.md` each state that rule.
- **The domain terms.** **Template**, **Generated App** and **Release** keep their `CONTEXT.md` meanings. The Workshop's own terms (Job, Gate, Checks, Surface and the rest) join `CONTEXT.md` under
  their own heading.

## 1. The adoption PR

Who: a person with a session, by hand. The Workshop isn't installed yet, so no job can build it.
Branch: `chore/adopt-workshop`, a name both the current branch check and the Workshop accept.

### Apply the Workshop

Run the Workshop's `apply.sh` against this repo, then make the changes below in the same PR.
[Ticket #479](https://github.com/mpaulosky/Blazor-Server/issues/479) has the fate of every current file.

- **Overwritten by `apply.sh`:** `release.yml`, `backfill-blog-posts.yml`, `.github/hooks/pre-push`, `.github/scripts/` (mirrored; delete the untracked `__pycache__/` by hand).
- **`ci.yml`** is rewritten from the seed: one `Checks` job running `factory/checks.sh --merge` (`--docs` for release-docs-only PRs), with `environment: ci` and `TEST_ENV`,
  a Playwright deps step if Chromium needs one, and `ASPIRE_ALLOW_UNSECURED_TRANSPORT: "true"`. It also takes over what the deleted `prepare.sh` did: the seed's
  `corepack enable pnpm` (with `COREPACK_ENABLE_DOWNLOAD_PROMPT: "0"`) covers it, since the UI build runs `pnpm install --frozen-lockfile` itself.
- **Two `.github/ci/` scripts stay, with their tests:** `expose-dnx.sh` (ci.yml runs it before `checks.sh`; `checks.sh` puts the SDK folder on `PATH` too,
  but only this script refuses a `dnx` found inside the checkout, so a PR can't plant one)
  and `check-dependabot-trigger.sh` (it guards `dependabot-auto-merge.yml`'s trigger and the event and Dependabot-author terms of its `if:`, which `zizmor` doesn't).
  `factory/checks.sh` is Owned by the Workshop, so a repo-owned test class, `factory/tests/Workshop.Tests.Repository/Ci/CiScriptsTests.cs`, runs `check-dependabot-trigger.sh`
  on the real workflow and both scripts' tests in `.github/ci/tests/`, in the fast tier. The rest of `.github/ci/` goes: `prepare.sh` with its test `tests/prepare.test.sh`,
  `gate-checks.sh` and `coverage-threshold`.
- **Deleted workflows:** `codeql-analysis.yml` (the owned `codeql.yml` replaces it), `claude-review`, `code-metrics`, `copilot-review-sync`, `lint-actions`, `lint-markdown`, `lint-yaml`,
  `pr-automerge`, `pr-review-submitted`, `pr-title` and `sandcastle`.
- **Kept:** `dependabot-auto-merge.yml`, on its `pull_request` trigger. Check that it relies on nothing this PR deletes.
- **Deleted tooling:** `.github/hooks/pre-commit`, `post-checkout` and `.github/hooks/tests/` (the Workshop's `pre-push` has its own tests); `.github/ci/` but the two scripts above;
  `scripts/`; `.sandcastle/`
  (**delete `.sandcastle/.env` from disk**: the root `.gitignore` keeps it untracked, but it holds live secrets. Deleting it doesn't revoke them: see [After it merges](#after-it-merges));
  `.claude/skills/pre-push-review/`, `.claude/agents/pre-push-reviewer.md`, `.claude/skills/code-review/`, `.github/copilot-instructions.md`, `scripts/sync-copilot-review.sh`;
  `.claude/rules/baseline.md` and `sandcastle.md`; `codecov.yml`, `GitVersion.yml`, `CODE_METRICS.md`, `docs/plans/sandcastle-workflow.md`,
  `docs/plans/plan-workflow-list.md`, `.github/ISSUE_TEMPLATE/sandcastle_task.md`.
- **`package.json`:** drop the Sandcastle scripts and dependencies, keep `markdownlint-cli2`, add `html-validate` for `docs/index.html`. Run `pnpm install` and commit `pnpm-lock.yaml`.
- **Kept, with their mentions of the retired tooling reworded:** `.github/dependabot.yml` (the Sandcastle workspace comment), `pnpm-workspace.yaml`, `.gitignore` (the Sandcastle
  blocks), `.yamllint.yml` and `.markdownlint-cli2.jsonc` (headers naming the lint workflows and `scripts/gate.sh`), `.claude/rules/markdown.md`, `.claude/skills/README.md`,
  `src/UI/.editorconfig` and `tests/.editorconfig` (their "Owned by the Baseline" headers), and the comments in `src/UI/UI.csproj` (`.github/ci/prepare.sh` and the code-metrics
  workflow), `src/AppHost/AppHost.cs`, `tests/AppHost.Tests.Integration/AppHostTests.cs` and `tests/UI.Tests.E2E/Fixtures/WebAppFixture.cs`, and the two kept `.github/ci/` scripts and
  their tests (which name `prepare.sh` and the gate).
- **README badges** (in `README.md` and its copy `docs/README.md`): the code-metrics, Lint Markdown, Lint YAML and Codecov badges go; the CodeQL badge points at `codeql.yml`.
- **The Baseline's Owned files become the repo's own** once `.claude/rules/baseline.md` is gone, so this PR may edit them. Files the Workshop owns are changed only through the Workshop.
- **Coverage:** the Workshop's Gate fails a job whose changed files are under 80% line coverage, which replaces `.github/ci/coverage-threshold`.
  `docs/CODING_STANDARDS.md`'s coverage sentence and its Sandcastle header comment are reworded to match.
- **Expect a formatting pass:** `checks.sh` runs `dotnet format --verify-no-changes`.

### `factory/config.json`

From [ticket #482](https://github.com/mpaulosky/Blazor-Server/issues/482):

- **`humanPaths`** (a job may change them, but stops at Approve):

  ```json
  "src/UI/Components/Features/Authentication/**",
  "src/UI/Security/**",
  "src/UI/Program.cs",
  "src/Domain/Constants/ApplicationConstants.cs",
  "src/UI/appsettings*.json",
  "tests/UI.Tests.Integration/Components/Features/Admin/**",
  "tests/UI.Tests.Integration/Components/Features/Profile/**",
  "tests/UI.Tests.Integration/Components/Features/Authentication/**",
  "tests/UI.Tests.Unit/Components/Features/Authentication/**",
  "tests/UI.Tests.Unit/Security/**"
  ```

- **`protectedPaths`** (only a person changes them): the seeded list, with `**/package.json` in place of the root-only entry, `*.slnx` in place of the literal `Blazor-Server.slnx`,
  and `pnpm-workspace.yaml`, `**/.editorconfig`, `docs/CODING_STANDARDS.md` and `CONTEXT.md` added.
- **`uiPaths`** (adds the UX and UI reviewers):

  ```json
  "src/UI/**/*.razor*",
  "src/UI/Styles/**",
  "src/UI/wwwroot/**",
  "src/UI/Components/Shared/**",
  "src/UI/Components/Features/Themes/**",
  "src/UI/Components/Features/Palettes/**"
  ```

- **`labels.exclusive`:** `manual-run`, `wayfinder:map`, `wayfinder:research`, `wayfinder:prototype`, `wayfinder:grilling`, `wayfinder:task`.
- **Ports:** `dashboard.port` 5092; `browser.portBase` 5300 with `portStride` 10.
- **No `browser.preview` yet,** so the UX review is skipped until [the preview host](#3-the-preview-host).
- **`concurrency` 1** until `/workshop retro` has seen three jobs ([ticket #487](https://github.com/mpaulosky/Blazor-Server/issues/487)). `factory/docs/workshop.md` is Owned, so
  the decision is recorded in `Config/RepositoryConfigTests.cs` and in `CLAUDE.md`. The seeded test `Load_TheRepositorysConfig_AllowsTwoJobsAtOnce` becomes
  `AllowsOneJobAtATime`, asserts 1, and its comment names ticket #487 in place of `workshop.md`; the retro that raises the number changes the test with it.
- **`gate.maxLineWidth` 0** (the rule off), as in Articles: the rule judges every line a PR adds, Owned files included. The adoption PR adds all the Workshop's files,
  many of them with lines over 120, and a `workshop-update` PR fails whenever the Workshop's own new lines are over. A Workshop issue asks the rule to skip Owned files,
  and a follow-up (see [After it merges](#after-it-merges)) turns it back on at 120 once a Workshop Release does. Until then only markdownlint's 200 columns hold, and for Markdown alone.

### Review and triage rules

From [ticket #483](https://github.com/mpaulosky/Blazor-Server/issues/483):

- **`factory/review.md`:**
  - **Out of scope**, with a **Template only** subsection the bootstrap deletes: no business features or domain entities, no persistence layer or database, no identity provider but
    Auth0, no gray-family Palettes, no mediator library without an ADR.
  - **Security:** protected pages use `[Authorize]` or the `AdminOnly` policy, and `<AuthorizeView>` only hides UI; tokens stay on the server; Auth0 settings are never committed;
    the role claim is mapped only in `RoleClaimsTransformation`; every `returnUrl` goes through `LocalReturnUrl`; Auth0 is the only outside service, for sign-in only.
    **Escalate** any change to sign-in, the Admin policy, the role-claim namespace or redirects.
  - **Browser:** there's no preview host yet, so the UX review is skipped.
  - **Styling:** `.claude/rules/blazor.md` and `CODING_STANDARDS.md`'s Blazor section are the rules. Above all: `accent-*`, never a raw hue; text stays slate; every surface reads in
    both Themes and each Palette; `focus-visible:outline-accent-500` pairs with `dark:focus-visible:outline-accent-300`; the Palette menu stays slate; fixed-meaning colours keep
    their hue; reusable pieces come from `Components/Shared/`.
  - **Words:** Theme, Palette, Visitor, User and Admin, as `CONTEXT.md` defines them, never their *Avoid* words.
- **`factory/triage.md`:** the seed's rules, plus a warning in the issue body when its work touches a `humanPaths` file, and exactly one of `bug`, `enhancement` or `documentation`.
- **New `.claude/rules/architecture.md`** (`paths: src/**, tests/Architecture.Tests/**`): the Shared Kernel boundary; slices don't use each other's types; `src/UI` references only
  Domain and ServiceDefaults (ADR 0005–0007); flag any loosening of `tests/Architecture.Tests`; leave analyzer findings to the build.
- **`.claude/rules/testing.md`:** keep **What a test proves** as seeded. **Conventions** names `CODING_STANDARDS.md`'s Testing section as the rules, then adds the six test projects,
  the frameworks, `--DOTNET_LAUNCH_PROFILE=http` for the two AppHost projects, and that the E2E fixture installs Chromium itself.

### Process documents

From [ticket #484](https://github.com/mpaulosky/Blazor-Server/issues/484):

- **`CLAUDE.md` gains a "The Workshop" section:** its commands (`/workshop run`, `/workshop manual`, `/workshop retro`, `/triage`, `factory/checks.sh`), the
  one-job-at-a-time line, and the Workshop's files that are changed only through the Workshop. Its "Project layout" lists `factory/`, and `docs/CODING_STANDARDS.md`'s
  Testing conventions name `factory/tests/` as the Workshop's test projects, the one exception to "under `tests/`".
- **Delete `docs/PROCESS.md`.** Its lasting rules move into `CLAUDE.md`'s "Git workflow": every change in a worktree (`../<Repo>-worktrees/<branch-with-dashes>`, main clone on
  `main`); the PR description is published; `semver:minor` and `semver:major`; `[skip-release]`. Update the links in `CLAUDE.md` and `docs/CONTRIBUTING.md`;
  the other mentions are old Release titles, which stay.
- **Branches:** `feature/{issue}-{slug}`, `fix/{issue}-{slug}`, and `chore/{issue}-reapply-workshop` for reapplies. Every change starts from an issue. Written down, not enforced.
  `hotfix/` and the issue-less `chore/{slug}` are dropped. The only exceptions are the two one-off branches no job builds: this PR's `chore/adopt-workshop` and a Generated App's
  `chore/bootstrap`.
- **A person's own change** goes through the Workshop. The ruleset requires no approvals, only Checks on an up-to-date branch.
- **New ADR 0009, "The Workshop replaces the Baseline, Sandcastle and the GitHub review flow".** ADRs 0002–0004 keep their text and are marked "Superseded by 0009".
  It also records the shared Auth0 tenant, and the rule that no Generated App is deployed until it has its own.
- **`.github/pull_request_template.md`:** Summary, Evidence, Merge Danger, then `Closes #n`.
- **`CONTEXT.md`:** the seed's Workshop terms word for word under `### The Workshop`, without redefining **Release**.
- **`CLAUDE.md`, `docs/CONTRIBUTING.md`, `README.md`, `docs/SECURITY.md`, `docs/README.md`:** no mention of the gate, Sandcastle or `review:claude` is left.
  `README.md` is the source, and `docs/README.md` is its copy. `CLAUDE.md`'s "Project layout" adds `factory/` (and later `preview/` and `bootstrap/`).
- **The README's "After generating your app"** is rewritten: run `/bootstrap`; `UserSecretsId` and the Auth0 tenant stay shared, so don't deploy the app until it has its own
  tenant and secrets; the `release.yml` and `ANTHROPIC_API_KEY`
  bullets go. "Getting started", "Project layout" and "Contributing" drop the gate, Sandcastle and the old branch rules.

### GitHub setup

Done by the person while the PR is open, since the old ruleset would block it:

- Change the `main` ruleset to require only `Checks` on an up-to-date branch, with no approvals or Copilot review. `doctor --fix` never edits an existing ruleset.
- Turn off Copilot's automatic review.
- Run `doctor --fix`, then `doctor` until it reports nothing.
- Remove Blazor-Server and Articles from `~/.claude/skills/repo-ci-baseline/github/repos.txt`.

### After it merges

1. Start the first Release by hand: `gh workflow run release.yml --ref main -f pr_number=<this PR>`.
1. Record the test baseline on a clean `main` (`gate.cs -- --baseline`).
1. Delete the retired labels: `review:claude`, `Sandcastle`, `Sandcastle:dev`, `Sandcastle:local`, `sandcastle:ready`, `sandcastle:building`, `sandcastle:needs-info`, `sandcastle:needs-human`.
1. Close [#491](https://github.com/mpaulosky/Blazor-Server/issues/491)'s findings about deleted files as not planned.
1. Revoke at their issuers every credential `.sandcastle/.env` held: the GitHub token behind `GH_TOKEN` and `SANDCASTLE_GH_TOKEN`, and the Claude OAuth token from
   `claude setup-token`. Then remove the `SANDCASTLE_GH_TOKEN` and `CLAUDE_CODE_OAUTH_TOKEN` secrets. Removing a secret doesn't revoke the token it held.
1. Rotate the `ANTHROPIC_API_KEY` that was in `.sandcastle/.env`. When the repository secret of that name holds the same key, update it with the new one, so the
   release workflow's AI Summary keeps working.
1. File an issue on `mpaulosky/workshop` asking the line-width rule to skip Owned files, then one here to set `gate.maxLineWidth` back to 120, blocked on it.

### Acceptance of the adoption

- `factory/checks.sh --merge` passes locally and in CI.
- `doctor` reports nothing to fix.
- `git grep -i -E 'sandcastle|scripts/gate\.sh|review:claude|repo-ci-baseline'` finds nothing outside `docs/adr/`, `docs/blogs/`, `docs/plans/` (the plans keep their history),
  the Releases table rows in `README.md` and `docs/README.md`, the Releases rows and latest-post cards in `docs/index.html`, which quote old PR titles, and two of the Workshop's
  Owned files' uses: `factory/tests/Workshop.Tests.Unit/`, which uses `Sandcastle` as an example label, and `.github/scripts/ReleasePost.cs`, which names the
  `.sandcastle/` area.
- The first Release is cut and its blog post written.

## 2. The smoke test

Who: `/workshop run`. From [ticket #487](https://github.com/mpaulosky/Blazor-Server/issues/487).

**The issue:** #491's finding R3, filed on its own as [#496](https://github.com/mpaulosky/Blazor-Server/issues/496):
nothing in CI fails if `UiWebApplicationFactory`'s `Auth0:RoleClaimType` setting is removed.
The fix is a test in `tests/UI.Tests.Integration/Fixtures/` (outside the `humanPaths` test folders) that sets `Auth0__RoleClaimType` in the environment,
in a non-parallel test collection, and checks the Admin tests still pass.
It touches no protected or `humanPaths` file. `/triage` it, add `workshop`, then `/workshop run`.

**It passes when all five hold:**

1. Intake, Spec, Build, Gate, Review and Approve each run and leave their file in `factory/jobs/<n>/`.
1. No escalation to the person, and the Gate passes in at most 2 build rounds.
1. `job.cs merge` merges the PR with CI green, and the job ends at Merged.
1. The Release workflow cuts a Release on its own and writes its blog post.
1. The job's cost shows on the dashboard (port 5092).

An escalation for a real reason is the Workshop working: handle it, then run one more small issue as the smoke test.
A failure in this repo's files is fixed here in a `fix/` PR; a failure in the Workshop's files gets an issue on mpaulosky/workshop with the job folder's evidence, and a workaround here
only if the fix would wait on a Workshop Release. The smoke test passes only on a clean re-run.

**The record:** the smoke-test issue's closing comment (stages, Gate rounds, cost, Release tag, what failed and how it was fixed), a line on the map, and an issue on
mpaulosky/workshop for anything that changed the Workshop.

## 3. The preview host

Who: `/workshop manual <n>`. `factory/config.json` and `factory/review.md` are protected, so a person makes those changes.
From [ticket #486](https://github.com/mpaulosky/Blazor-Server/issues/486) and the research in [ticket #481](https://github.com/mpaulosky/Blazor-Server/issues/481).

- **One project, `preview/UI.Preview`:** an Exe, not packable or publishable, in the `.slnx`, with no `.Tests` in its name.
  `UiWebApplicationFactory`'s Auth0 placeholder settings and static OIDC configuration move into it, with the smoke test's `Auth0:RoleClaimType` pin
  (its test stays in `tests/UI.Tests.Integration`), and `tests/UI.Tests.Integration` references it.
  `Directory.Build.props` treats it as production code (XML docs, warnings as errors, versions in `Directory.Packages.props`).
- **`tests/Architecture.Tests`** scans `preview/` as well as `src/` for Central Package Management and project references.
- **A `WebApplicationFactory<Program>`** on a loopback Kestrel that refuses any URL that isn't loopback `http`. Outside Development it refuses to start.
- **Fake sign-in,** taking over `/authentication/login` and `/authentication/logout`:

  | Request | Signed in as |
  | --- | --- |
  | no cookie | a Visitor |
  | `/authentication/login` | Admin ("Ada Admin") |
  | `/authentication/login?as=user` | a User ("Uma User") |
  | `/authentication/login?as=long` | a User with a very long name and email |
  | `/authentication/login?as=noname` | a User with no name claim |

  Any other `?as=` value gets 400 and signs nobody in.
  Logout signs out and redirects only to a local `returnUrl`. Claims carry an `@example.com` email and roles under `https://blazor-server-template/roles`, so the real role mapping runs.
- **Kept in every Generated App, out of production:** a new architecture test fails if `UI` references `UI.Preview`; no pack or publish; loopback and Development only.
  The bootstrap leaves it alone.
- **Config:** `preview/` added to `gate.codeFolders`; `browser.preview` with `project: preview/UI.Preview`, `pagesFolder: src/UI/`,
  `featuresFolder: src/UI/Components/Features/` and no `alertRoutes`; `browser.palettes` `["blue", "rose"]`.
- **`factory/review.md`'s Browser section** describes the sign-in table above.
- **New ADR 0010, "A preview host with fake sign-in ships in every app":** why, what keeps it out of production, and that publishing an app doesn't change it.
- **Upstream:** file the `shoot.cs` `alertRoutes` bug (hard-coded to Auth0-Management's Users) on mpaulosky/workshop.

### Preview host tests

`tests/UI.Tests.Integration/Preview/PreviewHostTests.cs`:

- opening `/admin` signs in as Admin;
- `/` stays a Visitor;
- `?as=user` sees `/profile` but not `/admin`;
- `?as=long` and `?as=noname` render `/profile`;
- an unknown `?as=` value is refused with 400, never signed in as Admin;
- logout redirects to a local `returnUrl`, and to `/` for any other;
- a URL that isn't loopback `http` is refused;
- outside Development the host refuses to start, so the fake sign-in is never registered.

`tests/Architecture.Tests` gets the check that `UI` never references `UI.Preview`.

### Acceptance of the preview host

A second smoke test, for the `ui` Surface: a small visible change touching both Themes goes through the five pass criteria, plus Light and Dark screenshots from the UX and UI reviewers.

## 4. The bootstrap

Who: `/workshop manual <n>`, since the `/bootstrap` skill lives under the protected `.claude/`.
From [ticket #485](https://github.com/mpaulosky/Blazor-Server/issues/485), with the facts from [ticket #480](https://github.com/mpaulosky/Blazor-Server/issues/480) and the real copy in
[ticket #489](https://github.com/mpaulosky/Blazor-Server/issues/489).

### What ships

- **`bootstrap/bootstrap.sh`:** one script, safe to re-run, with `--dry-run`, and its own tests in `bootstrap/tests/` that run it against a scratch copy.
- **`.claude/skills/bootstrap/`:** the `/bootstrap` skill. It asks for the slug (`Acme-Portal`) and title (`Acme Portal`), runs the script, walks the person through
  `docs/BOOTSTRAP.md`, and checks each step.
- **`docs/BOOTSTRAP.md`:** the person's steps, starting with the rule that the app isn't deployed until it has its own Auth0 tenant.
- **README:** the "Use this template" section says to run `/bootstrap`, warns against "Include all branches", and states the rule that generic improvements go into the Workshop.

### What the script does

1. **Settings.** `doctor --fix`, then the settings the doctor misses: delete-branch-on-merge, the update-branch button, merge commits and rebase off, squash commits take the PR title
   and body, Actions require SHA pinning, Actions can approve PRs. File an issue on mpaulosky/workshop asking the doctor to cover these, and drop each one from the script once a
   Workshop Release does.
1. **Rename, text only.** The `// Solution Name :` headers, `# Blazor Server Template` titles, `mpaulosky/Blazor-Server` URLs, and the `.slnx` name and every reference to it.
   Namespaces, project names, `UserSecretsId` (`94491f6e-auth0-values-3ff40da38702`) and the role-claim namespace stay as they are.
1. **Releases and blog reset.** Empty the README table between the `RELEASES_*` markers; delete `docs/blogs/*`; clear the copies in `docs/README.md` and `docs/index.html`.
1. **Ports.** `dashboard.port` and `browser.portBase` take the next free pair across the sibling clones' `factory/config.json`. The app's launch ports become a random free set.
   Print the new `https://` and `http://` callback and logout URLs for the shared Auth0 app.
1. **Template-only rules.** Delete `factory/review.md`'s **Template only** subsection. Put `<!-- Seeded by bootstrap -->` back at the top of `CONTEXT.md` and `factory/review.md`,
   so the doctor reports them until rewritten.
1. **Commit** steps 2–5 on `chore/bootstrap` and open one PR, which must pass Checks.

### The person's steps

1. Add the printed callback and logout URLs to the shared Auth0 app, by hand.
1. Run `/add-secrets` in the new repo, skipping `ANTHROPIC_API_KEY` and the Sandcastle token. This sets `ci`'s `TEST_ENV` and `release`'s `RELEASE_PR_PAT`.

The skill checks them with the doctor's secret checks and a test sign-in. Local user secrets need nothing, since `UserSecretsId` is kept.

### After the bootstrap PR merges

1. Start the first Release by hand, tagged `v0.1.0`.
1. Comment `@dependabot recreate` on each of Dependabot's early PRs.
1. Run the app's own smoke test (section 2's five criteria).
1. Once it passes, open a PR deleting `bootstrap/`, `docs/BOOTSTRAP.md` and the `/bootstrap` skill from the app.

### Acceptance of the bootstrap

A throwaway copy of the Template, after its bootstrap, runs one small issue through the five pass criteria with no fixes by hand.
A manual step the checklist doesn't name is a bootstrap bug. The copy is deleted afterwards, with the person's OK.

## Out of scope

- **Publishing a Generated App:** its own Auth0 tenant (by hand or with the Auth0 CLI), and renaming the role-claim namespace with its Action.
- **Running two jobs side by side:** decided by `/workshop retro` after three jobs.
- **The Baseline's own `pull_request_target` problem:** [Application_Factory#235](https://github.com/mpaulosky/Application_Factory/issues/235).

## Implementation issues

Filed with native "blocked by" links. `/triage` adds the `workshop` label to each one a job builds.

| Issue | Who | Blocked by |
| --- | --- | --- |
| [Adopt the Workshop](https://github.com/mpaulosky/Blazor-Server/issues/495) | a person | this spec |
| [Smoke test: pin the role-claim setting in the integration tests](https://github.com/mpaulosky/Blazor-Server/issues/496) | `/workshop run` | #495 |
| [Add the preview host with fake sign-in](https://github.com/mpaulosky/Blazor-Server/issues/497) | `/workshop manual` | #495, #496 |
| [Add the bootstrap for Generated Apps](https://github.com/mpaulosky/Blazor-Server/issues/498) | `/workshop manual` | #496, #497 |
