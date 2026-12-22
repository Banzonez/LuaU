# Combat System

A battlegrounds combat system for Roblox by BanZonez (GitHub). **Credit is required.**

You can chain four punches, block, dash, use four abilities and build up your ultimate by dealing damage. Open **Training** to practice against a dummy that blocks, attacks or does both.

The client handles input and the HUD. The server checks whether you can use a move, figures out who you hit and applies damage and cooldowns.

## Controls

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Punch | Left click | RT |
| Block | Hold F | Hold LT |
| Dash | Q + WASD | B + movement |
| Abilities | 1, 2, 3, 4 | LB, RB, X, Y |
| Ultimate | G with a full meter | D-pad Up |

Hold the attack button to keep punching. Abilities and the ultimate activate when you release the button. Holding it longer changes how the button cracks and bounces back. It doesn't increase damage.

The order of your inputs matters on the **second punch** of a combo.

- **Uppercut** — Press attack, then jump while you're still on the ground. Your character stays grounded.
- **Downcut** — Jump first, then attack on the way down.

WASD follows the camera. The server uses the direction your character is facing to decide whether the dash hits. Only a forward dash deals damage.

On touchscreens, the combat buttons sit near the jump button. In portrait mode, the ability bar moves above them.

## Setup

**Rojo syncs the scripts. You also need the objects from the Studio place.** Building this repository alone won't give you the HUD, dummy or animations.

1. Open the place in Roblox Studio. Check the objects in the table below.
2. Run `rojo serve default.project.json` from this folder. Connect the Rojo plugin to port `34874`.
3. Press Play. Open **Training**, choose **Block** and walk up to the dummy to try a combo. Use **Clear** to remove your dummies.

| Studio object | What it needs |
| --- | --- |
| `StarterGui.CombatInterface` | The original HUD, buttons, labels and bars. Keep the names and hierarchy when editing them. |
| `ServerStorage.CombatNpc` | A rig with a living Humanoid and a HumanoidRootPart. The current dummy uses R15. |
| `ReplicatedStorage.AnimationsIds` | Animation slots grouped by style, with optional R6 and R15 overrides. |

The [server loader](src/server/Loader.server.luau) starts the combat modules. The [client loader](src/client/Loader.client.luau) starts the controls and HUD. Both run automatically.

## Training

You can spawn up to three dummies per player and twelve per server, including in published games. Each dummy keeps the direction it faced when it spawned. Its attacks can only hit the player who spawned it.

| Mode | Behavior |
| --- | --- |
| Block | Holds its guard while you're nearby. |
| Attack | Punches in place and waits 0.7 seconds after each recovery. |
| Mixed | Alternates between blocking and attacking when you're close enough. |

Block and Mixed dummies expire after three minutes. Attack dummies have no timer. Dummies disappear when they die, when you clear them or when you leave.

## Changing a move

Start with [BasicStyle](src/server/Modules/Utils/CombatStyles/BasicStyle.luau). For example, to change how far **Knee Rush** carries you, edit `kneeRush.dashSpeed` or `kneeRush.dashDuration`. To change its damage, edit the Knee Rush entry in `moves`.

| Ability | Damage | Guard damage | Cooldown | Cooldown during ultimate |
| --- | ---: | ---: | ---: | ---: |
| Straight Strike | 11 | 2 | 4 s | 2 s |
| Knee Rush | 13 | 4 | 6 s | 4 s |
| Spinning Kick | 15 | 3 | 8 s | 5 s |
| Aerial Slam | 17 | 6 | 7 s | 5 s |

Explicit `AbilityCooldowns` settings take priority over the cooldown in each move. A setting for a specific punch also takes priority over the combo defaults.

- **Guard** starts at 15. An ordinary punch deals 5 damage or costs 1 guard if blocked. A finisher deals 8 damage or costs 2 guard. The hit that breaks guard deals full damage and stuns the defender. Hits from behind bypass guard.
- **Recovery** starts 2.5 seconds after the last blocked hit or loss of health. You recover 2 guard per second.
- **Ultimate** requires 200 charge. You gain charge from the damage you actually deal. Dummies give half as much as players. While your ultimate is active, abilities 2–4 can break a full guard in one hit.

### Adding a style

Add a ModuleScript next to `BasicStyle` with a `new(player, settings)` function. Return `StyleName`, `Settings` and `Abilities`. For NPCs, `player` is `nil`.

[CombatSetup](src/server/Modules/Systems/CombatSetup.luau) fills in missing settings and gives each character its own copy. See [Types](src/shared/Types.luau) for `StyleSettingsOverrides` and `AttackSettingsOverrides`. Each move can change its hitbox, timing, damage, stun, knockback, target limit, guard break and animation.

