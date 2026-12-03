# Foxy: missing animation clips (spec for the Blender artist)

Written 2026-12-03. Four new clips for the player character Foxy. They fill gaps in movement feel; combat clips are not part of this request.

## Rig and export facts (read from the current `.blend` and `foxy.glb`)

- Armature object: `Foxy_Rig` (collection `Foxy_Game`). Meshes: `Foxy_Mesh`, `Foxy_Face`, and `Sword` parented to bone `hand.R`.
- Main bones: `root`, `hips`, `spine`, `chest`, `neck`, `head`, `ear.L/R.01-02`, `hood`, `pack`, `upper_arm.L/R`, `forearm.L/R`, `hand.L/R`, `thigh.L/R`, `shin.L/R`, `foot.L/R`, `tail.01`-`tail.05`, IK helpers `foot_ik.L/R`, `ik_target.L/R`, `knee_pole.L/R`.
- Frame rate **30 fps**. Every action starts at frame 0.
- Foxy faces **-Y** in Blender, which becomes +Z in Godot.
- **No root motion.** In every existing clip `root` is keyed but stays at the origin. Keep it that way: the game moves the character body in code. A turn must be in the pose only (hips, spine and so on), never in `root`.
- Export goes into the same `assets/characters/foxy/foxy.glb` as one more action on `Foxy_Rig`. The action name must match exactly (case-sensitive).

Existing clips for reference (frames at 30 fps):

| Clip | Frames | Loop |
|---|---|---|
| Idle / Idle_Sword | 48 | yes |
| Run / Run_Sword | 14 | yes |
| Walk | 12 | yes |
| Land | 8 | no |
| Fall | 16 | yes |
| Dodge_Roll | 18 | no |
| PickUp | 24 | no |

## Sword variants

The game switches between an empty-handed set and a sword-in-hand set (`Idle` / `Idle_Sword`, `Run` / `Run_Sword`). Clips marked **+ _Sword** below need a second version with the sword in `hand.R`, held the same way as in `Run_Sword`. Name it with the `_Sword` suffix, for example `Run_Stop_Sword`. The bow pose is built in code, so no bow variants are needed.

## Clips

### 1. `Run_Start` (+ `Run_Start_Sword`), start running from idle

- **When it plays:** standing still, the player starts moving.
- **Length:** 6-8 frames, no loop.
- **Start pose:** first frame of `Idle`. **End pose:** first frame of `Run`.
- **Key beats:** small anticipation dip (hips down about 3 cm, frames 0-2), strong forward lean and first push-off step (frames 2-5), then blend into the run cycle.

### 2. `Run_Stop` (+ `Run_Stop_Sword`), stop from a run

- **When it plays:** running, the player releases all movement keys.
- **Length:** 10-12 frames, no loop.
- **Start pose:** matches `Run`. **End pose:** first frame of `Idle`.
- **Key beats:**
  - Frames 0-4: skid. One foot forward, heel planted, torso leans back, arms forward.
  - Frames 4-8: weight rocks forward past the balance point (small overshoot).
  - Frames 8-end: settle back to idle.
- **Secondary motion:** tail and ears keep moving forward for 2-3 frames after the body stops, then swing back.

### 3. `Land_Light` (+ `Land_Light_Sword`), small landing

- **When it plays:** landing from a short fall (stepping off a ledge or a low drop). The existing `Land` stays for big falls.
- **Length:** 4-5 frames, no loop.
- **Start pose:** matches `Fall`. **End pose:** first frame of `Idle`.
- **Key beats:** knees bend on contact (hips down about 4 cm on frame 1), arms dip slightly, quick recovery. Much smaller than `Land`, and the player must be able to keep running right after it.

### 4. `Interact`, use or activate an object

- **When it plays:** pressing interact on a lever, shrine, door switch or NPC. Sword is put away, so this clip has no `_Sword` variant.
- **Length:** 14-18 frames, no loop.
- **Start / end pose:** first frame of `Idle`.
- **Key beats:**
  - Frames 0-4: small lean forward, right hand reaches out at chest height.
  - Frames 4-8: hand presses or pulls (contact frame at about frame 6). The game triggers the object here.
  - Frames 8-end: hand returns, small nod.
- Please tell us the exact contact frame so it can be set as a marker in the game.

## Delivery checklist

- [ ] Actions named exactly: `Run_Start`, `Run_Start_Sword`, `Run_Stop`, `Run_Stop_Sword`, `Land_Light`, `Land_Light_Sword`, `Interact`.
- [ ] 30 fps, starting at frame 0, `root` kept at the origin (no root motion).
- [ ] Start and end poses match the clips listed above so blends do not pop.
- [ ] Existing actions unchanged.
- [ ] Exported into `foxy.glb` together with all existing actions.
- [ ] Send the `Interact` contact frame number.
