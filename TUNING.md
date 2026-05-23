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
| `max_turn_rate` | `0.5` | rad / sec | Max rotation speed when the wheel is fully held at top sailing speed. **Cut from 1.0 → 0.5 across M5.6.1/M5.6.2** to make the anchor slingshot the dominant cornering tool. Combined with `max_speed`, sets minimum turn radius: `radius_in_lengths ≈ max_speed / max_turn_rate` (= 2.8 ship-lengths today). With `deep_water_turn_multiplier = 0.7`, deep-water effective = 0.35 rad/s. |
| `turn_accel` | `1.5` | rad / sec² | How quickly the wheel reaches its target turn rate when held. Divided by mass at runtime. Low = sluggish wind-up before the ship really starts turning. |
| `angular_drag` | `3.0` | per second | How fast angular velocity decays when the wheel is released. Higher = wheel re-centers snappily. |
| `turn_scale_at_zero_speed` | `0.2` | unitless | Turn rate multiplier at full stop. At max speed it's `1.0`. **This is the tension knob: a stalled ship near rocks barely turns.** |
| `deep_water_speed_multiplier` | `1.2` | unitless | When the ship's center is over deep water, both `max_speed` and `thrust` are multiplied by this. Open ocean = faster. Set to `1.0` to disable. |
| `deep_water_turn_multiplier` | `0.7` | unitless | When in deep water, `max_turn_rate` is multiplied by this. < 1.0 = wider turn circles offshore, reinforcing "open-ocean = committed long sweeps". |

### Hull banking — REMOVED (M5.6.3)

Hull banking was a Spider-Man PS4 character-action affordance that
conflicted with the §13 "heavy ship" brief. Deleted along with the
tangential whip and soft spring rope. The `HullVisual` subnode remains
in `ship.tscn` (inert; Hull and Bow are still its children) so future
visual experiments can attach there without scene surgery.

---

## Sails Station — [`sails.gd`](sails.gd)

Tap up/down to command the target sail level. Actual sail position lags
behind the target so there's visible "rigging" delay between command and
ship response.

**M5.5 raise-block:** while the bridge is not STOWED, the Up tap is
ignored. Folding (Down) still works. Order rule: fold sails → drop
bridge → disembark → re-board → stow bridge → raise sails.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `step` | `0.25` | sail-level units | How much each up/down tap changes the **commanded** sail level. Step `0.25` = 5 settings (0/25/50/75/100). Smaller = finer control. |
| `response_rate` | `0.8` | sail-level / sec | How fast the actual sail position chases the commanded target. `0.8` means going from fully furled to fully raised takes 1.25 seconds; a single 25% tap resolves in ~0.3 sec. Lower = sluggish, mechanically heavy sails. |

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
| `min_alignment` | `0.25` | unitless, 0..1 | Soft floor on the alignment factor — applied **outside the irons cone**. Inside the cone, `irons_alignment` takes over. |

### M4.5 — Irons cone & called tack

Inside the irons cone, the alignment formula above is replaced by either
`irons_alignment` (stuck) or `tack_alignment` (mid-tack). State machine
lives in [`ship.gd`](ship.gd) (`enum TackState`). Tack throw signal lives
in [`sails.gd`](sails.gd) (`tack_thrown`).

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `irons_cone_degrees` | `60.0` | degrees | Total angular width of the no-go zone centered on directly-upwind (30° each side). Narrow = small targeted irons; wide = "you can't sail anywhere near upwind". |
| `irons_alignment` | `0.05` | unitless, 0..1 | Alignment factor while inside the cone with no active tack grace. Tiny = the ship grinds to a halt in irons; higher = forgiving. |
| `tack_warning_seconds` | `1.5` | seconds | Lead-in countdown after the ship enters the cone, BEFORE the throw window opens. Sail visual fades to pastel yellow. **Pressing the throw key during this phase is a false start — ship goes straight to IRONS_STALLED.** Sail handler must wait for the orange (window) phase. |
| `tack_window_seconds` | `0.5` | seconds | Reaction window AFTER the warning countdown ends. HUD shows "TACK!". Throw press in this window = successful tack. Window expires without throw = `IRONS_STALLED`. |
| `tack_alignment` | `0.8` | unitless, 0..1 | Alignment factor inside the cone during the grace period after a successful throw. High = ship coasts through; lower = even a "good" tack loses noticeable speed. |
| `tack_grace_seconds` | `1.5` | seconds | Duration of the grace period after a successful tack throw. If the ship is still in the cone when this expires, irons returns. Should be longer than the time the ship typically takes to turn through the cone. |
| `tack_impulse` | `1.12` | ship-lengths / sec | Forward velocity impulse on a successful throw, applied when sails are fully folded. ≈ 80% of max_speed at default settings (`1.12 / 1.4 = 0.8`). |
| `tack_impulse_min_factor` | `0.05` | unitless, 0..1 | Fraction of `tack_impulse` that still gets applied when sails are fully raised. So full-sail tacks get only ~4% of max_speed — making folded-sail tacks ~20× more rewarding and effectively obligating sail drops for upwind progress. Set to 0 for "no boost at full sails". |

**Tack-tuning playbook** (from [§4b](PIRATE_GAME_DESIGN.md)):
- *Irons is too punishing* → raise `irons_alignment` first; only change `irons_cone_degrees` as a last resort.
- *Tack timing too forgiving* → shrink `tack_window_seconds` before nerfing `tack_alignment`.
- *Even good tacks feel sluggish* → raise `tack_alignment`, or shorten `tack_grace_seconds` so grace doesn't outlast the cone crossing.

### Wind Indicator — [`wind_indicator.gd`](wind_indicator.gd)

HUD arrow. Pure visual, no gameplay effect.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `arrow_color` | white, α=0.9 | Color | Arrow color. |
| `shaft_length` | `44.0` | pixels | Total arrow length (tail to tip). |
| `shaft_thickness` | `3.0` | pixels | Stroke width of the shaft. |
| `arrowhead_size` | `14.0` | pixels | Length and half-width of the arrowhead triangle. |

