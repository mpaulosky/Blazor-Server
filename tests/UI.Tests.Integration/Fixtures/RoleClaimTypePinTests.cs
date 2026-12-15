// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     RoleClaimTypePinTests.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI.Tests.Integration
// =============================================

using System.Net;

using UI.Components.Features.Authentication;

namespace UI.Tests.Integration.Fixtures;

/// <summary>
///   Runs the tests that change process-wide environment variables on their own, so no other test's host reads
///   them.
/// </summary>
[CollectionDefinition(Name, DisableParallelization = true)]
public sealed class EnvironmentVariableTests
{
	/// <summary>
	///   The collection's name.
	/// </summary>
	public const string Name = "Environment variables";
}

[Collection(EnvironmentVariableTests.Name)]
public sealed class RoleClaimTypePinTests : IAsyncLifetime
{
	private const string RoleClaimTypeVariable = "Auth0__RoleClaimType";

	private const string OtherRoleClaimType = "https://custom/roles";

	private string? _previousRoleClaimType;

	private UiWebApplicationFactory? _factory;

	public ValueTask InitializeAsync()
	{
		_previousRoleClaimType = Environment.GetEnvironmentVariable(RoleClaimTypeVariable);
		Environment.SetEnvironmentVariable(RoleClaimTypeVariable, OtherRoleClaimType);

		// Built after the variable is set, so the host reads it while the Auth0 SDK registers its options.
		_factory = new UiWebApplicationFactory();

		return ValueTask.CompletedTask;
	}

	public async ValueTask DisposeAsync()
	{
		try
		{
			if (_factory is not null)
			{
				await _factory.DisposeAsync();
			}
		}
		finally
		{
			Environment.SetEnvironmentVariable(RoleClaimTypeVariable, _previousRoleClaimType);
		}
	}

	[Fact]
	public async Task GetAdmin_EnvironmentRoleClaimTypeSetToAnotherValue_AdminStillGetsAdminPage()
	{
		// Arrange
		OtherRoleClaimType.Should().NotBe(Auth0Options.DefaultRoleClaimType);
		// xUnit runs InitializeAsync, which sets _factory, before each test.
		using HttpClient client = _factory!.CreateClient();
		client.DefaultRequestHeaders.Add(TestAuthHandler.UserHeaderName, "an-admin");
		client.DefaultRequestHeaders.Add(TestAuthHandler.RoleClaimHeaderName, "Admin");

		// Act
		HttpResponseMessage response =
			await client.GetAsync(new Uri("/admin", UriKind.Relative), TestContext.Current.CancellationToken);
		string html = await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken);

		// Assert
		response.StatusCode.Should().Be(HttpStatusCode.OK);
		html.Should().Contain("Only an Admin can see this page.");
	}
}
