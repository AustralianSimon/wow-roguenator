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

### Requirements

- A **WoW Forever** client (interface `16001`). The vanilla 1.12 client
  and Retail are not supported.
- A Rogue character. On other classes the addon loads but does nothing.

### 1. Find your AddOns folder

Addons live in the `Interface/AddOns/` folder inside your WoW Forever
game folder, next to the game executable. For a Classic-style client
that's usually:

```
<WoW Forever folder>/_classic_/Interface/AddOns/
```

If your client doesn't have a `_classic_` subfolder, use
`<WoW Forever folder>/Interface/AddOns/`. If `Interface/` or `AddOns/`
doesn't exist yet, create it (start the game once first if you can).

### 2a. Install from a ZIP download

1. On the [GitHub page](https://github.com/AustralianSimon/wow-roguenator),
   click **Code → Download ZIP** (or download a release, if there is one).
2. Extract the ZIP. You get a folder called `wow-roguenator-main/`.
3. Copy the **`Roguenator/`** folder from inside it (the one that holds
   `Roguenator.toc`) into your `AddOns/` folder.

The result must look like this:

```
Interface/AddOns/Roguenator/Roguenator.toc
Interface/AddOns/Roguenator/Core.lua
...
```

Don't copy the whole `wow-roguenator-main/` folder: the game only finds
the addon if `Roguenator.toc` sits directly in `AddOns/Roguenator/`.

### 2b. Install with git (easy to update)

Clone the repository anywhere and link the addon folder into `AddOns/`.

Windows (Command Prompt; a junction needs no admin rights):

```bat
git clone https://github.com/AustralianSimon/wow-roguenator.git
mklink /J "C:\path\to\WoW Forever\_classic_\Interface\AddOns\Roguenator" "%CD%\wow-roguenator\Roguenator"
```

macOS / Linux:

```sh
git clone https://github.com/AustralianSimon/wow-roguenator.git
ln -s "$PWD/wow-roguenator/Roguenator" "/path/to/WoW Forever/_classic_/Interface/AddOns/Roguenator"
```

### 3. Enable it in game

1. Restart the game completely (a `/reload` doesn't pick up new addons).
2. On the character select screen, click **AddOns** and make sure
   **Roguenator** is ticked.
3. If it's listed as *out of date*, tick **Load out of date AddOns**.
4. Log in on your Rogue. The combo bar, energy bar and Sap countdown
   appear; type `/rgn` to open the settings.

### Update

- ZIP install: delete `AddOns/Roguenator/` and repeat step 2a. Your
  settings are kept (they're stored in the `WTF/` folder, not the addon
  folder).
- git install: run `git pull` in the cloned folder, then restart the game
  or `/reload`.

### Uninstall

Delete `AddOns/Roguenator/` (or the link). To remove the saved settings
too, delete `Roguenator.lua` from
`WTF/Account/<account>/<realm>/<character>/SavedVariables/`.

### Troubleshooting

- **Not in the AddOns list:** check the folder layout above. The usual
  mistake is a nested folder such as
  `AddOns/wow-roguenator-main/Roguenator/` or
  `AddOns/Roguenator/Roguenator/`.
- **`/rgn` does nothing:** the addon didn't load. Check that it's enabled
  on the character select screen, and look for a Lua error (enable them
  with `/console scriptErrors 1`).
- **Frames are off screen:** type `/rgn reset`.
- **Combo points don't light up:** type `/rgn debug` with a target that
  has points and include the output in your bug report. It shows what
  the game reports, whether the bar is shown, and any errors.
- **Hidden behind another UI addon (EllesmereUI, ElvUI...):** set
  *Frame strata* to *High* on the General tab, or move the frames with
  `/rgn unlock`.

## Use

- `/rgn` or `/rgn config`: open the settings window. It's also listed
  under the game's AddOns options, with a button that opens the same window.
- `/rgn markers`: open the settings on the **Ability markers** tab, where
  you tick the abilities to mark on the energy bar.
- `/rgn unlock`: drag the frames around. `/rgn lock` when you're done.
- `/rgn reset`: put the frames back in their default positions.
- `/rgn debug`: print combo point diagnostics for bug reports.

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
