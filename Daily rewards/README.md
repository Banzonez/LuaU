# Daily rewards

A daily rewards system for Roblox, built in Luau. There are seven coin rewards. Open the menu to see what you can claim now and how long until the next rewards unlock.

## How it works

- The week starts the first time the player joins. Reward 1 is available right away. Another reward unlocks every 24 hours, up to the seventh.
- The timer keeps running while the player is offline, even if they leave a reward unclaimed. Unlocked rewards can be claimed until the week rolls over.
- When the week rolls over, the cycle goes back to reward 1. The player keeps the coins they already earned.
- The server checks the week, the time, and whether the reward has already been claimed. The balance and the claim are saved together. The HUD reads the balance from the `Coin` attribute.

## Installation

1. Open the experience where you want to use the system in Roblox Studio. Use a separate test experience if you plan to test DataStore.
2. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/) and its Studio plugin. Run `rojo serve` from the folder containing this README, then click **Connect** in the plugin.
3. Build or copy the UI below into `StarterGui`. Rojo syncs the scripts in this repository. The UI lives in the Studio place.
4. To test persistence in Studio, publish the **test experience** and enable **Enable Studio Access to API Services** under **Experience Settings → Security**. Then press **F5** to playtest. [DataStore setup in Studio](https://create.roblox.com/docs/cloud-services/data-stores#enable-studio-access)

```text
StarterGui
├─ DailyRewards (ScreenGui)
│  ├─ OpenFrame (TextButton)
│  └─ MainFrame (Frame)
│     ├─ UIScale
│     ├─ UIGridLayout
│     └─ Template (Frame)
│        └─ TextButton
└─ Coins (ScreenGui)
   └─ CoinsLabel (TextLabel or TextButton)
```

Leave `Template.Visible` off. On the `OpenFrame` button, add `OpenColor` and `ClosedColor` as `Color3` attributes. To start with the menu closed, set the button's background color to match `ClosedColor` and leave `MainFrame.UIScale.Scale` at `0`. The server creates `RewardFunction` when it starts.

## Where to make changes

| What I want to change | File |
| --- | --- |
| How many coins each day gives | [`Rewards.luau`](src/shared/Rewards.luau) |
| When each reward unlocks and how the server confirms a claim | [`RewardsService.server.luau`](src/server/RewardsService.server.luau) |
| How the balance and progress are loaded and saved | [`DataService.luau`](src/server/DataService.luau) |
| The menu, buttons, and timer | [`RewardsController.client.luau`](src/client/RewardsController.client.luau) |
| The balance animation | [`CoinController.client.luau`](src/client/CoinController.client.luau) |

In `Rewards.luau`, keep the seven values in day order. The first value is the reward that unlocks as soon as the week starts. Player data is saved in the `Rewards` store by `UserId`. If an older profile doesn't have a coin balance in that record yet, the server loads it from the `Coin` store the first time the profile is updated.

## How to test

- Join with a new profile. Claim reward 1 and check that the balance goes up once, the button shows `COLLECTED`, and reward 2 is still counting down.
- Click the same reward twice. Close and reopen the menu, then leave and rejoin. The balance and the claimed reward should stay the same.
- Test with two players. A claim on one screen should only change that player's balance and progress.
- To test day 7 and the rollover without waiting a week, use a test profile with a controlled `firstEntry` value. When the week rolls over, reward 1 should unlock again and the player should keep their balance.
- To test failures, simulate a failed write and a write that goes through but loses its response. Read the profile again and check that the balance and the claim status match the same write.
