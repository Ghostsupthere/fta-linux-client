# data/

`patch-YF.mpq` (0.9 MB) is the model bounds fix. `tools/package.sh` puts it into the installer as `FTA-Data/patch-YF.mpq`; the installer copies it to `Data/patch-YF.mpq`
(`--no-modelfix` / `--modelfix`, and the Extras tab, switch it). It sorts after the base client's `Patch-YD.mpq`, so its files win.

It holds 17 world models (the Heartswood quest tree, a campfire, tents, fallen trees ...) copied from `Patch-YD.mpq` with only their animation bounds and radius rewritten.
Those models shipped with a corrupt radius, so the client culled them from low camera angles and could not pick them with the mouse. Rebuild it with
`tools/model-fix/build-patch-yf.py CLIENT_DATA_DIR data/patch-YF.mpq` (the script lists the models it repairs and touches nothing else).

## Flamestrike fix: `patch-Z9.mpq`

Flamestrike ranks 2-9 played a male voice line and stood with their hands down: the spell visual kit pointed at a sound with the spell's own ID, and no channel kit was set.
`patch-Z9.mpq` (0.4 MB) carries `SpellVisual.dbc` and `SpellVisualKit.dbc` (same sizes as the From The Ashes tables in `Patch-I.mpq`). Visual 10383 is shared by about 30 spells,
so the spell is repointed, never the shared row (the repoint itself, spell 2120 -> visual 23372, lives in `Spell.dbc` inside `patch-ZY.mpq`). `--no-flamestrike` / `--flamestrike`
and the Extras tab switch only this file.

## DBC overlay + Christmas art: `patch-ZY.mpq` + `patch-YH.mpq` (from 2026-12-06)

`patch-YH.mpq` (15 MB) is the Christmas event art (28 models, textures, icons); nothing in it collides with another archive. `patch-ZY.mpq` (10 MB) is the **one DBC overlay** and always
installs: `Spell` (2120 repoint + costume spells 1103002-4 + 26 scaled boss/mob spells 1103100-25), `CreatureDisplayInfo`, `CreatureModelData` (both on top of the Murloc patch's tables),
`ItemDisplayInfo`, `Item`, `ItemExtendedCost`. It is the only archive name that sorts after every other archive holding these tables (all ZA-ZX are taken), so any new row for these six
tables goes here.

**Maintenance rule:** a DBC inside a patch replaces the whole table, there is no row merge. `patch-ZY.mpq` hides every earlier copy, so it **must be rebuilt** whenever the Murloc patch
(`patch-ZD.mpq`), `Patch-I.mpq` or the realm changes one of those six tables. Rebuild: `Tools/work/events/build_client_patch.py --client-data <client>/Data --pack-out Tools/work/events/out/christmas
--out <dir>` (it reads each table from the highest-priority archive and adds only the pack's rows; idempotent when the current ZY is already in the client Data folder). Compare row counts with
the highest-priority existing copy before shipping. The names have to be `patch-??.mpq` to load.
