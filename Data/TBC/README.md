# TBC source-pack provenance

The generated Lua files in this directory are a normalized derivative of the
TBC loot/source, vendor, faction, and explicitly named quest-group data shipped
with **AtlasLootClassic v2.5.5.12275**.

- Upstream project: https://github.com/Hoizame/AtlasLootClassic
- Input files:
  - `AtlasLootClassic_Data/source-tbc.lua`
  - `AtlasLootClassic_Collections/data-tbc.lua`
  - `AtlasLootClassic_DungeonsAndRaids/data-tbc.lua`
  - `AtlasLootClassic_DungeonsAndRaids/Locales/constants.ru.lua`
  - `AtlasLootClassic_Factions/data-tbc.lua`
- Input license declaration: `GPL v2`
- Normalized data license: `GPL-2.0-only`
- Full license text: `COPYING-AtlasLoot-GPL-2.0.txt`
- Source-file hashes and the pack version are recorded in `Metadata.lua`.

The source pack contains normalized instance names, ordered boss records, and
item-to-source relationships for boss, craft, vendor, explicitly labelled
quest, and reputation records. Items without an explicit AtlasLoot mapping stay
unresolved; the generator does not infer their source. It does not contain
AtlasLoot UI code.

## Regeneration

From the project root, run:

```powershell
python tools/generate_tbc_sources.py --atlasloot-addons "E:\World of Warcraft\_anniversary_\Interface\AddOns"
```

Verify that the checked-in files are current without rewriting them:

```powershell
python tools/generate_tbc_sources.py --atlasloot-addons "E:\World of Warcraft\_anniversary_\Interface\AddOns" --check
```

Do not hand-edit `Metadata.lua`, `Instances.lua`, or `Sources.lua`. Update the
generator and regenerate the pack instead.
