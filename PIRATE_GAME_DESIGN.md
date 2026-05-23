# Salt & Sail — Game Design Document (v1)

> A local two-player co-op pirate game. Both players share one ship and run between
> stations to sail it together. v1 focuses on the core feel: cooperative sailing
> toward treasure while dodging hazards. No combat yet.
>
> This document is the brief. Hand it to Claude Code and build the milestones in order.

---

## 1. Concept

Two players, one keyboard, one ship. Inspired by *Lovers in a Dangerous Spacetime*:
neither player can sail the ship alone — they must coordinate, talk, and swap
stations under pressure. v1 is a relaxed-but-tense treasure run: read the map,
steer toward the X, manage your sails for the wind, and don't hit the rocks.

**Platform:** Godot 4 (GDScript). Free, open source, excellent 2D pixel pipeline,
clean readable code that an AI agent can iterate on well.

**View:** Top-down (bird's-eye). The ship is seen from above on an open sea.

**Art:** Placeholder shapes and flat colors for now (ship = a colored polygon,
players = small colored circles, hazards = gray shapes, treasure = an X). Real
pixel art is a later pass once the game feels good.

---

## 2. The Core Loop (v1)

1. The ship spawns at sea. A treasure map (corner of screen / toggle key) shows
   one or more **X** marks at world coordinates.
2. **Player A** steers the wheel; **Player B** manages the sails (raise/lower to
   control speed). Roles are not fixed — either player can run to any station.
3. They sail toward an X, adjusting heading and speed, avoiding **rocks, reefs,
   and whirlpools** along the way.
4. On reaching an X, the ship must come to a near-stop over the spot; a player
   runs to a **dig** action to collect the treasure.
5. Collect all treasure on the map → win screen. Hitting a hazard → damage /
   fail state (see §6).

The fun comes from **forced cooperation**: the steerer can't also manage sail
speed in a tight channel; the players must communicate.

---

## 3. Stations & Controls

Players move their character around the ship deck and "use" a station when
standing on it. Only one player per station at a time.

| Station | What it does | Notes |
|---|---|---|
| **Wheel** | Turns the ship left/right (changes heading) | Turn rate depends on current speed — barely turns when stalled |
| **Sails** | Raise / lower sails in steps (e.g. 0%–100%) | More sail = more thrust, BUT thrust also depends on wind angle (see §4) |
| **Map** | Toggles a treasure map overlay showing X marks + ship position | Can be a station OR a global toggle key — start with a global key for simplicity |
| **Dig** | When ship is near-stationary over an X, collect treasure | Only active when on-target and slow enough |

### Suggested keyboard layout (placeholder — make it configurable)

| Action | Player 1 | Player 2 |
|---|---|---|
| Move up / down / left / right | W A S D | Arrow keys |
| Interact / use station | E | Right Shift or `.` |
| (Map toggle) | M (global) | M (global) |

> Keep an `input_map` config so keys are easy to rebind. Two players on one
> keyboard means avoiding key overlap and being mindful of keyboard rollover
> (cheap keyboards can't register many simultaneous keys — keep simultaneous
> held keys low and test early).

---

## 4. Sailing Model (the heart of the game)

Keep the physics simple but make wind matter, because wind is what makes the
sail station meaningful and forces teamwork.

- **Ship has:** position, heading (facing direction), velocity, sail level (0–1).
- **Wind has:** a direction and a constant strength (v1: constant, maybe slowly
  rotating later).
- **Thrust** = `sail_level * wind_strength * alignment_factor`, where
  `alignment_factor` is high when the ship sails with the wind and low (or zero)
  when sailing straight into it. Sailing into the wind should feel sluggish so
  the steerer and sail-handler have to think about heading vs. wind.
- **Steering:** turn rate scales with speed. A stalled ship turns very slowly;
  this creates real tension near hazards.
- **Drag/inertia:** the ship should glide and feel heavy, not stop instantly.
  Coming to a stop over an X should require planning, not braking.

Show wind direction on screen (a simple arrow / pennant) so players can read it.

## 4b. Two-Sail / Called-Tack — DEFERRED to M4.5 (M4 still ships ONE sail)

[Unchanged from prior: M4 = one sail + wind + no-go cone + tacking.
 Backbone = Mechanic 2 (split control). Stakes = Mechanic 1
 (momentum tax / irons). Mechanic 3 rejected. #1 dial = irons
 severity. Do NOT build until M4 proves tacking fun.]

RESOLVED — tack direction:
Geometry forces the tack direction. The steerer owns ONLY the
timing decision ("when"). No port/starboard choice. Rationale:
one clean decision under pressure > two muddy ones; keeps the
call a pure timing handoff ("TACKING NOW!"), not a navigation
mouthful.

Strong implication to verify in M4.5 feel-test (not locked):
Because direction is forced, the sail handler's manoeuvre input
likely needs only ONE timed "throw sail across" key, NOT left/
right. Game knows the correct side. This:
  - drops manoeuvre sail from 2 keys to 1
  - kills the "two players both press L/R" muddle
  - keeps P1/P2 clusters tight, low keyboard rollover
Sail handler's full job becomes: main sail up/down (power) +
one timed throw key (tack assist).

Accepted cost:
Sail handler is PURELY REACTIVE during the tack itself (listen,
watch, hit the beat). This concentrates — does not add — the
existing risk: if the timing window is too forgiving, the sail
handler's tack role becomes a button-press-on-cue. Raises the
stakes on tuning the timing window + irons penalty correctly.

Where sail handler depth actually lives (already in Mechanic 1):
NOT a second decision inside the tack. It's the main-sail power
management BRACKETING the tack — drop to pivot clean, re-raise to
rebuild speed. Tack beat = dramatic punctuation; power management
= the continuous judgment. Do NOT add in-tack decisions to
compensate (that's the rejected heavier post-v1 design).

Status: SHIPPED in M4.5 (2026-05-20). See TUNING.md "M4.5 — Irons
cone & called tack" for the parameter map, and ship.gd for the
TackState enum + state machine. Behaviour delivered:
  - Irons cone (60° default) drops alignment to 0.05 while inside.
  - Two-phase timing: 1.5s yellow countdown → 0.5s orange window.
  - Q (P1) / `/` (P2) is the throw key, read by sails.gd while
    occupied; throw during yellow = false-start IRONS_STALLED.
  - Successful throw applies a forward impulse scaled by
    `(1 - sail_level)` AND a 1.5s grace boosting alignment to 0.8.
    Folded sails ≈ 65% max-speed boost; full sails ≈ 10%.
  - Sail-handler decision = whether to drop sails BEFORE the
    throw (bigger impulse, less thrust on the new tack) — matches
    the §4b power-management framing.
A second physical sail remains deferred; not needed so far.

## §4b addendum — Tack Indicator (M4.5 polish)

Shared top-left HUD. Communicates BOTH continuous irons/wind state AND 
discrete tack events. Two visual channels:

- Countdown (continuous): ring filling around sail icon. Yellow during 
  1.5s countdown, transitions to orange when window opens. Sail icon 
  pulses during orange window.
- Verdict (one-shot, ~0.4s): green burst + sail-icon swing on success; 
  red burst + shudder on failure. Returns to idle after.
- Ambient: sail icon tilts to show wind direction; background tints when 
  ship enters irons cone (even when no tack is active).

Every color cue paired with a motion/shape cue (pulse, swing, shudder) 
for legibility and accessibility. Decision deferred to feel-test: 
whether indicator should grow toward screen center during orange window 
to demand attention, or stay corner-pinned.

Status: SHIPPED (2026-05-20). Implemented in hud_sails.gd
(ring + pulse + swing/shudder + ambient wind tilt) and
hud_irons_overlay.gd (the full-screen red tint while in cone).
Feel-test iteration: ring DRAINS clockwise during the orange
window — when it hits empty, the tack fails. This proved more
readable than a static full ring as a timing indicator.
Decision on "grow toward screen center": not needed; corner-
pinned indicator + draining ring + screen tint already commands
sufficient attention.

---

## §4 / §4b addendum — Irons Cone Visualization (M4.5 polish)

Render the 60° irons cone as a translucent red wedge on the water,
anchored to wind direction (NOT ship heading), extending ~2 ship-lengths
forward from the ship and fading at its edges.

- Anchored to wind: the wedge stays put as the ship rotates, so players
  internalize wind as the fixed reference frame.
- Binary intensity: matches the physics (in-cone vs out-of-cone). No
  gradient zones the model doesn't have.
- Hidden when sails are at 0%: alignment is irrelevant when not under
  sail; removing the wedge declutters the "preparing to tack" moment.
- Coexists with the wind arrow from §4 (arrow = direction, wedge =
  danger zone). Revisit whether to delete the arrow after feel-testing.

Open: tune wedge length and fade for readability vs. clutter against
hazards and treasure X on the same water.

Status: SHIPPED (2026-05-20). Implemented in irons_zone.gd as a
child of Ship that counter-rotates each frame to stay anchored to
the wind in world space. Apex at ship.position, wedge opens in
the -wind_direction. Polygon uses arc_segments=16 along the
curved far edge. Length defaults to 2 * ship_length, alpha 0.18.
Wind arrow retained — direction and danger zone read as
complementary information channels.

---

## 5. Hazards

Placed in the world between spawn and the treasure Xs.

| Hazard | Behavior |
|---|---|
| **Rocks** | Static. Collision = hull damage. |
| **Reefs** | Static, shallow zones. Slow the ship and/or chip damage while inside. |
| **Whirlpools** | Static center that pulls the ship's velocity toward it within a radius. Strong near the center. Forces players to power around it. |

v1: hand-place a small number of hazards to create 1–2 deliberate "pinch points"
between spawn and treasure. Procedural generation is out of scope for v1.

---

## 6. Damage & Fail State

- The hull has **HP** (e.g. 100).
- Hitting a rock = chunk of damage + brief knockback. Sitting in a reef = slow
  drain. Whirlpool itself doesn't damage (it just drags you into things).
- At 0 HP: **game over** screen with a retry button. Keep it forgiving in v1 —
  generous HP so a single mistake isn't fatal; the goal is to learn the feel.
- Repair is **out of scope for v1** (it's a later station). v1 = don't sink.

---

## 7. Win State

- Map has N treasure Xs (start with 1, then try 3).
- Collect all → **Victory** screen showing time taken (and treasure count).
- Add a retry / next-map button.

---

## 8. Explicit v1 Scope

**In v1:**
- One shared ship, two players, top-down.
- Wheel + sails + map + dig stations.
- Wind-based sailing model.
- Rocks, reefs, whirlpools.
- Hull HP + game over + victory screens.
- Placeholder art (shapes/colors).

**NOT in v1 (later milestones):**
- Cannons, loading, firing.
- Enemy / cargo ships, boarding, looting.
- Storms, day/night, weather changes.
- Procedural generation. (Note: deterministic loading of a hand-painted PNG
  world map is NOT procgen — it's authored content in a different format.)
- Real pixel art and sound.
- Online multiplayer.


Resist scope creep. Get the sailing feel *fun first*.

---

## 9. Build Milestones (do these in order with Claude Code)

Each milestone should end in something **playable and testable**.

**M0 — Project setup**
Create a Godot 4 project. One main scene. A flat blue background = the sea.
Confirm it runs.

**M1 — A ship that moves**
A ship sprite (placeholder polygon) with heading + velocity. Hardcode constant
thrust. One player can steer it with the wheel keys. Tune until turning *feels*
like a boat (heavy, momentum-y).

**M2 — Two players on the deck**
Two character markers that walk around a fixed ship deck area. Collision so they
stay on the ship. Each uses their own control set.

**M3 — Stations**
Define wheel and sails as positions on the deck. A player standing on a station
and pressing interact "occupies" it. Wheel controls heading; sails set sail
level 0–1. Test: one player steers while the other changes speed.

**M4 — Wind & real sailing model**
Add wind direction + strength. Implement the thrust formula (§4). Add an
on-screen wind indicator. Tune until sailing with vs. against the wind feels
clearly different and the two stations genuinely depend on each other.
> NOTE: M4 ships ONE sail only. The two-sail / called-tack design is
> deferred to M4.5 — see §4b. Do not build sail #2 in M4.

**M4.5 — Called tack (SHIPPED — see §4b)**
Irons cone + two-phase tack timing (yellow countdown → orange window
→ green grace / red fail). Throw key = Q / `/`. Sail-level-scaled
impulse on success creates the "drop sails to pivot, raise after"
power-management loop. Second physical sail remains deferred.

**M5 — World, cabin, and one treasure (SHIPPED)**
The biggest milestone yet. Three new things land together because they only
make sense as a set.

- **World loaded from a hand-painted PNG.** A `WorldMap` script reads a PNG
  and generates the world: each pixel color = one terrain type (deep water,
  shallow water, sand, grass, forest, reef-water). Color palette defined as
  constants in code, one source of truth. Loader is its own script,
  separate from gameplay. Camera follows the ship across the full world.
- **Cabin station.** A third deck station. When a player interacts, a
  treasure map UI appears on the right side of the shared screen. While
  occupying the cabin, that player's direction keys scroll the map
  (not the character). Leaving the cabin closes the map.
  - Cabin occupancy has a real cost: the other player handles BOTH wheel
    and sails alone. This is intentional — going to the cabin is a
    decision, not a free action.
  - All three stations now exist with two players: someone is always
    either running or doing two jobs. Watch for whether this feels like
    productive tension or punishing chaos in playtest.
- **One treasure map, one X, one island.** Start small.
  - The map is a separate hand-drawn PNG — a "fragment" of the true world,
    intentionally imperfect. M5 supports "stained" fragments (just paint
    brown blobs on top in the image editor). "Ripped" (transparent edges)
    and "inaccurate" (deliberately wrong details) come for free in the
    renderer — they're content choices, not code changes.
  - The X is hand-drawn on the map fragment in roughly the right spot.
    The puzzle is partly *which* island, not just where on it.
- **Coastal dig.** Ship pulls up near the X; a player at the dig action
  (deck position TBD) collects the treasure when the ship is slow and
  close enough. No disembarking yet.
- **Victory screen** on collect.

NOT in M5: disembarking, walking on islands, multiple maps, multiple
treasures, multiple islands as required navigation puzzle, ripped/inaccurate
map fragments as a featured mechanic.

> **Shipped:** `world_map.gd` (PNG loader, exact-color palette, spawn +
> treasure markers), `cabin.gd` (map panel; Q toggles fragment ↔ world
> view), `dig_station.gd` (hold Q to dig; green zone circle; hold-to-fill
> bar), `hud_victory.gd` (overlay + tree pause + any-key restart). Irons
> arc gained a radial fade. Key-role terminology (Direction / Interaction /
> Action keys) documented in TUNING.md.

Feel targets to watch in playtest:
- Does the cabin player periodically *return* to re-check the map as new
  terrain comes into view, or do they read it once and leave?
- Does the steerer feel informed by the cabin player's callouts, or are
  they sailing blind?
- Is the 3-stations / 2-players asymmetry creating communication or just
  frustration?

**M5.5 — Disembark & explore (SHIPPED 2026-05-21)**
- **Bridge / docking:** Q at the Wheel (sails must be fully folded) deploys a
  starboard gangplank (~0.3 hull width, centered). State machine:
  STOWED → EXTENDING → OPEN (over water) or LOCKED (outer edge on sand) →
  RETRACTING. While LOCKED, `ship.is_docked = true` freezes the ship.
  Sails cannot be raised while bridge is not STOWED.
- **Player reparenting:** players walk across the bridge polygon; once past
  the midpoint (bridge LOCKED only) they reparent to `/root/Main` and walk
  in world space. Water terrain blocks movement. Crossing back re-parents
  to Ship.
- **On-island dig:** player holds Action key (Q / /) while on sand within
  `dig_distance` (60 px) of the magenta treasure tile. Green zone circle
  shows only while actively digging. Progress bar above player. On full →
  `treasure_collected` → victory overlay.
- **Framing camera:** top-level Camera2D tracks centroid of Ship + all
  ashore players; zooms out to keep all in frame; lerps smoothly.
- **Open question resolved:** ship freezes while bridge is LOCKED (simplest,
  predictable). Anchor mechanic deferred to M5.6.

**M5.6 — Anchor: tethered maneuver (slingshot + brake) [SHIPPED]**

The anchor's primary purpose is the slingshot — a tight pivot maneuver
that conserves speed while changing heading, useful for navigating
tight passages now and (post-v1) for positioning broadsides during
combat. Braking and precision-docking fall out of the same physics as
the degenerate case (zero tangential velocity at drop).

The mechanic went through a Spider-Man-PS4 v1 (M5.6.0–M5.6.2) and was
then **rewritten** along the §13 "heavy ship, natural physics" brief
(M5.6.3–M5.6.9). The character-action affordances (tangential whip,
hull banking, soft damped spring, bite impulse) were all stripped in
favour of a clean Phase-1/2/3 rhythm: anticipation → committed swing →
release. The shipped feel is below; see §13 for the design rationale.

Gesture (P1 wheel example; P2 mirrored on arrows):
- Hold **S**: a translucent anchor marker appears off the ship's stern.
- **A / D** while holding S: aim the anchor left/right of the stern.
- Release **S**: anchor drops; chain pays out (DEPLOYED_FLYING).
- Wait ~0.6s: rope catches (DEPLOYED_BITTEN). Flash + camera shake.
- **A / D** during swing: shift the bow lean inward/outward.
- Press **W**: raise the anchor. Conservation slingshot, recovery ramp.

Behavior (as shipped):
- **Sail gate.** Anchor gesture only available below 76% sails
  (`bite_sail_threshold`). Forces "DROP SAILS!" calls.
- **The Catch (Phase 1).** drop() does NOT instantly engage the rope.
  Ship coasts on current velocity for `catch_delay_s = 0.6s`. Chain
  visibly sags (perpendicular Bezier). At expiry, `_do_catch()` engages
  a rigid land-aware distance pin, kills 30% of the radial velocity
  (catch deceleration), flashes the rope white for 0.12s, and shudders
  the camera. Tangential velocity is preserved — slingshot survives.
- **Adaptive rope length.** `_effective_rope_length` is set at catch
  time to `max(d_at_catch, 20px)` — rope catches the ship wherever it
  actually is, no snap-back at high speed, no slack zone in the brake.
  `rope_length` (150 px ≈ 1× ship_length) becomes a design hint for
  slingshot sizing rather than a hard radius.
- **The Swing (Phase 2).** Strict tangent every tick: ALL radial
  velocity (inward + outward) is killed on the circle, so the ship
  is committed to the arc. `swing_drag = 0.2/sec` overrides forward
  + lateral drag (low-glide swing). `swing_wheel_responsiveness = 0.7`
  mutes the wheel's torque cap. Wind/sail thrust still contributes
  (head-on slows, tail-on builds). Irons state machine suppressed.
- **Wheel = rope-frame lean control (M5.6.7).** During BITTEN, the
  wheel doesn't rotate the bow in world frame. Instead A/D shift the
  auto-rotation target inward/outward by `steer * sign(vel × outward)
  * player_lean_authority_degrees (20°)`. The sign-of-cross factor
  (M5.6.8) makes A always mean "inward" and D always "outward" in
  physical space, regardless of orbit direction (CCW or CW).
- **The Release (Phase 3).** W during BITTEN transitions to RAISING.
  Conservation of tangential velocity is automatic. Discrete sweet-
  spot bonus (M5.6.9):
    - Bow within ±4° of true tangent → +80% (perfect).
    - Bow within ±8° but outside the perfect window → +40% (aligned).
    - Outside → no bonus.
  Rope renders three discrete colors in BITTEN to telegraph the tier:
  brown (no bonus) → amber (aligned) → bright gold (perfect), with
  thicknesses 1× / 1.5× / 2×.
- **Recovery ramp.** `swing_wheel_responsiveness` and `lateral_drag`
  lerp back to normal over `recovery_duration_s = 1.5s` after release.
  `forward_drag` stays at `swing_drag` for the whole recovery (forward
  momentum carries through the follow-through).
- **Heavy-release bow chase.** Bow exponentially tracks LIVE
  `ship.velocity.angle()` over `release_snap_duration = 0.6s` (rate
  ~5/sec). As velocity drifts during recovery, the bow follows →
  natural arc rather than a frozen-target snap.
- **Release VFX.** Directional camera punch aligned with exit
  velocity (`release_camera_punch = 8 px`) and a brief water-spray
  stub (6 randomized lines from the bow over 0.3s).
- **Aim arc.** ±90° (perpendicular either side).
- **Baseline turn rate cut to 0.5 rad/s** (deep water 0.35) — anchor
  is the primary cornering tool; manual steering for fine adjustments.

Tuning target (write this down before iterating):
A good slingshot lets the ship change heading by 90°+ in roughly one
ship-length of space while losing < ~30% of its incoming speed. If we
can hit this, the maneuver will work both for tight navigation and
(post-v1) for repositioning broadsides under fire. If we can't, the
mechanic isn't earning its place and we should reconsider.

Feel targets to watch:
- Does the slingshot feel like a *decision* (when to drop, where to
  aim, when to raise) or a button I press because it's there?
- Does the "drop sails → drop anchor → swing → raise sails on new
  heading" rhythm feel cooperative, or does the steerer call all the
  shots while the sail handler just executes?
- Does braking-as-degenerate-slingshot feel natural for docking, or
  do players want an explicit "stop" mode?
- Sail handler: are they making interesting power decisions
  *between* anchor calls, or just waiting for the next "DROP!"?

NOT in M5.6:
- Variable rope length (gated on slingshot working at all).
- Anchor damage / rope breaking.
- Anchor as a separate station.
- Any combat-related tuning — note the use case, don't build for it.

POST-v1 NOTE:
The slingshot's combat job is repositioning broadsides — letting the
steerer present a clear shot for a gunner while under threat. When
combat arrives, expect a tuning pass on the slingshot against this
specific use case. Do not over-fit to it now.

**M6 — Hazards & damage**

Hand-painted terrain becomes live hazard. The fail condition arrives:
ships can sink. No repair in v1 — see §11 backlog for wood/repair.

Hazards (all loaded from the world PNG, all terrain, no placed entities):
- **Rocks** — NEW palette entry, grey `#808080`. Hard walls; the ship
  cannot enter a grey pixel. Collision = large damage + bounce + brief
  wheel-stun.
- **Sand** — already loaded by §12. Gains damage behavior: impact above
  `sand_impact_speed_fraction` of cruise speed deals damage scaled with
  impact velocity. Below threshold, sand is free — this protects the
  M5.5 gentle-docking flow.
- **Reef-water** — already loaded by §12 (purple). Gains damage
  behavior: damage while moving, scaled with current speed. A small
  floor speed (`reef_min_speed_fraction`) gates damage — stationary
  ships in reef are safe. Source of motion doesn't matter (wind-push,
  anchor swing, manual sailing all damage equally).

Damage specifics:
- Hull HP: 100 (per §6).
- Rocks are physical walls. Ship cannot push through. Bounce direction
  = the pixel-wall normal (corners use the averaged normal of adjacent
  rock pixels). `rock_bounce_restitution` ~ 0.45 — bounces preserve
  some velocity but lose energy.
- Rock stun (1.0s): the WHEEL station is unresponsive. Sails, anchor,
  dig, cabin, and player movement all still work. The intended co-op
  beat: steerer loses agency for a second, partner scrambles to drop
  sails / drop anchor to recover.
- Sand impact damage fires once per impact event, not as a continuous
  drain. Beached/docked ships do not bleed HP.
- Anchor swing into a rock: breaks the swing (state → RAISING /
  recovery), applies normal bounce + stun.

HP & visuals:
- HUD bar at the top of the shared screen. Drains visibly; brief flash
  on damage tick.
- Diegetic sprite degradation at 66% / 33% / 10% HP thresholds.
  Placeholder = color shift + slight listing angle. Cracks/smoke/water
  effects come in M7 polish or M8+ art pass.
- No regeneration. Damage is permanent within a run.

Failure (0 HP):
- Game-over screen with a "Retry" button.
- Retry resets: ship at spawn, all treasures uncollected, full HP,
  players on deck (any player who was ashore at the moment of sinking
  reappears at spawn on the ship).
- No sinking animation in v1. Promote to M7 polish if playtest asks
  for it.

Damage feedback (placeholder-art-friendly):
- Camera shake on rock impact (significant) and on sand impact (light).
- 1-frame white flash on the ship sprite on any damage event.
- HUD bar pulse/flash on damage tick.

Tunables (surface at the top of the damage script):
  hull_max_hp                       = 100
  sand_impact_speed_fraction        = 0.30
  sand_impact_damage_per_unit_speed = TBD by feel
  rock_impact_damage                = 25      # ~4 hits to sink
  rock_bounce_restitution           = 0.45
  rock_stun_duration_s              = 1.0
  reef_damage_per_sec_at_cruise     = 10      # ~10s to sink cruising
  reef_min_speed_fraction           = 0.10
  hp_degradation_thresholds         = [0.66, 0.33, 0.10]

Feel targets to watch in playtest:
- Sand 30% threshold: clear "you were going too fast", or arbitrary?
- Rock bounces: reactive ("I crashed → I bounced") or random ("why
  did it kick me that way")?
- Wheel-only stun: does the partner actually get to *save* the ship,
  or is 1s too short for a useful callout?
- Reef floor speed: do players learn to anchor through reefs, or does
  the rule feel like an exploit?
- HUD vs. sprite: do players read damage off the bar or the ship?
  Tells us whether the diegetic cue is earning its keep.

NOT in M6:
- Wood, repair, any HP recovery — see §11 post-v1 backlog.
- Cracks, smoke particles, hull-creak SFX (art/audio passes).
- Sinking animation.
- Localized / per-zone leaks (§11 still defers this).
- Placed (entity) rocks — terrain-only in v1 keeps the PNG-loader as
  the single authoring tool.

HP & visuals (revised 2026-XX-XX — moves §11's "cabin-gated HUD"
experiment forward from M7 polish into M6.0):

- HP bar is HIDDEN by default. It appears ONLY while a player is
  occupying the cabin. This makes the cabin a recurring reason-to-
  return station, not a one-shot map-reading visit, and forces real
  callouts ("how bad are we?" / "go check").
- Diegetic sprite degradation is the ONLY ambient signal of health.
  Four states (so the "critical" reading is unmistakable from sprite
  alone, since the HUD won't catch it):
    [66, 100] — full: clean sprite
    [33,  66] — wounded: color shift toward worn/desaturated
    [15,  33] — heavily damaged: stronger color shift + listing angle
    [ 0,  15] — critical: heavy list + visible twitching / unstable
  Placeholder art = color/tilt only. Cracks/smoke/water come in M7 or
  the M8+ art pass.
- The cabin shows MORE than the HP bar. While occupied, the cabin
  panel will additionally surfaces the ammunition, canons state etc. It will be discussed post v1. 

Sub-Milestones:
M6.0 — HP system + game-over flow. Stub damage with a debug keypress; confirm the retry flow resets everything, including any player who was ashore at sink-time.
M6.1 — Add grey rocks to palette and loader. Make grey pixels impassable walls. Confirm the ship can't enter; no damage yet.
M6.2 — Rock collision: damage + bounce + 1s wheel-stun. Confirm sails/anchor/movement still work during stun. Confirm anchor swing into a rock breaks the swing.
M6.3 — Sand impact damage above the 30%-cruise threshold. Confirm M5.5 gentle docking takes no damage; ramming a beach does.
M6.4 — Reef damage while moving. Confirm wind-push and anchor-swing both damage. Confirm sub-floor drift doesn't.
M6.5 — HUD HP bar.
M6.6 — Sprite degradation (color shift + listing) at the three thresholds.
M6.7 — Damage feedback polish (camera shake, sprite white-flash, HUD pulse).

**M7 — Vertical slice: rhythmic tack + multi-treasure + title screen**

Turns the game from "tech demo" into "thing you can hand to a friend." 
Three coordinated changes:
  1. Multi-X support (small): a fragment can hold multiple X marks; 
     victory fires only when all are dug.
  2. Tack rhythm rework (the centerpiece, real mechanic change): the 
     single-tap throw becomes a sustained beat pattern.
  3. Title screen subsystem: menu + controls + map select + first-run 
     how-to.
  4. Audio stub hooks (cosmetic): named function calls at every audible
     event, no playback yet. Sets up the M8 audio pass.

Sub-milestones ordered by dependency and risk. M7.1 is the only one
with real feel risk — budget 60%+ of milestone time there.

---

**M7.0 — Multi-X + auto-mark [SHIPPED 2026-05-23]**

- `world_map.gd` collects ALL `#ff00ff` magenta pixels into
  `treasure_positions: Array[Vector2]`. Per-index collected state
  (`_treasures_collected[]`) + `found_mark_positions[]` (world-space
  dig locations). New API: `mark_treasure_collected(idx, pos)`,
  `is_treasure_collected(idx)`, `get_treasures_total()`,
  `get_treasures_collected_count()`.
- `player.gd`: `_dig_target_index` replaces the old `_collected` flag.
  `_update_dig` scans all uncollected treasures each frame and locks
  onto the nearest within `dig_distance`. On completion: marks the
  index in WorldMap, resets progress, emits `treasure_collected`.
  Switching targets mid-dig resets progress cleanly.
- `hud_victory.gd`: counts signals from both players against the total
  from WorldMap. Non-final collections → 1.5 s toast banner
  "Treasure N / T" at top of screen, no pause. Final collection →
  full victory overlay showing "N / N found · M:SS" + retry.
- `hud_treasure_map.gd`: world-map view projects `found_mark_positions`
  (world → PNG pixel → panel pixel) and draws bold gold circles.
  Fragment view is a pure PNG clue — no overlays, ever.
- Bug fix: `_walk_ashore` now detects when the player landed on an
  unwalkable tile (water) and allows free movement to escape.

Design decisions locked in this session:
- Fragment = pure visual clue only. No overlays on the fragment.
- World map = terrain only + found marks after each dig. No X overlays.
- One fragment per map (multi-fragment = M8+). Fragment file is
  configured via WorldMap's `treasure_map_path` export in the inspector.
  Any PNG is valid — no required naming convention.

NOT in M7.0: auto-removing Xs on dig, fragment-to-fragment unlock
graph, multi-fragment authoring, multi-world (all deferred to M8).

---

**M7.1 — Tack rhythm rework (the design centerpiece)** ✓ SHIPPED 2026-05-23

Replaces M4.5's single-tap throw with a sustained-rhythm tack. The
steerer commits the heading and owns the exit; the sail handler 
performs a beat pattern under pressure; failure is hard.

State machine (replaces M4.5's TackState):
  READY → COUNTDOWN → RHYTHM → EXITING / FAILED

  READY      bow outside irons cone, no tack active.
  COUNTDOWN  bow inside cone; 1.5s yellow countdown (preserved from
             M4.5). Sail handler readies.
  RHYTHM     beats fire at fixed tempo. Sail handler taps Q (P1) / 
             `/` (P2) within ±beat_window_s of each beat.
  EXITING    steerer rotates bow out of cone → tack completes. Apply 
             accumulated impulse + 1.5s alignment grace (per M4.5).
  FAILED     sail handler missed a beat. Apply accumulated impulse,
             NO grace, apply -20% speed penalty, drop to irons (5% 
             alignment).

Reward (the heart of the mechanic):
- Each successful beat adds an impulse following a DIMINISHING-RETURNS
  curve. Default: `beat_impulse(n) = base * (falloff ^ (n / 2))` with
  falloff = 0.5 (halves every 2 beats).
- `beat_impulse_falloff` is the SINGLE MOST IMPORTANT TUNING DIAL in
  the milestone. Surface as `@export float` at top of script. Tune by
  feel.
- Calibrate `beat_impulse_base` so 3 successful beats ≈ M4.5's old 
  max throw impulse. Players who tap-and-exit-quickly should get 
  roughly the old experience; longer tacks add tapering bonus.

Visual feedback — NEW beat track HUD:
- Horizontal beat track at top of shared screen (NOT the corner ring 
  — that was a single-window indicator; we need continuous tempo).
- Beat markers slide right-to-left into a vertical "hit zone" line.
- Hit → marker bursts green + beat counter increments.
- Miss → marker bursts red + state transitions to FAILED.
- Cumulative impulse meter beside the track shows the diminishing 
  curve filling up — this is the STEERER's signal for "exit now?".
- M4.5's corner ring is repurposed for the COUNTDOWN phase only. 
  Once beats start, ring fades and beat track takes over.
- M4.5's sail-icon verdict pulse + ambient wind tilt are preserved.

Steerer's role (no new input):
- Same wheel control. Bow rotation out of cone = tack release.
- Decision is internal: "is the next beat worth the risk?" — driven 
  by diminishing returns + partner's apparent confidence.

Tunables (surface at top of script):
  countdown_duration_s     = 1.5
  beat_tempo_s             = 0.4      # ~150 BPM
  beat_window_s            = 0.15     # ± tolerance per beat
  beat_impulse_base        = TBD by feel
  beat_impulse_falloff     = 0.5      # ⭐ headline dial
  fail_speed_penalty_pct   = 0.20
  fail_alignment           = 0.05     # existing irons floor
  grace_alignment          = 0.8      # per M4.5
  grace_duration_s         = 1.5      # per M4.5

Co-op design check (CONFIRM before coding):
- Sail handler stays at the sail station throughout. They tap in 
  rhythm; no movement required during a tack.
- Steerer at wheel, rotating bow toward then away from wind, 
  watching the impulse meter.
- "Drop sails before tack for bigger impulse" decision from M4.5: 
  defer to feel-test. Sail-level modulation of per-beat impulse may
  preserve it; may not be needed if the rhythm itself is enough 
  decision surface.
- Keyboard rollover: sail handler taps Q stationary at station; 
  steerer holds direction keys. No collision.

Feel targets to watch in playtest:
- Does "exit now?" feel like a real choice, or do players always exit 
  at the same beat count? (Bad: curve too shallow OR too sharp.)
- Does the steerer feel like an active partner, or just "the person 
  who eventually turns the wheel"?
- Does the sail handler feel performance (nailed a long run!) or 
  labor (mashing Q)?
- Is -20% + irons painful enough to make the rhythm feel risky?
- Is the beat track readable, or does it compete with rocks/treasure
  for visual attention?

NOT in M7.1:
- Sail-level scaling of per-beat impulse (defer to feel-test).
- Variable beat tempo within one tack.
- Per-player rhythm difficulty / accessibility options.

Shipped notes (2026-05-23):
- beat_tempo_s = 0.8 s (user tuned from 0.4 → 0.5 → 0.8 during feel-test).
- beat_window_s = 0.08 s (±80 ms).
- Impulse applied immediately per beat (not accumulated for exit) — felt
  more responsive; steerer's exit decision is "keep the pushes coming".
- Marker rects span the full ±window so players can see the timing target
  as a bar rather than a dot-with-pause.
- Beat markers visible from COUNTDOWN (approach from right) for readiness.
- Whirlpool pull_strength reduced 80 → 40 as part of this session.
- Visual juice beyond the beat track + verdict flashes (camera, 
  particles, etc. come in M7.6 audio pass + later art pass).

---

**M7.2 — Title screen + main menu**

First UI flow above gameplay.

- Splash screen with title (text only, placeholder).
- Main menu: Start / Map Select / Controls / Quit.
- Navigation grammar: EITHER player's direction keys move selection.
  EITHER player's interact (E or `.`) confirms. No "both players 
  must confirm" gate in v1 — couch coordination handles it.

NOT in M7.2: settings/options, volume, key rebinding (defer to art 
pass), profile saving, leaderboards.

---

**M7.3 — Map select**

Loads PNGs from `assets/maps/`, displays visually.

- Each map: rendered thumbnail (upscaled PNG, ~200×150, 
  nearest-neighbor — preserves pixel art, no smoothing) + filename 
  underneath.
- Horizontal scrolling list (start simple; grid is a later polish).
- Direction keys navigate; interact confirms.
- Confirmed selection launches gameplay with that map.

NOT in M7.3: descriptions, difficulty, completion tracking, sorting.

---

**M7.4 — Controls reference screen**

Static screen reachable from main menu.

- Layout: stylized keyboard image with P1 keys and P2 keys 
  highlighted in two distinct colors; station names labeled where 
  the relevant key is.
- Cheapest fallback if keyboard graphic is too much work: two text 
  columns ("Player 1: WASD = move, E = interact, Q = action" + 
  same for P2).
- Interact returns to menu.

---

**M7.5 — First-run how-to-play**

ONE static screen, auto-shown the first time the game launches.

- Persist a flag in Godot's `user://` config (`first_run_done = true`).
  Subsequent launches skip this screen entirely.
- Content: controls reference (reuse M7.4 layout) + ONE sentence per 
  station:
    "Wheel: steer the ship."
    "Sails: control speed (more sail = more wind power)."
    "Cabin: read the map and track found treasure."
    "Dig: collect treasure when you're close and slow."
- Any key dismisses.

NOT in M7.5: always-available-from-menu version, multi-screen tour, 
in-game scripted tutorial.

---

**M7.6 — Audio stub hooks**

Cosmetic pass. Audit every place a sound *would* play; add a named 
hook function call (`audio.play("tack_beat_hit")`, etc.) that 
currently does nothing. Makes the M8 audio pass a mechanical drop-in.

Initial hook list (Sonnet should audit and add more):
- Tack: beat-hit, beat-miss, countdown-tick, tack-success-exit, 
  tack-fail-exit.
- Treasure: dig-start, dig-tick, dig-complete, treasure-found-toast,
  victory-fanfare.
- Damage: rock-hit, sand-impact, reef-tick, hp-critical-pulse, 
  game-over.
- Sailing: sail-raise, sail-lower, anchor-drop, anchor-catch, 
  anchor-raise, slingshot-release.
- UI: menu-navigate, menu-confirm, menu-back, splash-in, 
  toast-appear.

Acceptance: every audible event has a single-point hook ready.

---

**Sub-milestone dependency order**

M7.0 → M7.1 → M7.2 → M7.3 → M7.4 → M7.5 → M7.6.

Each independently playable and testable. M7.1 is by far the largest;
all others should ship quickly.

---

**NOT in M7 (deferred)**

- Fragment dependency graph + multi-fragment + multi-world system 
  (the full Fragment_AA_BB_CC naming convention) — moves to M8.
- Real audio assets (M8 audio pass).
- Real art / sprites (post-M8 art pass).
- Settings / options menu, volume, key rebinding UI.
- Per-X identification on dig — the X-stays-visible + auto-mark 
  ambiguity is intentional communication friction.
- Multi-screen tutorial, interactive onboarding.

---

**Tunables registry (for fast feel iteration)**

  # Tack rhythm — the active feel-test surface
  countdown_duration_s          = 1.5
  beat_tempo_s                  = 0.4
  beat_window_s                 = 0.15
  beat_impulse_base             = TBD
  beat_impulse_falloff          = 0.5    # ⭐ headline dial
  fail_speed_penalty_pct        = 0.20

  # Multi-X
  toast_duration_s              = 1.5
  mark_sprite_size_px           = 12
  x_alpha_after_dig             = 1.0    # stays visible
  mark_contrast_boost           = TBD    # so mark > X visually

  # Title screen
  splash_duration_s             = 1.0
  menu_navigate_repeat_s        = 0.2

**M8+ — (later) art pass, then cannons & enemies.**

---

## 10. How to Work With Claude Code on This

- Start each session by pointing Claude Code at this file and the current
  milestone: *"We're on M3. Here's the design doc. Implement stations only."*
- Keep a `CLAUDE.md` in the project root with: the tech (Godot 4, GDScript),
  the current milestone, and house rules (e.g. "placeholder art only",
  "keep scripts small and commented", "don't add features beyond the milestone").
- After each milestone: **run it yourself and play it** before moving on. The
  whole point of placeholder art is fast feel-testing. Tell Claude Code what
  felt wrong ("the ship turns too fast at low speed") and iterate.
- Commit to git after each working milestone so you can always roll back.
- Be specific in prompts. "Make the ship turn slower when nearly stopped, and
  add slight drift after releasing the wheel" beats "make steering better".

---

## 11. Open Questions to Revisit Later

- Should the map be a station you walk to (more co-op tension) or a global
  toggle (simpler)? v1 = global toggle; revisit in M7.
- Wind: constant, or slowly rotating to add variety? v1 = constant.
- One big shared HP bar, or localized leaks players must patch? Localized leaks
  is a great future co-op mechanic — defer to post-v1.

### §11 update — Maneuver mechanic (decision deferred to post-M5 playtest)

Considered two options for a "sharp turn" maneuver:

- **Fast sail-fold pivot:** REJECTED. Either does nothing useful (folded
  sails = no thrust = wheel doesn't turn at low speed) or, if turn rate
  is decoupled from speed when folded, it collapses the wheel/sail
  dependency the §4 sailing model is built on. Also overloads the
  meaning of "sails down," which §4b already uses for tack setup.

- **Anchor slingshot:** PROMISING but deferred. Creates a genuine 4th
  station (4 jobs, 2 players → always someone running), forces a 3-way
  callout, and is wind-dependent in the right way — it's a wind-aware
  maneuver, not a context-free panic button. Could also be a high-skill
  recovery from a botched tack.

  Risks: real physics complexity (constraint dynamics around a pivot
  point, not just position/velocity), large tuning surface (drop time,
  bite distance, tether length, behavior in deep water per §12),
  scope-creep into a new milestone.

DECISION: Do not build either now. After M5 ships and is playtested,
ask: do the existing wheel + sail + tack tools let us navigate the
hand-painted world's pinch points? If YES, no maneuver needed. If NO,
the nature of the failure tells us which mechanic — and anchor slingshot
is the candidate, not fast-fold. Promote to its own milestone (Mx, post-
M5.5) if pursued; do not bolt onto an existing one.

### Anchor Station (implemented; iterating on feel)

Status: implemented as a 4th deck station. Drop/raise via interact.
Currently being feel-pass'd — see §13 for the swing rhythm spec.

Open questions still live here (revisit after M5/M6 playtest):

- **Anchor wear / cooldown system.** Idea: anchor accrues wear every
  second the rope is taut (Phase 2 of the swing only — not during
  catch or release). At max wear, anchor is unusable for a penalty
  timeout, then regenerates slowly. Light use rebounds quickly; full
  exhaustion is punished harder. Trigger ("rope taut") is clean.
  
  Pressure-tested concerns before building this:
    1. Natural costs (committed heading, muted wheel, release timing)
       may already prevent abuse. Need playtest evidence first.
    2. Adds a persistent UI meter on an already-busy HUD.
    3. "Anchor broken, just sail" cooldown windows could read as 
       forced improvisation OR powerlessness — depends on whether 
       the rest of the loop gives players something to do.
    4. Tunable count for the anchor would go from ~9 to ~13 before
       the base swing itself has been tuned.
  
  Precondition for building: M5/M6 playtests must show that players
  ARE over-relying on the anchor and it's flattening the sailing
  decision-making. If they aren't, don't build it.
  
  Alternative to consider in the same slot: **finite chain length 
  per drop** (anchor only pays out so much rope, capping arc size).
  Same anti-abuse intent, no UI meter, no cooldown dead-time.
  Decide between wear-meter and finite-chain only after observing
  real play.

- **"Slingshot" variant feel** — already partially addressed by the 
  §13 feel pass (timed release for tangential velocity exit). 
  Revisit after Phase 3 is tuned.

- **Two-player choreography.** After testing the anchor station is consider to make it 
  reachable from the wheel or sails — i.e. someone has to leave a 
  job to use it. If it is reachable solo, the cooperative tension 
  the station was meant to add isn't there. Audit during M5 work.

### Phones-as-controllers + hidden information (major post-v1 direction)

**The idea:** Replace the shared keyboard with players' phones as controllers. 
The TV/monitor becomes a shared world view; each phone shows a station-specific 
private view. Different stations get genuinely different interfaces:
- Wheel: a heading dial + a private POV camera from the bow.
- Sails: a rope-untangling minigame to raise/lower, a timed "throw" gesture 
  for tacks.
- Cabin/Map: the treasure map, only visible to whoever's in the cabin.
- Future stations (cannons, repair, lookout) each get their own bespoke UI.

**Why it's tempting:** Hidden information is the single strongest tool co-op 
games have for forcing real communication. Right now both players see the 
same screen, so a lot of coordination happens silently by both just *seeing* 
the problem. Phones force the conversation: "I'm at the wheel, we're drifting 
into irons, get to the sails." "Untangling rope, give me 5 seconds." This is 
the *Keep Talking and Nobody Explodes* texture — and it would make the 
station-swap loop dramatically more meaningful.

It also unlocks per-station design depth that the keyboard constraint blocks: 
no more cramming every station into "movement keys + interact." Each station 
can have its own input grammar.

**Why it's NOT v1:**
- Turns a local game into a networked one (host + phone clients, lobby/pairing, 
  reconnection, latency tuning). Foundation rewrite, not a feature.
- Tack-timing windows measured in fractions of a second over a phone 
  connection is a tuning problem we don't want to fight while the core 
  sailing model is still being proven.
- Each per-station minigame is its own design surface (balancing, readability, 
  not-boring-on-replay). That's weeks per station.
- Changes the couch experience: less *Lovers in a Dangerous Spacetime* 
  shoulder-to-shoulder chaos, more *Jackbox* heads-down. Both are valid, but 
  it's a different game, not a polish of this one.
- v1 still hasn't shipped world, treasure loop, hazards, or damage. Adding 
  this now means none of those get built.

**The honest test for revisiting this:** if the keyboard version of the game 
isn't fun once v1 is complete, phones won't save it — the sailing model is 
either compelling or it isn't. If v1 *is* fun, phones become an interesting 
evolution and we'll have learned enough about the game (which stations need 
depth, where communication is already strong vs. weak, what the tack rhythm 
actually feels like) to design the phone UIs from a position of knowledge 
rather than speculation.

**Preconditions for picking this back up:**
1. v1 shipped and demonstrably fun at a couch with strangers.
2. We can name at least 2 specific moments in v1 where "if only the other 
   player couldn't see this, the game would be tenser" — i.e. concrete 
   evidence that shared-screen is a *ceiling*, not just a constraint.
3. Willingness to scope a v2 that is effectively a new project sharing the 
   sailing physics, not an incremental update.

**Smaller pieces we could steal earlier** (without committing to the full 
phones architecture):
- Station-specific HUDs on the shared screen (e.g. the map only renders when 
  someone's in the cabin) — gets some hidden-information benefit at near-zero 
  engineering cost. Could slot into M7 polish.
- A "fog" or "viewport" effect tied to who's at which station — same idea, 
  same channel.
These are the cheap experiments that would tell us whether hidden info 
actually makes this game better, before betting the farm on phones.

### Wood collection + on-ship repair (post-v1 backlog, captured 2026-05-23)

Considered for M6, deferred to post-v1. The idea: players walk on
shore (forest tiles), use interaction key to pick up wood, return to
ship, use action key to deposit; deposited wood restores some HP.
Wood would be a finite per-map resource — brown pixels harvested once
and gone, no regeneration — making every repair a permanent
expenditure of a strategic resource.

Why it's not v1:
1. §6 explicitly puts repair out of v1. Adding it now changes a
   pillar, not a milestone.
2. The feature surface is large: inventory state, pickup affordance,
   deposit logic, repair rate, scarcity tuning, forest authoring
   palette. Roughly the same complexity as M6 itself.
3. Repair softens M6's damage tension exactly where it needs to be
   felt cleanly. Tuning damage and tuning recovery against each
   other before either is felt on its own is a tuning trap.
4. Failure mode: both players abandoning ship to harvest. The game
   becomes logistics + sailing transitions, not co-op sailing. v1's
   M5.5 disembark already creates this risk for dig; doubling down
   on "leave the ship" gameplay is a wrong-direction commitment
   before the core sailing loop is proven.

Decisions already made (so we don't re-litigate when this comes back):
- Carrying wood is weightless inventory: a wood-carrying player can
  use all stations and move normally. Wood is a state flag, not a
  movement constraint.
- Forest is a NEW palette entry already in §12; harvestable wood
  would be either a SECOND palette entry (e.g. brown, specifically
  for harvestable tiles) or per-pixel metadata on forest tiles.
  Decide at pickup time.

Still open when picked up:
- Where does deposited wood "go"? Drop anywhere on deck (loose),
  dedicated repair station, or apply-at-hull-breach (most ambitious,
  pairs naturally with future localized leaks).
- Repair rate: instantaneous on deposit, or hold-to-repair like the
  dig station?
- What happens if wood runs out and damage still pending? Run becomes
  technically unwinnable — is that an acceptable consequence of player
  choices, or do we need a "minimum guaranteed wood" rule?

Precondition for picking this up: M6 must ship and be felt. If
playtest says "the damage rules are great but I want to recover from
mistakes," that's the signal. If it says "I keep dying and it feels
arbitrary," fix damage tuning first — don't paper over feel with
repair. Cheaper alternatives to test first: HP-on-treasure-collected,
or generous-but-fixed starting HP per run.

## 12. The image-based world map format

The world and treasure maps are PNGs the designer paints by hand. The
loader maps each pixel color to a terrain type via a palette defined in
code. This is the v1 level-authoring tool.

### Palette (initial, tweakable)
| Terrain | Hex | Description |
|---|---|---|
| Deep water | `#1a4a72` | dark navy blue — the default void color (sailable) |
| Shallow water | `#4d9bc7` | medium teal-blue |
| Reef water | `#7a5a92` | muted purple (will become a hazard in M6) |
| Sand | `#e8d49a` | warm pale beige (beaches) |
| Grass | `#6ba848` | medium leaf green |
| Forest | `#2a5a30` | dark olive green |
| Rocks | `#808080` | grey |
| **Spawn marker** | `#ff0000` | bright red — special: renders as deep water in-game, but the loader records the position and spawns the ship there. Falls back to world center if no marker is painted. Place exactly one red pixel anywhere on water. |
| **Treasure marker** | `#ff00ff` | bright magenta — special: renders as sand in-game (buried under it), but the loader records the precise world position. The Dig station only activates within `dig_distance` of this tile. Place exactly one magenta pixel on a beach or shallow tile. Missing marker = dig is permanently inactive. |

- Deep water (dark blue)
- Shallow water (lighter blue)
- Reef water (faint purple — also the reef HAZARD in M6)
- Sand (beige)
- Grass (green)
- Forest (darker green)
- Rock (grey `#808080`) — wall; ship cannot enter. HAZARD in M6.

Exact hex values defined as constants in the loader script. Colors picked
to be distinct under exact match AND visually calm (the brief: navigable,
not crowded).

**Special marker pixels** (render as a normal terrain in-game, but the
loader records their position as metadata):
- Spawn marker — bright red `#ff0000` — renders as deep water. One pixel marking ship spawn.
- Treasure marker — bright magenta `#ff00ff` — renders as sand. One pixel marking the precise buried-treasure tile (M5).

### Authoring rules
- Format: **PNG** (lossless; supports transparency for "ripped" fragments).
  Never JPG — its lossy compression breaks exact-color matching.
- **No antialiasing.** Hard pixel edges only. Use Aseprite, Piskel,
  Paint.NET, or MS Paint with the pencil tool (not brush).
- One pixel = one world tile (starting assumption; revisit if needed).
- Image files live in `assets/maps/` (world) and `assets/treasure_maps/`
  (fragments).

### World size
Start small (~150×200) and grow if needed. **Once a size feels right,
freeze it before tuning ship feel** — ship speed, turn rate, and "close
enough to dock" thresholds are all calibrated to world scale, and
re-scaling the world means re-tuning M1/M4 values.

### Treasure map fragments
- A separate PNG, cropped/edited from (or hand-drawn against) the true
  world map. Need not be pixel-accurate.
- M5: "stained" only — paint brown blobs over parts to obscure them.
- Later: ripped (transparent edges via PNG alpha), inaccurate (deliberate
  errors in coastline/island shape).
- The X is drawn directly into the fragment image — no special data layer
  in M5.

### Player count expansion (related to phones-as-controllers direction)

v1 is firmly 2 players. v2+ may expand to 3-4 players via phones or
cheap BT/USB controllers. This is intentionally NOT designed for now —
future-proofing v1 mechanics for higher player counts is a tax we
shouldn't pay until we know what the extra players actually do.

However, it's worth tracking which v1 mechanics have a "natural home"
for additional players, so when expansion is on the table we have a
map of where extra hands plug in. Current inventory:

- **Wheel / sails / cabin:** saturated at 2 players. A 3rd player
  here is a runner/messenger. Not a strong role.
- **Anchor (M5.6):** natural home for a dedicated anchor operator
  once combat introduces broadside-positioning use case.
- **Cannons (post-v1):** obvious multi-player station(s). Multiple
  guns → multiple gunners.
- **Lookout (post-v1, new):** a player whose job is to SEE — call out
  hazards, reefs, enemy ships. The role most enhanced by phones-as-
  controllers (private view forces verbal callouts). Not yet
  specified anywhere; add to the design when player expansion is
  seriously on the table.
- **Repair / leak patching (post-v1, already in §11):** scales
  naturally with player count.

Decision principle for v1 milestones: design for 2 players. Don't
add hooks, abstractions, or "scaling room" for higher counts. When
expansion happens, mechanics will be redesigned with knowledge we
don't have yet.

## 13 Anchor mechanic — feel pass

## Anchor mechanic — feel pass (heavy ship, Spider-Man-rhythm slingshot)

Goal: replace instant pivot-and-stop with a 3-phase anchor swing that
reads as a heavy ship committing to a maneuver and earning a slingshot
release. Steal the *rhythm* of Spider-Man's swing (anticipation → 
commitment → timed release), NOT the lightness. Every phase should
be ~3-5× slower than a Spider-Man swing.

### Phase 1 — The Catch (anticipation, ~0.4–0.8s)
- When anchor drops, do NOT engage the swing constraint immediately.
- Ship continues on its current heading + velocity for `catch_delay`
  seconds (tunable @export float, default 0.6).
- During this window, render the chain visibly paying out (sag curve
  shortening toward taut line).
- At end of window, snap constraint on:
  - Brief camera shudder (1-frame jolt, tunable)
  - Small forward deceleration spike (e.g. 30% velocity loss)
  - Chain line snaps from sag to straight; one-frame "tension" 
    visual (white flash or thicker line)

### Phase 2 — The Swing (committed motion)
- Once constraint engaged: ship velocity is projected onto the 
  tangent of the arc (perpendicular to rope) each physics tick.
- Drag during swing is LOW (ships glide). Tunable @export, default
  small enough that swing decays over ~6+ seconds with no input.
- Wheel input during swing is MUTED (e.g. 25% of normal torque). 
  Tunable @export float `swing_wheel_responsiveness`. Player should
  feel "committed to the arc," not "still steering."
- Optional but recommended: existing wind alignment formula from §4
  still contributes — sailing along the arc with the wind speeds up
  the swing slightly, into-wind slows it. Keeps the sailing model
  coherent.
- Ship sprite rolls/tilts toward the INSIDE of the arc (banking 
  turn). Tunable @export float `swing_lean_degrees`, default ~8°.

### Phase 3 — The Release (slingshot — the prize)
- When anchor is raised, ship's CURRENT tangential velocity becomes
  its new linear velocity. No artificial damping at release.
- Release at the bottom of the arc (perpendicular to original 
  heading) gives max exit speed = the slingshot.
- Release early/late = low exit speed (natural consequence of 
  conservation, no extra logic needed).
- Optional just-frame bonus: if release occurs within ±`sweet_spot_
  window_s` (default 0.2s) of perpendicular-to-original-heading, 
  apply small extra forward impulse (e.g. +20% velocity). Treat as
  a stretch goal; ship without it first and feel-test whether the 
  raw physics already creates a "moment."
- Visual on release:
  - Chain whips back (brief animation, ~0.3s)
  - Brief camera punch in direction of exit velocity
  - Water spray particles burst from bow
  - Ship rights itself from lean over ~1s, not instantly

### Recovery (follow-through, ~1–2s after release)
- Wheel responsiveness ramps from `swing_wheel_responsiveness` back
  to 100% over `recovery_duration_s` (tunable, default 1.5s).
- Ship lean returns to zero on a curve, not a snap.

### Visuals / Camera (all tunable @export, on by default)
- Visible chain/rope rendered between anchor world position and ship.
  Sag curve when slack, straight line when taut.
- Camera dollies out slightly (5–10% zoom out) during swing, snaps
  back on release. Single shared camera — must work for both players
  watching.
- Water spray particles intensify with swing speed.
- Subtle screen rumble (very small amplitude) when chain catches in
  Phase 1; punchier rumble on release in Phase 3. Keep small — co-op
  readability matters.

### Tunables — surface these at top of script
catch_delay_s            (default 0.6)
catch_velocity_loss_pct  (default 0.30)
swing_drag               (default low; tune by feel)
swing_wheel_responsiveness (default 0.25)
swing_lean_degrees       (default 8.0)
sweet_spot_window_s      (default 0.20)
sweet_spot_bonus_pct     (default 0.20)
recovery_duration_s      (default 1.5)
camera_zoom_during_swing (default 1.08)

### Co-op design check (CONFIRM BEFORE CODING)
- Is the anchor station reachable WITHOUT abandoning wheel or sails?
- If yes (1-player toy risk): consider repositioning so the player
  must actively choose to leave wheel/sails to drop or raise it.
- The intended fantasy: steerer calls the moment ("RAISE!"); 
  anchor-handler executes. The slingshot release is a 2-player beat,
  not a solo button-press.

### Out of scope for this pass
- Audio hooks (chain rattle, wood creak, splash) — placeholders only
  per CLAUDE.md
- Real art / sprites
- Anchor as a strategy beyond "swing fast around hazards" — that's
  level-design work, not feel work

### Test loop
After implementation, expect feel iteration on:
1. catch_delay_s: too short = still feels instant; too long = feels 
   broken
2. swing_wheel_responsiveness: too high = the swing feels optional;
   too low = the steerer feels useless
3. The "raise at right moment" payoff: if players can't tell whether
   they timed it well, increase visual/camera punch on release; 
   only THEN consider adding sweet_spot_bonus_pct