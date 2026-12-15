// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ErrorPage.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using System.Diagnostics;

using Microsoft.AspNetCore.Components;

namespace UI.Components.Pages;

/// <summary>
///   The app-wide Error page, shown when a request fails unexpectedly.
/// </summary>
public partial class ErrorPage
{
	[CascadingParameter]
	private HttpContext? HttpContext { get; set; }

	private string? RequestId { get; set; }

	private bool ShowRequestId => !string.IsNullOrEmpty(RequestId);

	/// <inheritdoc />
	protected override void OnInitialized()
	{
		RequestId = Activity.Current?.Id ?? HttpContext?.TraceIdentifier;
	}
}
