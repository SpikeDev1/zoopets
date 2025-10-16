# Character

Summary: Player avatar configured for arena combat, pickup, and feeding loops.

Parameters:
- Config/DMG: sets base damage and indirectly the character max health.
- Config/BATTLE_RADIUS: limits combat and attacking to the arena space.
- Config/ATK_CD: cooldown between bat swings.

Specification:
- Inventory module creates Grow1, Grow2, Mut, Total, Capacity values plus an Items folder for slot ordering.
- Combat service restores stored walk and jump metrics after stun and keeps joints intact on knockdowns.

Prefabs:
- Uses the bat tool from StarterPack/bat for attacks.

Requires:
- Access to remotes AttackRequest, PlayAttackAnim, PickupStart, and InventorySync.
- Proximity to MushroomCenter to satisfy battle radius checks.
