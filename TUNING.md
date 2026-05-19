# Tuning Parameters — Salt & Sails

All gameplay-feel values are `@export`ed at the top of their respective
scripts, so you can edit them either by changing the default in the script
or by selecting the node in the Godot editor and using the Inspector panel.

This doc lists every tunable with units, current value, and what it does.
Keep it in sync when you add or rename parameters.

---

## Ship — [`ship.gd`](ship.gd)

The ship's physics are written in **ship-length units**, so feel stays
consistent if you resize the hull — only `ship_length` and `mass` are
pixel-aware. Everything else describes the boat's character.

### Ship identity

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `ship_length` | `150.0` | pixels | Bow-to-stern length. Must match the hull polygon in [`ship.tscn`](ship.tscn). Scales all linear physics; turn radius scales with it automatically. |
| `mass` | `1.0` | unitless | Inertia multiplier. Higher = slower to wind up linear and angular velocity. **Top speed and max turn rate are unchanged** — only the time to reach them grows with mass. Useful later for damaged / flooded ships. |

### Linear motion

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `max_speed` | `1.4` | ship-lengths / sec | Hard cap on linear speed. At 150 px length → 210 px/s top speed. |
| `thrust` | `0.46` | ship-lengths / sec² | Forward acceleration at full sails, before mass divides it. |
| `forward_drag` | `0.3` | per second | How fast the ship sheds *forward* velocity. Low = ship glides for a long time after sails drop. Raise for a heavier-feeling coast. |
| `lateral_drag` | `3.0` | per second | How fast the ship sheds *sideways* velocity. **High = hull "grips" the water, so velocity realigns with heading instead of skidding sideways through turns. Low = hovercraft / spaceship feel.** |

### Angular motion

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `max_turn_rate` | `1.0` | rad / sec | Max rotation speed when the wheel is fully held at top sailing speed. Combined with `max_speed`, sets minimum turn radius: `radius_in_lengths ≈ max_speed / max_turn_rate` (= 1.4 ship-lengths today). |
| `turn_accel` | `1.5` | rad / sec² | How quickly the wheel reaches its target turn rate when held. Divided by mass at runtime. Low = sluggish wind-up before the ship really starts turning. |
| `angular_drag` | `3.0` | per second | How fast angular velocity decays when the wheel is released. Higher = wheel re-centers snappily. |
| `turn_scale_at_zero_speed` | `0.2` | unitless | Turn rate multiplier at full stop. At max speed it's `1.0`. **This is the tension knob: a stalled ship near rocks barely turns.** |

---

## Sails Station — [`sails.gd`](sails.gd)

Tap up/down to command the target sail level. Actual sail position lags
behind the target so there's visible "rigging" delay between command and
ship response.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `step` | `0.25` | sail-level units | How much each up/down tap changes the **commanded** sail level. Step `0.25` = 5 settings (0/25/50/75/100). Smaller = finer control. |
| `response_rate` | `0.2` | sail-level / sec | How fast the actual sail position chases the commanded target. `0.2` means going from fully furled to fully raised takes 5 seconds; a single 25% tap resolves in 1.25 sec. Lower = sluggish, mechanically heavy sails. |

---

## Wind — [`wind.gd`](wind.gd)

World property the ship reads each frame. Drives the alignment factor in
the thrust formula: `effective_thrust = base_thrust * sail_level * alignment * wind_strength`,
where `alignment = (forward·wind_direction + 1) / 2` (1 = with the wind,
0.5 = perpendicular, 0 = into the wind).

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `wind_angle_degrees` | `0.0` | degrees | Direction the wind blows toward. 0 = east, 90 = south (screen-down), 180 = west, 270 = north. |
| `wind_strength` | `1.0` | unitless multiplier | Global scalar on wind-driven thrust. Bump higher (1.5–2.0) if average sailing feels too sluggish since alignment now scales the thrust down most of the time. |
| `min_alignment` | `0.25` | unitless, 0..1 | Soft floor on the alignment factor. Sailing directly into the wind still gives this much thrust (so the ship is never fully dead). Also softens the whole curve — perpendicular gives `lerp(0.25, 1.0, 0.5) = 0.625` instead of `0.5`. Set to 0 to restore the "dead into the wind" model. |

### Wind Indicator — [`wind_indicator.gd`](wind_indicator.gd)

HUD arrow. Pure visual, no gameplay effect.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `arrow_color` | white, α=0.9 | Color | Arrow color. |
| `shaft_length` | `44.0` | pixels | Total arrow length (tail to tip). |
| `shaft_thickness` | `3.0` | pixels | Stroke width of the shaft. |
| `arrowhead_size` | `14.0` | pixels | Length and half-width of the arrowhead triangle. |

---

## Station Visual — [`station.gd`](station.gd) (base class)

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `unoccupied_color` | dark gray | Color | Station marker color when no player is using it. |
| `occupied_color` | near-white | Color | Station marker color while a player is using it. |

---

## Player — [`player.gd`](player.gd)

The same scene is used for P1 and P2 — the two instances in
[`ship.tscn`](ship.tscn) differ only by these exported properties.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `input_prefix` | `"p1"` | string | Which Input Map action set this player reads. Set to `"p1"` or `"p2"`. Determines walking keys (`<prefix>_up/down/left/right`) and interact key (`<prefix>_interact`). |
| `walk_speed` | `140.0` | px / sec | How fast the player walks across the deck. Does **not** scale with ship size — bigger ship means longer deck-crossing time. Bump this if the ship grows much larger. |
| `marker_color` | red (P1) | Color | Color of the player's marker. P1 = red, P2 = yellow (overridden in [`ship.tscn`](ship.tscn)). |

---

## Waves — [`waves.gd`](waves.gd)

Pure visual — no gameplay effect. Helps the player perceive ship speed and
heading by streaming past in world space.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `extent` | `4000.0` | pixels | Half-size of the wave field. Waves are drawn from `-extent` to `+extent` on both axes. |
| `spacing` | `90.0` | pixels | Base grid spacing between wave marks. Lower = denser. |
| `dash_length` | `10.0` | pixels | Length of each individual wave dash. |
| `thickness` | `2.0` | pixels | Stroke width of each dash. |
| `wave_color` | white, α=0.22 | Color | Color of the wave marks. Alpha controls visibility against the blue sea. |

---

## Input Map — [`project.godot`](project.godot)

Not script-level tunables, but worth knowing where the keys live. Edit via
**Project → Project Settings → Input Map**.

| Action | P1 | P2 |
|---|---|---|
| Up / Down / Left / Right | W / S / A / D | ↑ / ↓ / ← / → |
| Interact | E | Enter |

---

## How to tune

The feel-testing loop (see [CLAUDE.md](CLAUDE.md)):

> implement small slice → play it → describe what feels wrong in plain
> language → adjust the tunable values → repeat.

When asking Claude to tune, name the parameter and target direction
(*"raise lateral_drag a bit, ship is still skidding through turns"*).
Vague feedback like *"feels off"* is fine too — but a directional hint
makes the next iteration faster.
