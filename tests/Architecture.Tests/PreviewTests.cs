// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Xml.Linq;

using Architecture.Tests.Rules;

namespace Architecture.Tests;

public class PreviewTests
{
	// The preview host signs anyone in without Auth0, so it's never packed or published (ADR 0010).
	[Theory]
	[InlineData("IsPackable")]
	[InlineData("IsPublishable")]
	public void PreviewProject_Properties_AreNotPackableOrPublishable(string property)
	{
		// Arrange
		string projectPath = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), "preview", "UI.Preview",
			"UI.Preview.csproj");

		// Act
		string[] values = XDocument.Load(projectPath)
			.Descendants(property)
			.Select(element => element.Value.Trim())
			.ToArray();

		// Assert
		values.Should().Equal("false");
	}
}
