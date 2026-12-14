// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     UiWebApplicationFactory.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Tests.Integration
// =============================================

using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;

using UI.Preview;

namespace UI.Tests.Integration.Fixtures;

/// <summary>
///   A <see cref="WebApplicationFactory{TEntryPoint}" /> for <c>Program</c> configured with placeholder Auth0
///   settings and <see cref="TestAuthHandler" />, so the app's authentication pipeline can be exercised without a
///   real Auth0 tenant.
/// </summary>
public class UiWebApplicationFactory : WebApplicationFactory<Program>
{
	/// <summary>
	///   The placeholder Auth0 domain, from <see cref="Auth0StandIns" />.
	/// </summary>
	public const string PlaceholderDomain = Auth0StandIns.Domain;

	/// <summary>
	///   The placeholder Auth0 client ID, from <see cref="Auth0StandIns" />.
	/// </summary>
	public const string PlaceholderClientId = Auth0StandIns.ClientId;

	/// <summary>
	///   The placeholder Auth0 client secret, from <see cref="Auth0StandIns" />.
	/// </summary>
	public const string PlaceholderClientSecret = Auth0StandIns.ClientSecret;

	/// <inheritdoc />
	protected override void ConfigureWebHost(IWebHostBuilder builder)
	{
		ArgumentNullException.ThrowIfNull(builder);

		// The same stand-ins the preview host runs on, so the tests and the preview can't drift apart.
		builder.UseAuth0StandIns();

		builder.ConfigureTestServices(services =>
		{
			services.AddAuthentication()
				.AddScheme<AuthenticationSchemeOptions, TestAuthHandler>(TestAuthHandler.SchemeName, null);

			// A plain AddAuthentication(TestAuthHandler.SchemeName) loses to the Auth0 SDK's own
			// scheme-specific defaults, so the default scheme is forced here instead.
			services.Configure<AuthenticationOptions>(options =>
				options.DefaultAuthenticateScheme = TestAuthHandler.SchemeName);
		});
	}
}
