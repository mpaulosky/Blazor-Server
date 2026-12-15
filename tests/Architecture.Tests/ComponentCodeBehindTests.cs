// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ComponentCodeBehindTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using Architecture.Tests.Rules;

namespace Architecture.Tests;

public class ComponentCodeBehindTests
{
	private static readonly string RepositoryRoot = ProjectReferenceRule.FindRepositoryRoot();

	public static TheoryData<string> RazorFiles => new(FindRazorFiles());

	[Theory]
	[MemberData(nameof(RazorFiles))]
	public void RazorFile_Source_HasNoCodeOrFunctionsBlock(string repositoryRelativePath)
	{
		// Arrange
		string source = File.ReadAllText(Path.Combine(RepositoryRoot, repositoryRelativePath));

		// Act
		bool hasBlock = RazorCodeBlockRule.HasCodeOrFunctionsBlock(source);

		// Assert
		hasBlock.Should().BeFalse(
			$"{repositoryRelativePath} should keep its C# in a code-behind ({repositoryRelativePath}.cs), not in a " +
			"@code or @functions block, where the analyzers and dotnet format never see it " +
			"(docs/adr/0011-component-code-lives-in-code-behind.md)");
	}

	private static IEnumerable<string> FindRazorFiles()
	{
		string sourceDirectory = Path.Combine(RepositoryRoot, "src");

		return Directory.EnumerateFiles(sourceDirectory, "*.razor", SearchOption.AllDirectories)
			.Select(path => Path.GetRelativePath(RepositoryRoot, path).Replace('\\', '/'))
			.OrderBy(path => path, StringComparer.Ordinal);
	}
}
