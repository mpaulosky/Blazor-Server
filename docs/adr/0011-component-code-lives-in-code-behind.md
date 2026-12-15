# Component code lives in code-behind files

A component's C# lives in a code-behind, `<Component>.razor.cs`, as a `public partial class` in the component's namespace. No `.razor` file under `src/` has a `@code` or
`@functions` block. `tests/Architecture.Tests/ComponentCodeBehindTests.cs` fails the build's tests when one does.

The C# in a `@code` block compiles to generated code, which the analyzers and `dotnet format` skip. So the rules the build enforces everywhere else (`AnalysisMode` `All`,
the code style in `.editorconfig`, XML doc comments on public members) never reached the components, and a finding only showed in an IDE that inspects Razor itself, such
as Rider. Moving the C# into `.razor.cs` files puts it under the same build as every other class.

## What stays in the markup

- The directives: `@page`, `@attribute`, `@inject`, `@using`, `@namespace` and `@rendermode`.
- Short inline `@{ … }` blocks, such as the one that reads the greeting name in `LoginDisplay.razor`.
- Razor templates. A `RenderFragment` written as template markup (`@<button …>…</button>`) can't live in a `.cs` file, so a component declares each one in an inline
  `@{ … }` block at the top of its markup, as a local: `RenderFragment<Palette> tile = hue => @<button …>…</button>;`. The block holds only template declarations. What a
  template decides (whether a hue or a Theme is the current one, the `aria-pressed` string, which class applies) is a member of the code-behind, which the template calls.

The Tailwind class constants move with the C#, so `tests/Architecture.Tests/UiRestyleTests.cs` reads each `.razor.cs` as well as each `.razor`. It checks a class string
literal by literal, so a constant split over several lines keeps each pair it checks in one literal: the Light and Dark focus rings, and a Light `text-slate-*` with its
`dark:text-*`.

## Considered Options

- **Running Rider's InspectCode in the Checks**: it reads `@code` blocks, so the C# could have stayed where it was. But it's a change to the Workshop, not to the app; it
  adds a tool to install on every machine and in CI; and it makes every run of the Checks slower, to find what the build already finds in a `.cs` file.
- **Accepting the gap**: the components hold little C#, and it's simple. But it's the C# closest to what a visitor sees, it includes the sign-in control's return URL, and
  the gap grows with every component a Generated App adds.

## Consequences

- A new component gets a `.razor.cs` as soon as it needs any C# beyond an inline expression.
- A code-behind needs its own `using` directives, since `@using` and `_Imports.razor` don't reach a `.cs` file.
- The build now fails on analyzer findings in component C#, such as a public parameter without an XML doc comment.
- `docs/CODING_STANDARDS.md` and `.claude/rules/blazor.md` still say to move only "non-trivial" logic into a code-behind. Both are protected paths, so a person brings them
  in line with this record.
