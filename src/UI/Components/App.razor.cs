// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     App.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Domain.Constants;

using Microsoft.AspNetCore.Components;

using UI.Components.Features.Palettes;
using UI.Components.Features.Themes;

namespace UI.Components;

/// <summary>
///   The root component: the HTML document every page renders into.
/// </summary>
public partial class App
{
	[CascadingParameter] private HttpContext? HttpContext { get; set; }

	// Null for System, and for the default Palette, so Blazor omits the attribute instead of rendering it empty.
	private string? DataTheme { get; set; }

	private string? DataPalette { get; set; }

	/// <inheritdoc />
	protected override void OnInitialized()
	{
		IRequestCookieCollection? cookies = HttpContext?.Request.Cookies;
		DataTheme = Theme.FromCookie(cookies?[ApplicationConstants.ThemeCookie]).ToDataTheme();
		DataPalette = Palette.FromCookie(cookies?[ApplicationConstants.PaletteCookie]).ToDataPalette();
	}
}