---

## HUD Sails Visual — [`hud_sails.gd`](hud_sails.gd)

Replaces the old "Sails: X%" text label. Draws a wooden yard with a white
sail unfurling downward. Tack state changes the sail's render height and tint.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `yard_width` | `130.0` | pixels | Width of the brown yard beam at the top. |
| `yard_height` | `12.0` | pixels | Thickness of the yard. |
| `yard_color` | brown | Color | Yard color (wood). |
| `sail_max_height` | `95.0` | pixels | Height of the sail when fully raised (sail_level = 1.0). |
| `sail_inset` | `6.0` | pixels | Horizontal inset of the sail body from each end of the yard. |
| `sail_color` | near-white | Color | Sail body color. Multiplied by tack-state tint. |
| `sail_shadow_color` | light gray | Color | Color of the vertical fold stripes that suggest fabric shading. Multiplied by tint. |
| `fold_count` | `3` | integer | Number of vertical fold stripes on the sail. |
| `fold_width` | `4.0` | pixels | Width of each fold stripe. |
| `pastel_yellow` | (1.0, 0.96, 0.55) | Color | Tint at the end of the tack warning countdown (gradually faded in from white). |
| `pastel_orange` | (1.0, 0.78, 0.5) | Color | Tint during the throw window (the moment to press). |
| `pastel_red` | (1.0, 0.6, 0.6) | Color | Tint when the throw was missed (IRONS_STALLED). |
| `pastel_green` | (0.65, 0.95, 0.7) | Color | Tint after a successful throw (TACK_GRACE). |

### Countdown ring (around the sail icon)

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `ring_radius` | `78.0` | pixels | Radius of the ring drawn around the icon. |
| `ring_thickness` | `5.0` | pixels | Stroke width. |
| `ring_yellow` | (1.0, 0.96, 0.55) | Color | Ring color during the warning countdown. Fills clockwise from the top as `tack_progress` advances. |
| `ring_orange` | (1.0, 0.72, 0.4) | Color | Full ring color during the throw window. |

### Pulse during throw window

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `pulse_amplitude` | `0.10` | unitless | Peak scale wobble of the sail icon during TACK_WINDOW (±10% of base size). |
| `pulse_frequency` | `4.0` | Hz | How fast the pulse oscillates. |

### Verdict burst (one-shot on TACK_GRACE / IRONS_STALLED entry)

Triggered on the transition INTO either terminal state. Lasts `burst_duration`,
then disappears.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `burst_duration` | `0.4` | seconds | Total length of the burst animation. |
| `burst_radius_start` | `78.0` | pixels | Initial radius (matches the ring radius). |
| `burst_radius_end` | `130.0` | pixels | Final radius. Burst expands from start → end over the duration. |
| `burst_thickness` | `6.0` | pixels | Stroke width of the burst ring. |
| `burst_green` | (0.55, 1.0, 0.65) | Color | Burst color on successful tack (TACK_GRACE). |
| `burst_red` | (1.0, 0.55, 0.55) | Color | Burst color on failed tack (IRONS_STALLED). |

### Verdict motion (paired with the burst, per §4b addendum)

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `swing_amplitude_degrees` | `22.0` | degrees | Peak angle of the sail-icon SWING on success. Half-sine over `burst_duration`. |
| `shudder_amplitude_degrees` | `5.0` | degrees | Peak amplitude of the sail-icon SHUDDER on failure. |
| `shudder_frequency` | `18.0` | Hz | Frequency of the shudder jitter (decays over the burst). |

### Ambient wind tilt

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `wind_tilt_max_degrees` | `12.0` | degrees | Max sail-icon tilt when wind is fully perpendicular to ship heading. Sign convention: wind blowing toward ship's port tilts the icon clockwise (visually rightward), like a sail bulging leeward. |

### Irons cone wedge (world-space) — [`irons_zone.gd`](irons_zone.gd)

Translucent red wedge on the water, anchored to wind direction (not ship
heading). Apex at ship position, opening upwind, span = `irons_cone_degrees`,
length = `length_in_ship_lengths * ship_length`. Hidden when sails are fully
furled. Drawn under the hull, above the waves.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `fill_color` | (0.95, 0.10, 0.10, 0.18) | Color | Fill color of the wedge. Alpha controls intensity (low = subtle; high = wall of red). |
| `length_in_ship_lengths` | `2.0` | unitless | How far upwind the wedge extends, in ship-lengths. Scales automatically with `ship_length`. |
| `arc_segments` | `16` | integer | Triangle segments along the curved far edge. 14–20 plenty for smoothness. |

---

### Irons screen overlay — [`hud_irons_overlay.gd`](hud_irons_overlay.gd)

Full-screen ColorRect that fades in a red tint while the ship is in the
irons cone (excluding TACK_GRACE). Pure visual cue.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `irons_color` | (0.85, 0.15, 0.15, 0.10) | Color | Target tint while in the cone. Alpha controls intensity. |
| `clear_color` | (0, 0, 0, 0) | Color | Target when not in cone (fully transparent). |
| `fade_rate` | `6.0` | per second | Blend speed toward target color. Higher = snappier fade-in / fade-out. |

---

## Station Visual — [`station.gd`](station.gd) (base class)

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `unoccupied_color` | dark gray | Color | Station marker color when no player is using it. |
| `occupied_color` | near-white | Color | Station marker color while a player is using it. |

---

## Player — [`player.gd`](player.gd)

The same scene is used for P1 and P2 — the two instances in
[`ship.tscn`](ship.tscn) differ only by `input_prefix` and `marker_color`.

The player has two modes:
- **On ship** (default): parented to Ship; walks within the deck
  polygon. Deck "railing" is enforced in code (point-in-polygon check)
  rather than physics collision so the bridge gap works.
