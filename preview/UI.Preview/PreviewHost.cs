// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewHost.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Preview
// =============================================

using System.Net;

using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace UI.Preview;

/// <summary>
///   The app's own <c>Program</c> on real loopback ports, with Auth0 stood in for and a fake sign-in on the app's
///   sign-in and sign-out paths (ADR 0010). Whoever reaches it is signed in, so it starts only in Development and only
///   on loopback HTTP.
/// </summary>
public sealed class PreviewHost : WebApplicationFactory<Program>
{
	/// <summary>The environment variable naming the hosting environment, which must be Development.</summary>
	public const string EnvironmentVariable = "ASPNETCORE_ENVIRONMENT";

	/// <summary>The environment variable naming the URLs to listen on, separated by <c>;</c>.</summary>
	public const string UrlsVariable = "ASPNETCORE_URLS";

	private static readonly string[] s_loopbackHosts = ["127.0.0.1", "[::1]", "localhost"];

	private readonly IReadOnlyDictionary<string, string> _settings;

	private PreviewHost(IReadOnlyDictionary<string, string> settings)
	{
		_settings = settings;
	}

	/// <summary>
	///   Checks <paramref name="environment" />, then starts the preview on each of its URLs.
	/// </summary>
	/// <param name="environment">The process's environment variables, by name.</param>
	/// <returns>The started host; dispose it to stop it.</returns>
	/// <exception cref="InvalidOperationException">
	///   The environment isn't Development, or a URL isn't HTTP on a loopback host.
	/// </exception>
	public static PreviewHost Start(IReadOnlyDictionary<string, string?> environment)
	{
		return Start(environment, new Dictionary<string, string>());
	}

	/// <summary>
	///   Starts the preview as <see cref="Start(IReadOnlyDictionary{string, string?})" /> does, then serves until
	///   <paramref name="cancellationToken" /> or the host stops it, reporting on the process's two streams.
	/// </summary>
	/// <param name="environment">The process's environment variables, by name.</param>
	/// <param name="output">Where the address it serves is written.</param>
	/// <param name="error">Where a refusal is written.</param>
	/// <param name="cancellationToken">Stops the preview.</param>
	/// <returns>The process's exit code: 0 once stopped, 1 when the preview refused to start.</returns>
	public static async Task<int> RunAsync(IReadOnlyDictionary<string, string?> environment, TextWriter output,
		TextWriter error, CancellationToken cancellationToken)
	{
		ArgumentNullException.ThrowIfNull(output);
		ArgumentNullException.ThrowIfNull(error);

		// Start refuses anything but Development on loopback HTTP; a failure while serving is reported the same way, as
		// the process's one line of output and a non-zero exit.
		try
		{
			PreviewHost host = Start(environment);
			await using (host.ConfigureAwait(false))
			{
				await output.WriteLineAsync($"preview: serving {host.ClientOptions.BaseAddress}", CancellationToken.None)
					.ConfigureAwait(false);
				using CancellationTokenSource stopping = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken,
					host.Services.GetRequiredService<IHostApplicationLifetime>().ApplicationStopping);
				await Task.Delay(Timeout.Infinite, stopping.Token).ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing);
			}

			return 0;
		}
		catch (InvalidOperationException refused)
		{
			await error.WriteLineAsync($"preview: {refused.Message}", CancellationToken.None).ConfigureAwait(false);
			return 1;
		}
	}

	// Settings are what a test adds to the app's configuration, such as a Kestrel endpoint the guard must refuse.
	internal static PreviewHost Start(IReadOnlyDictionary<string, string?> environment,
		IReadOnlyDictionary<string, string> settings)
	{
		ArgumentNullException.ThrowIfNull(environment);

		string? environmentName = environment.GetValueOrDefault(EnvironmentVariable);
		if (!string.Equals(environmentName, "Development", StringComparison.OrdinalIgnoreCase))
		{
			throw new InvalidOperationException(
				$"The preview signs anyone in, so it runs only in Development; {EnvironmentVariable} is " +
				$"{(string.IsNullOrEmpty(environmentName) ? "unset" : environmentName)}.");
		}

		IReadOnlyList<Uri> urls = LoopbackUrls(environment.GetValueOrDefault(UrlsVariable));

		PreviewHost host = new(settings);
		host.UseKestrel(options => Listen(options, urls));
		host.StartServer();

		// A backstop for Listen's guard: should anything else ever add an endpoint, what Kestrel actually listens on is
		// checked too.
		IServerAddressesFeature? bound = host.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>();
		string? exposed = bound is null
			? "an address the server didn't report"
			: bound.Addresses.FirstOrDefault(address => !IsLoopbackHttp(address));
		if (exposed is not null)
		{
			host.Dispose();
			throw new InvalidOperationException(
				$"The preview signs anyone in, so it listens only on loopback HTTP (127.0.0.1, [::1] or localhost); " +
				$"refused {exposed}.");
		}

		return host;
	}

	/// <inheritdoc />
	protected override void ConfigureWebHost(IWebHostBuilder builder)
	{
		ArgumentNullException.ThrowIfNull(builder);

		builder.UseEnvironment("Development");

		// Host filtering refuses a request whose Host header isn't loopback, so a web page that rebinds its own name to
		// 127.0.0.1 (DNS rebinding) can't sign itself in through the visitor's browser.
		builder.UseSetting("AllowedHosts", "127.0.0.1;[::1];localhost");
		foreach ((string key, string value) in _settings)
		{
			builder.UseSetting(key, value);
		}

		builder.UseAuth0StandIns();
		builder.ConfigureTestServices(services =>
			services.AddSingleton<IStartupFilter, PreviewSignInStartupFilter>());
	}

	private static List<Uri> LoopbackUrls(string? urls)
	{
		string[] parts = (urls ?? string.Empty).Split(';', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
		if (parts.Length == 0)
		{
			throw new InvalidOperationException(
				$"Set {UrlsVariable} to loopback HTTP URLs, such as http://127.0.0.1:5290.");
		}

		List<Uri> result = [];
		foreach (string part in parts)
		{
			if (!IsLoopbackHttp(part))
			{
				throw new InvalidOperationException(
					$"The preview signs anyone in, so it listens only on loopback HTTP (127.0.0.1, [::1] or localhost); " +
					$"refused {part} from {UrlsVariable}.");
			}

			result.Add(new Uri(part));
		}

		return result;
	}

	// Uri.Host keeps the brackets of an IPv6 address, and a wildcard host such as * or + doesn't parse.
	private static bool IsLoopbackHttp(string address)
	{
		return Uri.TryCreate(address, UriKind.Absolute, out Uri? url)
			&& (url.Scheme == Uri.UriSchemeHttp)
			&& s_loopbackHosts.Contains(url.Host, StringComparer.OrdinalIgnoreCase);
	}

	private static void Listen(KestrelServerOptions options, IReadOnlyList<Uri> urls)
	{
		// The app's Kestrel configuration section (appsettings, environment variables, user secrets) would add endpoints
		// ASPNETCORE_URLS doesn't name, bound before anything could check them. An empty configuration replaces its
		// loader, so only the URLs checked above are bound.
		options.Configure(new ConfigurationBuilder().Build());

		foreach (Uri url in urls)
		{
			if (string.Equals(url.Host, "localhost", StringComparison.OrdinalIgnoreCase))
			{
				options.ListenLocalhost(url.Port);
			}
			else
			{
				options.Listen(IPAddress.Parse(url.Host.Trim('[', ']')), url.Port);
			}
		}
	}
}
