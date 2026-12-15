// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PublishingGuideTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Text.RegularExpressions;

using Architecture.Tests.Rules;

namespace Architecture.Tests;

// Refs #543: docs/PUBLISHING.md walks a person through giving a Generated App its own Auth0 setup before it's deployed.
public class PublishingGuideTests
{
	private const string GuidePath = "docs/PUBLISHING.md";

	private static readonly string[] Steps =
	[
		"## 1. Create the Auth0 tenant",
		"## 2. Create the Auth0 application",
		"## 3. Rename the role claim",
		"## 4. Create the Admin role and the test users",
		"## 5. Give the app its own UserSecretsId",
		"## 6. Set the secrets",
		"## 7. Sign in as each test user",
	];

	[Fact]
	public void PublishingGuide_Opening_StatesTheRuleAgainstDeploying()
	{
		// Arrange
		string[] lines = ReadLines(GuidePath);

		// Act
		string[] opening = [.. lines.Take(3)];

		// Assert
		opening.Should().Equal(
			"# Publishing",
			"",
			"**Until you finish these steps, don't deploy this app anywhere but your machine and CI.**");
	}

	[Fact]
	public void PublishingGuide_Steps_AppearOnceInOrder()
	{
		// Arrange
		string[] lines = ReadLines(GuidePath);

		// Act
		int[] positions = [.. Steps.Select(step => Array.IndexOf(lines, step))];

		// Assert
		foreach (string step in Steps)
		{
			lines.Count(line => line == step).Should().Be(1, "the step '{0}' appears exactly once", step);
		}

		positions.Should().BeInAscendingOrder();
	}

	[Theory]
	[InlineData("## 1. Create the Auth0 tenant")]
	[InlineData("## 2. Create the Auth0 application")]
	[InlineData("## 3. Rename the role claim")]
	[InlineData("## 4. Create the Admin role and the test users")]
	[InlineData("## 5. Give the app its own UserSecretsId")]
	[InlineData("## 6. Set the secrets")]
	[InlineData("## 7. Sign in as each test user")]
	public void PublishingGuide_EachStep_SaysWhatIsByHandAndWhatACommandDoes(string heading)
	{
		// Arrange
		string[] lines = ReadLines(GuidePath);

		// Act
		string[] section = Section(lines, heading);

		// Assert
		section.Should().NotBeEmpty("the guide has the step '{0}'", heading);
		section.Count(line => line.StartsWith("**By hand:**", StringComparison.Ordinal))
			.Should().Be(1, "the step '{0}' has one **By hand:** line", heading);
		section.Count(line => line.StartsWith("**With a command:**", StringComparison.Ordinal))
			.Should().Be(1, "the step '{0}' has one **With a command:** line", heading);
	}

	[Theory]
	[InlineData("## 1. Create the Auth0 tenant", "Auth0 CLI")]
	[InlineData("## 2. Create the Auth0 application", "Regular Web Application")]
	[InlineData("## 2. Create the Auth0 application", "Allowed Callback URLs")]
	[InlineData("## 2. Create the Auth0 application", "Allowed Logout URLs")]
	[InlineData("## 3. Rename the role claim", "setCustomClaim")]
	[InlineData("## 3. Rename the role claim", "https://blazor-server-template/roles")]
	[InlineData("## 3. Rename the role claim", "Auth0:RoleClaimType")]
	[InlineData("## 3. Rename the role claim", "Auth0__RoleClaimType")]
	[InlineData("## 4. Create the Admin role and the test users", "`Admin`")]
	[InlineData("## 5. Give the app its own UserSecretsId", "src/UI/UI.csproj")]
	[InlineData("## 5. Give the app its own UserSecretsId", "src/AppHost/AppHost.csproj")]
	[InlineData("## 5. Give the app its own UserSecretsId", "94491f6e-auth0-values-3ff40da38702")]
	[InlineData("## 6. Set the secrets", "/add-secrets")]
	[InlineData("## 6. Set the secrets", "TEST_ENV")]
	[InlineData("## 6. Set the secrets", "Auth0:ClientSecret")]
	[InlineData("## 6. Set the secrets", "Never paste a secret's value into a conversation.")]
	[InlineData("## 7. Sign in as each test user", "/admin")]
	public void PublishingGuide_StepSection_NamesWhatTheStepChanges(string heading, string literal)
	{
		// Arrange
		ArgumentNullException.ThrowIfNull(literal);
		string[] lines = ReadLines(GuidePath);
		bool wholeLine = literal.StartsWith("Never paste", StringComparison.Ordinal);

		// Act
		string[] section = Section(lines, heading);

		// Assert
		if (wholeLine)
		{
			section.Should().Contain(literal, "the step '{0}' holds the whole line", heading);
		}
		else
		{
			string.Join('\n', section).Should().Contain(literal, "the step '{0}' names it", heading);
		}
	}

	[Fact]
	public void Readme_AfterGeneratingYourAppSection_LinksThePublishingGuide()
	{
		// Arrange
		string root = ProjectReferenceRule.FindRepositoryRoot();
		string[] lines = ReadLines("README.md");
		string[] section = Section(lines, "## After generating your app");

		// Act
		Match link = Regex.Match(string.Join('\n', section), @"\[docs/PUBLISHING\.md\]\(([^)]+)\)");

		// Assert
		link.Success.Should().BeTrue("the README's 'After generating your app' section links docs/PUBLISHING.md");
		link.Groups[1].Value.Should().Be("docs/PUBLISHING.md");
		File.Exists(Path.Combine(root, link.Groups[1].Value)).Should().BeTrue("the link resolves from the root");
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
}
