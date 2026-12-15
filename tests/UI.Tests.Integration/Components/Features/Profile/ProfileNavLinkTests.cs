// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     ProfileNavLinkTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Tests.Integration
// =============================================

using System.Net;
using System.Text.RegularExpressions;

using UI.Tests.Integration.Fixtures;

namespace UI.Tests.Integration.Components.Features.Profile;

public partial class ProfileNavLinkTests : IClassFixture<UiWebApplicationFactory>
{
	private readonly UiWebApplicationFactory _factory;

	public ProfileNavLinkTests(UiWebApplicationFactory factory)
	{
		ArgumentNullException.ThrowIfNull(factory);

		_factory = factory;
	}

	[Fact]
	public async Task GetHome_User_NavLinksToProfileOnlyThroughTheGreeting()
	{
		// Arrange
		using HttpClient client = _factory.CreateClient();
		client.DefaultRequestHeaders.Add(TestAuthHandler.UserHeaderName, "a-user");

		// Act
		HttpResponseMessage response =
			await client.GetAsync(new Uri("/", UriKind.Relative), TestContext.Current.CancellationToken);
		string html = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		string nav = NavMarkup(html);
		string[] profileLinks =
		[
			.. AnchorPattern().Matches(nav).Select(match => match.Value)
				.Where(anchor => anchor.Contains("href=\"profile\"", StringComparison.Ordinal)),
		];

		// One greeting in the desktop menu and one in the mobile menu, and no separate Profile link beside them.
		profileLinks.Should().HaveCount(2);
		profileLinks.Should().AllSatisfy(anchor =>
		{
			anchor.Should().Contain("title=\"Profile\"");
			anchor.Should().Contain("Welcome! <bdi>a-user</bdi>");
		});
		AnchorPattern().Matches(nav).Should()
			.NotContain(match => match.Groups["content"].Value.Trim() == "Profile");
	}

	[Fact]
	public async Task GetHome_Visitor_HidesProfileLink()
	{
		// Arrange
		using HttpClient client = _factory.CreateClient();

		// Act
		HttpResponseMessage response =
			await client.GetAsync(new Uri("/", UriKind.Relative), TestContext.Current.CancellationToken);
		string html = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		NavMarkup(html).Should().NotContain("href=\"profile\"");
	}

	// Matches each whole <a ...>...</a> element; the nav's anchors hold no nested <a>, so the lazy match is exact.
	[GeneratedRegex("<a\\b[^>]*>(?<content>.*?)</a>", RegexOptions.Singleline)]
	private static partial Regex AnchorPattern();

	// Home's hero links to "profile" for a Visitor and a User alike (its Log in and Your profile buttons), so these
	// tests look only at the markup before <main>, where the layout renders the nav.
	private static string NavMarkup(string html)
	{
		int mainStart = html.IndexOf("<main", StringComparison.Ordinal);

		return mainStart >= 0 ? html[..mainStart] : throw new InvalidOperationException("No <main> element.");
	}
}
