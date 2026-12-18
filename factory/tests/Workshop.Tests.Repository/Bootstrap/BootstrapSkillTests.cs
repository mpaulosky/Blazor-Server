// =============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     BootstrapSkillTests.cs
// Company :       mpaulosky
// Author :        mpaulosky
// Solution Name : Workshop
// Project Name :  Workshop.Tests.Repository
// =============================================

using Workshop.Tests.Repository.Agents;

namespace Workshop.Tests.Repository.Bootstrap;

// The /bootstrap skill hands the app's title, as a person typed it, to bootstrap.sh. A heredoc puts that title in the
// shell's hands, so the skill writes it to a file with the Write tool and both runs read that file instead.
public sealed class BootstrapSkillTests
{
	private static readonly string SkillPath =
		Path.Combine(RepositoryRoot.Find(), ".claude", "skills", "bootstrap", "SKILL.md");

	[Fact]
	public void Skill_AnyLine_HoldsNoHeredoc()
	{
		// Arrange
		string[] lines = File.ReadAllLines(SkillPath);

		// Act
		string[] heredocs = [.. lines.Where(line => line.Contains("<<", StringComparison.Ordinal))];

		// Assert
		heredocs.Should().BeEmpty("no line of the skill may hold a heredoc or a here-string");
	}

	[Fact]
	public void Step2_BootstrapRuns_ReadTheTitleFile()
	{
		// Arrange
		string step = SkillText.Between(
			File.ReadAllText(SkillPath), "### 2. Run the bootstrap script", "### 3. Add the Auth0 URLs");

		// Act
		List<string> runs =
		[
			.. FencedBlocks(step).Where(block => block.StartsWith("bootstrap/bootstrap.sh", StringComparison.Ordinal)),
		];

		// Assert
		runs.Should().Equal(
			"bootstrap/bootstrap.sh --slug '<slug>' --title-file bootstrap/title.txt --dry-run",
			"bootstrap/bootstrap.sh --slug '<slug>' --title-file bootstrap/title.txt");
	}

	// Each fenced block's lines, joined with line breaks, without its fences.
	private static IEnumerable<string> FencedBlocks(string text)
	{
		List<string>? block = null;
		foreach (string line in text.Split('\n'))
		{
			if (block is null)
			{
				if (line.StartsWith("```", StringComparison.Ordinal))
				{
					block = [];
				}
			}
			else if (line == "```")
			{
				yield return string.Join('\n', block);
				block = null;
			}
			else
			{
				block.Add(line);
			}
		}
	}
}
