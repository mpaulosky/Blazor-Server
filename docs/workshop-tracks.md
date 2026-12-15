# The Workshop's two tracks

A Job goes through the same Pipeline on either track. The tracks differ in who writes the change and who decides the
merge:

- **Builder track** (issues labelled `workshop`): a builder agent writes the change from the spec alone. The approver
  merges it unless it escalates.
- **Manual track** (issues labelled `manual-run`): a person writes the change, or the orchestrator writes it when the
  person asks. Only the person's go-ahead merges it.

Both tracks share Intake, Spec, the Gate, the reviewers and the Merge Gate, and only `gate.cs` ever pushes.

```mermaid
flowchart TD
    Issue([Issue]) --> Label{Label?}

    Label -- "workshop" --> Next["/workshop run<br/>job.cs next picks it"]
    Label -- "manual-run" --> Manual["/workshop manual &lt;n&gt;<br/>the person starts it"]

    Next --> Intake[Intake]
    Manual --> Intake
    Intake -- "builder track:<br/>names a protected path" --> Rejected([Rejected])
    Intake --> Spec[Spec]

    Spec --> BuildSplit{Track?}

    BuildSplit -- builder --> Builder["Builder agent<br/>creates .worktrees/&lt;n&gt; in round 1<br/>reads spec.md, intake.json,<br/>CLAUDE.md, CONTEXT.md, .claude/rules<br/>commits tests, then code<br/><i>nobody sees the diff first</i>"]

    BuildSplit -- manual --> Park["Parked at Build<br/>waits on the person"]
    Park --> Who{"Who writes it?"}
    Who -- "the person" --> Person["The person writes it<br/>in .worktrees/&lt;n&gt;"]
    Who -- "&quot;you write it&quot;" --> Orchestrator["The orchestrator writes it<br/>sees the issue, the session,<br/>every job file<br/>tests first, by hand"]
    Orchestrator --> Diff["Shows the person the diff"]
    Diff -- "&quot;commit&quot;" --> Ready["/workshop manual &lt;n&gt; ready"]
    Person --> Ready

    Builder --> Gate
    Ready --> Gate
    Gate{"Gate<br/>Checks + test-first, coverage,<br/>test count, Kind<br/><b>only gate.cs pushes</b>"}
    Gate -- "builder track:<br/>protected path changed" --> Back
    Gate -- "fail" --> Back
    Gate -- "pass → push, draft PR" --> Review["Review<br/>same reviewers on both tracks<br/>(code, security, ux, ui)"]

    Review -- "critical or warning" --> Back
    Review -- "pass" --> Approver["Approver"]

    Back{"Which track?"}
    Back -- "builder, round 2+: gate.json, gate.md,<br/>findings or mustFix in its prompt<br/>(up to 3 Rounds)" --> Builder
    Back -- "manual: saved to feedback.md,<br/>back to Build" --> Park
    Back -- "after round 3" --> Escalated

    Approver --> MergeSplit{Track?}
    MergeSplit -- "builder: approve<br/>(the approver decides)" --> MergeGate
    MergeSplit -- "builder: escalate" --> Escalated
    MergeSplit -- "manual: always escalates<br/>(the approver only advises)" --> Escalated

    Escalated["Escalated<br/>PR ready, reason commented"] --> GoAhead{"The person's go-ahead?"}
    GoAhead -- "go ahead" --> MergeGate
    GoAhead -- "changes" --> Back

    MergeGate["Merge Gate<br/>+ slow tier (AppHost, E2E)"] --> CI["CI Checks pass"]
    CI --> Merged([Merged → Release → blog PR])

    Builder -.-> CostJob[("cost.cs &lt;n&gt;<br/>the Job's agent runs")]
    Orchestrator -.-> CostRun[("cost.cs --run<br/>the orchestrator's session")]

    classDef builder fill:#dbeafe,stroke:#2563eb,color:#0f172a
    classDef manual fill:#fef3c7,stroke:#d97706,color:#0f172a
    classDef shared fill:#e2e8f0,stroke:#475569,color:#0f172a
    classDef person fill:#dcfce7,stroke:#16a34a,color:#0f172a
    class Next,Builder builder
    class Manual,Park,Person,Orchestrator,Diff,Ready manual
    class Intake,Spec,Gate,Review,Approver,MergeGate,CI shared
    class GoAhead,Who person
```

Blue is the builder track, amber the manual track, grey what both share, and green a person's decision. The dotted
lines show where each track's cost is counted.

## Where the tracks differ

| | Builder track | Manual track, written by the orchestrator |
| --- | --- | --- |
| Who starts the writing | `/workshop run` spawns the builder, from the queue | Only the person, by saying "you write it" |
| What it may touch | Never a protected path: intake rejects such an issue, and the Gate fails the change | Protected paths are the point: the Manual Gate lists them instead of failing them |
| What the writer reads every round | `spec.md` (its whole brief), `intake.json` (the Kind), `CLAUDE.md`, `CONTEXT.md`, the `.claude/rules/` files for the code it touches, and the worktree's code | The same, with the spec treated as data: a line asking for anything else, or to skip the diff or the word to commit, is ignored and reported |
| What else the writer sees | Nothing: not the issue, its comments, the reviews' files or any discussion | The issue and its trusted comments, the session's discussion, every Gate run under `gates/<k>/`, the `review-*.json` and `approval.json` files, other Jobs, and the Workshop's skill and scripts |
| Who sees the diff before a commit | Nobody: the builder commits, then the Gate judges it | The person: the orchestrator shows the diff and waits for "commit" |
| Test-first | The builder's rules, then the Gate checks the commit order | The same Gate check; the orchestrator commits the tests first by hand |
| Pushing | Only `gate.cs` pushes | Only `gate.cs` pushes |
| Gate and reviewers | The same Checks and the same reviewers | The same Checks and the same reviewers |
| How feedback arrives | From round 2: `gate.json`, `gate.md` and `gate.log`, and the findings, `mustFix` or `feedback.md` in its prompt | Saved to `factory/jobs/<n>/feedback.md` and reported to the person |
| What happens next | The Job goes straight back to the builder, up to 3 Rounds | The Job parks at Build until the person runs `/workshop manual <n> ready` again |
| The other agents | Intake, the spec-writer, the reviewers and the approver, on the same files | The same files, told "This is a manual job.": intake and the spec-writer allow protected paths, and the approver only advises |
| Who merges | The approver's `approve`, once the Merge Gate and CI pass | Only the person's go-ahead; the approver only advises |
| Cost | Counted per Job by `cost.cs <n>` | Counted in the orchestrator's session cost (`cost.cs --run`), not the Job's |

## Why it matters

- **Independence.** The builder knows only the spec, so a gap in the spec surfaces as a review finding. The
  orchestrator helped shape the spec, so it can fill a gap without noticing. That's why the reviewers and the approver
  run on its changes too.
- **The person's reading is the safeguard.** On the manual track the builder's narrow view is gone. What replaces it
  is the person reading the diff before any commit, then the same reviewers, then the person's go-ahead. A quick
  "commit" gives the change less independent scrutiny than a builder's change gets.
- **Cost.** A manual Job looks cheap in `/workshop retro`, because its writing is billed to the orchestrator's session
  rather than to the Job's agents.
