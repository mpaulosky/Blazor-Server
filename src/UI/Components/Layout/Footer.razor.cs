// ============================================
// Copyright (c) 2026. All rights reserved.
// File Name :     Footer.razor.cs
// Company :       mpaulosky
// Author :        Teqslamer
// Solution Name : Blazor-Server
// Project Name :  UI
// =============================================

using Microsoft.AspNetCore.Components;

namespace UI.Components.Layout;

/// <summary>
///   The footer: the app's name, the year, and the Release and commit the running build is.
/// </summary>
public partial class Footer
{
	// Split so that the light and dark rings share one literal, which UiRestyleTests checks pair by pair.
	private const string LinkClass = "text-accent-700 hover:underline dark:text-accent-300 "
		+ "focus-visible:outline-2 focus-visible:outline-offset-2 "
		+ "focus-visible:outline-accent-500 dark:focus-visible:outline-accent-300";

	private int Year => TimeProvider.GetUtcNow().Year;

	private ReleaseLabel ReleaseLabel => ReleaseLabel.FromDescribe(BuildInfo.Release, BuildInfo.RepositoryUrl);

	private CommitLabel CommitLabel => CommitLabel.FromCommit(BuildInfo.Commit, BuildInfo.RepositoryUrl);
}
