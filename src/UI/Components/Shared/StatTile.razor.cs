// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     StatTile.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Microsoft.AspNetCore.Components;

namespace UI.Components.Shared;

/// <summary>
///   A labelled value, rendered as a <c>dt</c> and <c>dd</c> pair for use directly inside a <c>dl</c>.
/// </summary>
public partial class StatTile
{
	/// <summary>
	///   The value's label.
	/// </summary>
	[Parameter, EditorRequired]
	public required string Label { get; set; }

	/// <summary>
	///   The value shown.
	/// </summary>
	[Parameter, EditorRequired]
	public required string Value { get; set; }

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
