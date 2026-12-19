<p align="center">
  <img src="logo-512.png" alt="AuraGrid logo" width="128" height="128">
</p>

<h1 align="center">AuraGrid</h1>

<p align="center"><b>Movable Buff &amp; Debuff Frames</b></p>

<p align="center">Move, resize and sort your buffs and debuffs in two clean grids, for <b>WoW Forever</b> (1.60.1). English and French · v1.7.1</p>

<p align="center"><a href="https://www.curseforge.com/wow/addons/auragrid-movable-buff-debuff-frames">Download on CurseForge</a></p>

---

**AuraGrid** lets you move your buffs and debuffs anywhere on your screen and arrange them in two clean grids, one for buffs and one for debuffs. Choose the icon size, the number of icons per row, the direction and the order, then hide the buffs you never want to see.

No library needed, no setup required: install it, type `/ag`, drag the grids where you want them.

![Two grids: buffs and debuffs](gallery/ag-1-grids.png)

## Features

- **Move your buffs and debuffs**: two separate grids. Drag them with the mouse, or use the arrows for pixel-perfect placement.
- **Horizontal or vertical**: grow left or right, up or down, with 4 to 16 icons per row (or column) and 1 to 6 rows.
- **Resize the icons**: from 24 to 48 pixels, with the spacing you like, set separately for buffs and debuffs.
- **Sort them your way**: by time left, by name, or in the game's own order.
- **Hide any buff or debuff by name**: untick it in the list of your active auras and it stays hidden, even when it comes back. One click brings it back.
- **Right-click to remove a buff**: the default display uses the game's own secure grid, so it is designed to work in combat too.
- **Timers and stacks**: the time left under each icon and the number of stacks on it. Timers can be turned off.
- **Replaces the default buff frame**: the Blizzard buff and debuff frames are hidden for you. Prefer to keep them? One checkbox.
- **Demo mode**: fills both grids with sample buffs and debuffs while the options are open, so you see every change live.
- **Looks like the game**: the options window is drawn with the game's own art: metal frame, dark stone, gold titles.

![Settings](gallery/ag-2-settings.png)

![Active auras: untick one to hide it](gallery/ag-3-active-auras.png)

![Hidden auras: one click brings them back](gallery/ag-4-hidden.png)

![Move mode](gallery/ag-5-move.png)

## Installation

1. Download the latest release zip from the [Releases](../../releases) page (or from [CurseForge](https://www.curseforge.com/wow/addons/auragrid-movable-buff-debuff-frames)).
2. Extract the `AuraGrid` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Restart the game, then type `/ag`.

## Commands

| Command | Description |
| --- | --- |
| `/ag` or `/auragrid` | Open / close the options |
| `/ag unlock` and `/ag lock` | Unlock the grids to move them, then lock them |
| `/ag reset` | Back to the default positions |
| `/ag demo` | Sample buffs and debuffs on / off |
| `/ag minimap` | Show / hide the minimap button |
| `/ag fallback` | Switch between the secure grid and AuraGrid's own display |
| `/ag lang auto/fr/en` | Interface language (applied after `/reload`) |

## Known limits

- WoW Forever can block addons from reading auras during a fight. When it does, AuraGrid keeps the last icons it could read until the game allows it again.
- As soon as at least one aura is hidden, AuraGrid draws the icons itself, because the secure grid can't filter by name: in that mode, right-click removal only works out of combat.
- AuraGrid only handles your own buffs and debuffs, not party, raid or target frames.

## Privacy

Everything stays on your computer. AuraGrid sends nothing over the network, never talks in chat or to other players, and only saves its settings.

## More addons from the same author

- [Bag Rat](https://github.com/Blaeste/BagRat): bags, bank and inventory sorting, with quest items marked keep or toss.
- [MiniDock](https://github.com/Blaeste/MiniDock): every minimap button in one clean dock.
- [MiniMeter](https://github.com/Blaeste/MiniMeter): lightweight damage and healing meter built on the game's own meter.
- [Do I Get Scammed?](https://github.com/Blaeste/DoIGetScammed): loot roll window, every Need, Greed and Pass in one place.
- [RateMe](https://github.com/Blaeste/RateMe): player notes and blacklist.
- [Fly & Forge](https://github.com/Blaeste/FlyAndForge): idle garrison game while you fly, ride or queue.
- [Not My Aggro](https://github.com/Blaeste/NotMyAggro): your threat on every enemy nameplate.
- [Hammer & Dust](https://github.com/Blaeste/HammerAndDust): vendor, auction house or disenchant, every tooltip tells you which pays more.

## License

MIT, see [LICENSE](LICENSE).
