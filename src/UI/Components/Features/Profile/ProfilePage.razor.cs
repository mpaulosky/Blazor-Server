// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ProfilePage.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using System.Security.Claims;

using Microsoft.AspNetCore.Components;
using Microsoft.AspNetCore.Components.Authorization;

namespace UI.Components.Features.Profile;

/// <summary>
///   The Profile page, which shows a User their own claims.
/// </summary>
public partial class ProfilePage
{
	[CascadingParameter]
	private Task<AuthenticationState>? AuthenticationStateTask { get; set; }

	private IReadOnlyList<Claim> _claims = [];

	/// <inheritdoc />
	protected override async Task OnInitializedAsync()
	{
		if (AuthenticationStateTask is not null)
		{
			// Stays on the renderer's context, as a bare await would: the rest of the method sets what the page renders.
			AuthenticationState authenticationState = await AuthenticationStateTask.ConfigureAwait(true);
			_claims = [.. authenticationState.User.Claims];
		}
	}
}
