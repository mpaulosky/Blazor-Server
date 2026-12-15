// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     AdminPage.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using System.Security.Claims;

using Microsoft.AspNetCore.Components;
using Microsoft.AspNetCore.Components.Authorization;

namespace UI.Components.Features.Admin;

/// <summary>
///   The Admin page, which only an Admin can see.
/// </summary>
public partial class AdminPage
{
	[CascadingParameter]
	private Task<AuthenticationState>? AuthenticationStateTask { get; set; }

	private IReadOnlyList<string> _roles = [];

	/// <inheritdoc />
	protected override async Task OnInitializedAsync()
	{
		if (AuthenticationStateTask is not null)
		{
			// Stays on the renderer's context, as a bare await would: the rest of the method sets what the page renders.
			AuthenticationState authenticationState = await AuthenticationStateTask.ConfigureAwait(true);
			_roles = [.. authenticationState.User.Claims
				.Where(claim => claim.Type == ClaimTypes.Role)
				.Select(claim => claim.Value)];
		}
	}
}
