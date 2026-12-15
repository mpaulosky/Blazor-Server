// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     CentralPackageManagementTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Text.RegularExpressions;

using Architecture.Tests.Rules;

namespace Architecture.Tests;

public partial class CentralPackageManagementTests
{
	[GeneratedRegex(@"<PackageReference[^>]*\sVersion\s*=")]
	private static partial Regex VersionedPackageReferencePattern();

	[GeneratedRegex("<Project\\s+Sdk\\s*=\\s*\"([^\"]+)\"")]
	private static partial Regex ProjectSdkPattern();

	[GeneratedRegex("<PackageVersion\\s+Include\\s*=\\s*\"Aspire\\.Hosting\\.AppHost\"\\s+Version\\s*=\\s*\"([^\"]+)\"")]
	private static partial Regex AspireHostingAppHostVersionPattern();

	[GeneratedRegex("<PackageVersion\\s+Include\\s*=\\s*\"Aspire\\.Hosting\\.Dotnet\"\\s+Version\\s*=\\s*\"([^\"]+)\"")]
	private static partial Regex AspireHostingDotnetVersionPattern();

	[GeneratedRegex("<PackageVersion\\s+Include\\s*=\\s*\"([^\"]+)\"\\s+Version\\s*=\\s*\"([^\"]+)\"")]
	private static partial Regex PackageVersionPattern();

	internal static string[] FindAspNetCorePackagesOn10x(string packagesProps)
	{
		return
		[
			.. FindAspNetCorePackages(packagesProps)
				.Where(package => package.Version.StartsWith("10.", StringComparison.Ordinal))
				.Select(package => $"{package.Id} {package.Version}"),
		];
	}

	internal static bool HasVersionedPackageReference(string projectContent)
	{
		return VersionedPackageReferencePattern().IsMatch(projectContent);
	}

	private static (string Id, string Version)[] FindAspNetCorePackages(string packagesProps)
	{
		return
		[
			.. PackageVersionPattern().Matches(packagesProps)
				.Select(match => (Id: match.Groups[1].Value, Version: match.Groups[2].Value))
				.Where(package => package.Id.StartsWith("Microsoft.AspNetCore.", StringComparison.Ordinal)
					|| package.Id.StartsWith("Microsoft.Extensions.", StringComparison.Ordinal)),
		];
	}

	[Fact]
	public void DirectoryPackagesProps_AspNetCorePackageVersions_AreNot10x()
	{
		// Arrange
		string repositoryRoot = ProjectReferenceRule.FindRepositoryRoot();
		string packagesProps = File.ReadAllText(Path.Combine(repositoryRoot, "Directory.Packages.props"));

		// Act
		(string Id, string Version)[] aspNetCorePackages = FindAspNetCorePackages(packagesProps);
		string[] on10xPackages = FindAspNetCorePackagesOn10x(packagesProps);

		// Assert
		aspNetCorePackages.Select(package => package.Id).Should().Contain(
			["Microsoft.AspNetCore.Authentication.OpenIdConnect", "Microsoft.AspNetCore.Mvc.Testing"],
			"the rule must see the ASP.NET Core packages the Template pins, or it passes vacuously");
		on10xPackages.Should()
			.BeEmpty("the Template targets .NET 11, so its ASP.NET Core and Extensions packages are 11.x");
	}

	[Fact]
	public void FindAspNetCorePackagesOn10x_PropsWithMixedPackages_ReturnsOnlyAspNetCoreAndExtensionsOn10x()
	{
		// Arrange
		const string packagesProps = """
			<Project>
				<ItemGroup>
					<PackageVersion Include="Microsoft.AspNetCore.Mvc.Testing" Version="10.0.1" />
					<PackageVersion Include="Microsoft.Extensions.Hosting" Version="10.0.0" />
					<PackageVersion Include="Microsoft.AspNetCore.Authentication.OpenIdConnect" Version="11.0.0" />
					<PackageVersion Include="Newtonsoft.Json" Version="10.0.3" />
				</ItemGroup>
			</Project>
			""";

		// Act
		string[] result = FindAspNetCorePackagesOn10x(packagesProps);

		// Assert
		result.Should().Equal("Microsoft.AspNetCore.Mvc.Testing 10.0.1", "Microsoft.Extensions.Hosting 10.0.0");
	}

