# An alternative: one track, with a person's review before protected changes leave the machine

A proposal, not how the Workshop works today. [The Workshop's two tracks](workshop-tracks.md) describes today's flow.

Today a change to a protected path can't go through the builder: intake rejects its issue, and a person builds it on
the manual track. This proposal lets the builder make those changes too, and moves the protection to two other places:

1. **The issue says exactly what changes.** It names every file and folder the work targets, protected or not, and
   what changes in each. The spec carries that list forward, so the builder knows the whole change before it starts,
   and the Gate fails any protected file the spec didn't name.
2. **A person reviews the diff before anything leaves the machine.** When the branch changes a protected path, the
   Job escalates after Review, with the diff and the reviews, and before the push, the pull request and the approver.
   The person rejects it, sends it back, or gives the go-ahead that lets it go on to Approve.

## The flow

```mermaid
flowchart TD
    Issue(["Issue<br/>names every file and folder it targets,<br/>protected ones marked,<br/>and what changes in each"]) --> Triage{"Triage<br/>is the file list complete?"}
    Triage -- "no" --> Ask["Ask the author<br/>for the missing files"]
    Ask --> Triage
    Triage -- "yes: label workshop" --> Next["/workshop run<br/>job.cs next picks it"]

    Next --> Intake{"Intake"}
    Intake -- "no file list, or a protected<br/>path it doesn't name" --> NeedsInfo([NeedsInfo])
    Intake -- "author isn't trusted and<br/>a protected path is named" --> Rejected([Rejected])
    Intake -- "accept" --> Spec["Spec<br/>the issue's file list,<br/>protected files marked"]

    Spec --> Builder["Builder agent<br/>changes only the spec's files,<br/>protected ones included<br/>tests first, then code"]

    Builder --> Gate{"Gate<br/>Checks + the Workshop's rules"}
    Gate -- "fail, or a protected file<br/>the spec didn't name" --> Back["Back to the builder<br/>(up to 3 Rounds)"]
    Back --> Builder

    Gate -- "pass, no protected path" --> Push["Push, draft PR"]
    Gate -- "pass, protected path changed" --> Hold["Hold: no push, no PR, no CI<br/>review.diff from the local branch"]

    Push --> Review["Review<br/>code, + ux, ui as routed"]
    Hold --> ReviewP["Review<br/>code + security, always"]

    Review -- "critical or warning" --> Back
    ReviewP -- "critical or warning" --> Back

    Review -- "pass" --> Approver
    ReviewP -- "pass" --> Escalated["Escalated: needs a person<br/>the diff, the reviews,<br/>the protected files listed"]

    Escalated --> Decide{"The person decides<br/>on this head"}
    Decide -- "reject" --> Rejected2([Rejected])
    Decide -- "changes" --> Back
    Decide -- "go-ahead, pinned to the head" --> PushP["Push, PR, CI"]

    PushP --> Approver{"Approver"}
    Approver -- "changes:<br/>a new head ends the go-ahead" --> Back
    Approver -- "escalate" --> Escalated
    Approver -- "approve" --> MergeGate["Merge Gate<br/>+ slow tier (AppHost, E2E)"]
    MergeGate --> CI["CI Checks pass"]
    CI --> Merged([Merged → Release → blog PR])

    classDef person fill:#dcfce7,stroke:#16a34a,color:#0f172a
    classDef protected fill:#fee2e2,stroke:#dc2626,color:#0f172a
    classDef shared fill:#e2e8f0,stroke:#475569,color:#0f172a
    class Triage,Decide person
    class Hold,ReviewP,Escalated,PushP protected
    class Intake,Spec,Builder,Gate,Review,Approver,MergeGate,CI,Push shared
```

Red is the path a change to a protected file takes, and green a person's decision. A change with no protected file
takes today's builder track unchanged.

## What changes, step by step

| Step | Today | Proposed |
| --- | --- | --- |
| Issue | Lists the files; one that lists a protected file is labelled `manual-run`, or split | Must list every file and folder it targets, protected ones marked, and what changes in each; labelled `workshop` either way |
| Intake | Rejects an issue that names a protected path | Accepts it from a trusted author; sends an issue without a complete file list to NeedsInfo |
| Spec | May name a protected file only on a manual Job | Carries the issue's file list, marking the protected files |
| Builder | Never touches a protected path | May change the protected files the spec names, and only those |
| Gate | Fails any protected path (the Manual Gate lists them) | Lists the protected files the spec named; fails any it didn't |
| Push and PR | Right after the Gate passes | Right after the Gate passes, unless a protected path changed: then only after the person's go-ahead |
| Review | Adds the security reviewer when a protected path changed | The same, on the local diff before the push |
| Escalation | At Approve, for `humanPaths` and on a manual Job | Straight after Review, whenever a protected path changed |
| The person decides | Whether to merge, after the approver | Whether the change may go on at all, before the push and before the approver |
| Approver | Only advises on a manual Job | Decides as on any Job, after the go-ahead; a new head ends the go-ahead |
| Manual track | Required for protected paths | Kept only for work a person wants to do by hand |

## Why hold the push

The person's review has to come before the change can run anywhere with this repository's permissions:

- **CI runs the branch's own workflow files.** `ci.yml` runs on `pull_request`, and for a branch in this repository
  GitHub uses the workflow files from that branch. A change to `.github/workflows/` would run, with the repository's
  secrets, as soon as the draft pull request opens. Holding the push and the pull request until the go-ahead keeps it
  from running before a person has read it.
- **The pre-push hook runs from the branch.** `core.hooksPath` is `.github/hooks`, a relative path, so `git push`
  from a Job's worktree runs that worktree's own copy of `pre-push`, as a throwaway repository confirmed. The Gate
  therefore pushes with the main checkout's hooks, so a change to `.github/hooks/` runs only after it merges.

What doesn't need holding, since it's true today:

- `gate.cs` runs the main checkout's `checks.sh`, so a Job can't weaken its own Checks.
- The Workshop's agents and skills run from the main checkout, so a change to `.claude/` takes effect only after it
  merges.

## What stays out of the builder's reach

- **The Workshop's own files.** `factory/workshop.json`'s `owned` list (the engine, agents, skills and `checks.sh`)
  comes from `mpaulosky/workshop`, and the next apply overwrites them here. A Job that changes them is undone by the
  next reapply, so the Gate keeps failing them, and they're changed upstream.
- **Secrets.** No Job writes a secret, a credential or a `.env` file, on either track.

## Decisions

Settled with the person who runs the Workshop here.

| # | Question | Decision |
| --- | --- | --- |
| 1 | Who may file a protected change? | Only an issue whose author is an owner, member or collaborator may name protected files; intake rejects anyone else's |
| 2 | What counts as a complete file list? | Folders for unprotected work; exact files for every protected path, a new one included |
| 3 | Does a go-ahead survive a merge from `main`? | Yes, when the merge applies cleanly and leaves the branch's changes to the protected files as they were |
| 4 | What's left for the manual track? | It stays, but only for work a person wants to write by hand; no path requires it |
| 5 | Which hooks run at the push? | The main checkout's: the Gate pushes with `core.hooksPath` set to its absolute `.github/hooks` |
| 6 | Where does the person review the held diff? | In the session and on the board, in full; the issue gets a summary comment with the protected files and the reviewers' verdicts, not the diff |
| 7 | Where does the Gate read the protected files from? | A `protectedFiles` list of exact paths in `intake.json`, copied from the issue; the spec's Files section repeats it |
| 8 | Can a comment add a protected file? | No: only the issue body, by its trusted author; a trusted person edits the body or files a new issue |
| 9 | What if the builder changes a protected file the spec didn't name? | The Gate fails it and the Job goes back to the builder; the same failure in the next Round escalates it |
| 10 | How is "the protected changes are unchanged" checked? | The go-ahead records the `git patch-id` of `git diff origin/main...HEAD -- <protectedFiles>`; it holds while that still matches |
| 11 | Does the push after the go-ahead rerun the Gate? | No: it pushes the approved head as it is, once it matches the go-ahead and `gate.json`; the Merge Gate runs the full Checks before the merge |
| 12 | A new Stage for a held Job? | No: Escalated, with a note saying it's held for protected paths; it still counts against `concurrency` |
| 13 | Do `humanPaths` move to the early escalation? | No: they keep escalating at Approve, after the push |
| 14 | Where does the engine change go? | One issue in `mpaulosky/workshop`, then a reapply here |
| 15 | What does this repository change? | `factory/triage.md`, `CONTEXT.md`, `CLAUDE.md` and a Files section in both issue templates, as one manual Job that merges with the reapply |
| 16 | What about the open `manual-run` issues? | They stay on the manual track; whichever are still open after the reapply are triaged again |
