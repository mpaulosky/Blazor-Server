// =============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     CiScriptsTests.cs
// Company :       mpaulosky
// Author :        mpaulosky
// Solution Name : Workshop
// Project Name :  Workshop.Tests.Repository
// =============================================

using System.Diagnostics;

namespace Workshop.Tests.Repository.Ci;

// The repository's own checks in .github/ci/. factory/checks.sh is the Workshop's and can't name them, but it runs this
// project in its fast tier, so these run before every push and in CI.
public sealed class CiScriptsTests
{
	[Fact]
	public async Task CheckDependabotTrigger_TheRealWorkflow_Passes()
	{
		// Arrange
		string workflow = Path.Combine(".github", "workflows", "dependabot-auto-merge.yml");

		// Act
		ScriptResult result = await RunAsync(Path.Combine(".github", "ci", "check-dependabot-trigger.sh"), workflow);

		// Assert
		result.ExitCode.Should().Be(0, result.Output);
	}

	[Theory]
	[InlineData("check-dependabot-trigger.test.sh")]
	[InlineData("expose-dnx.test.sh")]
	public async Task CiScriptTests_Run_AllPass(string testFile)
	{
		// Arrange
		string script = Path.Combine(".github", "ci", "tests", testFile);

		// Act
		ScriptResult result = await RunAsync(script);

		// Assert
		result.ExitCode.Should().Be(0, result.Output);
	}

	private static async Task<ScriptResult> RunAsync(string script, params string[] arguments)
	{
		ProcessStartInfo start = new("bash")
		{
			WorkingDirectory = RepositoryRoot.Find(),
			RedirectStandardOutput = true,
			RedirectStandardError = true,
		};
		start.ArgumentList.Add(script);
		foreach (string argument in arguments)
		{
			start.ArgumentList.Add(argument);
		}

		// The pre-push hook runs these tests with its GIT_DIR set; the scripts read only files, so drop it.
		foreach (string name in start.Environment.Keys.Where(key => key.StartsWith("GIT_", StringComparison.Ordinal)).ToList())
		{
			start.Environment.Remove(name);
		}

		using Process process = Process.Start(start) ?? throw new InvalidOperationException("bash didn't start.");
		Task<string> output = process.StandardOutput.ReadToEndAsync(TestContext.Current.CancellationToken);
		Task<string> error = process.StandardError.ReadToEndAsync(TestContext.Current.CancellationToken);
		await process.WaitForExitAsync(TestContext.Current.CancellationToken);

		return new ScriptResult(process.ExitCode, await output + await error);
	}

	private sealed record ScriptResult(int ExitCode, string Output);
}
