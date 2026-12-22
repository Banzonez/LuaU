# Explode it!

A Roblox game made in Luau. The idea is simple: build a box out of little blocks, grab the rocket launcher, and see which pieces fly when the rocket hits. There's also a pistol that deals damage when its projectile hits.

## How to play

| Control | What it does |
| --- | --- |
| Left click | Fires the equipped weapon. |
| `Z` | Equips the pistol. |
| `X` | Equips the rocket launcher. |
| `R` | Reloads. Clicking with an empty weapon also starts a reload. |
| Text box + Enter | Creates a block in `width x height x depth` format. |

To see the destruction up close, type **`8x5x8`** in the text box and press Enter. This builds a box out of 320 `1×1×1` cubes on the ground, with its nearest face 10 studs in front of you. Equip the rocket launcher and hit the side. Only destructible cubes near the impact break loose. The server allows up to 4,096 pieces per box.

## How to run it in Studio

1. Open the **Explode it!** place in Roblox Studio with the Rojo plugin installed.
2. From the folder containing this README, run:

   ```sh
   rojo serve
   ```

3. In Studio, open the Rojo plugin, click **Connect**, and press **F5** to start a playtest.

This repository contains the scripts and the Rojo mapping. The map, models, and UI live in the Studio place. The place needs `Gun` and `RocketLauncher` in `ServerStorage`, `ExplosionVFX` in `ReplicatedStorage`, and `ScreenGui` with `AmmoLabel` and `TextBox` in `StarterGui`. If you generate a new place with `rojo build`, you'll need to bring those objects over. [Rojo guide](https://rojo.space/docs/v7/getting-started/new-game/)

## Where to make changes

| What I want to change | File |
| --- | --- |
| Projectile speed, time between shots, blast radius, and impulse | [`GunService.luau`](src/server/GunService.luau) |
| Max ammo and reload time for each weapon | [`AMMOS.luau`](src/shared/AMMOS.luau) |
| Block placement distance, size, and subdivision | [`BlockService.luau`](src/server/BlockService.luau) |
| Weapon controls, HUD, and firing effects | [`GunHandler.client.luau`](src/server/GunHandler.client.luau) |
| How the size is read from the text box | [`BlockConstructor.client.luau`](src/client/BlockConstructor.client.luau) |
| Starting weapon and tool assembly | [`Initialization.server.luau`](src/server/Initialization.server.luau) |

To make a block in the map destructible, tag the part or model with `Explodible` in Studio. The block builder already tags the models it creates. The server moves the projectiles and decides where they hit. The pistol deals damage on impact, and the rocket launcher uses the impact point to find the blocks around it.
