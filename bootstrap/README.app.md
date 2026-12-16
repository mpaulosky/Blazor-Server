# {{TITLE}}

[![CI](https://github.com/{{OWNER}}/{{SLUG}}/actions/workflows/ci.yml/badge.svg)](https://github.com/{{OWNER}}/{{SLUG}}/actions/workflows/ci.yml)
[![CodeQL](https://github.com/{{OWNER}}/{{SLUG}}/actions/workflows/codeql.yml/badge.svg)](https://github.com/{{OWNER}}/{{SLUG}}/actions/workflows/codeql.yml)

[![Latest release](https://img.shields.io/github/v/release/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/releases/latest)
[![License](https://img.shields.io/github/license/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/blob/main/LICENSE)
[![.NET 11](https://img.shields.io/badge/.NET-11-512BD4?logo=dotnet)](https://dotnet.microsoft.com/download/dotnet/11.0)

[![Open issues](https://img.shields.io/github/issues/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/issues)
[![Closed issues](https://img.shields.io/github/issues-closed/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/issues?q=is%3Aissue+is%3Aclosed)
[![Open PRs](https://img.shields.io/github/issues-pr/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/pulls)
[![Closed PRs](https://img.shields.io/github/issues-pr-closed/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/pulls?q=is%3Apr+is%3Aclosed)
[![Stars](https://img.shields.io/github/stars/{{OWNER}}/{{SLUG}})](https://github.com/{{OWNER}}/{{SLUG}}/stargazers)

A server-rendered Blazor Web App with Tailwind CSS theming and Auth0 authentication, made from the `mpaulosky/Blazor-Server` Template.

## Releases

<!-- RELEASES_START -->

| Version | Date | Title | Blog post |
| ------- | ---- | ----- | --------- |

<!-- RELEASES_END -->

## Getting started

Install the prerequisites:

- The .NET SDK pinned in [global.json](global.json).
- Node.js and pnpm (`corepack enable pnpm`), for the Tailwind CSS build and the lint tools.
- The [Aspire CLI](https://aspire.dev/get-started/install-cli/), which runs the app and its dashboard.

Then install the pnpm packages, build the solution and run the app through the Aspire AppHost:

```bash
pnpm install
dotnet build {{SLUG}}.slnx
aspire run
```

## After generating your app

- Finish setting up the app with [docs/BOOTSTRAP.md](docs/BOOTSTRAP.md).
- Before you deploy it anywhere but your machine and CI, give it its own Auth0 tenant and secrets: [docs/PUBLISHING.md](docs/PUBLISHING.md).
