---
paths:
  - "tests/**"
  - "factory/tests/**"
---

# Tests

## Conventions

`docs/CODING_STANDARDS.md`'s Testing section is the rule set: naming, Arrange/Act/Assert, one behaviour per test,
tests first, determinism and coverage. This repository adds:

- **Six test projects** under `tests/`, each mirroring the code it covers:
  - `Architecture.Tests`: the project and slice boundaries (`.claude/rules/architecture.md`).
  - `Domain.Tests.Unit`: the Shared Kernel.
  - `UI.Tests.Unit`: components with bUnit, and the UI's handlers, validators and `Security/` code.
  - `UI.Tests.Integration`: endpoints, middleware, authorization policies and DI wiring, through
    `WebApplicationFactory<Program>` with a test authentication handler in place of Auth0.
  - `AppHost.Tests.Integration`: the AppHost and its resources, through `Aspire.Hosting.Testing`.
  - `UI.Tests.E2E`: Playwright in headless Chromium, through the AppHost.
- **Frameworks:** xUnit v3 on Microsoft.Testing.Platform, FluentAssertions for every assertion, NSubstitute for doubles
  (interfaces only), bUnit for components.
- **The two AppHost projects** (`AppHost.Tests.Integration`, `UI.Tests.E2E`) start the AppHost with
  `--DOTNET_LAUNCH_PROFILE=http`, since the testing builder otherwise picks the `https` profile. They're the slow tier,
  which `factory/checks.sh --merge` runs.
- **The E2E fixture installs Chromium itself**, so a test never assumes a browser is there.

## What a test proves

A test proves its criterion only if it fails when that behavior breaks. Before committing one, break the code it covers
and watch it fail.

- **The expected value comes from outside the code**: a literal, a worked example or the spec, never recomputed the way
  the code computes it.

  ```csharp
  // Bad: repeats the code's sum, so a wrong sum passes too
  decimal expected = order.Lines.Sum(line => line.Price * line.Quantity);
  order.Total.Should().Be(expected);
  // Good: the spec's number
  order.Total.Should().Be(42.50m);
  ```

- **Assert the exact value**: not a substring, not a pattern something else on the page also matches, and not just
  "not null".

  ```csharp
  // Bad: any "Paid" on the page passes
  cut.Markup.Should().Contain("Paid");
  // Good: the one cell
  cut.Find("tr[data-order-id='1001'] [data-column='status']").TextContent.Should().Be("Paid");
  ```

- **Verify through the public interface**: ask the way a caller would, never through private state, reflection or a
  side channel.

- **Test doubles only at the system's edges**: substitute the outside services and the clock. The app's own types
  (handlers, validators, caches) run for real.

- **A fake honours every input the criterion is about**: a fake that ignores an input can't prove the code sends it.

- **Assert outcomes, not calls**, unless the call is the behavior: an outside call made, or never made.

  ```csharp
  // Bad: proves a call happened, not that the order is now paid
  await payments.Received(1).ChargeAsync(OrderId, Arg.Any<CancellationToken>());
  // Good: what a caller sees afterwards
  (await orders.FindAsync(OrderId, TestContext.Current.CancellationToken)).Status.Should().Be(OrderStatus.Paid);
  ```

The examples show the line that matters: a whole test still has its `// Arrange`, `// Act` and `// Assert` sections.
