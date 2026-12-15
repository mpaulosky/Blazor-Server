// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     Button.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Microsoft.AspNetCore.Components;

namespace UI.Components.Shared;

/// <summary>
///   A button, or a link styled as one when it has an <see cref="Href" />.
/// </summary>
public partial class Button
{
	/// <summary>
	///   The button's visual kind.
	/// </summary>
	[Parameter]
	public ButtonKind Kind { get; set; } = ButtonKind.Primary;

	/// <summary>
	///   Where the button links to. When set, it renders as a link instead of a button.
	/// </summary>
	[Parameter]
	public string? Href { get; set; }

	/// <summary>
	///   The <c>type</c> attribute of the button, when it isn't a link.
	/// </summary>
	[Parameter]
	public string Type { get; set; } = "button";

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

	private string KindClass => Kind switch
	{
		ButtonKind.Primary =>
			"rounded-xl bg-accent-600 px-4 py-2 text-sm font-semibold text-white shadow-sm hover:bg-accent-700 "
				+ "focus-visible:outline-2 focus-visible:outline-offset-2 "
				+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300 motion-safe:transition",
		ButtonKind.Secondary =>
			"rounded-xl border border-accent-300 px-4 py-2 text-sm font-semibold hover:bg-accent-200 "
				+ "focus-visible:outline-2 focus-visible:outline-offset-2 "
				+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300 dark:border-accent-700 "
				+ "dark:hover:bg-accent-800 motion-safe:transition",
		_ => throw new ArgumentOutOfRangeException(nameof(Kind), Kind, "Unknown ButtonKind."),
	};
}
