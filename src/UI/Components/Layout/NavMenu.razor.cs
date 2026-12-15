// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     NavMenu.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

namespace UI.Components.Layout;

/// <summary>
///   The app's menu: the desktop navigation bar and the mobile menu.
/// </summary>
public partial class NavMenu
{
	private const string FocusRingClass = "focus-visible:outline-2 focus-visible:outline-offset-2 "
		+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300";

	// The Light text colours and the Dark one share a literal, which UiRestyleTests checks literal by literal; the
	// focus ring that sits between them is too long for the same line, so it's interpolated.
	private const string DesktopLinkClass = "rounded-full px-3 py-1.5 text-sm "
		+ $"text-slate-600 hover:bg-accent-200 hover:text-slate-900 {FocusRingClass} dark:text-slate-300 "
		+ "dark:hover:bg-accent-800 dark:hover:text-white";

	private const string MobileLinkClass = "rounded-xl px-3 py-2 text-sm hover:bg-accent-200 dark:hover:bg-accent-800";

	// NavLink adds this on top of the link's resting and hover text colours, which Tailwind orders after
	// text-accent-*, so the active colours are important to win the cascade.
	private const string ActiveLinkClass =
		"bg-accent-200 font-medium text-accent-800! dark:bg-accent-800 dark:text-accent-200!";
}