- **Ashore** (M5.5): after crossing the LOCKED bridge, the player
  reparents to `/root/Main` and walks in world space. Movement onto
  any water terrain is blocked. The on-land dig logic lives here.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `input_prefix` | `"p1"` | string | Which Input Map action set this player reads. `"p1"` or `"p2"`. |
| `walk_speed` | `140.0` | px / sec | Walk speed on the deck. |
| `land_walk_speed` | `100.0` | px / sec | Walk speed ashore — slightly slower for "boots on sand" feel. |
| `marker_color` | red (P1) | Color | Marker color. P1 = red, P2 = yellow (overridden in [`ship.tscn`](ship.tscn)). |

### On-land dig (M5.5)

When ashore + on SAND + holding the Action key + within `dig_distance` of
the magenta treasure tile, `dig_progress` fills. On full, emits
`treasure_collected` — [`hud_victory.gd`](hud_victory.gd) listens on
both P1 and P2.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `dig_distance` | `60.0` | world px | Radius around the treasure tile where dig is valid. Also the green zone circle radius. Circle is only drawn while the player is actively holding the Action key over sand. |
| `dig_duration` | `2.0` | sec | Seconds of valid held-action to collect. |
| `zone_segments` | `40` | integer | Arc smoothness of the dig zone circle. |
| `zone_fill_color` | green (α=0.25) | Color | Solid interior of the dig zone. |
| `zone_fade_start` | `0.75` | unitless, 0..1 | Fraction of `dig_distance` where the fade ring begins. |
| `bar_width` | `40.0` | px | Width of the dig progress bar above the player. |
| `bar_height` | `6.0` | px | Bar height. |
| `bar_y_offset` | `-18.0` | px | Bar position above the player marker. |
| `bar_bg_color` | dark brown | Color | Empty bar background. |
| `bar_active_color` | bright gold | Color | Fill while digging. |
| `bar_paused_color` | muted gold | Color | Fill while paused (conditions not met). |

---

## World Map (M5 Phase 1) — [`world_map.gd`](world_map.gd)

PNG-based world loader (per [PIRATE_GAME_DESIGN.md §12](PIRATE_GAME_DESIGN.md)).
Reads a hand-painted PNG, maps each pixel color to a terrain type via the
palette below, and renders the world as a scaled `Sprite2D` with
nearest-neighbor filtering. Also sets the ship's `Camera2D` limits and
spawns the ship at world center.

### Palette (single source of truth)

These hex codes are the **only** colors the loader recognizes. Paint with
the pencil tool — antialiasing or blur produces UNKNOWN pixels that the
loader warns about.

| Terrain | Hex | Description |
|---|---|---|
| Deep water | `#1a4a72` | dark navy blue — the default void color (sailable) |
| Shallow water | `#4d9bc7` | medium teal-blue |
| Reef water | `#7a5a92` | muted purple (will become a hazard in M6) |
| Sand | `#e8d49a` | warm pale beige (beaches) |
| Grass | `#6ba848` | medium leaf green |
| Forest | `#2a5a30` | dark olive green |
| **Spawn marker** | `#ff0000` | bright red — special: renders as deep water in-game, but the loader records the position and spawns the ship there. Falls back to world center if no marker is painted. Place exactly one red pixel anywhere on water. |
| **Treasure marker** | `#ff00ff` | bright magenta — special: renders as sand in-game (buried under it), but the loader records the precise world position. The Dig station only activates within `dig_distance` of this tile. Place exactly one magenta pixel on a beach or shallow tile. Missing marker = dig is permanently inactive. |

### Tunables

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `png_path` | `res://assets/maps/world_01.png` | path | Where the loader reads the painted PNG from. Missing file = warning + empty world (no crash). |
| `tile_size` | `32.0` | world pixels / PNG pixel | The biggest scale knob. At ship_length=150, tile_size=32 means the ship spans ~5 tiles. Bigger tile_size = bigger, sparser world; smaller = denser, tighter channels. Per §12, freeze this once the world size feels right — it's the calibration anchor for all ship feel. |
| `position_ship_on_load` | `true` | bool | If true, the loader re-spawns the Ship at the world center after loading. Disable if you want main.tscn's hard-coded spawn position to win. |
| `clamp_camera_on_load` | `true` | bool | If true, the loader sets `Camera2D.limit_left/right/top/bottom` to the painted world bounds so the camera stops at world edges. |
| `treasure_map_path` | `res://assets/treasure_maps/fragment_01.png` | path | Where the loader reads the treasure-map fragment from. Missing file = warning + cabin shows "NO MAP" placeholder (no crash). |

### Authoring rules (recap from §12)

- **PNG only**, never JPG (lossy compression breaks exact-color match).
- **No antialiasing**: pencil tool in Aseprite, Piskel, Paint.NET, or MS Paint.
- One PNG pixel = one world tile.
- Recommended starting size: ~150 × 200 px.
- Files in `assets/maps/` (world) and `assets/treasure_maps/` (fragments — M5 Phase 2).

---

## Cabin Station (M5 Phase 2) — [`cabin.gd`](cabin.gd)

Third deck station (stern). While occupied, opens the right-side
square map panel. The occupant's TACK key (Q for p1, `/` for p2)
toggles between two views:

- **TREASURE MAP** — the hand-painted fragment (default on claim).
- **WORLD MAP** — the full painted world. Lets the cabin player
  mentally match the fragment's coastlines to the real world and
  call out where to sail.

Direction keys are intentionally idle here — both views auto-fit
the panel so there's nothing to scroll. The §9 design cost is being
IN the cabin, not what you press once there.

While one player is in the cabin, the other handles BOTH wheel and
sails alone. Cabin is a decision, not a free action.

**Cabin controls (updated):**
- `A` or `D` — toggle between treasure-map fragment and world-map view.
- `Q` / `/` (tack key) — toggle greyscale mode. State **persists** across cabin visits — use it as a "collected" marker.

The Cabin has no script-level tunables of its own; visuals are
configured in [`cabin.tscn`](cabin.tscn).

---

## Bridge (M5.5) — [`bridge.gd`](bridge.gd)

