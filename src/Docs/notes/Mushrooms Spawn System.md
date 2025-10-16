# Mushrooms Spawn System

Summary: Server service that keeps Food Arena pads stocked with collectible mushrooms for players.

Parameters:
- Config/INTERVAL: seconds between spawn waves.
- Config/WEIGHT: probability weights for Grow1, Grow2, and Mut mushrooms.

Specification:
- Uses the MushroomSpawns folder of base parts in workspace and toggles their HasMushroom attribute.
- Updates MushroomCenter with the NextWaveAt value so timer UI can display the next drop.
- Registers each spawned model with PickupCore so pads clear and pickups auto-start.

Prefabs:
- Mushroom variants stored under ReplicatedStorage/Mushrooms.

Requires:
- Workspace objects MushroomSpawns and MushroomCenter with TimeNextSpawnMushrooms and NameFoodArena parts.
- Server modules Inventory and PickupCore available when the spawner runs.
