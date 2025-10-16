# Pickup System

Summary: Server module that controls the hold-to-collect process for mushrooms and other drops.

Parameters:
- Config/HOLD: seconds a player must stay in range to finish pickup.
- Config/AUTO_RADIUS: distance used to scan for eligible players.
- Config/CHECK_STEP: heartbeat cadence for the background scanner.
- Config/DROP_LOCK_SEC: delay before a stunned player can reclaim personal drops.

Specification:
- Fires PickupStart and PickupCancel remotes while managing locks on the drop during the hold timer.
- Background scanner searches for the nearest valid player and launches the hold when conditions allow.
- Successful collections add the item to inventory, reset spawn pad state, play pickup audio, and remove the model.

Prefabs:
- Works with any drop cloned from ReplicatedStorage that includes Type and optional DropOwnerId attributes.

Requires:
- Remotes PickupStart, PickupCancel, and InventorySync available in ReplicatedStorage.
- Inventory and Sfx modules loaded on the server.
