// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     AccessDeniedPage.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Microsoft.AspNetCore.Components;

namespace UI.Components.Features.Authentication;

/// <summary>
///   The page a User without the needed role lands on, answered with a 403.
/// </summary>
public partial class AccessDeniedPage
{
	[CascadingParameter]
	private HttpContext? HttpContext { get; set; }

	/// <inheritdoc />
	protected override void OnInitialized()
	{
		if (HttpContext is not null)
		{
			HttpContext.Response.StatusCode = StatusCodes.Status403Forbidden;
		}
	}
}
