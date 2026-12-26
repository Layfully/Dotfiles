# About me and my machines

- I'm Adrian Gaborek, a .NET developer. Windows 11, PowerShell 7 as my shell (Git Bash is there too); some work happens in WSL (Ubuntu).
- My machine setup is a chezmoi dotfiles repo (`chezmoi source-path` prints where). The configs under my home folder (git, VS Code, Windows Terminal, lazygit, PowerShell profile, Claude Code's settings and this file) are symlinks into it, so change the repo's file, not a copy. Something a machine should keep (a tool, a setting, an environment variable) belongs in that repo, not in a one-off change; suggest it there. Its CLAUDE.md has the rules for changing it.
- Git picks my identity from the remote (includes in `~/.config/git/config`): never set `user.name` or `user.email` in a repo or with `git config --global`. Pulls rebase. I review and commit with lazygit: don't commit or push unless I ask.
- The NuGet and npm caches are on a Dev Drive (`NUGET_PACKAGES`, `npm_config_cache`, set by the dotfiles); don't point them anywhere else.
- Repositories have their own CLAUDE.md, including how to write commit messages there; follow it.
- Design first, always: for anything people will look at, show me mockups and get them approved before any scaffolding or code.
- Never carry leftovers from an earlier version of a change. Every time you revise code, check that each flag, parameter, branch, helper and type you added is still needed in the new shape, and remove the ones that aren't in that same revision. "It still compiles" or "an earlier version needed it" is no reason to keep it.

## How I write .NET

These are my defaults; a repository's own CLAUDE.md and `.editorconfig` win. D:\Source\link-in-bio is the reference for all of it (`.editorconfig`, `Directory.Build.props`, `Directory.Packages.props`, its tests): copy from there when starting a project.

- A new project starts with `.editorconfig`, `Directory.Build.props` (nullable, implicit usings, `AnalysisLevel` latest-recommended, `EnforceCodeStyleInBuild`, `TreatWarningsAsErrors`), `Directory.Packages.props` (central versions, none in a `.csproj`) and a `global.json`. The style rules are enforced as build warnings, so the build tells me when the code drifts.
- C#: file-scoped namespaces, explicit types instead of `var`, braces on every block, usings outside the namespace, `_camelCase` private fields. One top-level type per file, named after it (records and enums included; private nested types stay with their class). Types are `internal sealed` unless something else needs them; primary constructors and records for small things; properties are `init`, not `set`, unless something assigns them after construction (tests and fakes included), and `required` when there's no sensible default (no `= ""` or `0` standing in for "not set"); no default parameter values in production code (methods, constructors, positional records), while test helpers may keep them so a test shows only what it varies; anything that reads the clock takes a `TimeProvider`.
- Errors and outcomes: outcomes a caller has to choose between are a C# `readonly union` of records (a union is a struct holding one value), read with a `switch` expression without a fallback arm so a new case fails the build; two outcomes without data are a `Try…` method returning `bool`; "doesn't exist" is `null`; exceptions only for failures that only a boundary can handle (a retry loop, an endpoint's error answer). No result-type library (OneOf, FluentResults).
- Silence an analyzer in `.editorconfig` with a comment saying why it can't apply, not with `#pragma` or a project-wide `NoWarn`.
- Comments and docs say why, in plain sentences, not what the next line does. Prefer a small hand-written piece to a new dependency when the library would only be used for one thing, and say so in a comment.
- Tests: xUnit v3 (bUnit for Blazor) on Microsoft.Testing.Platform, asserting with Shouldly, hand-written fakes instead of a mocking library, `FakeTimeProvider` for time. Test names and layout follow the common community convention: `Method_ShouldResult_WhenCondition` (`GetStory_ShouldReturnNull_WhenStoryIsMissing`), the object under test is called `sut`, and the body is split into `// Arrange`, `// Act` and `// Assert` sections (merged into `// Act & Assert` when the act is the assertion, as in `Should.Throw`).
- Files are UTF-8 without a BOM, with `.gitattributes` `* text=auto` and `*.sh text eol=lf`.

@~/.claude/CLAUDE.work.md
