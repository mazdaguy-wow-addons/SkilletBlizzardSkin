# Skillet Blizzard Skin

Skillet, dressed like Blizzard's own profession window. For **WoW Forever**. Requires **Skillet**.

Skillet is a great crafting window, but it looks nothing like the rest of the game. This skin rebuilds its look from the same pieces Blizzard's profession window uses:

- **Portrait frame** with the profession's icon, Blizzard's metal border and title bar.
- **Dark recipe list** with the gold selection bar.
- **The profession's art** behind the recipe details.
- **Blizzard's skill bar** for your profession level.

Skillet itself isn't changed: the skin is applied after Skillet builds its windows, so Skillet updates keep working. If the game lacks a piece of art, that part keeps a plain Blizzard look instead.

## Also

- **Closes Skillet when combat starts.** Skillet's window can't be hidden once combat has begun, which could leave it stuck open; the skin closes it at the last moment the game allows.
- **Opening the Professions pane** (its key or menu button) with no profession open shows a **welcome window** listing your professions, Skillet's way. Its *Toggle Blizzard UI* button still shows Blizzard's pane.

## Install

- **CurseForge app**: search for *Skillet Blizzard Skin* with WoW Forever selected. Install **Skillet** too.
- **By hand**: download the zip from [Releases](https://github.com/mazdaguy-wow-addons/SkilletBlizzardSkin/releases) and extract it into
  `World of Warcraft\_forever_\Interface\AddOns`, so that you get `AddOns\SkilletBlizzardSkin\SkilletBlizzardSkin.toc`.

The green **Code → Download ZIP** button on GitHub gives the development files, not a ready-to-play add-on. Use a release.

## Commands

| Command | What it does |
|---|---|
| `/sbskin` | Turn the skin off or on (takes effect after a `/reload`). Closing Skillet in combat and the welcome window stay on. |

## Bugs and ideas

Open an [issue](https://github.com/mazdaguy-wow-addons/SkilletBlizzardSkin/issues). If something looks wrong after a Skillet update, mention the Skillet version.

## Credits

Built for Skillet, by its authors (thank you). Skillet Blizzard Skin only uses Blizzard's own art from the game; it ships no images except its icon.

## License

GNU General Public License v3.0 or later. See [LICENSE](LICENSE).
