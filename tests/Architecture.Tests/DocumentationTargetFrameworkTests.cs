// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     DocumentationTargetFrameworkTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using Architecture.Tests.Rules;

namespace Architecture.Tests;

public class DocumentationTargetFrameworkTests
{
	// Refs #530: the documents that state the app's platform must name .NET 11, C# 15 and net11.0.
	[Theory]
	[InlineData("README.md",
		"[![.NET 11](https://img.shields.io/badge/.NET-11-512BD4?logo=dotnet)]"
		+ "(https://dotnet.microsoft.com/download/dotnet/11.0)")]
	[InlineData("README.md", "- A server-rendered Blazor Web App on .NET 11.")]
	[InlineData("README.md",
		"   - The .NET SDK `11.0.100`, as pinned in "
		+ "[global.json](https://github.com/mpaulosky/Blazor-Server/blob/main/global.json) "
		+ "(later 11.0 feature bands are accepted). The app targets .NET 11.")]
	[InlineData("docs/README.md",
		"[![.NET 11](https://img.shields.io/badge/.NET-11-512BD4?logo=dotnet)]"
		+ "(https://dotnet.microsoft.com/download/dotnet/11.0)")]
	[InlineData("docs/README.md", "- A server-rendered Blazor Web App on .NET 11.")]
	[InlineData("docs/README.md",
		"   - The .NET SDK `11.0.100`, as pinned in "
		+ "[global.json](https://github.com/mpaulosky/Blazor-Server/blob/main/global.json) "
		+ "(later 11.0 feature bands are accepted). The app targets .NET 11.")]
	[InlineData("docs/CONTRIBUTING.md",
		"This project is a GitHub template for a server-rendered Blazor Web App built with .NET 11, C# 15, "
		+ "Tailwind CSS v4, and Auth0 authentication. See [CONTEXT.md](../CONTEXT.md) for the domain language.")]
	[InlineData("docs/CONTRIBUTING.md",
		"`tests/UI.Tests.E2E/bin/<Configuration>/net11.0/TestResults/playwright-artifacts/`. "
		+ "CI sets it and uploads the traces,")]
	[InlineData("docs/REFERENCES.md",
		"- [.NET 11](https://dotnet.microsoft.com/download/dotnet/11.0) – Main platform")]
	[InlineData("docs/REFERENCES.md",
		"- [C# 15](https://learn.microsoft.com/dotnet/csharp/whats-new/csharp-15) – Latest C# language features")]
	public void Documents_TargetFrameworkLine_SaysDotNet11AndCSharp15(string relativePath, string expectedLine)
	{
		// Arrange
		string path = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), relativePath);

		// Act
		// Normalize line endings so a CRLF checkout compares whole lines the same way as an LF one.
		string[] lines = File.ReadAllText(path).ReplaceLineEndings("\n").Split('\n');

		// Assert
		lines.Should().Contain(expectedLine);
	}
}
