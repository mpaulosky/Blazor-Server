// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PageHeader.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Microsoft.AspNetCore.Components;

namespace UI.Components.Shared;

/// <summary>
///   A page's heading, with an optional eyebrow, lead paragraph and actions.
/// </summary>
public partial class PageHeader
{
	/// <summary>
	///   The short label shown above the title.
	/// </summary>
	[Parameter]
	public RenderFragment? Eyebrow { get; set; }

	/// <summary>
	///   The page's title.
	/// </summary>
	[Parameter, EditorRequired]
	public required string Title { get; set; }

	/// <summary>
	///   The paragraph shown below the title.
	/// </summary>
	[Parameter]
	public string? Lead { get; set; }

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
}