The gangplank deployed from the ship's **starboard (right) side** by the
Wheel station's Action key (Q / /). State machine:

- **STOWED** — invisible.
- **EXTENDING** — animates outward over `extend_duration` seconds.
- **OPEN** — fully extended over water/non-sand. Ship still moves; players
  CANNOT cross (would strand them on water).
- **LOCKED** — outer edge touches SAND. Ship freezes (`is_docked = true`).
  Players cross here to disembark.
- **RETRACTING** — animates back in; ship unlocks immediately.

Requires sails fully folded (`sail_level == 0`) to begin EXTENDING.
While not STOWED, sails refuse to raise — fold first, dock, re-board,
then stow the bridge before sailing again.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `bridge_length` | `120.0` | px | Outward reach. Should at least span the typical shallow-water margin around an island. |
| `bridge_width` | `40.0` | px | Along the ship's length. ~0.3 of hull length, centered at ship mid. |
| `bridge_inner_y` | `30.0` | px | Local Y of the bridge's inner edge (matches the hull rim). |
| `extend_duration` | `0.8` | sec | Seconds to extend or retract. |
| `outer_sample_count` | `5` | integer | How many points along the outer edge test for sand on lock. |
| `bridge_color_open` | brown | Color | Tint while OPEN (over water — visual "not yet safe"). |
| `bridge_color_locked` | tan | Color | Tint while LOCKED (on sand — visual "safe to cross"). |

---

## Anchor (M5.6.9 — Discrete sweet-spot tiers + bigger boost) — [`anchor.gd`](anchor.gd)

Tethered maneuver tool. Phase 1 of the §13 "natural anchor" rewrite —
replaces the M5.6.1/M5.6.2 Spider-Man PS4 mechanic (tangential whip,
hull banking, damped spring rope, bite impulse) with a heavy ship
committing to a timed catch and a clean rigid pin.

Gesture (P1 wheel example; P2 mirrored on arrows):
- **Sail gate:** anchor only available when sails are below
  `bite_sail_threshold`. Above that, holding S does nothing — no ghost
  appears. (Forces a "fold sails first" commitment.)
- **Hold `_down` (S / ↓)** → AIMING. Ghost anchor at `drop_distance`
  behind the stern. `_left/_right` shifts aim within ±`aim_arc_degrees`.
  Steering is **suppressed** during AIMING.
- **Release `_down`** → DEPLOYED_FLYING. Anchor sits at the aim point;
  chain visibly sags. Ship coasts on current velocity for the full
  `catch_delay_s` window (default 0.6s).
- **At end of catch window** → DEPLOYED_BITTEN. Rigid constraint
  engages, a fraction of the ship's *radial* velocity is killed
  (`catch_velocity_loss_pct`, default 30%), the rope flashes white for
  `tension_flash_duration`, and the camera shudders by
  `catch_camera_shake` px.
- **Press `_up` (W / ↑)** → during AIMING cancels; during FLYING aborts
  the catch (anchor instantly stows, no animation); during BITTEN
  starts the RAISING animation (lerps to ship over `raise_duration`).

While **DEPLOYED_BITTEN**, the rope is a **rigid distance pin with
strict tangent projection** (Phase 2), land-aware:
- Ship moves freely INSIDE the circle (rope slack — short-circuits the
  constraint). This is what makes the brake/parking case work: at low
  speed the ship stays within `_effective_rope_length` and just sits.
- When ship moves outside, position is snapped to the rope circle and
  ALL radial velocity (inward AND outward) is killed. Ship is locked
  to the circle. Pure tangential motion — committed to the arc.
- Land-safe: the snap is refused if it would put the ship on more
  land samples than its current position has (uses
  `ship._count_hull_samples_on_land`); in that case only the radial
  velocity is killed, so the rope catches but doesn't yank the hull
  onto rocks.
- **Swing drag:** during BITTEN, ship.gd's `forward_drag` and
  `lateral_drag` are both overridden by `swing_drag` (default 0.2).
  The swing glides. Phase 3: drag also lerps smoothly back to its
  normal value over `recovery_duration_s` after release.
- **Muted wheel:** ship.gd scales both `max_turn_rate` and
  `turn_accel` by `swing_wheel_responsiveness` (default 0.5) while
  BITTEN. The wheel feels weaker AND slower → "committed to the arc."
  After release, the multiplier lerps smoothly back to 1.0 over
  `recovery_duration_s` (Phase 3 follow-through — no jolt at the
  release boundary).
- **Hull auto-rotation (M5.6.7 wheel = lean control):** the hull
  lerps toward a target whose lean is `swing_align_lean_degrees +
  steer * player_lean_authority_degrees` (default 12° + steer × 20°).
  The wheel during BITTEN no longer rotates the bow in world frame
  — it shifts the lean target inward (A) or outward (D) in rope
  frame. Auto-rotation tracks the shifted target at full
  `swing_align_rate = 2.0`. ship.gd skips the world-frame
  wheel→angular_velocity update during BITTEN so the systems don't
  double-count. M5.6.8: steer is multiplied by `sign(vel × outward)`
  so A/D map to inward/outward consistently in physical space —
  CCW orbits: A=inward, D=outward; CW orbits: A=outward, D=inward.
- **Wind/sails still contribute:** thrust applied along the bow each
  tick is projected against the rope direction by the strict tangent;
  only the tangential component survives. Tail-on wind along the arc
  → speed builds. Into-wind → swing decays faster. Free behaviour.
- **Irons state machine stays suppressed** during BITTEN (sailing
  player has full freedom during anchor work — no tack timing
  penalty). BUT wind direction still affects thrust magnitude via the
  outside-cone alignment formula: a swing whose bow heaves head-on
  into the wind bleeds speed; a tail-on swing sustains. Without this,
  alignment would be 1.0 always → the swing would orbit indefinitely
  with any sail level (the bug fixed in M5.6.4 feel-test).

