# Roguenator — Rough Design

Status: **draft for discussion**. Nothing here is built yet.

## 1. Goal

Roguenator is a lightweight World of Warcraft addon for Rogues. It gives
two pieces of information that the default UI shows badly or not at all:

1. **Combo points on the current target**, in a separate bar (not on the
   target frame).
2. **Time until the next energy tick.**

### Target game version (needs confirmation)

Both requests only make sense on Classic-style clients:

- Energy arrives in **ticks every 2 s** (Classic Era / Season of Discovery /
  Hardcore, and TBC/Wrath Classic). Retail regenerates energy continuously,
  so it has no tick.
- Combo points are **stored on the target** (lost when you switch targets)
  in these clients. Since Legion, Retail stores them on the player.

**Assumption:** the main target is **Classic Era (1.15.x)**. We keep the
code version-agnostic where we can, so TBC/Wrath Classic support is mostly
a TOC change. Retail is **out of scope**.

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

**Update triggers:** `PLAYER_TARGET_CHANGED`, `UNIT_POWER_UPDATE` /
`UNIT_POWER_FREQUENT` (power type `COMBO_POINTS`), plus
`PLAYER_ENTERING_WORLD` for the starting state. *(We must check which
events fire on the target client. Older clients used
`PLAYER_COMBO_POINTS`/`UNIT_COMBO_POINTS`. If we can't rely on any event,
we fall back to a cheap OnUpdate poll throttled to ~10 Hz.)*

### 2.2 Energy tick timer (MVP)

- A thin bar or spark that sweeps across 2.0 s and resets on each tick,
  with an optional numeric countdown (`1.3`).
- Shown next to, or as part of, an energy bar that shows current/max
  energy.

**How we detect a tick.** The client has no "tick" event, so we work it
out:

1. Listen to `UNIT_POWER_FREQUENT` for `player` with power type `ENERGY`.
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

Suggested MVP: **2.1 + 2.2 + A**. Then C and E, which are cheap and very
rogue-specific. The rest come later.

## 4. UI / configuration

- One parent frame that holds the combo bar, energy bar and tick timer.
  Each element can be toggled, and they can be moved separately when
  unlocked.
- `/roguenator` (alias `/rgn`) slash command: `lock`, `unlock`, `reset`,
  `config`.
- Settings saved per character in `RoguenatorDB` (SavedVariables):
  position, scale, alpha, element visibility, colours, out-of-combat fade.
- Fade out of combat when you have no target (optional).
- Only loads on Rogues. On other classes it unregisters its events and
  stays dormant.

## 5. Technical layout (proposed)

```
Roguenator/
  Roguenator.toc        # Interface version(s), SavedVariables
  Core.lua              # init, event dispatch, class check, DB defaults
  TickTracker.lua       # pure logic: energy samples -> tick predictions
  ComboBar.lua          # combo pip frame
  EnergyBar.lua         # energy bar + cost markers + tick spark
  Config.lua            # slash commands, (later) options panel
tests/
  tick_tracker_spec.lua # busted specs against mocked GetTime/UnitPower
```

- Plain Lua and FrameXML APIs. No library dependencies at first. We may
  add LibStub/Ace3 later if the options UI gets big.
- `TickTracker` takes `(time, energy, maxEnergy)` samples and doesn't
  touch the WoW API, so it can be tested offline with `busted`.
- Lint with `luacheck` using a WoW globals config.
- Update the UI in a throttled OnUpdate, only while the frame is shown.
  Rogues watch this every second, so CPU use matters.

## 6. Open questions

1. **Which client(s)?** Classic Era / SoD / Hardcore only, or TBC/Wrath
   Classic too?
2. Should the energy bar be part of the addon, or should we draw only the
   tick timer and let another addon handle energy?
3. Which ideas from §3 should go into the first release?
4. Style: minimal flat bars, or something closer to the default Blizzard
   look?
