# Contributing to RetroXR

Thanks for helping. Bug reports and pull requests are both welcome. You don't need to ask
before you open a PR: just send it.

Questions and chat go to the **[Discord](https://discord.gg/pgUkRhafca)**. Bugs go to
**[GitHub Issues](https://github.com/RetroXR/RetroXR/issues)**.

## Reporting a bug

The [bug report form](https://github.com/RetroXR/RetroXR/issues/new?template=bug_report.yml)
asks for everything below, and won't submit without a log:

- **Logs.** The form says how to get one on each platform, and so does
  [Reporting a bug](https://retroxr.app/guide/reference/reporting-bugs/). For a crash on a
  Quest, add an `adb bugreport` too. Attachments are public.
- **Platform and version:** Quest model or desktop OS, and the RetroXR version (or commit).
- **What you were running:** the system, the libretro core and the game. Please name the
  game, but don't attach the ROM.
- **Mods:** which mods are installed and enabled.
- What you did, what you expected and what happened.

## Pull requests

- **Rebase onto `master` before you submit, and keep merge commits out of the branch.**
  PRs are always rebase-merged so history stays linear.
- **Squash your commits** into one commit per feature or fix before you submit. This is
  strongly recommended: a few focused commits are much easier to review than dozens of
  work-in-progress ones.
- **Add test cases** for the fix or feature (`RetroXR/Tests/`; see
  [docs/dev/testing.md](docs/dev/testing.md)). Break the code once to check that your new
  case fails.
- **Show anything visual.** If the change affects how something looks, attach a screenshot,
  or a short video for motion. A headless test can't show how it looks.
- **Update the docs** for the area you touched. Each topic has its own file in
  `docs/dev/`, and [CLAUDE.md](CLAUDE.md) indexes them. Read the matching doc before you
  start, too: most areas have traps written down there.
- **Keep the description brief:** a few sentences on what changed, why, and how you tested
  it.

## Building

See [docs/dev/building.md](docs/dev/building.md) and [docs/dev/extensions.md](docs/dev/extensions.md).
In short: `git submodule update --init --recursive`, then `python Tools/build.py <platform>`.
Use RetroXR's own Godot 4.8 editor build, not a stock one. CLAUDE.md explains why.

## AI-assisted contributions

These are welcome. Point your agent at [CLAUDE.md](CLAUDE.md) and the `docs/dev/` pages it
links. You are still responsible for the change: test it, and keep the PR description short
and in plain words.

## License

RetroXR is GPL-3.0 ([LICENSE](LICENSE)) with an additional permission to link Meta's
proprietary SDKs ([LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md)). By submitting a
contribution, you agree to license it under GPL-3.0 with that same additional permission,
so it can ship in every build.