[CombatService](src/server/Modules/Systems/CombatService.luau) handles cooldowns, movement and attacks. Add an optional `execute(character)` function to an ability if it needs extra server behavior.

Use `CombatSetup:GetPlayerObj(player)` to get the player's combat object, then call `object:SetStyle(player, styleName, overrides)`. You can only switch while idle and outside an ultimate.

## Hit detection and movement

[CombatUtil](src/server/Modules/Utils/CombatUtil.luau) moves the hitbox with the attacker and checks up to six positions between frames. A swing can hit each humanoid once. Walls block hits. Other fighters don't.

By default, `hitDelay` controls when the hitbox opens. With `useHitMarker = true`, the animation needs a marker named `Hit`. If the marker never arrives, the attack misses. For a landing attack, use `waitForLanding` instead. The character has to be descending near the ground before the move ends.

[CombatStateHandler](src/server/Modules/Systems/CombatStateHandler.luau) locks jumping during combat actions and restores movement afterward. Each action gets an ID so a delayed callback from an interrupted move can't cancel the next one. Death, removal and respawn clear old connections and cached data.

If another server script moves or resets a character, use these functions.

| Function | When to call it |
| --- | --- |
| `resetCharacter(character)` | Reset a living fighter between rounds and cancel pending attacks. |
| `acceptTeleport(character)` | Immediately after a server teleport. |
| `authorizeMovement(character, distance)` | Before applying extra movement such as knockback. Combat moves already do this. |

Movement checks can return a player to their last accepted position. They don't catch every case of flying or walking through walls. Test the tolerances with real multiplayer latency.

## HUD and animations

[CombatController](src/client/Modules/Systems/CombatController.luau) reads input. [CombatInterface](src/client/Modules/Systems/CombatInterface.luau) uses the existing GUI objects and displays the cooldowns the server sends. Each ability and ultimate button has 161 glass segments under `Cracks` and 12 pieces under `Fragments`. Keep both groups when editing the buttons.

Missing style animations fall back to `MuayThai`. Downcut and the four abilities have preview clips in `ReplicatedStorage.AnimationsIds.MuayThai`, with R6 overrides in the `R6` folder. The R15 block and punch clips were adapted from the R6 animations. Publish the clips under the experience owner and set each slot's `AnimationId` before using them outside Studio.

The four dashes and ultimate still need dedicated clips. Downcut, forward dash and abilities can use their configured punch animations as fallbacks.

The source models were [Axe kick](https://create.roblox.com/store/asset/4813509054), [R15 Punch](https://create.roblox.com/store/asset/2043684873), [Jumping knee strike](https://create.roblox.com/store/asset/451471588), [Fire spin kick](https://create.roblox.com/store/asset/2224821138), [Ground Slam](https://create.roblox.com/store/asset/93354440157608). The alternate-rig clips were adapted for this project.

Studio's `ServerStorage.MuayThaiAnimationStudy` contains the free [Muay thai animations by InnardCrysis](https://create.roblox.com/store/asset/8297368716) for evaluation. Its sequences use R6 poses, while the current training rig uses R15, so these candidates are not assigned to gameplay slots. One candidate was played on a temporary R6 rig. These clips are by InnardCrysis. Save or export the study separately if you need it. Rojo doesn't include it in the build.

## Testing

[Combat.spec.luau](tests/Combat.spec.luau) runs on the Studio server and stays outside the Rojo build. During a playtest, switch to the server and paste the file into the Command Bar. Replace the final `return tests` with this before running it.

```luau
local result = tests.run()
print(game:GetService("HttpService"):JSONEncode(result))
```

Check that `failed` is empty. The suite creates and removes its own test rigs. It covers combos, blocking, cooldowns, hit detection, movement, all four abilities, interrupted attacks and character resets.

Earlier Studio sessions with two simulated players covered blocking, guard breaks, respawns, late joins and disconnects. A pending attack was cancelled when its owner left before impact. Those checks are separate from the automated suite.

Before publishing, check simultaneous knockouts, late joins, disconnects, respawns, network delays and any external round system. Try touch and gamepad controls on physical devices too.

See the Roblox documentation on [spatial queries](https://create.roblox.com/docs/reference/engine/classes/WorldRoot), [animation markers](https://create.roblox.com/docs/reference/engine/classes/AnimationTrack), [mover constraints](https://create.roblox.com/docs/physics/mover-constraints) and [client/server validation](https://create.roblox.com/docs/scripting/security/client-server-boundary).

If Studio warns about asset `203785492`, check the [Rojo sound preloading issue](https://github.com/rojo-rbx/rojo/pull/1351) before changing any combat animations. The project scripts don't reference that ID.
