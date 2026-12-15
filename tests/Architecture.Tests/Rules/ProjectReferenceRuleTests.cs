// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ProjectReferenceRuleTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Reflection;

using UI.Components;

namespace Architecture.Tests.Rules;

public class ProjectReferenceRuleTests
{
	[Fact]
	public void FindForbiddenProjectReferences_AssemblyReferencesDisallowedProject_ReturnsItsName()
	{
		// Arrange
		Assembly architectureTestsAssembly = typeof(ProjectReferenceRuleTests).Assembly;
		HashSet<string> allowed = [with(StringComparer.Ordinal), "Domain", "ServiceDefaults"];

		// Touch a UI type so the compiler keeps the reference to its assembly.
		_ = typeof(App);

		// Act
		IReadOnlyList<string> result =
			ProjectReferenceRule.FindForbiddenProjectReferences(architectureTestsAssembly, allowed);

		// Assert
		result.Should().BeEquivalentTo("UI");
	}

	[Fact]
	public void FindForbiddenProjectReferences_AssemblyHasNoDisallowedReferences_ReturnsEmpty()
	{
		// Arrange
		Assembly domainAssembly = typeof(Domain.AssemblyMarker).Assembly;
		HashSet<string> allowed = [with(StringComparer.Ordinal)];

		// Act
		IReadOnlyList<string> result = ProjectReferenceRule.FindForbiddenProjectReferences(domainAssembly, allowed);

		// Assert
		result.Should().BeEmpty();
	}

	[Fact]
	public void FindProjectAssemblyNames_RepositoryRoot_IncludesProjectsUnderSrcAndPreview()
	{
		// Arrange
		string[] expected = ["Domain", "UI", "UI.Preview"];

		// Act
		HashSet<string> result = ProjectReferenceRule.FindProjectAssemblyNames(ProjectReferenceRule.FindRepositoryRoot());

		// Assert
		result.Should().Contain(expected);
	}

	[Fact]
	public void FindForbiddenProjectReferences_OwnNameAmongReferencesAndProjects_ExcludesIt()
	{
		// Arrange
		string[] referencedNames = ["Architecture.Tests", "UI", "Domain", "System.Runtime"];
		HashSet<string> projectAssemblyNames = [with(StringComparer.Ordinal), "Architecture.Tests", "UI", "Domain"];
		HashSet<string> allowed = [with(StringComparer.Ordinal), "Domain"];

		// Act
		IReadOnlyList<string> result = ProjectReferenceRule.FindForbiddenProjectReferences(
			"Architecture.Tests", referencedNames, projectAssemblyNames, allowed);

		// Assert
		result.Should().Equal("UI");
	}

	[Fact]
	public void FindProjectAssemblyNames_RootWithoutPreviewFolder_ReturnsTheSrcProjectNames()
	{
		// Arrange
		string repositoryRoot = Path.Combine(Path.GetTempPath(), $"architecture-tests-{Guid.NewGuid():N}");
		string projectFolder = Path.Combine(repositoryRoot, "src", "Sample");
		Directory.CreateDirectory(projectFolder);
		File.WriteAllText(Path.Combine(projectFolder, "Sample.csproj"), "<Project Sdk=\"Microsoft.NET.Sdk\" />");

		try
		{
			// Act
			Func<HashSet<string>> act = () => ProjectReferenceRule.FindProjectAssemblyNames(repositoryRoot);

			// Assert
			act.Should().NotThrow().Which.Should().BeEquivalentTo(["Sample"]);
		}
		finally
		{
			Directory.Delete(repositoryRoot, true);
		}
	}
}
