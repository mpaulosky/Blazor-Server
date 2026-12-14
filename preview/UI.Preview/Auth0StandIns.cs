// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     Auth0StandIns.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Preview
// =============================================

using Microsoft.AspNetCore.Authentication.OpenIdConnect;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.IdentityModel.Protocols.OpenIdConnect;

using UI.Components.Features.Authentication;

namespace UI.Preview;

/// <summary>
///   Placeholder Auth0 settings and a static OpenID Connect configuration, so the app starts and builds its sign-in
///   redirect without reaching a real Auth0 tenant. The preview host and the integration tests both use them.
/// </summary>
public static class Auth0StandIns
{
	/// <summary>
	///   The placeholder Auth0 domain. The <c>.invalid</c> TLD never resolves, so nothing can reach a real tenant by
	///   accident.
	/// </summary>
	public const string Domain = "auth0.placeholder.invalid";

	/// <summary>The placeholder Auth0 client ID.</summary>
	public const string ClientId = "placeholder-client-id";

	/// <summary>The placeholder Auth0 client secret.</summary>
	public const string ClientSecret = "placeholder-client-secret";

	/// <summary>
	///   Applies the placeholder settings and the static OpenID Connect configuration to <paramref name="builder" />.
	/// </summary>
	/// <param name="builder">The web host builder of a <c>WebApplicationFactory</c>.</param>
	/// <returns><paramref name="builder" />, for chaining.</returns>
	public static IWebHostBuilder UseAuth0StandIns(this IWebHostBuilder builder)
	{
		ArgumentNullException.ThrowIfNull(builder);

		// UseSetting feeds Program as a command-line argument, available while services are registered. Auth0's SDK
		// reads its options at registration time, so ConfigureAppConfiguration (applied only at Build()) would be too
		// late. Command-line settings also outrank a developer's user secrets, which Development loads.
		builder.UseSetting("Auth0:Domain", Domain);
		builder.UseSetting("Auth0:ClientId", ClientId);
		builder.UseSetting("Auth0:ClientSecret", ClientSecret);

		// Pinned so user secrets can't change which role claim the Admin policy reads.
		builder.UseSetting("Auth0:RoleClaimType", Auth0Options.DefaultRoleClaimType);

		// Configure (not PostConfigure) runs before OpenIdConnect's own post-configure turns Configuration into a
		// static configuration manager, so the handler never fetches the discovery document.
		builder.ConfigureTestServices(services =>
			services.Configure<OpenIdConnectOptions>("Auth0", options =>
				options.Configuration = new OpenIdConnectConfiguration
				{
					AuthorizationEndpoint = $"https://{Domain}/authorize",
					EndSessionEndpoint = $"https://{Domain}/v2/logout",
					Issuer = $"https://{Domain}/",
				}));

		return builder;
	}
}
