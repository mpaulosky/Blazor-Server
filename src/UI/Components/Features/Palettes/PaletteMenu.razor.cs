// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PaletteMenu.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Domain.Constants;

using Microsoft.AspNetCore.Components;

namespace UI.Components.Features.Palettes;

/// <summary>
///   The menu a visitor picks the Palette from, one tile for each hue.
/// </summary>
public partial class PaletteMenu
{
	/// <summary>
	///   Lays the menu out for the <c>&lt;details&gt;</c> mobile menu instead of the desktop nav.
	/// </summary>
	[Parameter]
	public bool Mobile { get; set; }

	[CascadingParameter]
	private HttpContext? HttpContext { get; set; }

	private const string TileClass =
		"flex flex-col items-center gap-1 rounded-xl px-1 py-2 text-xs focus-visible:outline-2 "
		+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300";

	private const string CurrentTileClass = "bg-slate-100 font-semibold dark:bg-slate-800";

	private const string OtherTileClass = "hover:bg-slate-100 dark:hover:bg-slate-800";

	private const string CurrentSwatchRingClass =
		"ring-2 ring-slate-900 ring-offset-2 ring-offset-white dark:ring-white dark:ring-offset-slate-900";

	private string ReturnUrl => new Uri(Navigation.Uri).PathAndQuery;

	private Palette CurrentPalette =>
		Palette.FromCookie(HttpContext?.Request.Cookies[ApplicationConstants.PaletteCookie]);

	private string SummaryLabel => $"Palette: {CurrentPalette}";

	// aria-pressed takes the strings "true" and "false": Blazor would render a bool as a bare attribute, or drop it.
	private string PressedValue(Palette hue)
	{
		return (hue == CurrentPalette) ? "true" : "false";
	}

	private string TileStateClass(Palette hue)
	{
		return (hue == CurrentPalette) ? CurrentTileClass : OtherTileClass;
	}

	private string? SwatchRingClass(Palette hue)
	{
		return (hue == CurrentPalette) ? CurrentSwatchRingClass : null;
	}
}
