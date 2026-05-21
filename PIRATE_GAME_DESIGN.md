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

**M5.6 — Anchor: tethered maneuver (slingshot + brake)**

The anchor's primary purpose is the slingshot — a tight pivot maneuver
that conserves speed while changing heading, useful for navigating
tight passages now and (post-v1) for positioning broadsides during
combat. Braking and precision-docking fall out of the same physics as
the degenerate case (zero tangential velocity at drop).

Gesture (P1 wheel example; P2 mirrored on arrows):
- Hold **S**: a translucent anchor marker appears off the ship's stern.
- **A / D** while holding S: aim the anchor left/right of the stern.
- Release **S**: anchor drops. A rope unrolls to a fixed length.
- Press **W**: raise the anchor (rope rewinds, anchor stows).

Behavior (as shipped):
- Anchor gesture is only available when sail level is below 76%
  (`bite_sail_threshold`). Above that, holding S does nothing — no drag
  state, just silently unavailable. Forces "DROP SAILS!" calls.
- The tack / irons state machine is suppressed while the anchor is
  deployed, freeing the sails player to raise/fold without penalty.
- Once bitten, the rope is a **one-sided damped spring** (not a hard
  constraint): ship can stretch the rope slightly, spring pulls back.
  Progressive damper — gentle at low stretch, aggressive at full stretch
  — absorbs large impulses without position-snapping. Tactile "give."
- Anchor drops at 80% of rope length (slack start): the ship drifts
  ~30 px before the rope catches, softening brakes and reading as
  "rope flying out" on slingshots.
- Tangential whip: fake pendulum acceleration along the current arc
  tangent, speed-scaled, so swings build energy rather than bleeding it.
- Rope-bite impulse: tangential kick the instant the rope catches ("yoink").
- This means: drop with forward speed → ship arcs around the anchor.
  Drop while nearly stopped → ship simply parks within rope length.
  Same code, both behaviors.
- Rope length: fixed at ~1× ship-length. Variable rope deferred.
- Aim arc: ±90° from directly behind the stern (perpendicular either side).
- Camera zooms out and leads along the arc while deployed.
- Hull visual banks inward toward the anchor (proportional to centripetal).
- Baseline turn rate cut to 0.5 rad/s (deep water 0.35) — anchor is the
  primary cornering tool; manual steering for fine adjustments only.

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

**M6 — Hazards & damage (slight revision)**
As originally specified, but reef-water is now a TERRAIN TYPE loaded from
the PNG (purple-tinted), not a placed hazard entity. Rocks remain placed
entities (or could be a terrain type too — TBD during M6 design).

**M7 — Juice & polish pass**
Camera shake on impact, screen feedback, simple SFX hooks, a title screen,
3-treasure map. Now it's a vertical slice.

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

### Anchor Station (post-M3 candidate)
- Dedicated deck station; one player must run to it and interact to drop/raise.
- Drop = gradually arrests ship velocity (not instant).
- Possible uses: stopping precisely over treasure X; holding position in current.
- "Slingshot" variant (swing around anchor point on a tether) deferred — 
  requires stable inertia model first; revisit after M4 feel-testing.
- Design question to resolve before building: precision tool vs. dynamic maneuver?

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


## 12. The image-based world map format

The world and treasure maps are PNGs the designer paints by hand. The
loader maps each pixel color to a terrain type via a palette defined in
code. This is the v1 level-authoring tool.

### Palette (initial, tweakable)
- Deep water (dark blue)
- Shallow water (lighter blue)
- Reef water (faint purple — also the reef HAZARD in M6)
- Sand (beige)
- Grass (green)
- Forest (darker green)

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