The brake (parking) is the degenerate case: drop with near-zero
tangential velocity → ship coasts radially into the rope and stops
within `_effective_rope_length`. The slack-rope short-circuit keeps
the strict-tangent rule from engaging here.

**Phase 3 — The Release + Recovery (M5.6.5/6):**
- W-press during BITTEN transitions to RAISING. Conservation of
  tangential velocity is automatic: the strict-tangent constraint
  guarantees the ship's velocity is purely tangential at that
  moment, and the constraint simply stops applying.
- **Heavy-release rotation (M5.6.7 live arc):** on W-press, the
  bow exponentially chases the LIVE velocity direction each frame
  (rate `release_track_rate = 5.0/sec`) for `release_snap_duration`
  (0.6s). As velocity drifts during recovery — due to drag, residual
  lateral velocity, etc. — the bow follows the drift, producing a
  natural arc rather than a frozen-target snap. Player wheel input
  during this window is overridden by the tracking; normal world-
  frame wheel control resumes after.
- **Recovery ramp:** `swing_factor` from `anchor.get_swing_factor()`
  is `1.0` during BITTEN and lerps to `0.0` over `recovery_duration_s`
  (1.5s default) after release. M5.6.6: `forward_drag` STAYS at
  `swing_drag` for the entire recovery window (momentum carries),
  while `lateral_drag` lerps smoothly back to normal (hull grips
  sideways once steering resumes). `swing_wheel_responsiveness`
  also lerps back to 1.0.
- **Sweet-spot release bonus (M5.6.9 discrete tiers):** Two
  concentric alignment windows, each granting a flat bonus:
    - Inside ±`sweet_spot_perfect_window_degrees` (default 4°) →
      PERFECT tier → `sweet_spot_perfect_bonus_pct` (default +80%).
    - Inside ±`sweet_spot_window_degrees` (default 8°) but outside
      the perfect window → ALIGNED tier → `sweet_spot_bonus_pct`
      (default +40%).
    - Outside both → no bonus.
  Triggers when the BOW is within those windows of TRUE TANGENT
  (perpendicular to
  the rope) at the moment of release. Rewards the player for
  correcting against the outward auto-rotation lean. Checked
  BEFORE the heavy-release bow-snap so the bonus is based on the
  player's actual bow alignment, not the snapped one.
- **Sweet-spot visualization (M5.6.9 discrete):** during BITTEN the
  rope picks one of three discrete states based on the tier:
    - OUTSIDE → `rope_color` (brown), thickness 1×.
    - ALIGNED → `sweet_spot_aligned_color` (amber), thickness 1.5×.
    - PERFECT → `sweet_spot_color` (bright gold), thickness 2×.
  Sharp cutovers (no continuous blend) so the player can read tier
  changes at a glance.
