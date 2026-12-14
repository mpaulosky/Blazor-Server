// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewPeople.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Preview
// =============================================

using System.Security.Claims;

using UI.Components.Features.Authentication;

namespace UI.Preview;

// The made-up people the preview signs in, by the sign-in path's "as" value. None of them exists in any Auth0 tenant,
// so a screenshot never shows a real person.
internal static class PreviewPeople
{
	public static IReadOnlyList<Claim>? Find(string? signInAs)
	{
		return signInAs switch
		{
			null => Person("Ada Admin", "ada.admin@example.com", "Admin"),
			"user" => Person("Uma User", "uma.user@example.com"),
			"long" => Person("Philippa Wilhelmina Featherstonehaugh-Wolfeschlegelsteinhausenbergerdorff",
				"philippa.wilhelmina.featherstonehaugh-wolfeschlegelsteinhausenbergerdorff@example.com"),
			"noname" => Person(null, "nadia.noname@example.com"),
			_ => null,
		};
	}

	private static Claim[] Person(string? name, string email, string? role = null)
	{
		List<Claim> claims = [];
		if (name is not null)
		{
			claims.Add(new Claim("name", name));
		}

		claims.Add(new Claim("email", email));
		if (role is not null)
		{
			claims.Add(new Claim(Auth0Options.DefaultRoleClaimType, role));
		}

		return [.. claims];
	}
}
