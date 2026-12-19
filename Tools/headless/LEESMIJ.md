# Headless testen (Claude, ronde 34)

Claude kan Godot niet met een venster starten, maar wel zonder (headless) in de Linux-VM. Daarmee vangt hij
parse-fouten en crashes af voordat Daan test. Hoe het speelt en eruitziet blijft Daans test.

- `check_all.gd`: laadt elk .gd- en .tscn-bestand.
  `godot --headless --script res://Tools/headless/check_all.gd`  -> "CHECKED n bad=0"
- `r34_test.gd` / `r34_test2.gd`: rooktests van ronde 34 (start een run in save-slot 9 en 8 van de VM, zet alle
  nieuwe onderdelen neer, bezoekt thuisplaneet, thema-kamers, outpost, HQ en boss room).
  Niet draaien op Daans eigen pc: ze schrijven in Slot_8 en Slot_9.
- `r35_test.gd`: alle 6 soorten events in een factiekamer en de ruilmaan (slot 7).
- Godot 4.7.2 (linux) staat in de VM in `$HOME/gd/`; Claude werkt op een kopie van de repo (`$HOME/work`).
- `r42_test.gd`: speellog (PlayLog). Speelt 12 s in een factiekamer (God Mode), wisselt van kamer, sluit de run af en
  print de regels uit het logbestand (room, skill_buy, warning, run_end). Slot 9.
- `r43_test.gd`: speellog blijft aan na het hoofdscherm, opgeraapt wapen niet gekozen, Maser-straal + focus, beschoten
  scout roept anderen, grot van de koningin zonder stenen, ei kapotschieten zonder alien. Slot 9.
- `r45_test.gd`: chevrons alleen bij commando's, Valse vlag (schuld bij een andere factie, commando trapt er niet in),
  Scherend langs zonder skill, spores ontploffen (SpatialGrid), ChoicePanel met 30 keuzes scrollt. Slot 9.
- `r46_test.gd`: Valse vlag als effect (vermomming aan, schuld bij de factie van de vermomming, commando niet zonder 100,
  ontmaskeren, schip terug) en het flankpunt achter een gepantserde Apex-unit. Slot 9.
