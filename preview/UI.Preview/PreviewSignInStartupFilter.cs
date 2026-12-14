// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewSignInStartupFilter.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Preview
// =============================================

using System.Security.Claims;

using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Primitives;

using UI.Components.Features.Authentication;
using UI.Security;

namespace UI.Preview;

// Answers the app's own sign-in and sign-out paths before the app does, with the app's own cookie, so every page and
// policy downstream runs as it does after a real Auth0 sign-in. A Visitor opening an Admin page is sent to the sign-in
// path, so a browser lands on the page signed in as the Admin, with nothing to type.
#pragma warning disable CA1812 // Created by dependency injection.
internal sealed class PreviewSignInStartupFilter : IStartupFilter
#pragma warning restore CA1812
{
	public Action<IApplicationBuilder> Configure(Action<IApplicationBuilder> next)
	{
		return app =>
		{
			app.Use(async (context, proceed) =>
			{
				if (context.Request.Path == AuthenticationEndpoints.LoginPath && HttpMethods.IsGet(context.Request.Method))
				{
					await SignInAsync(context).ConfigureAwait(false);
					return;
				}

				if (context.Request.Path == AuthenticationEndpoints.LogoutPath && HttpMethods.IsPost(context.Request.Method))
				{
					await context.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme).ConfigureAwait(false);
					context.Response.Redirect(LocalReturnUrl.OrRoot(context.Request.Query["returnUrl"]));
					return;
				}

				await proceed(context).ConfigureAwait(false);
			});
			next(app);
		};
	}

	private static async Task SignInAsync(HttpContext context)
	{
		// Only one exact "as" value, or none, names a person: anything else is refused rather than guessed at.
		StringValues signInAs = context.Request.Query["as"];
		IReadOnlyList<Claim>? claims = signInAs.Count switch
		{
			0 => PreviewPeople.Find(null),
			1 => PreviewPeople.Find(signInAs[0] ?? string.Empty),
			_ => null,
		};

		if (claims is null)
		{
			context.Response.StatusCode = StatusCodes.Status400BadRequest;
			return;
		}

		ClaimsIdentity identity = new(claims, "Preview", "name", ClaimTypes.Role);
		await context.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, new ClaimsPrincipal(identity))
			.ConfigureAwait(false);
		context.Response.Redirect(LocalReturnUrl.OrRoot(context.Request.Query["returnUrl"]));
	}
}
