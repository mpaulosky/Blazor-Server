# What the Workshop's agents check in this repository

The Workshop's agents are the same in every repository it serves. This file holds what's specific to this one: the
agents read it, and it's this repository's to edit. Keep each section to what an agent can act on, and leave a section
empty rather than guess.

## Out of scope

### Template only

This repository is a Template: it holds only what every Generated App needs. A Generated App's bootstrap deletes this
subsection, so the app can grow its own features. Intake rejects an issue that asks for:

- a business feature or a domain entity;
- a persistence layer or a database;
- an identity provider other than Auth0;
- a gray-family Palette (slate, gray, zinc, neutral, stone), which reads as no Palette at all;
- a mediator library, unless an ADR in `docs/adr/` decides on one.

## Security

Check, beyond the security reviewer's own list:

- Every protected page uses `[Authorize]`, or the `AdminOnly` policy (`ApplicationConstants.AdminPolicy`) for Admin
  pages. `<AuthorizeView>` only shows or hides UI: it's never the only guard.
- Access and refresh tokens stay on the server. They never reach the browser, a log, an exception message or
  `localStorage`.
- `Auth0:Domain`, `Auth0:ClientId` and `Auth0:ClientSecret` come from configuration or user secrets, and are never
  committed.
- The Auth0 role claim is mapped to `ClaimTypes.Role` in one place, `RoleClaimsTransformation`.
- Every `returnUrl` goes through `LocalReturnUrl`, so sign-in and sign-out redirect only to local URLs.
- Auth0 is the only outside service the app calls, and only for sign-in: no Management API.

**Escalate** any change to sign-in or sign-out, the Admin policy, the role-claim namespace, or a redirect.

## Browser

The preview host, `preview/UI.Preview` ([ADR 0010](../docs/adr/0010-a-preview-host-with-fake-sign-in-ships-in-every-app.md)),
runs the app on loopback HTTP in Development with Auth0 stood in for. Its sign-in path signs in a made-up person, with no
Auth0 page:

| Sign-in | Signed in as | What it shows |
| --- | --- | --- |
| `/authentication/login` | Ada Admin, with the Admin role | Every page, the Admin page included |
| `/authentication/login?as=user` | Uma User, with no role | Profile, and "Access denied" on the Admin page |
| `/authentication/login?as=long` | Philippa Wilhelmina Featherstonehaugh-Wolfeschlegelsteinhausenbergerdorff, with no role | How a long name and email wrap in the menu and on Profile |
| `/authentication/login?as=noname` | No name, only `nadia.noname@example.com` | The greeting falling back to the email |

Add `returnUrl=<local path>` to land on a page after signing in. Opening the Admin or Profile page as a Visitor signs in
as Ada Admin on the way. Log out from the menu, as in the app. Any other `as` value gets 400. These people exist in no
Auth0 tenant, so screenshots never show a real User.

## Styling

The rules are `.claude/rules/blazor.md` and `docs/CODING_STANDARDS.md`'s Blazor section. Above all:

- Accent, surfaces, borders, dividers and hover fills use `accent-*`, never a raw hue such as `blue-*`, so the Palette
  can swap it.
- Text stays slate: secondary text is `slate-600` in Light and `slate-300` in Dark.
- Every surface has its `dark:` variant, and reads in both Themes and in each Palette.
- Every `focus-visible:outline-accent-500` is paired with `dark:focus-visible:outline-accent-300`.
- The Palette menu's panel and tiles stay slate, so its swatches read true. Colours with a fixed meaning, such as the
  amber warning and the badge tones, keep their hue.
- Reusable pieces (card, badge, button) come from `Components/Shared/`.

## Words

Use Theme, Palette, Visitor, User and Admin as `CONTEXT.md` defines them, never their _Avoid_ words. Theme is light or
dark; Palette is the hue. Neither is ever a "color scheme".
