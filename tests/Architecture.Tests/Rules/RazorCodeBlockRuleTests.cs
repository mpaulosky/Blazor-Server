// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     RazorCodeBlockRuleTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

namespace Architecture.Tests.Rules;

public class RazorCodeBlockRuleTests
{
	[Theory]
	[InlineData("@code {\n}")]
	[InlineData("@code{\n}")]
	[InlineData("\t@functions {\n}")]
	[InlineData("<p>x</p>\n@code\n{\n}")]
	[InlineData("<p>x</p>\r\n@functions\r\n{\r\n}")]
	public void HasCodeOrFunctionsBlock_SourceWithBlock_ReturnsTrue(string razorSource)
	{
		// Arrange

		// Act
		bool hasBlock = RazorCodeBlockRule.HasCodeOrFunctionsBlock(razorSource);

		// Assert
		hasBlock.Should().BeTrue(
			"a @code or @functions directive is a component code block, however its brace is spaced or placed, and " +
			"the test that keeps component C# in code-behind files relies on the rule catching every form");
	}

	[Theory]
	[InlineData("@{ string? greetingName = GreetingName.For(context.User); }")]
	[InlineData("<span>@codeLabel</span>")]
	[InlineData("<span>@(code)</span>")]
	[InlineData("<a href=\"mailto:me@code.org\">mail</a>")]
	[InlineData("@codeLabel\n<p>{</p>")]
	public void HasCodeOrFunctionsBlock_SourceWithoutBlock_ReturnsFalse(string razorSource)
	{
		// Arrange

		// Act
		bool hasBlock = RazorCodeBlockRule.HasCodeOrFunctionsBlock(razorSource);

		// Assert
		hasBlock.Should().BeFalse(
			"an inline code block, an expression and an \"@code\" in the middle of a line aren't component code " +
			"blocks, so the rule must leave them alone");
	}
}
