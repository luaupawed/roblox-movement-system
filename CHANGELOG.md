# Changelog

## v1.1.0: Playtested and fixed

### Fixed
- **FallRoll**: hard landings never happened with the default config, because every fall fast enough for a hard landing also rolled on its own. The roll now needs **C** pressed just before landing (`RollNeedsKey = true`), so a big fall without it is a hard landing.
- **MovementController**: pressing C in the air (to roll) also toggled a crouch, so you landed crouched. In the air C is now only the roll key.
- **FootIK**: with the hips right over a step edge, both feet could float up to about 40% of the step height. FootIK now uses the floor the character is really standing on instead of a ray under the hips.

### Changed
- README: fall roll steps, the roll key, and how to turn on aim slowdown from your own code.
- Example comments in `AnimationSlots` and `MovementConfig` use movement examples.

### Tested
Installed from this repo into a test place exactly as the Setup steps say, every animation slot left at 0, on an R6 character:
- Sprint (16 to 24, about 5 seconds on a full bar, no restart while empty), crouch (8, camera drop), slide (starts at 33, eases to walk speed in about 0.6 seconds).
- Foot IK on 15°, 25° and 35° side slopes and on 0.5 and 1 stud steps, with the hips on either side of the edge or right over it: feet within 0.01 studs of the ground. On 1.5 stud steps the lower foot stops 0.3 short because `MaxSink` is 1.2. Fades out while walking and back in when you stop.
- Edge balance: wobble starts at 2 seconds, stepping back recovers, staying put gets you shoved off.
- Vaulting: a 3 stud wall is vaulted; walls too tall, too deep, too short or with no headroom are a normal jump.
- Fall roll: C just before landing rolls, no key or C too early is a hard landing (half speed for 1 second), small drops are soft.
- Empty slots warn once each. Everything still works after dying and respawning.
- Not tested: the vault landing check over a deep drop, R15.

## v1.0.0: Standalone movement system

First standalone release: MovementController plus four new modules.

### Tested
- Every module loads in Roblox Studio without errors.
- **FootIK**: checked on a dummy standing across a 25° slope. Before, both feet sat at the same height (one floating, one sunk into the slope); after, each foot sat exactly on the ground under it.
- **EdgeBalance, Vaulting, FallRoll**: not playtested yet. Bug reports are welcome as GitHub issues.

### Added
- **FootIK** (R6): procedural foot planting on slopes, steps and uneven ground.
- **EdgeBalance** (R6): wobble when one foot hangs over a drop, recover or get shoved off. `Started` / `Recovered` / `Shoved` events and `GetProgress()` for UI.
- **Vaulting** (R6): jump-to-vault over low walls, with height, depth, clearance and landing checks.
- **FallRoll**: roll out of big falls, hard landings slow you down, `Landed(speed, kind)` event.
- `MovementController:SetSpeedMultiplier(name, multiplier)` and `SetEnabled(enabled)`, so other systems can work with it.
- Example config and client setup (with a small edge-balance bar).

### Changed
- `AnimationSlots` and every module now sit side by side in `src` (no subfolders).
