# Roguenator — Rough Design

Status: **revision 3, MVP build started** (task #9). The first build of
§2.1–§2.4 and the settings menu is in `Roguenator/`. Where it differs
from this document, the difference is noted in place ("Build note").
The §7 checks still have to be done in game.

Revision 3 (2026-11-28) follows the architecture review: WoW Forever runs
a **modern Classic-style client** (build 71139, interface `16001`,
Lua 5.1), not the vanilla 1.12 client revision 2 assumed. The API
choices, triggers, settings menu and code layout below are updated to
match. Section 7 lists what still has to be checked in game.

Revision 2 took in the answers from the first review (2026-11-28):
target server **WoW Forever**, a **Sap countdown**, an **energy bar with
user-chosen ability markers** plus a **settings menu**, and a look styled
after **Ellesmere's UI**. See §6 for what was decided and what's still open.

## 1. Goal

Roguenator is a lightweight World of Warcraft addon for Rogues. It gives
two pieces of information that the default UI shows badly or not at all:

1. **Combo points on the current target**, in a separate bar (not on the
   target frame).
2. **Time until the next energy tick.**

### Target game version: WoW Forever

The addon targets the **WoW Forever** server. Both features rely on
Classic-style mechanics, which this server has:

- Energy arrives in **ticks every 2 s**.
- Combo points are **stored on the target** and are lost when you switch
  targets.

**Client (confirmed in review, task #7):** `GetBuildInfo()` returns
`1.60.1 | 71139 | Nov 24 2026 | 16001 | Lua 5.1`. That is a modern
Classic-style client:

- TOC: `## Interface: 16001`.
- Lua 5.1: `#`, `select`, `...` and handler arguments all work.
- Modern APIs such as `UnitPower`, `C_Timer` and `BackdropTemplate` are
  expected to be there. `C_Spell` and `Settings` probably are too, but we
  feature-detect them (§5) because `1.60.1` is not a standard Blizzard
  version.

The vanilla 1.12 client (interface `11200`, Lua 5.0) and Retail are
**out of scope**.

## 2. Features

### 2.1 Combo point bar (MVP)

- A movable frame of 5 pips (one per combo point), separate from the
  target frame.
- Pips light up for the points you have on the **current target**
  (`GetComboPoints("player", "target")`).
- Dimmed/empty state when you have no target or the target is friendly or
  dead; you can also choose to hide the bar then.
- Optional colour ramp (e.g. yellow → orange → red at 5) so "ready to
  finish" can be read at a glance.

**Update triggers:**

- `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT` for `player` with
  powerType `"COMBO_POINTS"`.
- `PLAYER_TARGET_CHANGED`.
- `PLAYER_ENTERING_WORLD` for the starting state.
- `PLAYER_COMBO_POINTS` as well, if it still fires on this build
  (registering it is harmless if it doesn't).

The combo point count comes from the helper in `Core.lua` (§5), which
uses `GetComboPoints("player", "target")` or
`UnitPower("player", Enum.PowerType.ComboPoints)`, whichever exists and
matches the "stored on the target" behaviour. No polling fallback unless
testing shows the events are unreliable.

### 2.2 Energy tick timer (MVP)

- A thin bar or spark that sweeps across 2.0 s and resets on each tick,
  with an optional numeric countdown (`1.3`).
- Shown next to, or as part of, an energy bar that shows current/max
  energy.

**How we detect a tick.** The client has no "tick" event, so we work it
out:

1. Listen to `UNIT_POWER_FREQUENT` for `player` (powerType `"ENERGY"`)
   and read `UnitPower("player", Enum.PowerType.Energy)`. If `Enum` or
   `Enum.PowerType` is missing, use `UnitPower("player", 3)`.
2. If energy **went up**, and the increase matches the expected tick
   (≈20, or ≈40 under Adrenaline Rush), or energy just reached max, record
   `lastTick = GetTime()`.
3. The next tick is `lastTick + 2.0`. Between observed ticks we keep
   advancing in 2.0 s steps (`lastTick + 2.0 * n`). This keeps the timer
   right when energy is **full**: the server keeps ticking, but we can't see
   those ticks.
4. Ignore increases that aren't ticks: Thistle Tea, Relentless Strikes,
   Combat Potency (TBC), and energy refunds. We filter by amount and/or by
   requiring the increase to land within ~0.15 s of a predicted tick once we
   are in sync.
5. Re-sync on `PLAYER_ENTERING_WORLD`, after loading screens, and after any
   observed tick that drifts too far from the prediction.

The edge cases (spending and gaining energy in the same frame, a tick
landing exactly on max) are the riskiest part of the addon. We should
prototype this early and keep the logic in a pure Lua module that can be
unit-tested.

The tick logic assumes **2.0 s / 20 energy** per tick. This is still to
be confirmed in game on WoW Forever (§7).

### 2.3 Sap countdown (MVP)

What you asked for: **how long until I have enough energy to Sap.**

- A number (and optional fill bar) showing seconds until energy ≥ Sap
  cost. It shows **"READY"** (highlighted) once you have enough.
- Because energy only arrives in ticks, the countdown is exact:

  ```
  needed  = sapCost - currentEnergy             (≤ 0 → READY)
  ticks   = ceil(needed / energyPerTick)        (20 by default)
  seconds = timeToNextTick + (ticks - 1) * 2.0
  ```

- Until the first tick has been seen (right after login, or while energy
  stays full), the tick phase is unknown. The countdown then shows a
  worst-case estimate with a `~` prefix (build note).
- Sap cost defaults to **65** and can be changed in settings (in case of
  talents, gear or server changes). The actual cost is read from the
  spell power cost API (see Abilities below), so a user override is only
  needed if that API is missing or wrong.
- By default it shows **only while stealthed or out of combat**, which is
  when Sap matters. You can make it always visible.
- **Generalised:** the countdown can follow any ability, not only Sap
  (for example Cheap Shot, Ambush or Eviscerate). Sap is the default.
  Later we can show more than one countdown.

**Abilities and costs (`Abilities.lua`).** Costs are looked up in this
order:

1. **User override** from settings, if set.
2. **Spell power cost API:** `C_Spell.GetSpellPowerCost(spellID)` if
   it exists, otherwise `GetSpellPowerCost(spellID)`. Take the entry
   whose type is energy. Look the cost up again on
   `SPELLS_CHANGED` (and `CHARACTER_POINTS_CHANGED` / `PLAYER_TALENT_UPDATE`,
   whichever fires on this build) so talents are reflected.
3. **Static table** of default rogue costs, used only if neither API
   returns a value.

No tooltip scanning.

### 2.4 Energy bar with chosen ability markers (MVP)

- A horizontal energy bar (current / max) with the **tick spark** from 2.2
  moving along it, or drawn as a thin strip underneath.
- **Ability markers:** thin vertical lines at the energy cost of each
  ability you pick, with an optional short label (`SS`, `Evis`, `Sap`…).
- A marker lights up when you have enough energy, and pulses gently when
  the **next tick** will get you there (idea B from the first draft).
- You choose the abilities in the settings menu (§4.1). We ship a cost
  table for every rogue ability, and you can override any cost.

## 3. Other ideas (for discussion)

Ordered roughly by how useful they are vs. how much work they take:

| # | Idea | Why it helps |
|---|------|--------------|
| A | **Energy bar with ability-cost markers** (e.g. lines at 35/40/45/60) | Shows at a glance whether the next tick lets you cast Sinister Strike or Eviscerate. Pairs naturally with the tick timer. |
| B | **"Next tick will be enough" highlight** | Tints the tick timer when the coming tick takes you over a chosen threshold. Helps with energy pooling. |
| C | **Slice and Dice timer** | The most important buff to track in Classic. A small bar under the combo pips. |
| D | **Target debuff timers** (Rupture, Garrote, Expose Armor) | Keeps finishers rolling without a full aura addon. |
| E | **Combo points on the previous target** | In Classic, points stay on the old target. If you swap back, they're still there. Show a faint "3 on <name>" hint. |
| F | **5-CP alert** | Optional sound and/or pulse on the pips at max points. |
| G | **Stealth / Vanish / Kick / Evasion cooldown icons** | A compact strip of the key rogue cooldowns. |
| H | **Poison reminder** | Warns when weapon poisons are missing or about to expire, out of combat. |
| I | **Riposte / Surprise-Attack-style "usable now" proc icon** | Easy to miss in the default UI. |

**Decision (review 1):** A and B are now part of the MVP as §2.4. The
others are **not in the first release**. Suggested next steps after the
MVP: C and E, which are cheap and very rogue-specific, then the rest. Each
new feature gets its own toggle in settings.

## 4. UI / configuration

- One parent frame that holds the combo bar, energy bar, tick timer and
  Sap countdown. Each element can be toggled, and they can be moved
  separately when unlocked (a grid snap helps line them up).
- `/roguenator` (alias `/rgn`): `config` opens the settings menu.
  `lock`, `unlock` and `reset` are shortcuts.
- Settings saved per character in `RoguenatorDB`
  (`## SavedVariablesPerCharacter`).
- Fade out of combat when you have no target (optional).
- Only loads on Rogues. On other classes it unregisters its events and
  stays dormant.

### 4.1 Settings menu

**Recommendation:** register the addon in the game's own options window,
and draw our own Ellesmere-styled content inside it.

- If the native Settings API exists (`Settings` and
  `Settings.RegisterCanvasLayoutCategory`), create one canvas frame,
  register it with `Settings.RegisterCanvasLayoutCategory(frame,
  "Roguenator")` and `Settings.RegisterAddOnCategory(category)`. The addon
  then shows up under the game's AddOns options.
- On that canvas we lay out our own content in the §4.2 style (dark
  panel, flat accents, our tab strip). We **reuse the stock widget
  templates** (`UICheckButtonTemplate`, the stock slider and dropdown
  templates, `ScrollBox` for the ability checklist, `InputBoxTemplate`
  for numbers) and re-skin them (flat textures, our font and colours)
  instead of writing every widget by hand.
- `/rgn config` opens our category directly
  (`Settings.OpenToCategory(category:GetID())`).
- **Fallback:** if `Settings` is missing, put the same canvas inside a
  standalone, movable frame and have `/rgn config` show that. The
  content code is the same either way; only the host frame differs.

Tabs on the canvas:

| Tab | Contents |
|-----|----------|
| **General** | Lock/unlock, scale, alpha, out-of-combat fade, reset positions |
| **Combo points** | Show/hide, pip size and spacing, colour ramp, hide with no target |
| **Energy bar** | Show/hide, width/height, show numbers, tick spark on bar vs. strip below |
| **Ability markers** | Checklist of rogue abilities with their cost (editable) and label; colour when affordable; "next tick" pulse on/off |
| **Countdown** | Which ability to count down to (default Sap), cost override, when to show (stealth / out of combat / always), "READY" colour |

Widgets we need: checkbox, slider, colour swatch, number input, dropdown,
and a scrollable checklist. All but the colour swatch come from stock
templates (re-skinned); the swatch opens the stock `ColorPickerFrame`. No
library needed.

**Build note:** checkbox (`UICheckButtonTemplate`) and number/text inputs
(`InputBoxTemplate`) use stock templates as planned. The slider is a bare
stock `Slider` widget with a flat track and thumb, and the dropdown is a
small flat popup of our own. Slider and dropdown template names differ
between modern Classic builds (`OptionsSliderTemplate` vs.
`MinimalSliderWithSteppersTemplate`, `UIDropDownMenu` vs. the new menu
API), and `1.60.1` is non-standard, so we don't depend on either. The
checklist uses `UIPanelScrollFrameTemplate` instead of `ScrollBox`, which
is simpler for a fixed list of about 20 rows. Colour choices are saved in
`RoguenatorDB.colors`.

**Build note (task #14):** the canvas is now always hosted in our own
standalone window. On WoW Forever `Settings.OpenToCategory` didn't
reliably show it, so users couldn't find the ability marker list. When
the Settings API exists, the game's AddOns options get a small launcher
page with an "Open settings" button. `/rgn markers` opens the window on
the Ability markers tab, and the first login prints a `/rgn` hint.

**Build note (task #14):** power updates. In game the energy bar froze
at 100 and combo pips never lit, so the event filtering is now looser and
there is a fallback. Any player power event (`UNIT_POWER_FREQUENT`,
`UNIT_POWER_UPDATE`, `UNIT_MAXPOWER`, plus the old `UNIT_ENERGY` /
`UNIT_COMBO_POINTS` if they exist) re-reads energy and combo points,
whatever its powerType token says. A 0.1 s poll compares the live values
with the last ones shown and updates only on a change. Combo points are
the larger of `GetComboPoints("player", "target")` and
`UnitPower("player", ComboPoints)`.

**Build note (task #15):** combo pips still didn't light on WoW Forever.
Its client (build 71139) is a modern engine, and Midnight-era clients
can return *secret* values: numbers addons may pass to widgets but not
compare or do maths with. Comparing one throws an error, so the old pip
code (`i <= points`) failed as soon as there were points to show, while
the energy bar kept working. Changes:

- Each pip is a `StatusBar` with range `(i-1, i)`, and every pip gets the
  raw point count with `SetValue`. The client decides what's filled; Lua
  never compares the value. The colour ramp only applies to plain
  numbers (secret values get the accent colour).
- `API.IsSecret` (via `issecretvalue`, if it exists) is checked before
  any comparison or truth test on API results. A plain source that
  reports points wins over a secret one. Change detection always
  redraws for secret values.
- Each listener runs in `pcall`, and energy and combo points are polled
  separately. One failure no longer stops the other elements. Errors are
  printed once and passed to the error handler (BugSack etc.).
- `/rgn debug` prints the client build, both combo sources, the bar's
  shown/visible/alpha/strata/position, power event counts and errors.
- A *Frame strata* setting (default Medium) lets the bars sit above
  other UI addons such as EllesmereUI. Roguenator doesn't rely on any
  other addon and uses only its own uniquely named frames.

### 4.2 Visual style: Ellesmere's UI

The look follows **Ellesmere's UI**: clean, flat and modern. We copy the
*style*, not its files or assets.

- **Flat textures:** a plain white texture tinted by code. No gradients,
  no Blizzard bar art.
- **Dark translucent backgrounds** (about `#000000` at 50–60% alpha) with a
  **1 px solid black border**. No rounded corners, no shadows or glow
  beyond a subtle highlight.
- **Class colour accent:** rogue yellow `#FFF468` for energy and active
  pips. Empty pips are dark grey.
- **Thin and compact:** energy bar about 200×14 px, pips square with 2 px
  gaps, tick strip 2–3 px high.
- **Clean font:** one sans-serif font with a thin outline, used for all
  numbers and labels. It ships with the addon if its licence allows,
  otherwise we use the client default.
- The settings window uses the same palette: dark panel, class-colour
  accent on the selected tab and active toggles.

- Every frame that calls `SetBackdrop` must be created with
  `BackdropTemplate`: `CreateFrame("Frame", name, parent,
  "BackdropTemplate")`. Without it `SetBackdrop` does not exist on a
  modern client.

All colours and sizes live in one `Style.lua` table, so the theme can be
tweaked in one place.

## 5. Technical layout (proposed)

```
Roguenator/
  Roguenator.toc        # ## Interface: 16001, SavedVariables
  Style.lua             # colours, sizes, font, flat-texture helpers
  Core.lua              # init, event dispatch, class check, DB defaults,
                        # a few API feature-detect helpers
  Abilities.lua         # cost lookup: override -> spell power cost API -> static table
  TickTracker.lua       # pure logic: energy samples -> tick predictions
  Countdown.lua         # pure logic: energy + tick -> seconds until cost
  ComboBar.lua          # combo pip frame
  EnergyBar.lua         # energy bar + ability markers + tick spark
  CountdownFrame.lua    # Sap/ability countdown display
  Config.lua            # slash commands
  Options.lua           # settings canvas (Settings API or standalone fallback)
tests/
  tick_tracker_spec.lua # busted specs against mocked time/energy samples
  countdown_spec.lua
  abilities_spec.lua    # (build) cost lookup order
  addon_smoke_spec.lua  # (build) loads the whole addon against wow_mock.lua
  wow_mock.lua          # (build) permissive mock of the client API
  run.lua               # (build) minimal runner for machines without busted
```

- Plain Lua and FrameXML APIs. No library dependencies at first. We may
  add LibStub/Ace3 later if the options UI gets big.
- `TickTracker` and `Countdown` take plain values (time, energy,
  maxEnergy, cost) and don't touch the WoW API, so they can be tested
  offline with `busted`.
- Write against **Lua 5.1**: `#`, `select`, `...` and event handler
  arguments (`function(self, event, ...)`), no `this` / `arg1` globals.
- Lint with `luacheck`, `std = "lua51"` plus a list of the WoW globals
  we use.
- **No separate compat layer.** A few lines in `Core.lua` pick the API
  that exists on this build, by checking for the function, never by
  comparing version numbers (`1.60.1` is not a standard Blizzard
  version). For example:

  ```lua
  local GetPowerCost = (C_Spell and C_Spell.GetSpellPowerCost)
      or GetSpellPowerCost

  local ENERGY = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3

  local function GetTargetComboPoints()
      if GetComboPoints then
          return GetComboPoints("player", "target")
      end
      return UnitPower("player", Enum.PowerType.ComboPoints)
  end
  ```

- **Timers:** use `C_Timer.After` / `C_Timer.NewTimer` for one-off
  delays (re-sync after a loading screen, alert fade-outs). Keep a
  throttled OnUpdate only for the moving tick spark and the countdown
  text, and only while those frames are shown. Rogues watch this every
  second, so CPU use matters.

## 6. Decisions and open questions

**Decided (review 1, 2026-11-28):**

1. **Client:** WoW Forever.
2. **Energy:** the addon draws its own energy bar with chosen ability
   markers, plus a Sap countdown. Both are set up in a settings menu.
3. **First release:** 2.1 combo bar, 2.2 tick timer, 2.3 Sap countdown,
   2.4 energy bar with markers (ideas A and B), and the settings menu.
4. **Style:** Ellesmere's UI look (§4.2).

**Decided (architecture review, task #7, 2026-11-28):**

5. **Client build:** WoW Forever is build 71139 (`1.60.1`), TOC
   `## Interface: 16001`, Lua 5.1. The 1.12 client is out of scope, and
   there is no `Compat.lua` (§5).
6. **Settings:** registered in the game's options via the Settings API
   when available, standalone frame otherwise (§4.1).

**Still open:**

1. Does the server use custom energy values (tick size, Sap cost,
   talents)? If yes, the defaults in `Abilities.lua` need adjusting.
2. Should the Sap countdown follow only one ability, or would several at
   once be useful (for example Sap and Cheap Shot)?

## 7. Verify in game

Check these on WoW Forever before or while building the MVP. Most can be
answered with `/dump` or a short `/run`.

- [ ] **Energy tick:** interval is 2.0 s and amount is 20 (watch
  `UnitPower("player", 3)` while regenerating).
- [ ] **Sap cost:** 65 energy, or something else on this server
  (`/dump C_Spell and C_Spell.GetSpellPowerCost(6770) or
  GetSpellPowerCost(6770)`).
- [ ] **Combo points on the target:** switch targets after building
  points. Do they go to 0 and come back when you switch back? Which of
  `GetComboPoints("player","target")` and
  `UnitPower("player", Enum.PowerType.ComboPoints)` gives the right
  number?
- [ ] **Combo point events:** do `UNIT_POWER_UPDATE` /
  `UNIT_POWER_FREQUENT` fire with `"COMBO_POINTS"`? Does
  `PLAYER_COMBO_POINTS` still fire?
- [ ] **Settings API:** `/dump Settings` (and
  `Settings.RegisterCanvasLayoutCategory`).
- [ ] **C_Spell:** `/dump C_Spell` (and `C_Spell.GetSpellPowerCost`).
