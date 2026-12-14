# A preview host with fake sign-in ships in every app

The Workshop's UI and UX reviewers need the app running for a job: `shoot.cs` takes screenshots of each page in each
Theme and Palette, and the UX reviewer clicks through the changed flows. Most pages worth looking at are behind sign-in.
Real Auth0 sign-in doesn't fit:

- Auth0 checks the callback URL against a fixed list. Each job runs on its own port (`portBase + portStride * <issue>`),
  so every job would need a new entry in the tenant first.
- A real sign-in puts a real User of the tenant, with their name and email, into every screenshot and review file.

So the Template ships `preview/UI.Preview`: the app's own `Program`, hosted by `WebApplicationFactory` on real loopback
ports, with placeholder Auth0 settings and a static OpenID Connect configuration, so no tenant is ever called. A startup
filter answers the app's own sign-in and sign-out paths with the app's own cookie, signing in one of four made-up people
(an Admin, a User, a long name and no name). Every page and policy past the cookie runs as it does in production.

## What keeps it out of production

It signs anyone in, so each of these holds it back:

- It's its own project, outside `src/`. `src/UI` never references it (an architecture test checks), so nothing in the
  app's build, image or published output contains it.
- `IsPackable` and `IsPublishable` are false (an architecture test checks).
- It refuses to start unless `ASPNETCORE_ENVIRONMENT` is Development and every URL in `ASPNETCORE_URLS` is HTTP on
  127.0.0.1, [::1] or localhost (integration tests check both).
- It calls no Auth0 tenant: the placeholder domain ends in `.invalid`, which never resolves.

Publishing a Generated App (ADR 0009: its own tenant and secrets) changes none of this. The preview never used the
tenant, so it keeps working the same way.

## Considered Options

- **A fake sign-in inside `src/UI`, behind a Development check.** One wrong environment variable in production would
  sign anyone in as an Admin. Keeping it out of the app's assembly makes that impossible.
- **A dedicated Auth0 tenant or test Users for previews.** Every job's port would still need adding to the tenant, and the
  screenshots would still show tenant Users.
- **No preview host.** The UI and UX reviewers would be skipped, and the code reviewer would judge every page change from
  its markup alone.

## Consequences

- `UI.Tests.Integration` and the preview share the same Auth0 stand-ins (`Auth0StandIns`), so the tests run the code
  the reviewers look at.
- A change to sign-in, such as a new claim the app reads, needs the preview's people updated too, or the screenshots
  stop showing it.
- `factory/config.json` names the project under `browser.preview`, and `gate.codeFolders` includes `preview/`, so its
  code is held to the same coverage and test-first rules as `src/`.
