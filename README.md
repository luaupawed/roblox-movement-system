# roblox-movement-system

A movement system for Roblox, written in Luau: sprint with stamina, crouch, slide, aim slowdown, plus procedural **foot IK**, **edge balance**, **vaulting** and **fall rolls**. Everything is config-driven, and every animation is ID-based: paste your animation IDs into slots and the code plays them by name.

Part of a set of three standalone systems:

| Repo | What it is |
|---|---|
| [roblox-gun-framework](https://github.com/luaupawed/roblox-gun-framework) | Guns: hitscan, reloads, aiming, server hit checks |
| **roblox-movement-system** | Movement (this repo) |
| [roblox-melee-system](https://github.com/luaupawed/roblox-melee-system) | Punch combos, blocking, server hit checks, test dummies |

## Modules

| Module | What it does |
|---|---|
| [`AnimationSlots`](src/AnimationSlots.lua) | Paste animation IDs into slots and play them by name. Empty slots are skipped safely |
| [`MovementController`](src/MovementController.lua) | Walk / Sprint / Crouch / Slide state machine, stamina, aim slowdown, speed multipliers for other systems |
| [`FootIK`](src/FootIK.lua) | Feet plant on slopes, steps and uneven ground: the body sinks so the lower foot reaches, the other leg slides up at the hip |
| [`EdgeBalance`](src/EdgeBalance.lua) | One foot over a drop for too long starts a wobble; fix your footing in time or get shoved off |
| [`Vaulting`](src/Vaulting.lua) | Jump in front of a low wall to vault it instead (height, depth, clearance and landing all checked) |
| [`FallRoll`](src/FallRoll.lua) | Roll out of big falls, or take a hard landing that slows you for a moment |

All of them run on the client. FootIK, EdgeBalance and Vaulting are written for **R6** characters.

## How the pieces fit

```
MovementController ── StateChanged ──► FootIK / EdgeBalance pause while sliding
Vaulting ── Started / Finished ──────► everything else pauses mid-vault
FallRoll ── hard landing ────────────► MovementController:SetSpeedMultiplier("HardLanding", 0.5)
```

### Foot IK, step by step
1. Raycast down under the body and under each leg to find the ground heights.
2. Sink the body (`Humanoid.HipHeight`) so the **lower** foot touches its ground.
3. Lift the other leg at the hip (`Motor6D.Transform`) by the height difference, on top of whatever animation is playing.
4. Fade out while moving fast or in the air, and smooth everything so it never pops.

### Edge balance, step by step
1. Every frame, check for ground just under each foot.
2. Exactly one foot hanging, while standing still, for `StartDelay` seconds → the wobble starts (`Started` event + `Wobble` animation slot).
3. Both feet back on the ground → `Recovered`. Still hanging after `Time` seconds → a short sideways push off the edge (`Shoved`).

## Setup

1. Put the `src` folder in **ReplicatedStorage** and rename it `MovementSystem`.
2. Put [`MovementConfig`](examples/MovementConfig.lua) in **ReplicatedStorage** as a ModuleScript.
3. Add [`ClientSetup`](examples/ClientSetup.client.lua) as a LocalScript in **StarterPlayerScripts**. It also draws a small "step back" bar for the edge wobble.
4. Paste your animation IDs into the config. Any slot left at `0` is skipped with one warning.

Default controls: **Shift** sprint · **C** crouch (C while sprinting slides) · **Space** in front of a low wall vaults.

## Animation slots

| Module | Slots |
|---|---|
| MovementController | Sprint, Crouch, Slide |
| EdgeBalance | Wobble |
| Vaulting | Vault |
| FallRoll | Roll, HardLanding |

## Status

**v1.0.0**. MovementController comes from [roblox-weapon-framework](https://github.com/luaupawed/roblox-weapon-framework); FootIK, EdgeBalance, Vaulting and FallRoll are new. See [`CHANGELOG.md`](CHANGELOG.md).

## Roadmap

- [ ] R15 support for FootIK, EdgeBalance and Vaulting
- [ ] Prone
- [ ] Ledge grab / climb up
- [ ] Optional server-validated fall damage
- [ ] Debug view: draw the IK rays and ground hits

## License

MIT, see [LICENSE](LICENSE).