- **Release VFX:** directional camera punch (`release_camera_punch`)
  aligned with exit velocity, plus a brief water-spray placeholder
  (6 fanning lines over `spray_duration`).

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `rope_length` | `150.0` | px | Design hint for slingshot sizing (~1× ship_length). The **actual** taut radius at any catch is just the ship's distance from the anchor at catch time (clamped to a 20 px safety floor) — the rope catches the ship wherever it actually is. High-speed catches → larger arcs; brake catches → pinned at parked distance (no slack zone, no snap when the player rotates). |
| `drop_distance` | `120.0` | px | How far behind the ship the anchor positions at drop. ~80% of `rope_length`. With pure-time catch, this is mostly a placement/visual choice; the chain pays out as the ship drifts. |
| `aim_arc_degrees` | `90.0` | deg | Max ± aim offset from directly-behind-stern. 90° = full perpendicular deployment. |
| `aim_turn_rate` | `90.0` | deg / sec | How fast A/D sweeps the aim while AIMING. |
| `bite_sail_threshold` | `0.76` | 0..1 | Sails must be below this for the anchor gesture to be available at all. |
| `raise_duration` | `0.4` | sec | W-press raise animation length (anchor lerps to ship). |
| `catch_delay_s` | **`0.6`** | sec | **The Catch (§13).** Anticipation window between drop and constraint engagement. Tuning range 0.4–0.8: below 0.4 reads as "still instant"; above 0.8 reads as "broken / unresponsive". |
| `catch_velocity_loss_pct` | **`0.30`** | 0..1 | Fraction of the ship's RADIAL velocity component killed at the catch moment. Tangential survives → slingshot still works. |
| `catch_camera_shake` | **`6.0`** | px | Camera shudder magnitude at the catch. Applied as a single random offset that decays through `shake_decay_rate` in [`framing_camera.gd`](framing_camera.gd). |
| `tension_flash_duration` | **`0.12`** | sec | How long the rope renders thicker / white-tinted at the catch moment. |
| `release_snap_duration` | **`0.6`** | sec | **M5.6.7.** Duration of the bow-toward-velocity chase at release. Bow exponentially tracks the LIVE velocity direction each frame, not a frozen target — as velocity drifts during recovery, bow follows → natural arc. Lower (0.4) for a snappier exit; raise (0.8) for slower. During this window the player's wheel input is overridden; normal control resumes after. |
| `release_track_rate` | **`5.0`** | per sec | **M5.6.7.** Per-second exponential rate at which the bow chases live velocity during the release window. ~5.0 closes 95% of any angle gap within `release_snap_duration`. Higher (8.0) = bow snaps quickly to velocity (less arc visible). Lower (3.0) = bow lags more (more visible arc as velocity drifts). |
| `sag_amplitude` | **`24.0`** | px | Max perpendicular sag depth on the chain during DEPLOYED_FLYING. Scales by slack ratio — rope near full extension renders straight. Top-down "sag" reads as the chain swimming, not literal gravity. |
| `swing_align_rate` | **`2.0`** | per sec | Hull auto-rotation lerp rate. **Raised from 1.0 → 2.0 in M5.6.6** so the bow tracks the leaned target in ~0.5s — fast enough for the player to react against. Layers additively with manual steering. |
| `swing_align_min_speed` | `5.0` | px / sec | Below this tangential speed, auto-rotation is suppressed. |
| `swing_align_lean_degrees` | **`12.0`** | deg | **M5.6.6 outward lean.** Auto-rotation target is biased this many degrees radially outward from the true tangent. Player must counter-rotate to align the bow with true tangent for max tangential thrust + sweet-spot eligibility. Reduced from 15° → 12° after feel-test (less prominent off-axis pull). Set to 0 to restore pure-tangent auto-rotation; raise (20°) for a more demanding correction. |
| `player_lean_authority_degrees` | **`20.0`** | deg | **M5.6.7/8 wheel = lean control.** During BITTEN, A/D no longer rotate the bow in world frame — they shift the auto-rotation target inward/outward in rope-frame by `steer * sign(vel × outward) * player_lean_authority_degrees`. The `sign(vel × outward)` term (M5.6.8) flips the steer based on swing direction: in CCW orbits A→inward / D→outward; in CW orbits A→outward / D→inward. Result: A and D always feel consistent in physical space regardless of which way the ship is spinning. Tune down (10°) for finer correction; up (30°) for more reach. ship.gd skips the world-frame angular_velocity update during BITTEN so the two systems don't double-count. |
| `swing_drag` | **`0.4`** | per sec | **Phase 2.** Replaces ship.gd's `forward_drag` and `lateral_drag` while DEPLOYED_BITTEN. At 0.4, velocity is ~5% of peak after 6s — visibly decays. M5.6.6: `forward_drag` STAYS at this low value through the entire recovery window (forward momentum carries); only `lateral_drag` lerps back to normal. |
| `swing_wheel_responsiveness` | **`0.7`** | 0..1 | **Phase 2 / M5.6.6.** Multiplier applied to `max_turn_rate` and `turn_accel` while BITTEN. Raised from 0.5 → 0.7 so the player has enough authority to correct against the outward-lean and earn the sweet-spot. 0.0 = fully committed, no steering. 1.0 = no muting. Lerps back to 1.0 over `recovery_duration_s`. |
| `recovery_duration_s` | **`1.5`** | sec | **Phase 3.** Time over which `swing_wheel_responsiveness` and `lateral_drag` lerp back to normal after W-press. (`forward_drag` stays low for the whole window — M5.6.6 heavy-release.) Lower (0.8) for snappier exit; raise (2.0) for a more leisurely follow-through. |
| `sweet_spot_perfect_window_degrees` | **`4.0`** | deg | **M5.6.9.** Inner (perfect) tier. Bow within ±4° of true tangent triggers `sweet_spot_perfect_bonus_pct` on release and renders the rope bright gold. |
| `sweet_spot_window_degrees` | **`8.0`** | deg | **M5.6.7/9.** Outer (aligned) tier band. Bow within ±8° but outside the perfect window triggers `sweet_spot_bonus_pct` on release and renders the rope amber. Outside ±8° = no bonus, rope renders normal brown. |
| `sweet_spot_perfect_bonus_pct` | **`0.80`** | 0..1 | **M5.6.9.** Forward-velocity bonus on a release inside the perfect window. Default +80% — substantial reward for nailing the tangent. |
| `sweet_spot_bonus_pct` | **`0.40`** | 0..1 | **M5.6.6/9.** Forward-velocity bonus on a release inside the outer (aligned) window but outside the perfect window. Default +40%. Set both this and `sweet_spot_perfect_bonus_pct` to 0 to disable the mechanic entirely. |
| `sweet_spot_aligned_color` | amber (`0.85, 0.65, 0.35, 1.0`) | Color | **M5.6.9.** Rope color while in the aligned (outer) tier. Thickness 1.5×. |
| `sweet_spot_color` | bright gold (`1.0, 0.9, 0.5, 1.0`) | Color | **M5.6.7/9.** Rope color while in the perfect tier. Thickness 2×. Discrete cutover at the perfect-window boundary — no gradient. |
| `release_camera_punch` | **`8.0`** | px | **Phase 3.** Directional camera offset magnitude at the release moment, aligned with the ship's exit-velocity direction. Reuses `framing_camera.shake_decay_rate`. Slightly stronger than `catch_camera_shake` to mark the "prize." |
| `spray_duration` | **`0.3`** | sec | **Phase 3.** How long the water-spray stub (six short fanning lines from the bow) renders after release. |
| `spray_color` | light blue (α=0.8) | Color | **Phase 3.** Tint of the spray lines. |
| `anchor_color` | near-black (α=1.0) | Color | Deployed anchor square color. |
| `ghost_color` | near-black (α=0.4) | Color | AIMING ghost color. |
| `rope_color` | dark brown (α=0.9) | Color | Rope line color. |
| `rope_thickness` | `2.0` | px | Rope stroke width. |
| `anchor_size` | `12.0` | px | Side length of the square anchor visual. |

**Retired in M5.6.3** (deleted exports): `bite_impulse_speed`,
`bite_impulse_min_speed`, `whip_accel`, `whip_ref_speed`,
`whip_max_scale`, `whip_min_speed`, `rope_stiffness`, `rope_damping`,
`rope_hard_damp`, `rope_max_stretch`, plus `bank_*` on ship.gd. See
PIRATE_GAME_DESIGN.md §13 for the design rationale.

**Tuning playbook (Phase 1 — The Catch):**
- *Catch still feels instant* → raise `catch_delay_s` toward 0.8.
- *Catch feels broken / unresponsive* → lower `catch_delay_s` toward 0.4.
- *Catch is too jarring on radial deceleration* → lower
  `catch_velocity_loss_pct` (0.0–0.3 range). Set to 0 to remove the
  spike entirely; the rigid pin alone still kills outward radial vel.
- *Tension flash invisible* → raise `tension_flash_duration` (try 0.2)
  or thicken the multiplier inside `_draw_taut_rope()`.
- *Chain sag invisible* → raise `sag_amplitude` (try 40).
- *Camera shudder unfelt* → raise `catch_camera_shake` (try 10–12).
  *Shudder lingers* → raise `shake_decay_rate` in framing_camera.gd.

