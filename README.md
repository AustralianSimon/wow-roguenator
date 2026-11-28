# Roguenator

A lightweight World of Warcraft addon for Rogues on **WoW Forever**
(client build 71139, interface `16001`, Lua 5.1). See
[docs/DESIGN.md](docs/DESIGN.md) for the design.

It shows:

- **Combo points** on your current target, in a bar of 5 pips.
- An **energy bar** with a **tick timer** (a spark or strip that sweeps over 2 s).
- **Ability markers** on the energy bar at the cost of the abilities you
  choose. They pulse when the next tick will be enough.
- A **Sap countdown**: seconds until you have enough energy for Sap (or
  any ability you pick), then `READY`.

## Install

Copy (or symlink) the `Roguenator/` folder into
`World of Warcraft/_classic_/Interface/AddOns/` (or wherever your
WoW Forever client keeps its addons), then restart the game.

## Use

- `/rgn` or `/rgn config`: open the settings.
- `/rgn unlock`: drag the frames around. `/rgn lock` when you're done.
- `/rgn reset`: put the frames back in their default positions.

Settings are saved per character.

## Develop

The tick and countdown logic (`TickTracker.lua`, `Countdown.lua`,
`Abilities.lua`) is plain Lua with no WoW API calls. The specs in
`tests/` cover it, plus a smoke test that loads the whole addon against a
mocked client API (`tests/wow_mock.lua`).

```sh
busted tests          # with busted installed
lua tests/run.lua     # without busted: built-in minimal runner
luacheck .            # lint (config in .luacheckrc)
```

Run both from the repository root.

### Continuous integration

`.github/workflows/ci.yml` runs on every pull request and on pushes to
`main`:

- **Lint**: `luacheck .` on Lua 5.1.
- **Tests**: `busted tests` and `lua tests/run.lua` on Lua 5.1.5.
- **Addon structure**: `.github/scripts/check_toc.sh` checks that
  `Roguenator.toc` has `## Interface: 16001`, that every file it lists
  exists and that every `.lua` file is listed.
  `.github/scripts/check_spec_list.sh` checks that `tests/run.lua` lists
  every `*_spec.lua` file.
