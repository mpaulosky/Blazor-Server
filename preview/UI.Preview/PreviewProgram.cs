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

namespace UI.Preview;

// A class rather than top-level statements, whose global Program would clash with the app's.
[ExcludeFromCodeCoverage(Justification = "The process entry point hands the process's environment and streams to PreviewHost.RunAsync, which the tests cover.")]
internal static class PreviewProgram
{
	public static Task<int> Main()
	{
		// WebApplicationFactory looks for the manifest naming the app's content root in the current folder. A test run
		// starts there; dotnet run doesn't.
		Directory.SetCurrentDirectory(AppContext.BaseDirectory);
		return PreviewHost.RunAsync(
			Environment.GetEnvironmentVariables().Cast<DictionaryEntry>()
				.ToDictionary(entry => (string)entry.Key, entry => (string?)entry.Value, StringComparer.Ordinal),
			Console.Out, Console.Error, CancellationToken.None);
	}
}
