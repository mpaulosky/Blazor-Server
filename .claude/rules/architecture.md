---
paths:
  - "src/**"
  - "tests/Architecture.Tests/**"
---

# Architecture

The boundaries `tests/Architecture.Tests` holds, and why. `docs/CODING_STANDARDS.md`'s Architecture section is the
full rule set.

- **The Shared Kernel** (`src/Domain/`) holds only `Result`/`Result<T>` and `ApplicationConstants`. It references no
  other project or package, and carries no business concept or persistence (ADR 0001).
- **Feature slices** live in `src/UI/Components/Features/<Feature>/`. A slice never uses another slice's types: shared
  components go to `Components/Shared/`, and other cross-cutting code to a top-level `src/UI/<Concern>/` folder such as
  `Security/`, which depends on no slice (ADR 0005, 0007).
- **`src/UI`** references only `src/Domain` and `src/ServiceDefaults` (ADR 0005, 0006).
- Flag any change that loosens `tests/Architecture.Tests`, or works around it (a new exception, a type moved only to
  dodge a rule), as a finding for a person.
- Leave analyzer and style findings to the build: `TreatWarningsAsErrors` already fails them.
