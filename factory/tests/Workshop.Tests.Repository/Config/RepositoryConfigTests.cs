// =============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     RepositoryConfigTests.cs
// Company :       mpaulosky
// Author :        mpaulosky
// Solution Name : Workshop
// Project Name :  Workshop.Tests.Repository
// =============================================

using System.Diagnostics;
using System.Text.Json;

using Workshop.Config;
using Workshop.Costs;
using Workshop.Gates;

namespace Workshop.Tests.Repository.Config;

// This repository's own config files, factory/config.json and the tool manifest: what they must say here, which another
// repository running the Workshop sets for itself.
public sealed class RepositoryConfigTests
{
	// A pattern that matches no file protects nothing, which a typo or a moved folder would do silently. A pattern that
	// starts with **/ guards files a job might add anywhere, so it needn't match one yet.
	[Fact]
	public void Load_TheRepositorysConfig_EveryProtectedAndHumanPathMatchesAFile()
	{
		// Arrange
		string root = RepositoryRoot.Find();
		string[] files = TrackedFiles(root);

		// Act
		WorkshopConfig config = WorkshopConfig.Load(Path.Combine(root, "factory", "config.json")).Value!;

		// Assert
		foreach (string pattern in config.ProtectedPaths.Concat(config.HumanPaths).Where(pattern => !pattern.StartsWith("**/", StringComparison.Ordinal)))
		{
			ProtectedPaths.Touched([pattern], files).Should().NotBeEmpty($"{pattern} should match a file");
		}
	}

	// The files checks.sh sees: tracked or new, never ignored, so build output never stands in for a tracked file that's gone.
	private static string[] TrackedFiles(string root)
	{
		ProcessStartInfo start = new("git", ["ls-files", "-z", "--cached", "--others", "--exclude-standard"])
		{
			WorkingDirectory = root,
			RedirectStandardOutput = true,
		};
		using Process git = Process.Start(start) ?? throw new InvalidOperationException("git didn't start.");
		string output = git.StandardOutput.ReadToEnd();
		git.WaitForExit();
		git.ExitCode.Should().Be(0, "git ls-files lists the tracked files");
		return output.Split('\0', StringSplitOptions.RemoveEmptyEntries);
	}

	[Fact]
	public void Load_TheRepositorysConfig_IsValid()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		Outcome<WorkshopConfig> outcome = WorkshopConfig.Load(path);

