# Mushroom

Summary: Collectible growth item players gather in the arena and spend to advance their pets.

Parameters:
- Config/WEIGHT: influences how often each mushroom variant appears in spawn waves.
- Config/AUTO_RADIUS: distance that triggers automatic pickup.
- Config/HOLD: time a player must hold to complete collection.
- Config/DEFAULT_CAP: base number of mushrooms a player can carry.

Specification:
- Models carry Type, SpawnName, Locked, DropOwnerId, and PickupUnlockAt attributes for pickup logic.
- Inventory module converts collected mushrooms into slot entries and updates HUD counters.

Prefabs:
- Stored in ReplicatedStorage/Mushrooms for spawners and combat drops.

Requires:
- Spawn pad in MushroomSpawns folder with HasMushroom attribute toggled by PickupCore.
- FeedPet service to consume mushrooms and raise pet body level.
