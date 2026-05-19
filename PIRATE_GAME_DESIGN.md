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
- Procedural world / multiple islands.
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

**M5 — World, map & treasure**
A larger sea world with a camera that follows the ship. Place 1 treasure X at
world coords. A toggleable map overlay showing ship + X. A dig action that works
only when slow and on-target. Collecting it triggers a victory screen.

**M6 — Hazards & damage**
Add rocks, reefs, whirlpools. Add hull HP, collision damage, game-over screen.
Place hazards to create one tense pinch point on the route to the treasure.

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

### Anchor Station (post-M3 candidate)
- Dedicated deck station; one player must run to it and interact to drop/raise.
- Drop = gradually arrests ship velocity (not instant).
- Possible uses: stopping precisely over treasure X; holding position in current.
- "Slingshot" variant (swing around anchor point on a tether) deferred — 
  requires stable inertia model first; revisit after M4 feel-testing.
- Design question to resolve before building: precision tool vs. dynamic maneuver?