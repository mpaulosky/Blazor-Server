// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewProgram.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Preview
// =============================================

using System.Collections;
using System.Diagnostics.CodeAnalysis;

using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace UI.Preview;

// A class rather than top-level statements, whose global Program would clash with the app's.
[ExcludeFromCodeCoverage(Justification = "The process entry point: PreviewHost.Start, which it calls, is what the tests cover.")]
internal static class PreviewProgram
{
	public static async Task<int> Main()
	{
		Dictionary<string, string?> environment = new(StringComparer.Ordinal);
		foreach (DictionaryEntry entry in Environment.GetEnvironmentVariables())
		{
			environment[(string)entry.Key] = (string?)entry.Value;
		}

		// WebApplicationFactory looks for the manifest naming the app's content root in the current folder. A test run
		// starts there; dotnet run doesn't.
		Directory.SetCurrentDirectory(AppContext.BaseDirectory);

		// Start refuses anything but Development on loopback HTTP; any other failure while serving is reported the same
		// way, as the process's one line of output and a non-zero exit.
		try
		{
			PreviewHost host = PreviewHost.Start(environment);
			await using (host.ConfigureAwait(false))
			{
				await Console.Out.WriteLineAsync($"preview: serving {host.ClientOptions.BaseAddress}").ConfigureAwait(false);
				CancellationToken stopping = host.Services.GetRequiredService<IHostApplicationLifetime>().ApplicationStopping;
				await Task.Delay(Timeout.Infinite, stopping).ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing);
			}

			return 0;
		}
		catch (InvalidOperationException refused)
		{
			await Console.Error.WriteLineAsync($"preview: {refused.Message}").ConfigureAwait(false);
			return 1;
		}
	}
}
