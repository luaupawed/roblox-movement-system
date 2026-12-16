# roblox-movement-system (WIP)

I am developing it because I don't like how most frameworks are either behind a paywall or private. I feel like it should be accessible to everyone.

- Use it if you want an open source framework for free, and you wanna develop but don't have the money for it
- A customizable base to start off with
- If you're curious to see how IK works inside Roblox

A movement system for Roblox, written in Luau: sprint with stamina, crouch, slide, aim slowdown, plus procedural **foot IK**, **edge balance**, **vaulting** and **fall rolls**. Everything is config-driven, and every animation is ID-based: paste your animation IDs into slots and the code plays them by name.


## Modules

| Module | What it does |
|---|---|
| [`AnimationSlots`](src/AnimationSlots.lua) | Paste animation IDs into slots and play them by name. Empty slots are skipped safely |
| [`MovementController`](src/MovementController.lua) | Walk / Sprint / Crouch / Slide state machine, stamina, aim slowdown, speed multipliers you can set from your own scripts |
| [`FootIK`](src/FootIK.lua) | Feet plant on slopes, steps and uneven ground: the body sinks so the lower foot reaches, the other leg slides up at the hip |
| [`EdgeBalance`](src/EdgeBalance.lua) | One foot over a drop for too long starts a wobble; fix your footing in time or get shoved off |
| [`Vaulting`](src/Vaulting.lua) | Jump in front of a low wall to vault it instead (height, depth, clearance and landing all checked) |
| [`FallRoll`](src/FallRoll.lua) | Press C just before a big landing to roll out of it; land without rolling and you take a hard landing that slows you for a moment |

All of them run on the client. FootIK, EdgeBalance and Vaulting are written for **R6** characters.

## How the pieces fit

```
MovementController ── StateChanged ──► FootIK / EdgeBalance pause while sliding
Vaulting ── Started / Finished ──────► everything else pauses mid-vault
FallRoll ── hard landing ────────────► MovementController:SetSpeedMultiplier("HardLanding", 0.5)
```

### Foot IK, step by step
1. Raycast down under each leg to find the ground heights, and read the floor the body is standing on.
2. Sink the body (`Humanoid.HipHeight`) so the **lower** foot touches its ground.
3. Lift the other leg at the hip (`Motor6D.Transform`) by the height difference, on top of whatever animation is playing.
4. Fade out while moving fast or in the air, and smooth everything so it never pops.

### Edge balance, step by step
1. Every frame, check for ground just under each foot.
2. Exactly one foot hanging, while standing still, for `StartDelay` seconds → the wobble starts (`Started` event + `Wobble` animation slot).
3. Both feet back on the ground → `Recovered`. Still hanging after `Time` seconds → a short sideways push off the edge (`Shoved`).

### Fall roll, step by step
1. While falling, keep track of the fastest downward speed.
2. On landing: faster than `RollSpeed` and C pressed within `RollWindow` seconds before touching down → roll forward (`Roll` slot).
3. Faster than `HardSpeed` without rolling → hard landing (`HardLanding` slot) and half speed for `HardSlowTime` seconds.
4. Every landing fires `Landed(speed, kind)` with kind `"Roll"`, `"Hard"` or `"Soft"`, so a server script can add fall damage.

Set `RollNeedsKey = false` in the config if you want every big fall to roll on its own (then hard landings never happen).

## Setup

1. Put the `src` folder in **ReplicatedStorage** and rename it `MovementSystem`.
2. Put [`MovementConfig`](examples/MovementConfig.lua) in **ReplicatedStorage** as a ModuleScript.
3. Add [`ClientSetup`](examples/ClientSetup.client.lua) as a LocalScript in **StarterPlayerScripts**. It also draws a small "step back" bar for the edge wobble.
4. Paste your animation IDs into the config. Any slot left at `0` is skipped with one warning.

Default controls: **Shift** sprint · **C** crouch (C while sprinting slides) · **Space** in front of a low wall vaults · **C** just before landing a big fall rolls.

### Aim slowdown

Aim slowdown is off until your own aiming code turns it on. In `ClientSetup`, the `movement` object is the one to call:

```lua
movement:SetAiming(true)  -- caps speed at AimSpeed and stops a sprint
movement:SetAiming(false) -- back to normal
```

## Animation slots

| Module | Slots |
|---|---|
| MovementController | Sprint, Crouch, Slide |
| EdgeBalance | Wobble |
| Vaulting | Vault |
| FallRoll | Roll, HardLanding |

## Status

**v1.1.0**. See [`CHANGELOG.md`](CHANGELOG.md) for what was tested.

## Roadmap

- [ ] R15 support for FootIK, EdgeBalance and Vaulting
- [ ] Prone
- [ ] Ledge grab / climb up
- [ ] Optional server-validated fall damage
- [ ] Debug view: draw the IK rays and ground hits

## License

MIT, see [LICENSE](LICENSE).
