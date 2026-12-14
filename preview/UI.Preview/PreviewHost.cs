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
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;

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

	private PreviewHost()
	{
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
		ArgumentNullException.ThrowIfNull(environment);

		string? environmentName = environment.GetValueOrDefault(EnvironmentVariable);
		if (!string.Equals(environmentName, "Development", StringComparison.OrdinalIgnoreCase))
		{
			throw new InvalidOperationException(
				$"The preview signs anyone in, so it runs only in Development; {EnvironmentVariable} is " +
				$"{(string.IsNullOrEmpty(environmentName) ? "unset" : environmentName)}.");
		}

		IReadOnlyList<Uri> urls = LoopbackUrls(environment.GetValueOrDefault(UrlsVariable));

		PreviewHost host = new();
		host.UseKestrel(options => Listen(options, urls));
		host.StartServer();
		return host;
	}

	/// <inheritdoc />
	protected override void ConfigureWebHost(IWebHostBuilder builder)
	{
		ArgumentNullException.ThrowIfNull(builder);

		builder.UseEnvironment("Development");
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
			// Uri.Host keeps the brackets of an IPv6 address, and a wildcard host such as * or + doesn't parse.
			if (!Uri.TryCreate(part, UriKind.Absolute, out Uri? url)
				|| (url.Scheme != Uri.UriSchemeHttp)
				|| !s_loopbackHosts.Contains(url.Host, StringComparer.OrdinalIgnoreCase))
			{
				throw new InvalidOperationException(
					$"The preview signs anyone in, so it listens only on loopback HTTP (127.0.0.1, [::1] or localhost); " +
					$"refused {part} from {UrlsVariable}.");
			}

			result.Add(url);
		}

		return result;
	}

	private static void Listen(KestrelServerOptions options, IReadOnlyList<Uri> urls)
	{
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
