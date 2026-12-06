# Player animation and timing baseline

This is the pre-refactor timing contract. Do not edit `World.tscn` animation resources, node transforms, or these timing values as part of FSM work.

## Player sprite animations (`World.tscn`, `SpriteFrames_d7dfr`)

| Animation | Frames | FPS | Loop | Duration |
|---|---:|---:|---|---:|
| `attack1` | 7 | 25 | no | 0.28 s |
| `attack2` | 12 | 25 | no | 0.48 s |
| `attack3` | 11 | 25 | no | 0.44 s |
| `parry` (guard) | 5 | 25 | no | 0.20 s |
| `run` | 12 | 20 | yes | 0.60 s |

Each sprite frame has duration 1. Sword effect `AttackSword` animation `attack` has 29 frames at 25 FPS, non-looping (1.16 s).

## Existing action timing in `world.gd`

- Sword effect starts only on combo segment 1, 0.08 s after player attack animation begins.
- Attack hitbox frame windows (inclusive player sprite frame indices): segment 1: 0–5; segment 2: 11–14; segment 3: 23–27. These are current values even though segment 3 has fewer frames; preserve unless explicitly revisited later.
- Attack temporarily sets `speed = 0`, disables speed-scaled player animation, and sets player Y to 49; on completion returns Y to 93 and restores prior speed.
- Dash adds 5 to global `speed` for 0.2 s; dash cooldown/visual sweep is 1.0 s. Sweep progress is mapped to shader `angle` from -1 to -0.3.
- Guard temporarily sets `speed = 0`, disables speed-scaled player animation, plays `parry`, then resumes `run` and restores prior speed.
- Jump uses `Jumper` animation `jump`, length 0.5 s, step 0.1 s, Y curve keyed at 0 and 0.5 s (Bezier handle offset -1000 in serialized Bézier data); its RESET Y is 93.
- Extreme feedback animation length is 0.5 s.

## Input/state behavior before refactor

- State strings: `run`, `attack`, `parry`, `dash`, `jump`.
- Attack advances a three-segment counter; pressing attack during an attack queues the next segment. Segment starts are cycled 1,2,3.
- Attack currently accepts input while `run` or `attack`; guard accepts while `run` or `attack`; dash and jump only accept while `run`.
- Dash duration and cooldown are separate: 0.2 s boost and 1.0 s visual/cooldown.
- Scene node positions, animation frame assets, speeds, and AnimationPlayer tracks are the untouched baseline.

Correction during runtime audit: the 0–5 / 11–14 / 23–27 windows belong to the continuous 29-frame sword sequence. The old player-frame comparison was incorrect. Sword onset remains 0.08 s.