**Tuning playbook (post-catch swing — Phase 2):**
- *Hull doesn't track the swing arc / bow stays pointed wherever* →
  raise `swing_align_rate`. Default 1.0 is deliberately heavy.
- *Hull spins on its own when parked* → raise `swing_align_min_speed`.
- *Swing feels "on rails" / robotic* → raise `swing_drag` (sooner
  decay so the player has to keep working) or raise
  `swing_wheel_responsiveness` (more player say).
- *Swing feels uncommitted / still drifty* → lower
  `swing_wheel_responsiveness` toward 0.3 or raise `swing_align_rate`
  toward 2.0.
- *Swing decays too fast (~2s)* → lower `swing_drag` (try 0.1 or 0.08).
- *Swing never decays / orbits forever* → raise `swing_drag` (try 0.3+).
- *Wheel feels useless during swing* → raise
  `swing_wheel_responsiveness` toward 0.7.
- *Wheel feels too normal during swing* → lower
  `swing_wheel_responsiveness` toward 0.25 (the original §13 spec).
- *Strict-tangent feels like "stuck on a wall"* → the slack short-
  circuit may not be triggering. Check `_effective_rope_length` is
  set in `_do_catch()` and that `d <= _effective_rope_length` short-
  circuits in `apply_rope_constraint`.
- *Ship snaps into the circle hard on catch at high speed* → should
  not happen with adaptive `_effective_rope_length`. If it does,
  verify `_do_catch` sets it via `maxf(d, rope_length)`.
- *Slingshot is too easy / cheesy* → lower `rope_length` (tighter
  circle is harder to position) or raise `bite_sail_threshold`.
- *Full sails mid-swing don't seem to accelerate* → look at bow
  alignment. Thrust acts along the bow; strict tangent projects out
  any radial component. Until the heave brings the bow into the
  tangent direction, only the projected tangential portion of thrust
  matters. The bow + heave lerp takes ~1s to align.

**Tuning playbook (release & recovery — Phase 3):**
- *Recovery feels too long ("give me my wheel back NOW")* → lower
  `recovery_duration_s` toward 0.8.
- *Recovery feels too short ("snap-back is back")* → raise toward 2.0.
- *Want to enable the apex-timing bonus* → set
  `sweet_spot_bonus_pct = 0.2` (or higher). Widen
  `sweet_spot_window_degrees` if hitting the window feels too hard;
  shrink it for a more precision-rewarding release.
- *Camera punch on release feels unfelt / too strong* → tune
  `release_camera_punch` (default 8.0). Decay speed is controlled by
  `shake_decay_rate` on the camera.
- *Spray reads as flicker rather than spray* → could be switched to
  deterministic seeds later; for now, raise `spray_duration` to 0.5
  for more dwell.
- *Sweet-spot fires at the wrong angle* (M5.6.6): the check is now
  bow ⊥ rope (= bow aligned with tangent at release). If players
  consistently miss the window, widen `sweet_spot_window_degrees`
  or lower `swing_align_lean_degrees` so less correction is needed.

**Tuning playbook (M5.6.6 feel pass):**
- *Outward lean reads as "the bow is broken"* → lower
  `swing_align_lean_degrees` to 10 or 8 (default 12 already reduced
  from 15 after feel-test).
- *Outward lean does nothing / hull seems to track tangent already*
  → raise to 20°, and verify `swing_align_rate` is high enough that
  the bow actually reaches the leaned target each tick.
- *Wheel input during swing has no effect on the bow* (M5.6.7
  regression): check ship.gd's `in_bitten` branch is skipping the
  world-frame wheel update, AND check anchor.gd's
  `apply_rope_constraint` is reading `ship.wheel.steering` and
  adding `steer * player_lean_authority_degrees` to the lean
  target. Both must be in place.
- *Wheel lean control too sensitive / overshoots* → lower
  `player_lean_authority_degrees` to 12-15.
- *Wheel lean control can't reach the sweet-spot window* → raise
  `player_lean_authority_degrees`, OR widen `sweet_spot_window_degrees`.
- *Sweet-spot still invisible* → verify default lean (12°) is
  greater than `sweet_spot_window_degrees` (default 8°). If they're
  equal/inverted, the bow sits inside the window by default and
  there's no correction goal.
- *Release rotation reads as too fast* → raise
  `release_snap_duration` toward 0.8, OR lower `release_track_rate`
  toward 3.0.
- *Release rotation reads as too slow* → lower
  `release_snap_duration` toward 0.4, OR raise `release_track_rate`
  toward 8.0.
- *No visible arc on release* → lower `release_track_rate` so the
  bow lags more behind live velocity. The arc comes from the gap
  between bow direction and velocity direction during recovery.
- *Forward momentum carries TOO long after release* → bump
  `forward_drag` back into the post-recovery range, OR re-enable
  the lerp (set `fwd_drag = lerpf(forward_drag, anchor.swing_drag,
  swing_factor)` in ship.gd).
- *Rope gold blend too subtle* → brighten `sweet_spot_color` toward
  white, or increase the thickness multiplier in `_draw_taut_rope`.
- *Sweet-spot fires too easily / too rarely* → tune
  `sweet_spot_window_degrees` (8 = strict, 25 = forgiving).
- *Bonus overpowering / underwhelming* → tune `sweet_spot_bonus_pct`
  (0.15 / 0.35).

---

## Framing Camera (M5.5) — [`framing_camera.gd`](framing_camera.gd)

