# Roguenator — Rough Design

Status: **draft, revision 2**. Nothing here is built yet.

Revision 2 takes in the answers from the first review (2026-11-28):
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

**Assumption to check before we write code:** WoW Forever runs a
**vanilla 1.12.x client** (interface `11200`). That client is very
different from the modern Classic Era client:

| | 1.12 client (assumed) | Modern Classic Era (1.15) |
|---|---|---|
| Lua | 5.0 (`table.getn`, `arg`, no `#`, no `select`) | 5.1 |
| Event handlers | globals `this`, `event`, `arg1…` | handler arguments |
| Energy event | `UNIT_ENERGY` | `UNIT_POWER_FREQUENT` |
| Combo points | `GetComboPoints()`, event `PLAYER_COMBO_POINTS` | `GetComboPoints("player","target")`, `UNIT_POWER_*` |
| Timers | OnUpdate only | `C_Timer` |
| Spell cost lookup | tooltip scan only | `GetSpellPowerCost` |

To check: type `/script DEFAULT_CHAT_FRAME:AddMessage(GetBuildInfo())` in
game (or look at the patch number on the login screen). If the server
turns out to use the modern client, we only change the small API
compatibility layer (`Compat.lua`, §5). The rest of the design stays the
same. Retail is **out of scope**.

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

**Update triggers (1.12):** `PLAYER_COMBO_POINTS`, `PLAYER_TARGET_CHANGED`
and `PLAYER_ENTERING_WORLD` for the starting state. If the server doesn't
fire these reliably, we fall back to a cheap OnUpdate poll throttled to
~10 Hz.

### 2.2 Energy tick timer (MVP)

- A thin bar or spark that sweeps across 2.0 s and resets on each tick,
  with an optional numeric countdown (`1.3`).
- Shown next to, or as part of, an energy bar that shows current/max
  energy.

**How we detect a tick.** The client has no "tick" event, so we work it
out:

1. Listen to `UNIT_ENERGY` for `player` (`UNIT_POWER_FREQUENT` on a modern
   client) and read `UnitMana("player")`.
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

- Sap cost defaults to **65** and can be changed in settings (in case of
  talents, gear or server changes). Read it from the spellbook tooltip
  when we can.
- By default it shows **only while stealthed or out of combat**, which is
  when Sap matters. You can make it always visible.
- **Generalised:** the countdown can follow any ability, not only Sap
  (for example Cheap Shot, Ambush or Eviscerate). Sap is the default.
  Later we can show more than one countdown.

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
- Settings saved per character in `RoguenatorDB` (SavedVariables).
- Fade out of combat when you have no target (optional).
- Only loads on Rogues. On other classes it unregisters its events and
  stays dormant.

### 4.1 Settings menu

A standalone, movable settings window in the same visual style as the
bars (§4.2). The 1.12 client has no Interface Options addon tab we could
rely on, so we build our own window. Tabs:

| Tab | Contents |
|-----|----------|
| **General** | Lock/unlock, scale, alpha, out-of-combat fade, reset positions |
| **Combo points** | Show/hide, pip size and spacing, colour ramp, hide with no target |
| **Energy bar** | Show/hide, width/height, show numbers, tick spark on bar vs. strip below |
| **Ability markers** | Checklist of rogue abilities with their cost (editable) and label; colour when affordable; "next tick" pulse on/off |
| **Countdown** | Which ability to count down to (default Sap), cost override, when to show (stealth / out of combat / always), "READY" colour |

Widgets we need: checkbox, slider, colour swatch, number input, dropdown,
and a scrollable checklist. We keep them small and write them ourselves
rather than pull in a library.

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

All colours and sizes live in one `Style.lua` table, so the theme can be
tweaked in one place.

## 5. Technical layout (proposed)

```
Roguenator/
  Roguenator.toc        # Interface version(s), SavedVariables
  Compat.lua            # thin wrapper over client API differences (1.12 vs 1.15)
  Style.lua             # colours, sizes, font, flat-texture helpers
  Core.lua              # init, event dispatch, class check, DB defaults
  Abilities.lua         # rogue ability cost table + tooltip cost lookup
  TickTracker.lua       # pure logic: energy samples -> tick predictions
  Countdown.lua         # pure logic: energy + tick -> seconds until cost
  ComboBar.lua          # combo pip frame
  EnergyBar.lua         # energy bar + ability markers + tick spark
  CountdownFrame.lua    # Sap/ability countdown display
  Config.lua            # slash commands
  Options.lua           # settings window and widgets
tests/
  tick_tracker_spec.lua # busted specs against mocked time/energy samples
  countdown_spec.lua
```

- Plain Lua and FrameXML APIs. No library dependencies at first. We may
  add LibStub/Ace3 later if the options UI gets big.
- `TickTracker` and `Countdown` take plain values (time, energy,
  maxEnergy, cost) and don't touch the WoW API, so they can be tested
  offline with `busted`. Write them in the **Lua 5.0 subset** so the same
  code runs on the 1.12 client.
- Lint with `luacheck` using a WoW globals config.
- Update the UI in a throttled OnUpdate, only while the frame is shown.
  Rogues watch this every second, so CPU use matters.

## 6. Decisions and open questions

**Decided (review 1, 2026-11-28):**

1. **Client:** WoW Forever.
2. **Energy:** the addon draws its own energy bar with chosen ability
   markers, plus a Sap countdown. Both are set up in a settings menu.
3. **First release:** 2.1 combo bar, 2.2 tick timer, 2.3 Sap countdown,
   2.4 energy bar with markers (ideas A and B), and the settings menu.
4. **Style:** Ellesmere's UI look (§4.2).

**Still open:**

1. **Exact client build of WoW Forever:** is it 1.12.x (assumed) or a
   modern Classic client? This decides `Compat.lua` and the TOC interface
   number.
2. Does the server use custom energy values (tick size, Sap cost,
   talents)? If yes, the defaults in `Abilities.lua` need adjusting.
3. Should the Sap countdown follow only one ability, or would several at
   once be useful (for example Sap and Cheap Shot)?
