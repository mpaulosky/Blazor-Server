# Publishing

**Until you finish these steps, don't deploy this app anywhere but your machine and CI.**

The app still shares the Template's Auth0 tenant, test users, role claim and `UserSecretsId` with every other app made
from the Template. Anyone who can sign in to one of those apps can sign in to yours, and an Admin of one is an Admin of
all of them. These steps give the app its own Auth0 setup. They don't deploy it: where and how you host the app is up
to you, once they're done.

Each step says what you do by hand and what a command can do instead. The commands use the
[Auth0 CLI](https://github.com/auth0/auth0-cli) and the .NET SDK. Run them in your own terminal, at the root of your
clone.

## 1. Create the Auth0 tenant

**By hand:** sign in to the [Auth0 dashboard](https://manage.auth0.com/), open the tenant menu and create a tenant for
this app. Note its domain, such as `my-app.us.auth0.com`.

**With a command:** none creates a tenant: the Auth0 CLI can list tenants and switch between them, but not create one.
Once the tenant exists, sign the CLI in to it, so the commands in the later steps change this tenant and no other:

```bash
auth0 login
auth0 tenants use <your-tenant>.auth0.com
```

## 2. Create the Auth0 application

The app signs in with the authorization-code flow and keeps its client secret on the server, so it needs an
application of type **Regular Web Application**. Its URLs are your app's own `http` and `https` URLs, as
`src/UI/Properties/launchSettings.json` names them, and the URLs of wherever you'll host it.

**By hand:** in the dashboard, open **Applications**, create an application of type **Regular Web Application**, then
in its **Settings**:

- add each URL with `/callback` on the end to **Allowed Callback URLs**, such as `https://localhost:<port>/callback`;
- add each URL with `/` on the end to **Allowed Logout URLs**, such as `https://localhost:<port>/`;
- save, and keep the tab open: step 6 needs its **Domain**, **Client ID** and **Client Secret**.

**With a command:** `auth0 apps create` makes the same application, with `--type regular` for a Regular Web
Application, `--callbacks` for the Allowed Callback URLs and `--logout-urls` for the Allowed Logout URLs:

```bash
auth0 apps create --name "<your app>" --type regular \
  --callbacks "http://localhost:<http port>/callback,https://localhost:<https port>/callback" \
  --logout-urls "http://localhost:<http port>/,https://localhost:<https port>/"
```

## 3. Rename the role claim

A Post Login Action writes the User's roles into the ID token, under a claim the app reads through
`Auth0:RoleClaimType`. The Template's claim is `https://blazor-server-template/roles`, which every app made from the
Template shares. Replace it with a URL that you control, such as `https://my-app.example.com/roles`. It is only a
name: nothing calls the URL. Auth0 recommends a namespaced URL like this so the claim doesn't collide with another,
and it won't take one on an Auth0 domain such as `auth0.com`.

Change the Action and the setting together. The Action writes the claim with `setCustomClaim`, and the app reads
`Auth0:RoleClaimType` (`Auth0Options`, then `RoleClaimsTransformation`). When the two names differ, no User gets the
Admin role and `/admin` turns everyone away.

The Action, with your claim in place of the Template's:

```javascript
exports.onExecutePostLogin = async (event, api) => {
  api.idToken.setCustomClaim('https://my-app.example.com/roles', event.authorization?.roles ?? []);
};
```

The setting: step 6 sets `Auth0:RoleClaimType` in user secrets on your machine, and `aspire run` passes it to the app
as the `Auth0__RoleClaimType` environment variable. Wherever you host the app, set `Auth0__RoleClaimType` there. You
may change `Auth0Options.DefaultRoleClaimType` in `src/UI` to your claim instead, so the app reads it with no setting.

**By hand:** in the dashboard, open **Actions**, then **Library**, create a **Post Login** Action from the code above
and deploy it. Then open **Actions**, then **Triggers**, then **post-login**, and drag the Action into the flow.

**With a command:** `auth0 actions create` makes the Action from a file holding the code above, and
`auth0 actions deploy` deploys it, with the id the first command printed. No CLI command adds it to the Login flow:
do that by hand, as above.

```bash
auth0 actions create --name "Add roles to the ID token" --trigger post-login --code "$(cat add-roles.js)"
auth0 actions deploy <action-id>
```

## 4. Create the Admin role and the test users

The app's Admin policy needs a role named `Admin`. You need at least two test users: one with the `Admin` role, to
see the Admin page, and one without it, to see it refused.

**By hand:** in the dashboard, open **User Management**, then **Roles**, and create the role `Admin`. Then open
**User Management**, then **Users**, create each test user, and on the Admin user's **Roles** tab assign `Admin`.

**With a command:** `auth0 roles create` makes the role, `auth0 users create` makes each user, and
`auth0 users roles assign` gives a user the role, with the ids the first two printed. Leave out a value, such as the
password, and the CLI asks for it, so it stays out of your shell's history.

```bash
auth0 roles create --name Admin --description "Can see the Admin page"
auth0 users create --connection-name "Username-Password-Authentication" --name "Test Admin" --email <admin email>
auth0 users create --connection-name "Username-Password-Authentication" --name "Test User" --email <user email>
auth0 users roles assign <admin user id> --roles <Admin role id>
```

## 5. Give the app its own UserSecretsId

`src/UI/UI.csproj` and `src/AppHost/AppHost.csproj` both hold the Template's `UserSecretsId`,
`94491f6e-auth0-values-3ff40da38702`, which every app made from the Template shares. Give both projects the same new
id: the AppHost reads the UI's user secrets through it, so `aspire run` passes the UI's Auth0 settings to the app.
Secrets kept under the old id stay there, and the app no longer reads them: step 6 sets them again.

**By hand:** make a new GUID (for example with `uuidgen`) and put it in place of
`94491f6e-auth0-values-3ff40da38702` in the `<UserSecretsId>` of both `src/UI/UI.csproj` and
`src/AppHost/AppHost.csproj`.

**With a command:** `dotnet user-secrets init --id` replaces the id. Without `--id` it keeps the old one, so pass the
same new id to both projects:

```bash
id="$(uuidgen)"
dotnet user-secrets init --project src/UI --id "$id"
dotnet user-secrets init --project src/AppHost --id "$id"
```

Commit the two `.csproj` files.

## 6. Set the secrets

Two places hold the new tenant's settings: your machine's user secrets, under the id step 5 set, and the `TEST_ENV`
secret in the repository's `ci` environment, which CI reads as `NAME=value` lines (such as `Auth0__Domain=...`).

Never paste a secret's value into a conversation.

**By hand:** set the local user secrets in your own terminal, with the values from step 2's **Settings** and your
claim from step 3. `Auth0:Domain` is the tenant's host only, with no `https://`:

```bash
dotnet user-secrets set "Auth0:Domain" "<your-tenant>.auth0.com" --project src/UI
dotnet user-secrets set "Auth0:ClientId" "<client-id>" --project src/UI
dotnet user-secrets set "Auth0:ClientSecret" "<client-secret>" --project src/UI
dotnet user-secrets set "Auth0:RoleClaimType" "https://my-app.example.com/roles" --project src/UI
```

**With a command:** run `/add-secrets` in Claude Code, and give it the new tenant's values for `TEST_ENV`. If you
don't have `/add-secrets`, run `dotnet run factory/bin/doctor.cs` and use the `gh secret set` command each `MISSING`
secret line names, in your own terminal. `TEST_ENV` is already set from the bootstrap, so replace it from a file of
`NAME=value` lines that you delete afterwards: `gh secret set TEST_ENV --env ci < test.env`.

## 7. Sign in as each test user

**By hand:** start the app with `aspire run` and open its `https` URL. Sign in as the Admin test user and open
`/admin`: the Admin page shows. Sign out, sign in as the other test user and open `/admin` again: the app refuses it.
An error from Auth0 about the callback or logout URL means step 2 missed one, and an Admin who is refused `/admin`
means step 3's Action and setting name different claims.

**With a command:** none; signing in takes a person at the browser.

Once both sign-ins work, the app has its own Auth0 setup, and you may deploy it.
