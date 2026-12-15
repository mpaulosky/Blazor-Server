// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     RazorCodeBlockRule.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using System.Text.RegularExpressions;

namespace Architecture.Tests.Rules;

internal static partial class RazorCodeBlockRule
{
	public static bool HasCodeOrFunctionsBlock(string razorSource)
	{
		return CodeOrFunctionsBlockPattern().IsMatch(razorSource);
	}

	// A @code or @functions directive opens a line (after any indentation) and is followed by its brace, on the same
	// line or a later one. So an inline @{ … } block, an expression such as @codeLabel or @(code), and an "@code" in
	// the middle of a line, as in an e-mail address, don't match.
	[GeneratedRegex(@"^[ \t]*@(?:code|functions)\s*\{", RegexOptions.Multiline)]
	private static partial Regex CodeOrFunctionsBlockPattern();
}