		// Assert
		outcome.ErrorCode.Should().BeNull();
	}

	// A manual-run issue is a person's to start with /workshop manual. Excluding its label keeps /workshop run from
	// claiming it when it also carries the queue label, which would send the builder at protected paths.
	[Fact]
	public void Load_TheRepositorysConfig_KeepsManualRunIssuesOutOfTheQueue()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		Outcome<WorkshopConfig> outcome = WorkshopConfig.Load(path);

		// Assert
		outcome.Value!.Labels.ExcludedLabels.Should().Contain("manual-run");
	}

	// /workshop retro over jobs #496 to #531 raised the limit from 1 to 3 (mpaulosky/Blazor-Server#537). Changing it
	// is a retro's decision, not a config edit.
	[Fact]
	public void Load_TheRepositorysConfig_AllowsThreeJobsAtOnce()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		Outcome<WorkshopConfig> outcome = WorkshopConfig.Load(path);

		// Assert
		outcome.Value!.Concurrency.Should().Be(4);
	}

	// The line rule was off from #501 until #531. It judges only the lines a branch adds, so lines already on main
	// pass until a branch edits them. A different width is a decision, not a config edit.
	[Fact]
	public void Load_TheRepositorysConfig_LimitsAddedLinesTo120Columns()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		Outcome<WorkshopConfig> outcome = WorkshopConfig.Load(path);

		// Assert
		outcome.Value!.GateRules.MaxLineWidth.Should().Be(120);
	}

	// factory/docs/workshop.md: low-risk test-fix and refactor jobs write their spec on Sonnet, every other job on Opus.
	[Fact]
	public void Load_TheRepositorysConfig_RoutesLowRiskTestFixAndRefactorSpecsToSonnet()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		Outcome<WorkshopConfig> outcome = WorkshopConfig.Load(path);

		// Assert
		outcome.Value!.Routing.Spec.Should().BeEquivalentTo(new SpecRouting(
			"opus",
			[new SpecOverride("test-fix", "low", "sonnet"), new SpecOverride("refactor", "low", "sonnet")]));
	}

	// The preview host (mpaulosky/Blazor-Server#497) runs the app with fake sign-in, so shoot.cs and the UX review see
	// its pages in two Palettes. Its code is held to the Gate's test-first and coverage rules like src/.
	[Fact]
	public void Load_TheRepositorysConfig_PreviewsTheUiInBlueAndRose()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		WorkshopConfig config = WorkshopConfig.Load(path).Value!;

		// Assert
		config.Browser.Preview.Should().Be(new PreviewSettings("preview/UI.Preview", "src/UI/", "src/UI/Components/Features/"));
		config.Browser.Preview!.AlertPages.Should().BeEmpty();
		config.Browser.Palettes.Should().Equal("blue", "rose");
		config.GateRules.Code.Should().Contain(["preview/", "src/"]);
	}

	// The preview host signs anyone in as Admin, so a change to its Development-only or loopback guards, or to the tests
	// that pin them, is a person's decision. The guard tests include PreviewTests.cs, which keeps the preview host from
	// being packed or published; the other Architecture tests stay with the builder (mpaulosky/Blazor-Server#511).
	[Fact]
	public void Load_TheRepositorysConfig_SendsThePreviewHostAndItsGuardTestsToAPerson()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");
		string[] paths =
		[
			"preview/UI.Preview/PreviewHost.cs",
			"preview/UI.Preview/PreviewSignInStartupFilter.cs",
			"preview/UI.Preview/UI.Preview.csproj",
			"tests/UI.Tests.Integration/Preview/PreviewHostTests.cs",
			"tests/UI.Tests.Integration/Preview/PreviewHostFixture.cs",
			"tests/Architecture.Tests/PreviewTests.cs",
			"tests/Architecture.Tests/UiTests.cs",
		];

		// Act
		WorkshopConfig config = WorkshopConfig.Load(path).Value!;
		IReadOnlyList<string> touched = ProtectedPaths.Touched(config.HumanPaths, paths);

		// Assert
		config.HumanPaths.Should().Contain(
			["preview/**", "tests/UI.Tests.Integration/Preview/**", "tests/Architecture.Tests/PreviewTests.cs"]);
		touched.Should().Equal(
			"preview/UI.Preview/PreviewHost.cs",
			"preview/UI.Preview/PreviewSignInStartupFilter.cs",
			"preview/UI.Preview/UI.Preview.csproj",
			"tests/UI.Tests.Integration/Preview/PreviewHostTests.cs",
			"tests/UI.Tests.Integration/Preview/PreviewHostFixture.cs",
			"tests/Architecture.Tests/PreviewTests.cs");
	}

	// A Job that swapped or added a .NET tool manifest could swap the coverage tool the Gate reads, so every manifest is
	// a person's to change: the one in .config/, and one at the root or in any folder (mpaulosky/Blazor-Server#516).
	[Theory]
	[InlineData(".config/dotnet-tools.json")]
	[InlineData("dotnet-tools.json")]
	[InlineData("src/UI/dotnet-tools.json")]
	public void Load_TheRepositorysConfig_ProtectsEveryDotnetToolManifest(string manifest)
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		WorkshopConfig config = WorkshopConfig.Load(path).Value!;
		IReadOnlyList<string> touched = ProtectedPaths.Touched(config.ProtectedPaths, [manifest]);

		// Assert
		touched.Should().Equal(manifest);
	}

	// checks.sh runs its merged coverage step, which the Gate's coverage rule reads, only when the tool manifest lists
	// ReportGenerator, and then calls it as `dotnet tool run reportgenerator`. Without it every job that changes code
	// fails with Gate.NoCoverage (mpaulosky/Blazor-Server#516).
	[Fact]
	public void ToolManifest_TheRepositorysManifest_ListsReportGeneratorWithItsCommand()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), ".config", "dotnet-tools.json");
		File.Exists(path).Should().BeTrue("the tool manifest lists ReportGenerator");

		// Act
		using JsonDocument manifest = JsonDocument.Parse(File.ReadAllText(path));

		// Assert
		manifest.RootElement.GetProperty("tools").TryGetProperty("dotnet-reportgenerator-globaltool", out JsonElement tool)
			.Should().BeTrue("the manifest lists dotnet-reportgenerator-globaltool");
		tool.GetProperty("commands").EnumerateArray().Select(command => command.GetString()).Should().Equal("reportgenerator");
	}

	// A hung slow tier should fail its step within minutes: #677's Merge Gate ran about 20 minutes, until a person
	// stopped it by hand, without the 1800-second default firing, while the slowest slow-tier run seen took about 25 s.
	// WorkshopConfig doesn't model `checks`, so this reads the JSON itself. Changing the limit is a decision, not a
	// config edit (mpaulosky/Blazor-Server#679).
	[Fact]
	public void Config_TheRepositorysConfig_StopsASlowTestProjectAfterTenMinutes()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		using JsonDocument config = JsonDocument.Parse(File.ReadAllText(path));

		// Assert
		JsonElement timeout = default;
		bool found = config.RootElement.TryGetProperty("checks", out JsonElement checks)
			&& checks.TryGetProperty("slowTestTimeoutSeconds", out timeout);
		found.Should().BeTrue("factory/config.json sets checks.slowTestTimeoutSeconds");
		timeout.ValueKind.Should().Be(JsonValueKind.Number, "checks.slowTestTimeoutSeconds is a JSON number");
		timeout.GetDecimal().Should().Be(600m, "checks.slowTestTimeoutSeconds stops a slow test project after 600 s");
	}

	[Fact]
	public void Load_TheRepositorysConfig_HasAPriceForEveryModelTheAgentsUse()
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		PriceList prices = PriceList.Load(path).Value!;

		// Assert
		string[] models =
		[
			"claude-fable-5-2",
			"claude-opus-5-5",
			"claude-opus-5-6",
			"claude-sonnet-5-5",
			"claude-sonnet-5-6",
			"claude-haiku-5-5",
		];
		models.Should().AllSatisfy(model => prices.CostOf(new TokenUsage(model, 1, 1, 1, 1, 1)).Should().BePositive());
	}

	// A model without a price counts as $0, so a Job's cost comes out too low (mpaulosky/Blazor-Server#696). Each kind of
	// token is priced on its own, so two wrong prices can't cancel out, and the one tier keeps a prompt's size from
	// changing the price. The prices are Anthropic's, in US dollars per million tokens.
	[Theory]
	[MemberData(nameof(Opus56AndSonnet56Prices))]
	public void Load_TheRepositorysConfig_PricesOpus56AndSonnet56(
		string model, decimal input, decimal output, decimal cacheWrite5m, decimal cacheWrite1h, decimal cacheRead)
	{
		// Arrange
		const long million = 1_000_000;
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");

		// Act
		PriceList prices = PriceList.Load(path).Value!;

		// Assert
		prices.CostOf(new TokenUsage(model, million, 0, 0, 0, 0)).Should().Be(input, "that's the input price");
		prices.CostOf(new TokenUsage(model, 0, million, 0, 0, 0)).Should().Be(output, "that's the output price");
		prices.CostOf(new TokenUsage(model, 0, 0, million, 0, 0)).Should().Be(cacheWrite5m, "that's the 5m write price");
		prices.CostOf(new TokenUsage(model, 0, 0, 0, million, 0)).Should().Be(cacheWrite1h, "that's the 1h write price");
		prices.CostOf(new TokenUsage(model, 0, 0, 0, 0, million)).Should().Be(cacheRead, "that's the cache read price");
		ReadTiers(path, model).Should().ContainSingle("a prompt of any size has the same price");
	}

	/// <summary>Each 5.6 model with its input, output, 5m cache write, 1h cache write and cache read price.</summary>
	public static TheoryData<string, decimal, decimal, decimal, decimal, decimal> Opus56AndSonnet56Prices => new()
	{
		{ "claude-opus-5-6", 4m, 20m, 5m, 8m, 0.20m },
		{ "claude-sonnet-5-6", 2m, 10m, 2.50m, 4m, 0.10m },
	};

	// A new model's price is an entry of its own: the earlier models keep theirs, so a Job that ran on one is still
	// priced right. This reads the JSON itself, since PriceList doesn't show its tiers.
	[Theory]
	[MemberData(nameof(EarlierModelsTiers))]
	public void Config_TheRepositorysConfig_KeepsTheEarlierModelsPrices(
		string model, int tierCount, int tierIndex, int? maxPromptTokens, decimal[] expected)
	{
		// Arrange
		string path = Path.Combine(RepositoryRoot.Find(), "factory", "config.json");
		string[] names = ["input", "output", "cacheWrite5m", "cacheWrite1h", "cacheRead"];

		// Act
		JsonElement[] tiers = ReadTiers(path, model);

		// Assert
		tiers.Should().HaveCount(tierCount, $"{model} keeps its tiers");
		JsonElement tier = tiers[tierIndex];
		bool hasMax = tier.TryGetProperty("maxPromptTokens", out JsonElement max);
		hasMax.Should().Be(maxPromptTokens is not null, "only a tier before the last has maxPromptTokens");
		(hasMax ? max.GetInt32() : (int?)null).Should().Be(maxPromptTokens);
		names.Select(name => tier.GetProperty(name).GetDecimal()).Should().Equal(expected);
	}

	/// <summary>
	///   Each tier of the earlier models: how many tiers the model has, the tier's index, its maxPromptTokens, and its
	///   input, output, 5m cache write, 1h cache write and cache read price.
	/// </summary>
	public static TheoryData<string, int, int, int?, decimal[]> EarlierModelsTiers => new()
	{
		{ "claude-fable-5-2", 1, 0, null, [8m, 40m, 10m, 16m, 0.20m] },
		{ "claude-opus-5-5", 1, 0, null, [4m, 20m, 5m, 8m, 0.20m] },
		{ "claude-sonnet-5-5", 1, 0, null, [2m, 10m, 2.50m, 4m, 0.10m] },
		{ "claude-haiku-5-5", 2, 0, 100_000, [0.10m, 0.50m, 0.125m, 0.20m, 0.01m] },
		{ "claude-haiku-5-5", 2, 1, null, [0.50m, 2.50m, 0.625m, 1m, 0.05m] },
	};

	// The model's tiers as the config file lists them, or none when it has no entry for the model.
	private static JsonElement[] ReadTiers(string path, string model)
	{
		using JsonDocument config = JsonDocument.Parse(File.ReadAllText(path));
		return config.RootElement.GetProperty("prices").TryGetProperty(model, out JsonElement tiers)
			? [.. tiers.EnumerateArray().Select(tier => tier.Clone())]
			: [];
	}
}
