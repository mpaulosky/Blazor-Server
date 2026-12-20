// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     DotnetRulesDocsTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using Architecture.Tests.Rules;

namespace Architecture.Tests;

// Refs #677: an agent runs the test commands in .claude/rules/dotnet.md as written, so each names one test project
// rather than building and starting every one, and the Verification Checklist names only checks an agent can run.
public class DotnetRulesDocsTests
{
	private const string DotnetRulesPath = ".claude/rules/dotnet.md";

	[Fact]
	public void DotnetRules_TestingSection_ScopesEachTestCommandToAProject()
	{
		// Arrange
		string[] lines = ReadLines(DotnetRulesPath);
		string[] section = Section(lines, "## Testing");

		// Act
		string[] testCommands =
			[.. Bullets(section).Where(bullet => bullet.Contains("dotnet test", StringComparison.Ordinal))];

		// Assert
		testCommands.Should().Equal(
			"- Use `dotnet test --project tests/<Project>/<Project>.csproj "
				+ "--filter FullyQualifiedName~{Namespace}.{ClassName}.{MethodName}` to run a single test method.",
			"- Use `dotnet test --project tests/<Project>/<Project>.csproj "
				+ "--filter FullyQualifiedName~{Namespace}.{ClassName}` to run all tests in a class.");
	}

	[Fact]
	public void DotnetRules_VerificationChecklist_ListsOnlyTheTestAndChecksItems()
	{
		// Arrange
		string[] lines = ReadLines(DotnetRulesPath);
		string[] section = Section(lines, "## Verification Checklist");

		// Act
		string[] items = [.. section.Where(line => line.StartsWith("- [ ] ", StringComparison.Ordinal))];

		// Assert
		section.Count(line => line == "Before handing back code changes, confirm:")
			.Should().Be(1, "the checklist keeps its opening line once");
		items.Should().Equal(
			"- [ ] At least one test covers the change",
			"- [ ] `factory/checks.sh` passes "
				+ "(it builds with warnings as errors, lints, and runs every fast test project)");
	}

	private static string[] ReadLines(string relativePath)
	{
		string path = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), relativePath);

		// Normalize line endings so a CRLF checkout compares whole lines the same way as an LF one.
		return File.Exists(path) ? File.ReadAllText(path).ReplaceLineEndings("\n").Split('\n') : [];
	}

	// The lines from the heading up to, but not including, the next line that starts with "## ", or the end of the file.
	private static string[] Section(string[] lines, string heading)
	{
		int start = Array.IndexOf(lines, heading);
		if (start < 0)
		{
			return [];
		}

		return [heading, .. lines.Skip(start + 1).TakeWhile(line => !line.StartsWith("## ", StringComparison.Ordinal))];
	}

	// Each "- " bullet joined with a single space to the two-space-indented continuation lines that follow it.
	private static List<string> Bullets(string[] section)
	{
		List<string> bullets = [];
		foreach (string line in section)
		{
			if (line.StartsWith("- ", StringComparison.Ordinal))
			{
				bullets.Add(line);
			}
			else if (bullets.Count > 0 && line.StartsWith("  ", StringComparison.Ordinal))
			{
				bullets[^1] = bullets[^1] + " " + line.TrimStart(' ');
			}
		}

		return bullets;
	}
}
