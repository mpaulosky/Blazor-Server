// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     PreviewHostTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Tests.Integration
// =============================================

using System.Net;
using System.Net.Sockets;
using System.Text.RegularExpressions;

using UI.Components.Features.Authentication;
using UI.Preview;

namespace UI.Tests.Integration.Preview;

public sealed partial class PreviewHostTests : IClassFixture<PreviewHostFixture>
{
	private const string RoleClaimType = "https://blazor-server-template/roles";

	private readonly PreviewHost _host;

	public PreviewHostTests(PreviewHostFixture fixture)
	{
		ArgumentNullException.ThrowIfNull(fixture);

		_host = fixture.Host;
	}

	[GeneratedRegex("<bdi>(.*?)</bdi>", RegexOptions.Singleline)]
	private static partial Regex GreetingPattern();

	[GeneratedRegex("href=\"(authentication/login[^\"]*)\"")]
	private static partial Regex LoginLinkPattern();

	[GeneratedRegex("<link rel=\"stylesheet\" href=\"(css/app[^\"]*)\"")]
	private static partial Regex StylesheetPattern();

	[GeneratedRegex(@"<tr[^>]*>\s*<td[^>]*>(?<type>[^<]*)</td>\s*<td[^>]*>(?<value>[^<]*)</td>\s*</tr>",
		RegexOptions.Singleline)]
	private static partial Regex ClaimRowPattern();

	[Fact]
	public async Task GetAdmin_VisitorFollowsSignIn_SignsInAsAdmin()
	{
		// Arrange
		using HttpClient client = _host.CreateClient();

		// Act
		HttpResponseMessage response =
			await client.GetAsync(new Uri("/admin", UriKind.Relative), TestContext.Current.CancellationToken);
		string html = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		// HttpClient sets RequestMessage, with the URI it sent, on every response it returns.
		response.RequestMessage!.RequestUri!.AbsolutePath.Should().Be("/admin");
		html.Should().Contain("Only an Admin can see this page.");
		Greeting(html).Should().Be("Ada Admin");
	}

	[Fact]
	public async Task GetHome_NoCookie_StaysAVisitor()
	{
		// Arrange
		using HttpClient client = _host.CreateClient();

		// Act
		HttpResponseMessage response =
			await client.GetAsync(new Uri("/", UriKind.Relative), TestContext.Current.CancellationToken);
		string html = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		LoginLinkPattern().Match(html).Groups[1].Value.Should().Be("authentication/login?returnUrl=%2F");
		html.Should().NotContain("Log out");
	}

	[Fact]
	public async Task Login_AsUser_SeesProfileButNotAdmin()
	{
		// Arrange
		using HttpClient client = _host.CreateClient();

		// Act
		HttpResponseMessage profile = await client.GetAsync(
			new Uri("/authentication/login?as=user&returnUrl=%2Fprofile", UriKind.Relative),
			TestContext.Current.CancellationToken);
		HttpResponseMessage admin =
			await client.GetAsync(new Uri("/admin", UriKind.Relative), TestContext.Current.CancellationToken);
		string adminHtml = await admin.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);

