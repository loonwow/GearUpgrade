# GearUpgrade (WoW Forever)

Finds gear upgrades for your character: from the auction house, quest rewards, dungeons, and what you already own (spec swap). Open it from the minimap button or with `/gearup`.

It shows information and advice only. Buying is always your own click. Status: early, still being tested in game.

## What you need
GearUpgrade loads with nothing else installed. These add-ons make it better:

| Add-on | What it adds | Without it |
|---|---|---|
| **Pawn** (recommended) | Uses your own Pawn stat weights, so numbers you set from WoWSims carry over. Pick the scale in the Weights window. | Uses RestedXP's weights, or the built-in estimates |
| **TradeSkillMaster** (+ its desktop app) | Auction house prices without scanning | Auctionator prices, or no auction list |
| **Auctionator** | Auction house prices from your own scans (used if TSM is missing) | No auction prices |
| **RestedXP Guides** (free version is enough) | Stat weights per class, spec and level | Built-in estimates |
| **ForeverDungeonJournal** | Dungeon loot and dungeon quest rewards in the plan view | Plan view uses the built-in quest list and the auction house |
| **Questie** | Item level requirements and "drops from" tooltip lines | Asks the game for item info instead |
| **Bagnon** | Reads your bank for the Swap view if you haven't opened the bank | Open your bank once instead |

## Quest rewards, Plan view and enchants
- A quest reward list is built in, so rewards show before you have opened the quest. Quests far above your target level are marked "quest, help". Set **Target level** (19 for a level 19 twink).
- The **Plan** view lists the best item found for each slot with the best enchant or armor kit by your stat weights.
- These come from classic data and published guides. WoW Forever may differ, so check the tooltip in game.

## Stat weights
Open **Weights** in the window: Pawn (default if installed), RestedXP, Built-in, or Custom (type your own numbers). The choice is saved for each character.

## Install with WowUp
WowUp 2.24.1 or newer, with your WoW Forever install selected. Get Addons > Install from URL > paste `https://github.com/loonwow/GearUpgrade` > Install. Updates show up in WowUp. `/reload` after updating.

More detail: [NEEDS.txt](NEEDS.txt).

## Credits
Quest reward data: [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0, license in the add-on folder). World of Warcraft content is Blizzard's.
