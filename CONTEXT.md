# Blazor Server Template

A GitHub template repository that scaffolds a Blazor Web App (server-rendered) with Tailwind CSS theming and Auth0 authentication/authorization baked in.

## Language

**Template**:
This repository itself, used via GitHub's "Use this template" button to create a new repository seeded with its contents. Distinct from the app that repository becomes.
_Avoid_: Project, solution (when referring to the repository itself)

**Generated App**:
The Blazor Web App created by using the Template via GitHub's "Use this template" button. What a template consumer actually builds, runs, and deploys.
_Avoid_: Instance, output, the app (when the distinction from Template matters)

**Palette**:
The color scale that tints the Generated App's UI: its accent (buttons, links, highlights) and its surfaces and borders, in both Themes. Text stays neutral.
Chosen by the visitor at runtime from a dropdown in the Generated App's menu.
Offers a curated set of Tailwind CSS hue scales (e.g. Rose, Blue, Violet — the full set minus the gray-family scales, which are visually redundant for this purpose).
Persisted in a cookie, the same mechanism as Theme.
Defaults to a single fixed hue until the visitor picks one; there is no OS-level signal to default from.
Orthogonal to Theme — Palette decides the hue, while Theme decides light or dark.
_Avoid_: Theme, color scheme, skin

**Theme**:
The light/dark rendering mode: Light, Dark, or System (follow the OS `prefers-color-scheme`).
Chosen by the visitor at runtime from a control in the Generated App, persisted in a cookie (read during server-side prerender to avoid a flash of the wrong theme on first paint), and System until the
visitor picks one. Choosing System again returns to following the OS.
_Avoid_: Palette, mode, color scheme

**Visitor**:
An unauthenticated caller of the Generated App. Can see public pages (e.g. Home) but not the Profile or Admin pages.
_Avoid_: Guest, anonymous user

**User**:
A Visitor who has authenticated through Auth0. Can see the Profile page, showing their own claims.
_Avoid_: Account, member

**Admin**:
A User whose Auth0 claims include the Admin role. The only audience for the Admin page, which demonstrates role-based authorization.
_Avoid_: Administrator, superuser

**Shared Kernel**:
The set of building blocks every Generated App needs no matter what it does or where it stores data: operation
outcomes (success or failure, with a failure category) and the names the Template itself relies on (authorization
policy, role, cookie names). It carries no business concepts and assumes no persistence technology.
_Avoid_: Common, Core, Utilities

**Release**:
A published, versioned snapshot of the Generated App (`vX.Y.Z`), cut each time a change merges to `main`.
The footer shows the Release the running build is, or the nearest Release before it.
_Avoid_: Version, build, deploy

### The Workshop

**Workshop**:
The software factory in `factory/` that builds the app: how work moves from an issue to a merged change, and the
checks and agents that do it. A change to how work is done goes into the Workshop, not into the app.
_Avoid_: Factory, pipeline (the Pipeline is what a Job moves through)

**Job**:
The Workshop's work on one issue, from Intake until it's Merged or Rejected. An issue gets one Job, ever.
_Avoid_: Task, ticket, run

**Kind**:
What a Job sets out to do, which decides what it may change: a feature (new behavior), a change (to shipped
behavior), a fix (a bug in shipped code), a refactor (same behavior, cleaner code) or a test-fix (a wrong test, with no
app change).
_Avoid_: Type, category

**Risk**:
How much a Job could break if it's wrong: low for a contained change with no security or data impact, medium for one
with some reach, high for one that could break much or expose data.
_Avoid_: Severity, impact

**Surface**:
A part of the app a Job touches that needs its own review: ui (pages and components a person sees) or security
(sign-in, authorization, tokens and secrets). A Job may touch neither, one or both.
_Avoid_: Area, component

**Pipeline**:
The Stages a Job moves through in order: Intake, Spec, Build, Gate, Review, Approve and Merged. A Job leaves it to wait
in NeedsInfo or Escalated, or to end in Rejected.
_Avoid_: Workflow, process

**Stage**:
Where a Job is: one step of the Pipeline, or NeedsInfo, Rejected or Escalated.
_Avoid_: Status, state, phase

**Round**:
One attempt at a Job, by the builder or, on the manual track, by a person; each move to Build starts the next one, except a move back
for a conflict with `main`, which keeps the Round. A Job gets three Rounds, after which a failure escalates it instead
of sending it back.
_Avoid_: Iteration, retry

**Escalated**:
The Stage of a Job that waits on a person's go-ahead or feedback. It still counts against how many Jobs run at once.
_Avoid_: Needs-human, stuck, blocked

**Checks**:
The lints, build and tests every change must pass (`factory/checks.sh`), the same on this machine and in CI: a fast
tier on every push and a slow tier before a merge.
_Avoid_: Gate, CI checks

**Gate**:
The Checks plus the Workshop's own rules for a Job (protected paths, test-first, coverage, test count and its Kind), run
on the Job's commits before anything is pushed.
_Avoid_: Checks, CI

**Merge Gate**:
The Gate with the Checks' slow tier, run just before a Job merges.
_Avoid_: Final check, slow gate

**Manual track**:
How a Job a person builds goes through the Pipeline, for work only a person may do, such as a change to protected
paths. `/workshop manual <issue>` starts it and parks it at Build for the person, and `/workshop manual <issue> ready`
hands it back for the Gate, Review and Approve. Only a person's go-ahead merges it.
_Avoid_: Manual run (the label, `manual-run`, marks its issue), by hand

**Manual Gate**:
The Gate on a Job on the manual track: every rule but protected paths, whose changed files it lists for the person who
decides the merge instead of failing them.
_Avoid_: Relaxed gate, human gate
