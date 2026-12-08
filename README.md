# TinuQuest

Open-source quest leveling guide for **World of Warcraft Classic: Forever** (levels 1-60).
Horde and Alliance, every class, 6 languages. Type `/tq` in game.

![NOW panel and arrow](docs/screenshots/1-hud-dunya.png)

## Features

- **NOW panel + arrow**: one task at a time, with distance and direction. The arrow, map pin and panel always point to the same target.
- **Reads your quest log**: accepted, finished and turned-in quests update the route instantly. Nothing to tick off by hand.
- **Map and minimap pins**: objectives, turn-ins and nearby quest givers.
- **Quest item button**: a clickable button for the usable item of your current quest.
- **Quest book**: every available quest by zone, plus built-in guides.
- **Item / BiS upgrade guide**: quest rewards and dungeon drops worth chasing for your class and spec, with pre-raid BiS lists.
- **T0.5 chain**: the full Tier 0.5 set quest chain, step by step, with class variants.
- **Dungeons tab**: dungeon quests and where to pick them up before you queue.
- **Zone plan**: which zones fit your level and how many quests are left in each.
- **6 languages**: English, Türkçe, Deutsch, Español, Français, Italiano.

| Panel | Quest book | World map |
|---|---|---|
| ![](docs/screenshots/2-panel.png) | ![](docs/screenshots/3-defter-gorev.png) | ![](docs/screenshots/7-harita.png) |

## Install

- **CurseForge**: search for *TinuQuest*.
- **Manual**: copy `addon/PalaRota` into `World of Warcraft/_forever_/Interface/AddOns/`.
  The folder name stays `PalaRota` (the addon's original internal name), so saved settings keep working.

## Repository layout

```
addon/PalaRota/   the addon (Lua, data tables, locales, media)
  Core/           quest log reader, routing engine, live state
  UI/             panel, arrow, map/minimap pins, quest book, guides
  Data/           generated quest/NPC/object tables, class rules, guides
  Locales/        translations
tools/            development tools (Python 3 + lupa/LuaJIT)
  luacheck.py     compile-check every Lua file with LuaJIT
  smoketest.py    mocked WoW API used by the tests
  smoke_v2.py     load the addon for every race/class/faction and run smoke tests
  cf_build.py     build the CurseForge release zip
docs/screenshots/
```

## Development

```
pip install lupa
python tools/luacheck.py
python tools/smoke_v2.py
python tools/cf_build.py      # -> dist/curseforge/TinuQuest-<version>.zip
```

WoW Forever runs on the modern client API (interface 16001), so the addon avoids
APIs that return secret values in combat and does not rely on secure snippets.

## Contributing

Bug reports and pull requests are welcome. Wrong quest coordinates, missing quests,
translation fixes and class-specific quest data are the most useful contributions.
Please open an issue with your class, faction, level and the quest ID.

## Credits

- Quest, NPC, object and item data derived from **QuestieDB** (Questie project, GPL-3.0). Thanks to the Questie team.
- Fonts: Inter and Cinzel (SIL Open Font License 1.1), see `addon/PalaRota/media/fonts`.
- Website: [wowforeverprogress.com](https://wowforeverprogress.com)

## License

TinuQuest is free software released under the **GNU General Public License v3.0**. See [LICENSE](LICENSE).
