// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     Card.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Microsoft.AspNetCore.Components;

namespace UI.Components.Shared;

/// <summary>
///   A bordered surface that groups a page's content, with an optional title and actions.
/// </summary>
public partial class Card
{
	/// <summary>
	///   The card's visual size.
	/// </summary>
	[Parameter]
	public CardSize Size { get; set; } = CardSize.Section;

	/// <summary>
	///   The card's heading.
	/// </summary>
	[Parameter]
	public RenderFragment? Title { get; set; }

	/// <summary>
	///   Controls shown beside the heading.
	/// </summary>
	[Parameter]
	public RenderFragment? Actions { get; set; }

	/// <summary>
	///   The content shown inside the component.
	/// </summary>
	[Parameter]
	public RenderFragment? ChildContent { get; set; }

	/// <summary>
	///   Extra classes, added after the component's own.
	/// </summary>
	[Parameter]
	public string? Class { get; set; }

	/// <summary>
	///   Attributes the component doesn't declare, passed on to its root element.
	/// </summary>
	[Parameter(CaptureUnmatchedValues = true)]
	public IReadOnlyDictionary<string, object>? AdditionalAttributes { get; set; }

	private string SizeClass => Size switch
	{
		CardSize.Hero =>
			"grid gap-8 rounded-[2rem] border border-accent-200 bg-white/80 p-8 shadow-xl shadow-slate-900/5 "
				+ "lg:p-10 dark:border-accent-800 dark:bg-accent-900/70 dark:shadow-black/30",
		CardSize.Section =>
			"rounded-3xl border border-accent-200 bg-white/80 p-6 shadow-sm dark:border-accent-800 "
				+ "dark:bg-accent-900/70",
		_ => throw new ArgumentOutOfRangeException(nameof(Size), Size, "Unknown CardSize."),
	};
}
