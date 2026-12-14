// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     TargetFrameworkTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Reflection;
using System.Runtime.Versioning;

using Domain.Abstractions;

using ServiceDefaults;

using UI.Components;

namespace Architecture.Tests;

public class TargetFrameworkTests
{
	public static TheoryData<string, Type> ProjectAssemblies => new()
	{
		{ "Domain", typeof(Result) },
		{ "ServiceDefaults", typeof(ServiceDefaultsExtensions) },
		{ "UI", typeof(App) },
		{ "Architecture.Tests", typeof(TargetFrameworkTests) },
	};

	[Theory]
	[MemberData(nameof(ProjectAssemblies))]
	public void ProjectAssemblies_TargetFramework_IsNet11(string assemblyName, Type typeInAssembly)
	{
		// Arrange
		ArgumentNullException.ThrowIfNull(typeInAssembly);
		Assembly assembly = typeInAssembly.Assembly;

		// Act
		string? frameworkName = assembly.GetCustomAttribute<TargetFrameworkAttribute>()?.FrameworkName;

		// Assert
		frameworkName.Should().Be(".NETCoreApp,Version=v11.0",
			"{0} builds for .NET 11, set once for every project in Directory.Build.props", assemblyName);
	}
}
