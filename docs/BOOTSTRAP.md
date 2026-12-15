# Bootstrap

**Don't deploy this app anywhere but your machine and CI until it has its own Auth0 tenant and secrets.**

The app keeps the Template's `UserSecretsId` and its Auth0 test tenant, so it signs in with the same test settings as
every other app made from the Template. That is fine on your machine and in CI, and nowhere else.

Run `/bootstrap` in Claude Code, in your clone of the new repository. It runs `bootstrap/bootstrap.sh`, which renames
the Template to your app, picks free ports, resets the Releases and blog posts, sets the GitHub settings and opens the
bootstrap pull request. The steps below are the ones only you can do. The skill walks you through them and checks
each one, and they're done before the bootstrap pull request merges.

Once the app is bootstrapped, [docs/PUBLISHING.md](PUBLISHING.md) gives it its own Auth0 tenant and secrets, before
you deploy it anywhere else.

## 1. Add the Auth0 URLs

`bootstrap.sh` printed two lines, `Allowed Callback URLs` and `Allowed Logout URLs`, with your app's own `http` and
`https` URLs. Add them to the shared Auth0 app, by hand:

1. Open the Auth0 dashboard, then **Applications**, then the app the Template signs in with.
1. Add the URLs `bootstrap.sh` printed to **Allowed Callback URLs** and to **Allowed Logout URLs**. Keep the URLs
   already there: other apps use them.
1. Save.

## 2. Add the secrets

Run `/add-secrets` in the new repository.

Skip `ANTHROPIC_API_KEY` and the Sandcastle token.

That sets the two secrets the workflows need: `TEST_ENV` in the `ci` environment and `RELEASE_PR_PAT` in the
`release` environment. Local user secrets need nothing, since the app keeps the Template's `UserSecretsId`.

Never paste a secret's value into a conversation. If you don't have `/add-secrets`, run
`dotnet run factory/bin/doctor.cs` and use the `gh secret set` command each `MISSING` secret line names, in your own
terminal.

## 3. Sign in once

Start the app with `aspire run`, open the `https` URL `bootstrap.sh` printed (the callback URL without its
`/callback`), and sign in with a test user. You should come back to the app signed in. An error from Auth0 about the
callback or logout URL means step 1 missed one.

## 4. Merge the bootstrap pull request

The skill adds the `semver:minor` label to the bootstrap pull request, so the first Release is `v0.1.0`. Once its
Checks pass, merge it, by squash. Re-run Checks that failed before step 2 set `TEST_ENV`.

After the merge, `/bootstrap` goes on by itself, asking before each change: it starts the first Release, has
Dependabot recreate its early pull requests, runs the app's smoke test and, once that passes, opens the pull request
that removes the bootstrap, this file included.
