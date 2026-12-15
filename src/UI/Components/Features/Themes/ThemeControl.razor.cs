// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ThemeControl.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Domain.Constants;

using Microsoft.AspNetCore.Components;

namespace UI.Components.Features.Themes;

/// <summary>
///   The control a visitor picks the Theme with: Light, Dark or System.
/// </summary>
public partial class ThemeControl
{
	/// <summary>
	///   Lays the control out for the <c>&lt;details&gt;</c> mobile menu instead of the desktop nav.
	/// </summary>
	[Parameter]
	public bool Mobile { get; set; }

	[CascadingParameter]
	private HttpContext? HttpContext { get; set; }

	private const string DesktopFormClass = "flex rounded-full border border-accent-200 p-0.5 dark:border-accent-700";

	private const string MobileFormClass =
		"grid grid-cols-3 rounded-full border border-accent-200 p-0.5 dark:border-accent-700";

	private const string ButtonClass =
		"flex items-center justify-center gap-1.5 rounded-full px-2.5 py-1.5 text-sm focus-visible:outline-2 "
		+ "focus-visible:outline-offset-2 "
		+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300";

	private const string CurrentButtonClass = "bg-accent-600 text-white";

	private const string OtherButtonClass =
		"text-slate-600 hover:bg-accent-200 dark:text-slate-300 dark:hover:bg-accent-800";

	private string FormClass => Mobile ? MobileFormClass : DesktopFormClass;

	private string ReturnUrl => new Uri(Navigation.Uri).PathAndQuery;

	private Theme CurrentTheme =>
		Theme.FromCookie(HttpContext?.Request.Cookies[ApplicationConstants.ThemeCookie]);

	// The button's name is its tooltip on the desktop, where only screen readers get it as text; the mobile menu shows
	// it, so it needs neither.
	private string? NameClass => Mobile ? null : "sr-only";

	private string? ButtonTitle(string name)
	{
		return Mobile ? null : name;
	}

	// aria-pressed takes the strings "true" and "false": Blazor would render a bool as a bare attribute, or drop it.
	private string PressedValue(Theme theme)
	{
		return (theme == CurrentTheme) ? "true" : "false";
	}

	private string ButtonStateClass(Theme theme)
	{
		return (theme == CurrentTheme) ? CurrentButtonClass : OtherButtonClass;
	}
}
