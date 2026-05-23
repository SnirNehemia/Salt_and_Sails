# CLAUDE.md — Project Rules for Salt & Sail

This file governs how you (Claude Code) work on this project. Read it at the
start of every session, along with `PIRATE_GAME_DESIGN.md`.

---

## What this project is

A **local two-player co-op pirate game**. Both players share ONE ship on ONE
keyboard and run between stations to sail it together (à la *Lovers in a
Dangerous Spacetime*). Top-down view. v1 = cooperative treasure sailing with
hazards. **No combat in v1.**

The full design lives in `PIRATE_GAME_DESIGN.md`. That document is the source
of truth for scope and mechanics. This file is the source of truth for *how
you work*.

---

## Tech stack

- **Engine:** Godot 4 (use the latest stable 4.x).
- **Language:** GDScript (not C#). Keep it idiomatic Godot.
- **Art:** Placeholder only — colored polygons, shapes, flat colors. No sprite
  art, no asset packs, no shaders until explicitly told we're on the art pass.
- **No external dependencies / plugins** unless I explicitly approve one.
- **Version control:** git. Commit after every working milestone.

---

## The milestone rule (most important)

Work is organized into milestones M0–M8 in `PIRATE_GAME_DESIGN.md` §9.

- **Only work on the current milestone.** I will tell you which one we're on.
- **Do not build ahead.** If you see a tempting feature from a later milestone,
  do NOT add it. Note it as a one-line TODO and move on.
- A milestone is "done" only when it is **playable and I have tested it myself**.
  Never declare the project or a milestone finished on your own — stop and tell
  me it's ready to test.
- If a milestone seems too big, propose splitting it before coding, don't just
  expand scope.

**Current milestone:** M6 — Hazards & damage (in progress). M6.0 (HP + game-over foundation), M6.1 (rock terrain #808080 + damage/knockback), M6.2 (whirlpool marker #00e5ff + pull physics) shipped. Awaiting playtest on world PNG with hazards painted in.

---

## How to work

1. **Plan before coding.** For any non-trivial change, briefly state your plan
   and which files you'll touch, then implement.
2. **Small, readable scripts.** Prefer several small, single-responsibility
   scripts over one large one. Comment the non-obvious bits — especially the
   sailing physics. I am a beginner; favor clarity over cleverness.
3. **One concern at a time.** Don't refactor unrelated code while implementing
   a feature. If something needs refactoring, flag it separately.
4. **Tunable values up top.** Movement, turn rate, wind strength, drag, HP, etc.
   must be `@export` variables or constants at the top of their script with
   sensible names — so I can tweak feel without reading logic.
5. **After implementing**, give me: (a) what changed, (b) exactly how to run
   and test it, (c) what I should be feeling/looking for, (d) what to tell you
   if it's wrong.
6. **Stop and ask** if a requirement is ambiguous or you're about to make an
   architectural decision (scene structure, input system, physics approach).
   Don't guess on architecture.
7. **Don't make assumptions.** every time you use plan mode or start a new milestone/system:
use the AskUserQuestion tool to ask me 3 to 10 non-obvious questions about edge cases, tradeoffs, or game flows.

---

## Code & structure conventions

- Use Godot's node/scene system idiomatically. Ship, players, stations, and
  hazards should be their own scenes where it makes sense.
- Use the **Input Map** for all controls (named actions like `p1_up`,
  `p1_interact`, `p2_up`, ...). Never hardcode raw keycodes in gameplay
  scripts — keys must be reconfigurable.
- Be mindful of **two players on one keyboard**: keep simultaneously-held keys
  minimal and keep P1/P2 key clusters physically separate. Flag any design
  that needs many simultaneous keys.
- Keep a short `## TODO (later milestones)` list at the bottom of this file for
  anything deferred. Append to it; don't act on it.
- **PNG-based world loader:** the world and treasure maps are hand-painted
  PNGs (see PIRATE_GAME_DESIGN.md §12). The loader is its own script,
  separate from gameplay code. The color palette is a set of named
  constants in one place — never magic color strings scattered through
  the loader. Use exact-color matching, not fuzzy.

---

## Feel-testing loop (the actual point)

Placeholder art exists so we can find the fun fast. The loop is:

> implement small slice → I play it → I describe what feels wrong in plain
> language → you adjust the tunable values / logic → repeat.

Treat "the ship turns too sharply when stopped" as a precise, actionable spec.
Movement feel (M1) and the wind/sailing model (M4) deserve the most iteration —
do not rush them.

---

## Hard "do nots"

- Do NOT add combat, cannons, enemy ships, boarding, storms, procedural
  generation (note: PNG-based deterministic level loading is authored
  content, not procgen, and IS allowed), sound, or real art in v1.
- Do NOT mark milestones complete yourself.
- Do NOT add libraries/plugins without approval.
- Do NOT silently expand scope to "be helpful." Staying in scope IS helpful.

---

## TODO (later milestones — do not act on these)

- *(empty — anchor moved into M5.6 active work)*
