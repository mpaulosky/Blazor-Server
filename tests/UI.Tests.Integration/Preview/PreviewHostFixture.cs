// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewHostFixture.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Tests.Integration
// =============================================

using UI.Preview;

namespace UI.Tests.Integration.Preview;

/// <summary>
///   One preview host on a free loopback port, shared by the tests of a class. Each test makes its own client, so
///   each has its own cookies.
/// </summary>
public sealed class PreviewHostFixture : IAsyncLifetime
{
	/// <summary>
	///   The process environment the host is started with: Development, on a port the OS picks.
	/// </summary>
	public static IReadOnlyDictionary<string, string?> ProcessEnvironment { get; } = new Dictionary<string, string?>
	{
		[PreviewHost.EnvironmentVariable] = "Development",
		[PreviewHost.UrlsVariable] = "http://127.0.0.1:0",
	};

	private PreviewHost? _host;

	/// <summary>
	///   Gets the running host.
	/// </summary>
	public PreviewHost Host => _host ?? throw new InvalidOperationException("The preview host hasn't started.");

	/// <inheritdoc />
	public ValueTask InitializeAsync()
	{
		_host = PreviewHost.Start(ProcessEnvironment);

		return ValueTask.CompletedTask;
	}

	/// <inheritdoc />
	public async ValueTask DisposeAsync()
	{
		if (_host is not null)
		{
			await _host.DisposeAsync();
		}
	}
}