	[Theory]
	[InlineData("<PackageReference Include=\"Foo\" Version=\"1.2.3\" />", true)]
	[InlineData("<PackageReference\n\tInclude=\"Foo\"\n\tVersion=\"1.2.3\" />", true)]
	[InlineData("<PackageReference Include=\"Foo\" />", false)]
	[InlineData("<Project><PropertyGroup><TargetFramework>net11.0</TargetFramework></PropertyGroup></Project>", false)]
	public void HasVersionedPackageReference_ProjectContent_MatchesOnlyAVersionAttribute(
		string projectContent,
		bool expected)
	{
		// Arrange

		// Act
		bool result = HasVersionedPackageReference(projectContent);

		// Assert
		result.Should().Be(expected);
	}

	[Fact]
	public void SourceProjectFiles_PackageReferences_HaveNoVersionAttribute()
	{
		// Arrange
		string sourceDirectory = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), "src");
		string[] projectFiles = Directory.GetFiles(sourceDirectory, "*.csproj", SearchOption.AllDirectories);

		// Act
		string[] projectFilesWithVersionedReferences =
		[
			.. projectFiles.Where(path => HasVersionedPackageReference(File.ReadAllText(path))),
		];

		// Assert
		projectFilesWithVersionedReferences.Should().BeEmpty(
			"Central Package Management keeps every package version in Directory.Packages.props; a Version attribute on a PackageReference fails restore with NU1008");
	}

	[Fact]
	public void PreviewProjectFiles_PackageReferences_HaveNoVersionAttribute()
	{
		// Arrange
		string previewDirectory = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), "preview");
		string[] projectFiles = Directory.GetFiles(previewDirectory, "*.csproj", SearchOption.AllDirectories);

		// Act
		string[] projectFilesWithVersionedReferences =
		[
			.. projectFiles.Where(path => HasVersionedPackageReference(File.ReadAllText(path))),
		];

		// Assert
		projectFiles.Should().NotBeEmpty("preview/ holds the preview host's project; none found would pass this rule vacuously");
		projectFilesWithVersionedReferences.Should().BeEmpty(
			"Central Package Management keeps every package version in Directory.Packages.props, preview/ included");
	}

	[Fact]
	public void DirectoryPackagesProps_PackageVersions_ExcludeResilienceAndServiceDiscovery()
	{
		// Arrange
		string packagesPropsPath = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), "Directory.Packages.props");
		string content = File.ReadAllText(packagesPropsPath);

		// Act
		bool referencesResilienceOrServiceDiscovery = content.Contains("Resilience", StringComparison.OrdinalIgnoreCase)
			|| content.Contains("ServiceDiscovery", StringComparison.OrdinalIgnoreCase);

		// Assert
		referencesResilienceOrServiceDiscovery.Should().BeFalse(
			"no service in this template calls another service yet, so HTTP resilience and service discovery packages stay out (issue #246)");
	}

	[Fact]
	public void AppHostCsproj_Sdk_IsMicrosoftNetSdk()
	{
		// Arrange
		string repositoryRoot = ProjectReferenceRule.FindRepositoryRoot();
		string appHostCsprojPath = Path.Combine(repositoryRoot, "src", "AppHost", "AppHost.csproj");

		// Act
		Match sdkMatch = ProjectSdkPattern().Match(File.ReadAllText(appHostCsprojPath));

		// Assert
		sdkMatch.Success.Should().BeTrue("AppHost.csproj names its SDK in the Project element");
		sdkMatch.Groups[1].Value.Should().Be("Microsoft.NET.Sdk",
			"Aspire 13.x's Aspire.AppHost.Sdk is obsolete from Aspire 17; the AppHost is a plain SDK project that references Aspire.Hosting.AppHost and Aspire.Hosting.Dotnet");
	}

	[Fact]
	public void DirectoryPackagesProps_AspireHostingDotnetVersion_MatchesAspireHostingAppHostVersion()
	{
		// Arrange
		string repositoryRoot = ProjectReferenceRule.FindRepositoryRoot();
		string packagesProps = File.ReadAllText(Path.Combine(repositoryRoot, "Directory.Packages.props"));

		// Act
		Match appHostMatch = AspireHostingAppHostVersionPattern().Match(packagesProps);
		Match dotnetMatch = AspireHostingDotnetVersionPattern().Match(packagesProps);

		// Assert
		appHostMatch.Success.Should().BeTrue("Directory.Packages.props pins the Aspire.Hosting.AppHost package version");
		dotnetMatch.Success.Should().BeTrue("Directory.Packages.props pins the Aspire.Hosting.Dotnet package version");
		dotnetMatch.Groups[1].Value.Should().Be(appHostMatch.Groups[1].Value,
			"Aspire.Hosting.Dotnet (AddDotnetProject) is released in step with Aspire.Hosting.AppHost, and a drift between the two is hard to trace as a build or orchestration failure");
	}
}
