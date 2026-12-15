# Blazor Server Template

[![CI](https://github.com/mpaulosky/Blazor-Server/actions/workflows/ci.yml/badge.svg)](https://github.com/mpaulosky/Blazor-Server/actions/workflows/ci.yml)
[![CodeQL](https://github.com/mpaulosky/Blazor-Server/actions/workflows/codeql.yml/badge.svg)](https://github.com/mpaulosky/Blazor-Server/actions/workflows/codeql.yml)

[![Latest release](https://img.shields.io/github/v/release/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/releases/latest)
[![License](https://img.shields.io/github/license/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/blob/main/LICENSE)
[![.NET 11](https://img.shields.io/badge/.NET-11-512BD4?logo=dotnet)](https://dotnet.microsoft.com/download/dotnet/11.0)

[![Open issues](https://img.shields.io/github/issues/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/issues)
[![Closed issues](https://img.shields.io/github/issues-closed/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/issues?q=is%3Aissue+is%3Aclosed)
[![Open PRs](https://img.shields.io/github/issues-pr/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/pulls)
[![Closed PRs](https://img.shields.io/github/issues-pr-closed/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/pulls?q=is%3Apr+is%3Aclosed)
[![Stars](https://img.shields.io/github/stars/mpaulosky/Blazor-Server)](https://github.com/mpaulosky/Blazor-Server/stargazers)

## About

This repository is the **Template**: a GitHub template repository. Selecting **Use this template** creates a new
repository seeded with its contents, and the Blazor Web App that repository becomes is a **Generated App**. This README
describes the Template; a Generated App is expected to replace it.

The Template is intended to give every Generated App:

- A server-rendered Blazor Web App on .NET 11.
- Tailwind CSS styling with a light/dark **Theme** and a selectable **Palette** that tints the accent color and the
  surfaces, both persisted in cookies.
- Auth0 authentication and authorization, distinguishing a **Visitor** (unauthenticated), a **User** (authenticated)
  and an **Admin** (a User with the Admin role).

See [CONTEXT.md](https://github.com/mpaulosky/Blazor-Server/blob/main/CONTEXT.md) for the exact meaning of these terms.

**Status:** early stage. The Template currently contains the **Shared Kernel** (`src/Domain`), the Blazor Web App
scaffold (`src/UI`: a Home page, a nav menu, a NotFound page and the Tailwind CSS v4 build), sign-in and sign-out through
Auth0 with the Admin role mapped, a Profile page listing a **User**'s own claims, an Admin page only an **Admin** can
open, the light/dark **Theme**, the **Palette** that tints the accent and the surfaces, and their tests.

The **Theme** is chosen from a Light, Dark and System group in the nav, on desktop and in the mobile menu. Each button
posts to `/theme`, which stores the choice in a `theme` cookie and returns to the same page, so it works without
JavaScript. The server reads the cookie as it renders and writes `data-theme` on `<html>`, so the first paint already
uses the chosen Theme. System, the default, deletes the cookie and follows the OS preference.

The **Palette** is chosen from a menu of 17 Tailwind hues, from Red to Rose, opened from a swatch button in the nav on desktop and shown
as a Palette section in the mobile menu. Each tile posts to `/palette`, which stores the hue in a `palette` cookie and returns to the
same page, again without JavaScript. The server writes `data-palette` on `<html>`, and a CSS rule for each hue swaps the accent scale.
The Palette tints the accent (buttons, links and highlights) and the surfaces (the page, cards, nav, footer, borders, dividers and hover
fills), in both Themes. Text stays neutral, and the Palette menu's own panel stays slate so each swatch shows its true hue.
Blue, the default, renders no attribute.

## Releases

<!-- RELEASES_START -->

| Version | Date | Title | Blog post |
| ------- | ---- | ----- | --------- |
| [v0.0.214](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.214) | 2026-12-15 | refactor(style): Enforce file-scoped namespaces and each project's file header | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-568-refactor-style-enforce-file-scoped-namespaces-and-each-project-s-file-header.md) |
| [v0.0.213](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.213) | 2026-12-15 | feat(bootstrap): Add the bootstrap for Generated Apps | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-565-feat-bootstrap-add-the-bootstrap-for-generated-apps.md) |
| [v0.0.212](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.212) | 2026-12-15 | fix(ci): Refuse odd job-level keys and any other job in the auto-merge workflow | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-564-fix-ci-refuse-odd-job-level-keys-and-any-other-job-in-the-auto-merge-workflow.md) |
| [v0.0.211](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.211) | 2026-12-15 | fix(ci): Read only the auto-merge job's own if: as an AND chain | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-561-fix-ci-read-only-the-auto-merge-job-s-own-if-as-an-and-chain.md) |
| [v0.0.210](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.210) | 2026-12-15 | docs(triage): Bring the filing rules up to the Workshop's current seed | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-557-docs-triage-bring-the-filing-rules-up-to-the-workshop-s-current-seed.md) |
| [v0.0.209](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.209) | 2026-12-15 | chore(workshop): Reapply the Workshop v0.2.66 | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-555-chore-workshop-reapply-the-workshop-v0-2-66.md) |
| [v0.0.208](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.208) | 2026-12-15 | docs(workshop): Describe the Workshop's two tracks and the proposed single track | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-15-pr-552-docs-workshop-describe-the-workshop-s-two-tracks-and-the-proposed-single-track.md) |
| [v0.0.207](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.207) | 2026-12-14 | chore(workshop): Protect the tool manifests and send PreviewTests.cs to a person | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-14-pr-548-chore-workshop-protect-the-tool-manifests-and-send-previewtests-cs-to-a-person.md) |
| [v0.0.206](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.206) | 2026-12-14 | fix(ui): Say .NET 11 on the Home page and in the docs | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-14-pr-545-fix-ui-say-net-11-on-the-home-page-and-in-the-docs.md) |
| [v0.0.205](https://github.com/mpaulosky/Blazor-Server/releases/tag/v0.0.205) | 2026-12-14 | chore(ci): Correct check-dependabot-trigger.sh's header and test a multi-line pull_request_review list | [Post](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/blogs/2026-12-14-pr-540-chore-ci-correct-check-dependabot-trigger-sh-s-header-and-test-a-multi-line-pull-request-review-list.md) |

<!-- RELEASES_END -->

[All releases →](https://github.com/mpaulosky/Blazor-Server/releases)

## Getting started

1. Select **Use this template** on the [repository page](https://github.com/mpaulosky/Blazor-Server) to create your
   own repository, then clone it:

   ```bash
   git clone https://github.com/<your-account>/<your-repo>.git
   cd <your-repo>
   ```

2. Install the prerequisites:

   - The .NET SDK `11.0.100`, as pinned in [global.json](https://github.com/mpaulosky/Blazor-Server/blob/main/global.json) (later 11.0 feature bands are accepted). The app targets .NET 11.
   - Node.js and pnpm (`corepack enable`), used by the Tailwind CSS build and the lint tools. The repo refuses `npm install`.
   - yamllint, actionlint, zizmor, shellcheck and shfmt, which `factory/checks.sh` runs (it stops with a clear message
     when one is missing).
   - The [Aspire CLI](https://aspire.dev/get-started/install-cli/), or the .NET SDK's folder (which holds `dnx`) on `PATH`:
     building the AppHost needs the CLI's bundle (the dashboard and DCP), and sets it up with `dnx aspire.cli` when there's no `aspire`.

3. Install the pnpm packages, then build and test each test project:

   ```bash
   pnpm install
   dotnet build Blazor-Server.slnx
   (for project in tests/*/*.csproj; do dotnet test --project "$project" || exit 1; done)
   ```

   Run the test projects one at a time, as `factory/checks.sh` and CI do. Under Microsoft Testing Platform,
   `dotnet test --solution` can report zero tests even when the projects pass.

   `pnpm install` must come first: `dotnet build` runs the Tailwind CLI to write `src/UI/wwwroot/css/app.css`, and fails
   with an error naming `pnpm install` when the packages are missing. Run the app with:

   ```bash
   dotnet run --project src/UI
   ```

   Or run it through the Aspire AppHost, which starts the UI as `WebApp` and opens the Aspire dashboard with its logs,
   traces and metrics. `aspire run` needs the [Aspire CLI](https://aspire.dev/get-started/install-cli/). Building the
   AppHost needs the CLI's bundle (the dashboard and DCP) too: `dotnet build` and `dotnet run` use the `aspire` on your
   `PATH`, or set up the matching one with `dnx aspire.cli` when `dnx` (in the .NET SDK's folder) is on `PATH`.
   The AppHost's `https` profile, which `aspire run` uses, serves both the dashboard and `WebApp`
   over HTTPS (`https://localhost:7161`), and the `http` profile needs no developer certificate:

   ```bash
   aspire run
   dotnet run --project src/AppHost --launch-profile https
   dotnet run --project src/AppHost --launch-profile http
   ```

   The `https` profile needs a trusted developer certificate. Trust it once with `dotnet dev-certs https --trust`. On
   Linux, .NET also reads the trusted copy only when `$HOME/.aspnet/dev-certs/trust` is in `SSL_CERT_DIR`, for example
   `export SSL_CERT_DIR="$HOME/.aspnet/dev-certs/trust:/etc/ssl/certs"` (see <https://aka.ms/dev-certs-trust>).

   In Development, the UI reports its health at `/health` and `/alive`.

   While editing markup, `pnpm --dir src/UI run watch:css` rebuilds the CSS as you save.

4. Turn on the pre-push hook, which runs `factory/checks.sh` (every lint, the build and the fast tests) before a push:

   ```bash
   git config core.hooksPath .github/hooks
   ```

   Run `factory/checks.sh` by hand to check a branch, and `factory/checks.sh --merge` to add the AppHost and E2E tests.

## Auth0 setup

The app won't start without an Auth0 tenant's settings: it validates `Auth0:Domain`, `Auth0:ClientId` and
`Auth0:ClientSecret` on startup and names any that's missing.

1. In the [Auth0 dashboard](https://manage.auth0.com/), create an application of type **Regular Web Application**.
   Sign-in uses the authorization-code flow, so leave the **Authorization Code** grant on (it is by default). The app
   sends the client secret only to Auth0's token endpoint, from the server.
2. In the application's settings, add:
   - **Allowed Callback URLs:** `http://localhost:5112/callback, https://localhost:7161/callback`
   - **Allowed Logout URLs:** `http://localhost:5112/, https://localhost:7161/`

   Sign-in works on the `http` profile only on `localhost`, because the browser keeps Auth0's `Secure` sign-in cookies
   for `http://localhost` alone. The `https` profile is the safer choice anywhere else.
3. Under **User Management → Roles**, create a role named `Admin` and assign it to the users who should be an **Admin**.
4. Under **Actions → Library**, create a **Post Login** Action that adds the user's roles to the ID token, and add it to
   the Login flow:

   ```javascript
   exports.onExecutePostLogin = async (event, api) => {
     api.idToken.setCustomClaim('https://blazor-server-template/roles', event.authorization?.roles ?? []);
   };
   ```

5. Store the application's settings as user secrets. `Auth0:Domain` is the tenant's host only, with no `https://`
   (for example `my-tenant.us.auth0.com`):

   ```bash
   dotnet user-secrets set "Auth0:Domain" "<your-tenant>.auth0.com" --project src/UI
   dotnet user-secrets set "Auth0:ClientId" "<client-id>" --project src/UI
   dotnet user-secrets set "Auth0:ClientSecret" "<client-secret>" --project src/UI
   ```

   The AppHost shares the UI's user secrets, so `aspire run` reads the same values and passes them to `WebApp` as
   `Auth0__Domain`, `Auth0__ClientId` and `Auth0__ClientSecret`. When one is missing, the Aspire dashboard asks for it.
   Outside Development, set those environment variables instead.

`Auth0:RoleClaimType` names the claim the roles arrive in. It defaults to `https://blazor-server-template/roles`, the
claim the Action above sets; change both together. The app maps each role in that claim to a .NET role, so an `Admin`
there satisfies the Admin policy.

## After generating your app

- Leave **Include all branches** off when you select **Use this template**. Your app needs only `main`: the other
  branches are the Template's own work in progress.
- Run `/bootstrap` in Claude Code. It renames the Template to your app, picks free ports, resets the Releases and blog
  posts, sets up the GitHub settings, and walks you through the steps only you can do, in
  [docs/BOOTSTRAP.md](docs/BOOTSTRAP.md).
- The app keeps the Template's `UserSecretsId` and its Auth0 test tenant, so it signs in with the same test settings
  as every other app made from this Template. Don't deploy it anywhere but your machine and CI until it has its own
  Auth0 tenant and secrets.
- Improvements to tooling, checks and settings go into the Workshop (`mpaulosky/workshop`), and reach every app through
  `workshop-update.yml`. The Template's own later changes don't reach apps already made from it.
- [docs/index.html](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/index.html) is the GitHub Pages home page. Repoint its header links at your
  repository, or delete it and `docs/.nojekyll` if you don't publish Pages.

## Project layout

```text
src/AppHost/                     -- Aspire AppHost: runs the UI as the WebApp resource
src/Domain/                      -- Shared Kernel: Result, Result<T>, ApplicationConstants
src/ServiceDefaults/             -- Aspire service defaults: OpenTelemetry and health checks
src/UI/                          -- Blazor Web App (server-rendered)
src/UI/Components/Features/      -- One folder per feature slice (e.g. Home)
src/UI/Styles/                   -- Tailwind CSS v4 source
preview/UI.Preview/              -- The app with made-up people signed in, for the Workshop's reviewers (ADR 0010)
tests/AppHost.Tests.Integration/ -- AppHost integration tests (Aspire.Hosting.Testing)
tests/Architecture.Tests/        -- Architecture rules (Domain's dependencies, UI's references, slice boundaries)
tests/Domain.Tests.Unit/         -- Shared Kernel unit tests
tests/UI.Tests.Unit/             -- UI component tests (bUnit)
tests/UI.Tests.Integration/      -- UI integration tests (WebApplicationFactory)
tests/UI.Tests.E2E/              -- End-to-end tests (Playwright, through the AppHost)
docs/adr/                        -- Architecture decision records
aspire.config.json               -- Aspire CLI settings, pointing at src/AppHost
CONTEXT.md                       -- Domain language
factory/                         -- The Workshop: the job pipeline, its checks, config and review rules
docs/CODING_STANDARDS.md         -- Coding standards
CLAUDE.md, .claude/              -- Claude Code instructions, rules and skills
.github/workflows/               -- CI, CodeQL, Dependabot auto-merge, release and Workshop update workflows
.github/scripts/                 -- Release notes, blog post generator and backfill
```

## Contributing

- Every change starts from an issue. Name branches `feature/{issue}-{slug}` or `fix/{issue}-{slug}`, for example
  `feature/14-add-root-readme`.
- Issues labelled `workshop` are worked by the Workshop (`/workshop run`), which opens a pull request once its
  reviewers and checks pass.
- Read [CONTRIBUTING.md](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/CONTRIBUTING.md), the [Code of Conduct](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/CODE_OF_CONDUCT.md)
  and the [Security Policy](https://github.com/mpaulosky/Blazor-Server/blob/main/docs/SECURITY.md) before contributing.

## License

Licensed under the [MIT License](https://github.com/mpaulosky/Blazor-Server/blob/main/LICENSE).
