// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     AgentSkillsDocsTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Text.RegularExpressions;

using Architecture.Tests.Rules;

namespace Architecture.Tests;

// Refs #649: the mattpocock-skills engineering skills read where issues live and where the domain docs are from
// docs/agents/, which CLAUDE.md's "## Agent skills" section links. This repository's glossary is CONTEXT.md.
public class AgentSkillsDocsTests
{
	private const string DomainDocsPath = "docs/agents/domain.md";

	private const string IssueTrackerDocsPath = "docs/agents/issue-tracker.md";

	private const string ClaudeMarkdownPath = "CLAUDE.md";

	[Fact]
	public void DomainDocs_BeforeExploringSection_ListsContextMarkdownAndAdrs()
	{
		// Arrange
		string[] lines = ReadLines(DomainDocsPath);

		// Act
		string[] section = Section(lines, "## Before exploring, read these");

		// Assert
		section.Should().NotBeEmpty("domain.md has a '## Before exploring, read these' section");
		section.Count(line => line.StartsWith("- **`CONTEXT.md`** at the repo root", StringComparison.Ordinal))
			.Should().Be(1, "the section lists CONTEXT.md once");
		section.Count(line => line.StartsWith("- **`docs/adr/`**", StringComparison.Ordinal))
			.Should().Be(1, "the section lists docs/adr/ once");
		section.Should().NotContain(line => line.Contains("GLOSSARY.md", StringComparison.Ordinal));
		section.Should().NotContain(line => line.Contains("GLOSSARY-MAP.md", StringComparison.Ordinal));
	}

	[Fact]
	public void DomainDocs_Glossary_IsContextMarkdownAndNotGlossaryMarkdown()
	{
		// Arrange
		const string glossaryLine =
			"This repository's glossary is `CONTEXT.md`. There is no `GLOSSARY.md`: don't create one.";
		string[] lines = ReadLines(DomainDocsPath);

		// Act
		string[] mentions = [.. lines.Where(line => line.Contains("GLOSSARY", StringComparison.Ordinal))];

		// Assert
		lines.Count(line => line == glossaryLine).Should().Be(1, "domain.md names CONTEXT.md as the glossary once");
		mentions.Should().Equal(glossaryLine);
	}

	[Fact]
	public void IssueTrackerDocs_Opening_NamesTheRepositoryAndGh()
	{
		// Arrange
		string[] lines = ReadLines(IssueTrackerDocsPath);

		// Act
		string[] opening = [.. lines.Take(3)];

		// Assert
		opening.Should().Equal(
			"# Issue tracker: GitHub",
			"",
			"Issues and specs for this repo live as GitHub issues on `mpaulosky/Blazor-Server`. "
				+ "Use the `gh` CLI for all operations.");
	}

	[Fact]
	public void IssueTrackerDocs_PullRequestsAsRequestSurface_IsOff()
	{
		// Arrange
		string[] lines = ReadLines(IssueTrackerDocsPath);

		// Act
		int offLines = lines.Count(line => line.StartsWith("**PRs as a request surface: no.**", StringComparison.Ordinal));

		// Assert
		lines.Should().NotBeEmpty("issue-tracker.md exists");
		offLines.Should().Be(1, "the flag is set to no exactly once");
		lines.Should().NotContain(line => line.Contains("PRs as a request surface: yes", StringComparison.Ordinal));
	}

	[Fact]
	public void IssueTrackerDocs_FilingRulesSection_LinksTriageAndStatesTheOrder()
	{
		// Arrange
		string root = ProjectReferenceRule.FindRepositoryRoot();
		string[] lines = ReadLines(IssueTrackerDocsPath);
		string[] section = Section(lines, "## This repository's filing rules");

		// Act
		Match link = Regex.Match(string.Join('\n', section), @"\[factory/triage\.md\]\(([^)]+)\)");

		// Assert
		section.Should().NotBeEmpty("issue-tracker.md has a '## This repository's filing rules' section");
		link.Success.Should().BeTrue("the section links factory/triage.md");
		link.Groups[1].Value.Should().Be("../../factory/triage.md");
		File.Exists(Path.GetFullPath(Path.Combine(root, "docs", "agents", link.Groups[1].Value)))
			.Should().BeTrue("the link resolves from docs/agents/ to the existing factory/triage.md");
		section.Should().Contain("- File an issue without labels, then set its blockers, then add its labels.");
		section.Should().Contain("- Only a person adds the `workshop` label.");
	}

	[Fact]
	public void ClaudeMarkdown_AgentSkillsSection_HasIssueTrackerAndDomainDocsOnly()
	{
		// Arrange
		string[] lines = ReadLines(ClaudeMarkdownPath);

		// Act
		string[] section = Section(lines, "## Agent skills");
		string[] subheadings = [.. section.Where(line => line.StartsWith("### ", StringComparison.Ordinal))];

		// Assert
		lines.Count(line => line == "## Agent skills").Should().Be(1, "CLAUDE.md has one '## Agent skills' section");
		subheadings.Should().Equal("### Issue tracker", "### Domain docs");
	}

	[Theory]
	[InlineData("### Issue tracker", "[docs/agents/issue-tracker.md](docs/agents/issue-tracker.md)",
		"docs/agents/issue-tracker.md")]
	[InlineData("### Domain docs", "[docs/agents/domain.md](docs/agents/domain.md)", "docs/agents/domain.md")]
	public void ClaudeMarkdown_AgentSkillsSubsection_LinksItsDocsAgentsFile(string heading, string link, string target)
	{
		// Arrange
		string root = ProjectReferenceRule.FindRepositoryRoot();
		string[] section = Section(ReadLines(ClaudeMarkdownPath), "## Agent skills");

		// Act
		string[] subsection = Subsection(section, heading);
		string[] text = [.. subsection.Skip(1).Where(line => line.Length > 0)];

		// Assert
		text.Should().ContainSingle("the subsection '{0}' is a one-line summary", heading)
			.Which.Should().Contain(link, "the subsection '{0}' links its file", heading);
		File.Exists(Path.Combine(root, target)).Should().BeTrue("the link '{0}' resolves from the root", link);
	}

	[Theory]
	[InlineData("GLOSSARY.md")]
	[InlineData("GLOSSARY-MAP.md")]
	[InlineData("docs/agents/triage-labels.md")]
	public void Repository_SkillsSetupFileThisRepositoryDoesNotUse_IsAbsent(string relativePath)
	{
		// Arrange
		string root = ProjectReferenceRule.FindRepositoryRoot();

		// Act
		bool exists = File.Exists(Path.Combine(root, relativePath));

		// Assert
		exists.Should().BeFalse("this repository doesn't use '{0}'", relativePath);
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

	// The lines from a "### " heading up to, but not including, the next heading of any level.
	private static string[] Subsection(string[] lines, string heading)
	{
		int start = Array.IndexOf(lines, heading);
		if (start < 0)
		{
			return [];
		}

		return [heading, .. lines.Skip(start + 1).TakeWhile(line => !line.StartsWith('#', StringComparison.Ordinal))];
	}
}
