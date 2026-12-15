// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     LoginDisplay.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

namespace UI.Components.Features.Authentication;

/// <summary>
///   The menu's sign-in control: a log-in link for a Visitor, and a greeting and log-out button for a User.
/// </summary>
public partial class LoginDisplay
{
	private const string PillClass =
		"rounded-full border border-accent-200 px-3 py-1.5 text-sm font-medium hover:border-accent-400 "
		+ "hover:text-accent-700 focus-visible:outline-2 focus-visible:outline-offset-2 "
		+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300 dark:border-accent-700 "
		+ "dark:hover:border-accent-400 dark:hover:text-accent-300";

	private const string GreetingClass =
		"max-w-48 truncate rounded text-sm text-slate-600 dark:text-slate-300 " +
		"hover:text-accent-700 dark:hover:text-accent-300 focus-visible:outline-2 focus-visible:outline-offset-2 " +
		"focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300";

	// The links are base-relative, like the rest of NavMenu, so they still reach the app under a non-root base path.
	// The return URL keeps that base path, because the login endpoint redirects to it as given.
	private string LoginHref => $"{AuthenticationEndpoints.LoginPath[1..]}?returnUrl={Uri.EscapeDataString(ReturnUrl)}";

	private static string LogoutAction => AuthenticationEndpoints.LogoutPath[1..];

	// Signing in again from the access-denied page would land the User back on it, so it returns home instead.
	private string ReturnUrl => new Uri(IsOnAccessDeniedPage ? Navigation.BaseUri : Navigation.Uri).PathAndQuery;

	private bool IsOnAccessDeniedPage => Navigation.ToBaseRelativePath(Navigation.Uri)
		.StartsWith(AuthenticationEndpoints.AccessDeniedPath[1..], StringComparison.OrdinalIgnoreCase);
}
