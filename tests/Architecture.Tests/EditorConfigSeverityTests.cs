// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     EditorConfigSeverityTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  Architecture.Tests
// =============================================

using Architecture.Tests.Rules;

namespace Architecture.Tests;

public class EditorConfigSeverityTests
{
	private const string NamingRulePrefix = "dotnet_naming_rule.";

	private const string SeveritySuffix = ".severity";

	[Theory]
	[InlineData("IDE1006")]
	[InlineData("IDE0008")]
	[InlineData("IDE0003")]
	[InlineData("IDE0049")]
	[InlineData("IDE0040")]
	[InlineData("IDE0036")]
	[InlineData("IDE0011")]
	[InlineData("IDE0065")]
	[InlineData("IDE0055")]
	[InlineData("IDE0005")]
	[InlineData("IDE0044")]
	[InlineData("IDE0062")]
	[InlineData("IDE0028")]
	[InlineData("IDE0300")]
	[InlineData("IDE0305")]
	[InlineData("IDE0032")]
	[InlineData("IDE0330")]
	[InlineData("IDE0021")]
	[InlineData("IDE0023")]
	[InlineData("IDE0024")]
	[InlineData("IDE0061")]
	[InlineData("IDE0025")]
	[InlineData("IDE0026")]
	[InlineData("IDE0027")]
	[InlineData("IDE0053")]
	public void DiagnosticSeverity_RaisedRule_IsWarning(string diagnosticId)
	{
		// Arrange
		Dictionary<string, string> csharpSection = ReadCSharpSection();
		string key = $"dotnet_diagnostic.{diagnosticId}.severity";

		// Act
		string? severity = csharpSection.GetValueOrDefault(key);

		// Assert
		severity.Should().Be("warning",
			$"the build enforces {diagnosticId}, so the [*.cs] section of the root .editorconfig sets it to exactly warning");
	}

	[Fact]
	public void NamingRuleSeverity_EveryRule_IsWarning()
	{
		// Arrange
		Dictionary<string, string> csharpSection = ReadCSharpSection();
		string[] expectedRules =
		[
			"types_and_namespaces_should_be_pascalcase",
			"interfaces_should_be_ipascalcase",
			"type_parameters_should_be_tpascalcase",
			"methods_should_be_pascalcase",
			"properties_should_be_pascalcase",
			"events_should_be_pascalcase",
			"local_variables_should_be_camelcase",
			"local_constants_should_be_camelcase",
			"parameters_should_be_camelcase",
			"public_fields_should_be_pascalcase",
			"private_fields_should_be_camelcase",
			"private_static_fields_should_be_s_camelcase",
			"public_constant_fields_should_be_pascalcase",
			"private_constant_fields_should_be_pascalcase",
			"public_static_readonly_fields_should_be_pascalcase",
			"private_static_readonly_fields_should_be_pascalcase",
			"enums_should_be_pascalcase",
			"local_functions_should_be_pascalcase",
			"non_field_members_should_be_pascalcase",
		];

		// Act
		Dictionary<string, string> namingRuleSeverities = csharpSection
			.Where(entry => entry.Key.StartsWith(NamingRulePrefix, StringComparison.Ordinal)
				&& entry.Key.EndsWith(SeveritySuffix, StringComparison.Ordinal))
			.ToDictionary(
				entry => entry.Key[NamingRulePrefix.Length..^SeveritySuffix.Length],
				entry => entry.Value,
				StringComparer.Ordinal);
		string[] rulesBelowWarning =
		[
			.. namingRuleSeverities
				.Where(entry => entry.Value != "warning")
				.Select(entry => $"{entry.Key} = {entry.Value}"),
		];

		// Assert
		namingRuleSeverities.Keys.Should().Contain(expectedRules,
			"the [*.cs] section of the root .editorconfig declares every naming rule of the Coding Standards");
		rulesBelowWarning.Should().BeEmpty(
			"the build enforces every naming rule, so each one's severity is exactly warning");
	}

	[Theory]
	[InlineData("csharp_style_var_elsewhere", "false:warning")]
	[InlineData("csharp_style_var_for_built_in_types", "false:warning")]
	[InlineData("csharp_style_var_when_type_is_apparent", "false:warning")]
	[InlineData("csharp_style_expression_bodied_constructors", "false:warning")]
	[InlineData("csharp_style_expression_bodied_operators", "false:warning")]
	[InlineData("csharp_style_expression_bodied_local_functions", "false:warning")]
	[InlineData("csharp_style_expression_bodied_properties", "true:warning")]
	[InlineData("csharp_style_expression_bodied_indexers", "true:warning")]
	[InlineData("csharp_style_expression_bodied_accessors", "true:warning")]
	[InlineData("csharp_style_expression_bodied_lambdas", "true:warning")]
	public void StyleOption_RaisedOption_HasWarningSuffix(string option, string expectedValue)
	{
		// Arrange
		Dictionary<string, string> csharpSection = ReadCSharpSection();

		// Act
		string? value = csharpSection.GetValueOrDefault(option);

		// Assert
		value.Should().Be(expectedValue,
			$"the build reports the rule {option} backs only when the option carries the :warning suffix");
	}

	// The [*.cs] section of the root .editorconfig, from its header to the next section header, as key and value. A key
	// set more than once keeps its last value, as EditorConfig reads it.
	private static Dictionary<string, string> ReadCSharpSection()
	{
		string editorConfigPath = Path.Combine(ProjectReferenceRule.FindRepositoryRoot(), ".editorconfig");
		Dictionary<string, string> entries = [with(StringComparer.Ordinal)];
		bool inCSharpSection = false;

		foreach (string rawLine in File.ReadAllLines(editorConfigPath))
		{
			string line = rawLine.Trim();

			if (line is ['[', ..])
			{
				inCSharpSection = line == "[*.cs]";
				continue;
			}

			bool isComment = line is ['#' or ';', ..];

			if (!inCSharpSection || line.Length == 0 || isComment)
			{
				continue;
			}

			int equals = line.IndexOf('=', StringComparison.Ordinal);

			if (equals < 0)
			{
				continue;
			}

			entries[line[..equals].Trim()] = line[(equals + 1)..].Trim();
		}

		return entries;
	}
}
