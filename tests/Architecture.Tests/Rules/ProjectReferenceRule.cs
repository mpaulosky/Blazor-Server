// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ProjectReferenceRule.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Reflection;

namespace Architecture.Tests.Rules;

internal static class ProjectReferenceRule
{
	// The folders holding the app's projects: src/ for the app, preview/ for the preview host (ADR 0010).
	internal static readonly string[] ProjectFolders = ["src", "preview"];

	public static IReadOnlyList<string> FindForbiddenProjectReferences(Assembly assembly, IReadOnlySet<string> allowed)
	{
		HashSet<string> projectAssemblyNames = FindProjectAssemblyNames(FindRepositoryRoot());
		string assemblyName = assembly.GetName().Name ?? string.Empty;
		IEnumerable<string> referencedNames = assembly.GetReferencedAssemblies()
			.Select(referencedAssembly => referencedAssembly.Name ?? string.Empty);

		return FindForbiddenProjectReferences(assemblyName, referencedNames, projectAssemblyNames, allowed);
	}

	internal static IReadOnlyList<string> FindForbiddenProjectReferences(
		string assemblyName,
		IEnumerable<string> referencedNames,
		IReadOnlySet<string> projectAssemblyNames,
		IReadOnlySet<string> allowed)
	{
		return
		[
			.. referencedNames
				.Where(projectAssemblyNames.Contains)
				.Where(name => (name != assemblyName) && !allowed.Contains(name)),
		];
	}

	internal static HashSet<string> FindProjectAssemblyNames(string repositoryRoot)
	{
		return ProjectFolders
			.Select(folder => Path.Combine(repositoryRoot, folder))
			.Where(Directory.Exists)
			.SelectMany(folder => Directory.EnumerateFiles(folder, "*.csproj", SearchOption.AllDirectories))
			.Select(path => Path.GetFileNameWithoutExtension(path))
			.Where(name => name.Length > 0)
			.ToHashSet(StringComparer.Ordinal);
	}

	internal static string FindRepositoryRoot()
	{
		DirectoryInfo? directory = new(AppContext.BaseDirectory);

		while ((directory is not null) && !File.Exists(Path.Combine(directory.FullName, "Directory.Packages.props")))
		{
			directory = directory.Parent;
		}

		return directory?.FullName
			?? throw new InvalidOperationException(
				$"Could not find the repository root (Directory.Packages.props) above '{AppContext.BaseDirectory}'.");
	}
}
