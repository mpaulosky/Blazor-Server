// =============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     BootstrapScriptTests.cs
// Company :       mpaulosky
// Author :        mpaulosky
// Solution Name : Workshop
// Project Name :  Workshop.Tests.Repository
// =============================================

using System.Diagnostics;

namespace Workshop.Tests.Repository.Bootstrap;

// bootstrap/bootstrap.sh turns a copy of the Template into a Generated App. factory/checks.sh is the Workshop's and
// can't name the script's own tests, but it runs this project in its fast tier, so they run before every push and in
// CI.
public sealed class BootstrapScriptTests
{
	[Fact]
	public async Task BootstrapTest_Run_AllPass()
	{
		// Arrange
		string script = Path.Combine("bootstrap", "tests", "bootstrap.test.sh");

		// Act
		ScriptResult result = await RunAsync(script);

		// Assert
		result.ExitCode.Should().Be(0, result.Output);
	}

	private static async Task<ScriptResult> RunAsync(string script)
	{
		ProcessStartInfo start = new("bash")
		{
			WorkingDirectory = RepositoryRoot.Find(),
			RedirectStandardOutput = true,
			RedirectStandardError = true,
		};
		start.ArgumentList.Add(script);

		// The pre-push hook runs these tests with its GIT_DIR set, and the script's scratch repositories would then be
		// this one, so drop it.
		List<string> gitVariables =
			[.. start.Environment.Keys.Where(key => key.StartsWith("GIT_", StringComparison.Ordinal))];
		foreach (string name in gitVariables)
		{
			start.Environment.Remove(name);
		}

		using Process process = Process.Start(start) ?? throw new InvalidOperationException("bash didn't start.");
		try
		{
			Task<string> output = process.StandardOutput.ReadToEndAsync(TestContext.Current.CancellationToken);
			Task<string> error = process.StandardError.ReadToEndAsync(TestContext.Current.CancellationToken);
			await process.WaitForExitAsync(TestContext.Current.CancellationToken);

			return new ScriptResult(process.ExitCode, await output + await error);
		}
		finally
		{
			// A cancelled test would otherwise leave bash and the scratch runs it started going.
			if (!process.HasExited)
			{
				process.Kill(entireProcessTree: true);
			}
		}
	}

	private sealed record ScriptResult(int ExitCode, string Output);
}