		// Assert
		profile.StatusCode.Should().Be(HttpStatusCode.OK);
		// HttpClient sets RequestMessage, with the URI it sent, on every response it returns.
		profile.RequestMessage!.RequestUri!.AbsolutePath.Should().Be("/profile");
		admin.StatusCode.Should().Be(HttpStatusCode.Forbidden);
		adminHtml.Should().Contain("Access denied");
	}

	[Theory]
	[InlineData(null, "Ada Admin", "ada.admin@example.com", true)]
	[InlineData("user", "Uma User", "uma.user@example.com", false)]
	[InlineData("long", "Philippa Wilhelmina Featherstonehaugh-Wolfeschlegelsteinhausenbergerdorff",
		"philippa.wilhelmina.featherstonehaugh-wolfeschlegelsteinhausenbergerdorff@example.com", false)]
	[InlineData("noname", "nadia.noname@example.com", "nadia.noname@example.com", false)]
	public async Task GetProfile_SignedInAs_ShowsThatPersonsClaims(string? signInAs, string greeting, string email,
		bool isAdmin)
	{
		// Arrange
		using HttpClient client = _host.CreateClient();
		string query = signInAs is null ? string.Empty : $"as={signInAs}&";

		// Act
		HttpResponseMessage response = await client.GetAsync(
			new Uri($"/authentication/login?{query}returnUrl=%2Fprofile", UriKind.Relative),
			TestContext.Current.CancellationToken);
		string html = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);
		ILookup<string, string> claims = ClaimRows(html);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		// HttpClient sets RequestMessage, with the URI it sent, on every response it returns.
		response.RequestMessage!.RequestUri!.AbsolutePath.Should().Be("/profile");
		Greeting(html).Should().Be(greeting);
		claims["email"].Should().Equal(email);
		if (isAdmin)
		{
			claims[RoleClaimType].Should().Equal("Admin");
		}
		else
		{
			claims[RoleClaimType].Should().BeEmpty();
		}
	}

	[Theory]
	[InlineData("admin")]
	[InlineData("User")]
	[InlineData("root")]
	[InlineData("user ")]
	public async Task Login_UnknownAs_Returns400AndSignsNobodyIn(string signInAs)
	{
		// Arrange
		using HttpClient client = NoRedirectClient();

		// Act
		HttpResponseMessage login = await client.GetAsync(
			new Uri($"/authentication/login?as={Uri.EscapeDataString(signInAs)}", UriKind.Relative),
			TestContext.Current.CancellationToken);
		HttpResponseMessage profile =
			await client.GetAsync(new Uri("/profile", UriKind.Relative), TestContext.Current.CancellationToken);

		// Assert
		login.StatusCode.Should().Be(HttpStatusCode.BadRequest);
		profile.StatusCode.Should().Be(HttpStatusCode.Found);
		// The status asserted above is 302 Found, which the app always sends with a Location.
		profile.Headers.Location!.OriginalString.Should().StartWith(AuthenticationEndpoints.LoginPath);
	}

	[Theory]
	[InlineData("/profile", "/profile")]
	[InlineData("https://evil.example/", "/")]
	[InlineData("//evil.example", "/")]
	[InlineData(null, "/")]
	public async Task Login_ReturnUrl_RedirectsOnlyToALocalPath(string? returnUrl, string expected)
	{
		// Arrange
		using HttpClient client = NoRedirectClient();

		// Act
		HttpResponseMessage response = await client.GetAsync(
			new Uri($"/authentication/login{ReturnUrlQuery(returnUrl)}", UriKind.Relative),
			TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.Found);
		// The status asserted above is 302 Found, which the app always sends with a Location.
		response.Headers.Location!.OriginalString.Should().Be(expected);
	}

	[Theory]
	[InlineData("/profile", "/profile")]
	[InlineData("https://evil.example/", "/")]
	[InlineData("//evil.example", "/")]
	[InlineData(null, "/")]
	public async Task Logout_ReturnUrl_SignsOutAndRedirectsOnlyToALocalPath(string? returnUrl, string expected)
	{
		// Arrange
		using HttpClient client = NoRedirectClient();
		HttpResponseMessage login = await client.GetAsync(new Uri("/authentication/login?as=user", UriKind.Relative),
			TestContext.Current.CancellationToken);
		login.StatusCode.Should().Be(HttpStatusCode.Found);

		// Act
		HttpResponseMessage logout = await client.PostAsync(
			new Uri($"/authentication/logout{ReturnUrlQuery(returnUrl)}", UriKind.Relative), content: null,
			TestContext.Current.CancellationToken);
		HttpResponseMessage profile =
			await client.GetAsync(new Uri("/profile", UriKind.Relative), TestContext.Current.CancellationToken);

		// Assert
		logout.StatusCode.Should().Be(HttpStatusCode.Found);
		// The status asserted above is 302 Found, which the app always sends with a Location.
		logout.Headers.Location!.OriginalString.Should().Be(expected);
		profile.StatusCode.Should().Be(HttpStatusCode.Found);
		// The status asserted above is 302 Found, which the app always sends with a Location.
		profile.Headers.Location!.OriginalString.Should().StartWith(AuthenticationEndpoints.LoginPath);
	}

	[Theory]
	[InlineData("https://127.0.0.1:5300", "https://127.0.0.1:5300")]
	[InlineData("http://0.0.0.0:5300", "http://0.0.0.0:5300")]
	[InlineData("http://[::]:5300", "http://[::]:5300")]
	[InlineData("http://*:5300", "http://*:5300")]
	[InlineData("http://+:5300", "http://+:5300")]
	[InlineData("http://192.168.1.10:5300", "http://192.168.1.10:5300")]
	[InlineData("http://localhost.example.com:5300", "http://localhost.example.com:5300")]
	[InlineData("http://127.0.0.1:5300;http://0.0.0.0:5301", "http://0.0.0.0:5301")]
	[InlineData("", PreviewHost.UrlsVariable)]
	public void Start_UrlNotLoopbackHttp_IsRefused(string urls, string named)
	{
		// Arrange
		Dictionary<string, string?> environment = new()
		{
			[PreviewHost.EnvironmentVariable] = "Development",
			[PreviewHost.UrlsVariable] = urls,
		};

		// Act
		Action start = () => PreviewHost.Start(environment).Dispose();

		// Assert
		start.Should().Throw<InvalidOperationException>().WithMessage($"*{named}*");
	}

	[Theory]
	[InlineData("Production", "Production")]
	[InlineData("Staging", "Staging")]
	[InlineData(null, "unset")]
	public void Start_EnvironmentNotDevelopment_IsRefused(string? environmentName, string named)
	{
		// Arrange
		Dictionary<string, string?> environment = new()
		{
			[PreviewHost.EnvironmentVariable] = environmentName,
			[PreviewHost.UrlsVariable] = "http://127.0.0.1:0",
		};

		// Act
		Action start = () => PreviewHost.Start(environment).Dispose();

		// Assert
		start.Should().Throw<InvalidOperationException>().WithMessage($"*{named}*");
	}

	[Fact]
	public async Task Start_KestrelEndpointNotLoopback_IsNeverBound()
	{
		// Arrange
		int port = FreeLoopbackPort();
		Dictionary<string, string> settings = new()
		{
			["Kestrel:Endpoints:Network:Url"] = $"http://0.0.0.0:{port}",
		};

		// Act
		await using PreviewHost host = PreviewHost.Start(PreviewHostFixture.ProcessEnvironment, settings);

		// Assert
		using TcpClient probe = new();
		Func<Task> connect = () => probe.ConnectAsync(IPAddress.Loopback, port, TestContext.Current.CancellationToken).AsTask();
		await connect.Should().ThrowAsync<SocketException>();
		host.ClientOptions.BaseAddress.Port.Should().NotBe(port);
	}

	[Theory]
	[InlineData("evil.example")]
	[InlineData("127.0.0.1.nip.io")]
	public async Task Get_HostHeaderNotLoopback_Returns400(string hostHeader)
	{
		// Arrange
		using HttpClient client = NoRedirectClient();
		using HttpRequestMessage request = new(HttpMethod.Get, new Uri("/authentication/login", UriKind.Relative));
		request.Headers.Host = hostHeader;

		// Act
		using HttpResponseMessage response = await client.SendAsync(request, TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
		response.Headers.Contains("Set-Cookie").Should().BeFalse();
	}

	[Fact]
	public async Task RunAsync_EnvironmentNotDevelopment_WritesTheRefusalAndReturns1()
	{
		// Arrange
		Dictionary<string, string?> environment = new()
		{
			[PreviewHost.EnvironmentVariable] = "Production",
			[PreviewHost.UrlsVariable] = "http://127.0.0.1:0",
		};
		await using StringWriter output = new();
		await using StringWriter error = new();

		// Act
		int exitCode = await PreviewHost.RunAsync(environment, output, error, TestContext.Current.CancellationToken);

		// Assert
		exitCode.Should().Be(1);
		output.ToString().Should().BeEmpty();
		error.ToString().Should().Be(
			"preview: The preview signs anyone in, so it runs only in Development; ASPNETCORE_ENVIRONMENT is Production."
			+ Environment.NewLine);
	}

	[Fact]
	public async Task RunAsync_StoppedByItsCaller_WritesItsAddressAndReturns0()
	{
		// Arrange
		await using StringWriter output = new();
		await using StringWriter error = new();
		using CancellationTokenSource stop = new();
		await stop.CancelAsync();

		// Act
		int exitCode = await PreviewHost.RunAsync(PreviewHostFixture.ProcessEnvironment, output, error, stop.Token);

		// Assert
		exitCode.Should().Be(0);
		error.ToString().Should().BeEmpty();
		output.ToString().Should().MatchRegex(@"^preview: serving http://127\.0\.0\.1:[1-9][0-9]*/\r?\n$");
	}

	[Fact]
	public async Task GetStylesheet_FromHomePage_ServesAppCss()
	{
		// Arrange
		using HttpClient client = _host.CreateClient();
		string home = await client.GetStringAsync(new Uri("/", UriKind.Relative), TestContext.Current.CancellationToken);
		string stylesheet = StylesheetPattern().Match(home).Groups[1].Value;

		// Act
		HttpResponseMessage response =
			await client.GetAsync(new Uri($"/{stylesheet}", UriKind.Relative), TestContext.Current.CancellationToken);

		// Assert
		stylesheet.Should().StartWith("css/app");
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		// The static file middleware sets Content-Type on every file it serves with 200 OK.
		response.Content.Headers.ContentType!.MediaType.Should().Be("text/css");
	}

	// The factory's clients follow redirects on a real Kestrel server whatever AllowAutoRedirect says, so a test that
	// reads a redirect uses a plain client on the host's address, with a cookie jar of its own.
	private HttpClient NoRedirectClient()
	{
#pragma warning disable CA2000 // The client disposes the handler.
		HttpClientHandler handler = new()
		{
			AllowAutoRedirect = false,
			CheckCertificateRevocationList = true,
			CookieContainer = new CookieContainer(),
		};
#pragma warning restore CA2000
		return new HttpClient(handler, disposeHandler: true) { BaseAddress = _host.ClientOptions.BaseAddress };
	}

	private static string ReturnUrlQuery(string? returnUrl)
	{
		return returnUrl is null ? string.Empty : $"?returnUrl={Uri.EscapeDataString(returnUrl)}";
	}

	private static string Greeting(string html)
	{
		return WebUtility.HtmlDecode(GreetingPattern().Match(html).Groups[1].Value);
	}

	private static ILookup<string, string> ClaimRows(string html)
	{
		return ClaimRowPattern().Matches(html)
			.ToLookup(row => WebUtility.HtmlDecode(row.Groups["type"].Value.Trim()),
				row => WebUtility.HtmlDecode(row.Groups["value"].Value.Trim()), StringComparer.Ordinal);
	}

	private static int FreeLoopbackPort()
	{
		TcpListener listener = new(IPAddress.Loopback, 0);
		listener.Start();
		int port = ((IPEndPoint)listener.LocalEndpoint).Port;
		listener.Stop();
		return port;
	}
}