Top-level Camera2D in [`main.tscn`](main.tscn). Frames the Ship plus
every player with `is_ashore = true`. Target position = centroid; target
zoom = the largest that still fits all tracked entities within
`viewport − 2 * padding_px`, clamped to `[min_zoom, max_zoom]`. Position
and zoom both lerp toward target each frame.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `min_zoom` | `0.5` | unitless | Most zoomed out. Lower = wider view (smaller world on screen). |
| `max_zoom` | `1.5` | unitless | Most zoomed in. Caps how close the camera gets when everyone is bunched together. |
| `padding_px` | `240.0` | px | Minimum gap between any tracked entity and the viewport edge. |
| `smooth_rate` | `5.0` | per sec | How fast position and zoom chase the target. Higher = snappier. |
| `swing_lead_distance` | `80.0` | px | **M5.6.1.** Max camera offset toward the ship's velocity vector while the anchor is biting. Lets the camera "look ahead" into the swing arc. Suppressed when any player is ashore (to avoid shoving them off-screen). |
| `swing_lead_ref_speed` | `150.0` | px / sec | Tangential speed at which the lead offset saturates. |
| `swing_zoom_padding` | `120.0` | px | Extra padding added to the bbox during a taut swing → camera pulls back, selling the speed sensation. |
| `shake_decay_rate` | `15.0` | per sec | **M5.6.3.** Lerp rate at which the catch shudder offset decays back to zero. Higher = snappier jolt that fades fast. Triggered via `shake(magnitude)` from anchor.gd's `_do_catch()`. Applied via Camera2D's built-in `offset` so the framing lerp doesn't chase the shake. |

---

## HUD Treasure Map (M5 Phase 2) — [`hud_treasure_map.gd`](hud_treasure_map.gd)

Square parchment panel on the right side. Slides in on cabin claim,
slides out on release. Shows EITHER the treasure-map fragment or the
full world texture, depending on `cabin.show_world_map`. Both views
auto-fit the panel with **integer pixel zoom** for crisp pixel art at
any source resolution. A small header label ("TREASURE MAP" /
"WORLD MAP") shows which view is active.

**Recommended fragment sizes:** anything from 32×32 to 256×256 works.
At the default `panel_size_fraction = 0.9` (810 px panel side at
900px viewport):
- 32×32 → 25× zoom (huge chunky pixels)
- 64×64 → 12× zoom (chunky)
- 128×128 → 6× zoom (medium)
- 256×256 → 3× zoom (small pixels, lots of detail)

The shape need not be square — non-square textures are centered in
the panel with letterboxing.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `panel_size_fraction` | `0.45` | unitless, 0..1 | Square side as a fraction of viewport height. Raised from 0.225 → 0.45 so the panel area is ~4× larger; the bottom-left corner stays in the same place (the panel grows upward and rightward). Texture is fit so its LARGEST dimension exactly equals the inner-area side — no buffer along the dominant axis, aspect ratio preserved. |
| `panel_margin` | `24.0` | pixels | Right/top/bottom inset. |
| `bg_color` | dark parchment (α=0.9) | Color | Backing color. |
| `border_color` | warm tan | Color | Panel frame. |
| `border_thickness` | `3.0` | pixels | Frame stroke width. |
| `inner_padding` | `8.0` | pixels | Gap between the border and the rendered map. |
| `fade_seconds` | `0.15` | seconds | Open/close fade duration. |
| `placeholder_color` | tan (α=0.8) | Color | Color of the "NO MAP" / "NO WORLD" placeholder text. |
| `header_color` | tan (α=0.95) | Color | Color of the "TREASURE MAP" / "WORLD MAP" label above the panel. |
| `header_size` | `18` | pt | Header font size. |

---

## HUD Victory (M5 Phase 2) — [`hud_victory.gd`](hud_victory.gd)

Full-screen overlay shown when either P1 or P2 emits `treasure_collected`
(M5.5: dig moved off the ship onto the player). Pauses the tree (freezes
the ship) and reloads `main.tscn` on any key.

| Parameter | Default | Units | What it does |
|---|---|---|---|
| `bg_color` | black (α=0.75) | Color | Tint covering the screen. |
| `title_text` | `"TREASURE FOUND"` | string | Main message. |
| `subtitle_text` | `"Press any key to sail again"` | string | Restart prompt. |
| `title_color` | cream | Color | Title color. |
| `subtitle_color` | light gray | Color | Subtitle color. |
| `title_size` | `72` | pt | Title font size. |
| `subtitle_size` | `24` | pt | Subtitle font size. |
| `fade_seconds` | `0.4` | seconds | Fade-in duration. |
| `input_lockout_seconds` | `0.5` | seconds | Brief window after victory where input is ignored, so the same key that landed the dig doesn't instantly restart. |

---

## Input Map — [`project.godot`](project.godot)

Not script-level tunables, but worth knowing where the keys live. Edit via
**Project → Project Settings → Input Map**.

### Key roles (station-independent terminology)

| Role | Name in code | P1 | P2 | Used for |
|---|---|---|---|---|
| **Direction keys** | `<prefix>_up/down/left/right` | W / A / S / D | ↑ / ← / ↓ / → | Walking; wheel steering; (formerly) cabin scroll |
| **Interaction key** | `<prefix>_interact` | E | Enter | Claim / release any station |
| **Action key** | `<prefix>_tack` | Q | / | Sails: throw a tack. Wheel: drop / retract the bridge (M5.5). Cabin: toggle treasure map ↔ world map. Ashore: hold to dig (M5.5). |

**Wheel-station overloads (M5.6):** at the Wheel, the Direction keys
have extra meanings beyond steering:
- `_down` (S / ↓) — **hold** to aim the anchor (steering is suppressed
  during AIMING; A/D becomes aim-shift). Release to drop.
- `_up` (W / ↑) — cancel a mid-aim, or raise a deployed anchor.

> The "action key" name (`_tack` internally) reflects its origin as the
> tack-throw key. Its meaning is station-context-dependent: the same key
> does different things depending on which station the player occupies.

---

## How to tune

The feel-testing loop (see [CLAUDE.md](CLAUDE.md)):

> implement small slice → play it → describe what feels wrong in plain
> language → adjust the tunable values → repeat.

When asking Claude to tune, name the parameter and target direction
(*"raise lateral_drag a bit, ship is still skidding through turns"*).
Vague feedback like *"feels off"* is fine too — but a directional hint
makes the next iteration faster.
