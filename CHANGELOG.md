# Changelog

## v1.0.0: Standalone movement system

MovementController split out of [roblox-weapon-framework](https://github.com/luaupawed/roblox-weapon-framework) v0.2.0, plus four new modules.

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
