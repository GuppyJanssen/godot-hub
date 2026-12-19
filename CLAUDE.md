# CLAUDE.md – godot-hub (2D space rogue-lite)

Claude Code leest dit bestand aan het begin van elke sessie in deze map.
Houd het kort en actueel. Bijgewerkt: 7 december 2026 (ronde 19: skills per tier in paren, kopen zonder punten in de skill ervoor, tegenpolen doodlopend).

- Ontwerp: https://claude.ai/artifact/JjvwFyx6Jtb8dEDUjxFCj9
- Ideeën, planning en takenlijst: https://claude.ai/artifact/Cvi6x9PXQSMgAGeYU4JHJB

## Project

- 2D rogue-lite in de ruimte, **Godot 4.7** (GDScript).
- Kamers zoals The Binding of Isaac: één scherm (1920×1080) per kamer, deuren open als de kamer leeg is.
- De wereld is een bol van ringen (`LevelManager.LAYER_WIDTHS` = 1, 6, 12, 24, 48, 96, 48, 24, 12, 6, 1).
  Ring 0 heet de **thuisplaneet** (was: Zuidpool), de laatste ring de **boss room** (was: Noordpool). In oude
  commentaren staat soms nog Zuidpool/Noordpool: dat zijn dezelfde kamers.
- Run-loot gaat na de run naar een vaste kluis; daarmee koop je levels in de skill tree. Skills vervallen met speeltijd.
- Plan: eerst ring 1 compleet, daarna de rest als vertical slice.

## Werkafspraken

- **Taal:** antwoorden en commentaar in de code in het Nederlands. Gebruik "wil", nooit "wilt".
- **De eigenaar is beginner in programmeren.** Leg uit wat je verandert en waarom, in gewone woorden.
- **Lees eerst het echte script** voordat je iets wijzigt. Geen aannames over wat erin staat.
- **Geen code staat vast.** Stel gerust een betere aanpak voor, maar vraag het voordat je grote stukken herschrijft.
- **Kleine stappen.** Eén onderdeel tegelijk, daarna testen.
- **Test zelf.** Start Godot om te controleren of scripts zonder fouten laden voordat je zegt dat iets klaar is.
  Hoe het eruitziet en aanvoelt beoordeelt de eigenaar.
- **Bestanden verplaatsen of hernoemen** gebeurt in Godot (FileSystem-paneel), niet in de Verkenner,
  anders breken de verwijzingen in de scenes. Verplaats je iets vanuit hier, werk dan ook de paden in `.tscn` bij.
- **Maak een commit** voor en na elke ronde wijzigingen, zodat alles terug te draaien is.
- **Geluid bij alles wat nieuw is** (Daan, 6 dec): nieuw wapen, vijand, object, knop of gebeurtenis = meteen een
  geluid-id in `Sfx.CATALOG` (of `Sfx.MUSIC`), een aanroep `Sfx.play(id, positie)` / `Sfx.play_ui(id)`, en een
  placeholder in `Audio/Placeholders/SFX/<id>.wav` (of een fallback naar een bestaand geluid). Daarna de lijst in
  `Audio/LEESMIJ.md` bijwerken en een rij toevoegen aan de tabel "Geluiden die nog moeten" (sheet Open punten, VOOR KAREL).
  Karel maakt de echte geluiden en muziek. Formaat: SFX = WAV 16-bit 44,1 kHz mono; muziek = Ogg Vorbis 44,1 kHz stereo, naadloze loop.
- **Werkwijze Daan (13 dec):** eerst zoveel mogelijk ideeën erin en met elkaar verweven, daarna spelenderwijs bijschaven
  en balanceren. Niet voorstellen om te stoppen met nieuwe dingen.
- **Zo bouwen we alles (Daan, 18 dec, na ronde 40):** iets tekent zich één keer en draait/beweegt als node
  (rotation/position), niet elke frame `queue_redraw`. Wat niet vaak hoeft (schaduwen, kometen, zoeken,
  omgeving checken) op een timer van een paar keer per seconde, gespreid (randf). Zoeken alleen als de
  klok om is, dichtstbijzijnde eerst, met een maximum aantal controles. Voorbeelden: NeutralBody `_art`,
  DropShadow (`_look_key`, self_modulate), test_body `_scavenge`.
- **Prestaties en veiligheid hebben altijd voorrang** (Daan, herhaald 13 dec). Nooit elk frame een hele groep aflopen
  (`get_nodes_in_group` in `_process`/`_physics_process`): gebruik `SpatialGrid.near(get_tree(), &"groep", plek, straal)`,
  een timer of Area2D. Niet naar schijf schrijven midden in een gevecht.
- **Eén vaste manier van opslaan** (onderaan run_state.gd): kamerobjecten in groep "saveable"
  (get_run_id/get_run_state/apply_run_state; objecten zonder .tscn worden via hun script-pad teruggezet), dingen die met
  de speler meegaan in groep "carried_saveable" (carried_id/carried_state/apply_carried_state + RunState.restore_carried
  in _ready). Tijden als resterende seconden.
- **Toegankelijkheid altijd:** lettergrootte via `GameSettings.font_px(n)`, flitsen × `GameSettings.flash()`, kleur nooit
  als enige informatie (`AccessMarks`), alles met toetsenbord en controller bedienbaar.
- **Bestiary:** alles wat nieuw is (vijand, wapen, item, neutral, loot, baas) meldt zich bij `Discovery.note(soort, id)`.
- **Sheet:** waarden staan op de tabbladen Units, Player, Wapens, Skills, Items, Wereld, Loot & modules; die gaan met
  formules naar de SSoT, de CSV tab wordt Systems/ssot.csv. Controle: `Ssot.csv_code` (F1) = tabblad Controle in de sheet.
- **Documenten (Claude-project):** alleen open-punten, plan-volgende-ronde (overschrijven), archief (één regel per ronde),
  Projectoverzicht, sprites-voor-maik, plan-geluid. Geen nieuwe losse plan-documenten.

## SSOT (Single Source of Truth)

- Alle waarden komen uit **één CSV**, geëxporteerd uit de Google Sheet "One doc to rule them all"
  (tabblad 2 = invullen, tabblad 1 = export).
- Doel: de code zo bouwen dat alleen de SSOT aangepast hoeft te worden, nooit de code.
- Per stat een `base_` en een `_modifier` kolom. **Modifiers zijn percentages: 0 = neutraal, 0.1 = +10%.**
- **Leeg** = geldt niet voor deze rij. **0** = geldt wel en telt mee als 0.
- Skill-ID's zijn `skill_1`, `skill_2`... met een kolom voor de omschrijving en een kolom `parent_skill_id`.
- De CSV in de repo is nog de oude versie (12 kolommen, stats als tekst in één cel). De nieuwe brede sheet moet nog komen.

## Autoloads (in deze volgorde)

| Naam | Script | Rol |
| --- | --- | --- |
| `Game` | `Systems/Game.gd` | Centrale hub: actieve speler, save-slot, run-loot (als meta), debug (F1) |
| `LevelManager` | `Systems/LevelManager.gd` | Ring en kamer |
| `DebugOverlay` | `Systems/Debug_Overlay.gd` | Debugscherm |
| `Mods` | `Systems/modifier_stack.gd` | Alles wat stats van de speler aanpast (skills, items, effecten) |
| `Ssot` | `Systems/ssot.gd` | NIEUWE CSV-lezer op kolomnaam. Leest `Systems/ssot.csv` (export van de tab "CSV tab"). De enige CSV-lezer (MasterDatabase is weg sinds 18 nov) |
| `RunState` | `Systems/run_state.gd` | De lopende run: dodenlijst, gehaalde kamers, kamer-momentopnames, speeltijd. Start/stopt/bewaart ook de factie-oorlog |
| `FactionWar` | `Systems/faction_war.gd` | Factie-oorlog op de achtergrond: per kamer eigenaar en sterkte, tikt elke seconde speeltijd |
| `FactionWarMap` | `Systems/faction_war_map.gd` | Debugkaart van de oorlog (F2, F3 = versnellen). Alleen in debug-builds |
| `PadMenu` | `Systems/pad_menu.gd` | Controllerbediening van menu's |
| `Sfx` | `Systems/sfx.gd` | Alle geluidseffecten en muziek (zie "Geluid" hieronder en `Audio/LEESMIJ.md`) |

`Systems/SaveSystem.gd` is geen autoload en wordt op veel plekken los aangemaakt met `load(...).new()`.
Het regelt nog de kluis (`meta_data.json`) en een deel van `current_run.json`.

## Wat er op 16 november 2026 gebouwd is

- **Loot-splatter:** `Entities/Loot/loot_splatter.gd` + `loot_drop.gd`. Kegel ±35°, snelheid 60–400, afremming 600.
  Waarden staan nog als `DEFAULT_` in het script; moeten naar de SSOT, per wapen.
- **RunState:** schrijft `user://<slot>/run_state.json`, naast `current_run.json`.
  Positie, HP van de speler en de loot-tellers lopen nog via het oude systeem.
- **Kamer onthouden via de groep `saveable`:** elk object dat onthouden wil worden meldt zich aan in die groep
  en heeft `get_run_id()`, `get_run_state()` en `apply_run_state(data)`. De kamer (`World/Levels/game_room.gd`)
  verzamelt en zet terug, zonder te weten wat voor objecten het zijn. Uitleg staat in dat script onder "KAMER ONTHOUDEN".
  Groep `save_only_on_quit` = alleen bewaren bij "terug naar hoofdmenu" (kogels).
  Nu aangemeld: vijanden (`test_body.gd`), fabrieken (`enemy_spawner.gd`), loot, kogels (`weapon_output.gd`).
- **Eén spawner-script** (`enemy_spawner.gd`) met Faction, Unit Type en Sprite Scale in de Inspector.
- **Factie × type:** `Systems/enemy_stats.gd`. Een vijand = basis van `unit_<type>` × modifiers van `faction_<factie>`;
  een eigen rij `enemy_<factie>_<type>` gaat voor. Vijanden zonder factie/type (oude testvijanden) krijgen
  vaste testwaarden uit `test_body.gd` (LEGACY_TEST_HEALTH, DEFAULT_LOOT_*).
- **Kogels** verdwijnen als hun bereik op is en geven hun vliegrichting door bij een treffer.
  Het bereik komt uit de SSOT (`base_fire_range`), via `current_weapon_stats["weapon_range"]` van de speler.

Nog niet aangesloten (staan klaar, worden nergens aangeroepen): `World/ring_math.gd`, en alles in `Ideeen/`.
Basisopzet van Thomas, nog niet in gebruik: `Quirk/BaseQuirk.gd`, `Entities/Objects/entity.gd` (+ `meteor_entity.gd`,
`Entity.tscn`), `World/Levels/Level.gd`.

## Toegevoegd op 17 november 2026

- **Nieuwe CSV:** `Systems/ssot.csv` (Import As = Keep File, net als de oude CSV). De Google Sheet heeft tab "SSoT"
  (invullen, kopregel in rij 4) en "CSV tab" (export; één formule in A1: `=ARRAYFORMULA(SSoT!A4:EI1000)`; komen er kolommen achteraan bij, dan moet de laatste kolomletter mee, dus nieuwe rijen en
  tussengevoegde kolommen komen vanzelf mee). Claude kan de sheet bewerken via de ingebouwde browser van de desktop-app. Rij-ids: `world` (wereld- en
  oorloginstellingen), `unit_light`, `unit_heavy`, `unit_factory`, `faction_a` t/m `faction_i` en hybrides
  `faction_ab`, `faction_bc`, `faction_ca` (en zo verder per driehoek). data_type: `world_settings`, `unit_type`, `faction`.
- **Kamergrenzen:** `Systems/room_bounds.gd` (`RoomBounds.apply`) bepaalt de bewegingsruimte voor speler én vijanden
  (Zuidpool: onderkant dicht, links/rechts rondlopen; gewone ring: dicht zolang er vijanden leven).
- **Sheet opgeschoond (17 nov):** SSoT is ingedeeld in blokken met kopregels (SPELER, PLANETEN, ITEMS, WAPENS, LOOT,
  SKILLS, WERELD, VIJAND-TYPES, FACTIES, VIJAND-OVERRIDES). Kopregels hebben geen entry_id en worden door Ssot overgeslagen.
  Brainstorm-rijen staan in een eigen tabblad (niet in de CSV). Reservekopie: tabblad "SSoT backup 17-11".
  Skills: 25 rijen (skill_speed, skill_damage, skill_fire_rate, ...); de skill tree bouwt zich op uit alle upgrade_skill-rijen.
  Effect PER LEVEL: base_<stat> = vaste bonus, <stat>_modifier = procent (0.01 = +1% per level, +100% op 100).
  data_type `upgrade_skill` (SkillEffects.SKILL_TYPE). Kosten in fill_costs_per_point als "olrite:5" (skill_tree.gd leest dit).
  Teksten in de sheet mogen niet met + of - beginnen (Sheets maakt er een formule van).
  Let op: `decay_modifier` is wél een vermenigvuldiger (1 = neutraal), zie skill_decay.gd.
- **Skill tree (24 nov):** wordt in code opgebouwd (skill_tree.gd + SkillTreeLayout + SkillTreeNode), geen vaste knoppen
  meer in SkillTree.tscn. Takken kruisen nooit (rechte lijnen; klemt een tak, dan wordt de boom met een afgeleide seed opnieuw gelegd). Stamboom = SSOT `parent_skill_id` (leeg = vaste automatische keuze op skill-id, gelijk in elke save;
  "root" = het midden, anders de eerste skill). Plek van de takken = `tree_seed` in meta_data.json (per save, bij eerste keer
  openen gekozen). Nooit gekochte skills = zwart vakje met "?"; gekocht = `discovered_skills` in de save. Te koop als de parent
  punten heeft. Randkleur = SSOT `skill_kind` (wapen/schip/beweging/loot/tree/overig), tijdelijk FALLBACK_KIND in skill_tree.gd.
  Verborgen: `skill_menu_visible` = 0. Max level: `fill_levels_amount`.
- **Vijand-overrides** (sheet rij 21-38, data_type `enemy_override`): `enemy_<factienaam>_<type>`, bijvoorbeeld
  `enemy_organic_light`. De factienaam komt uit de ingame_name van de factie-rij (A = Organic, B = Mech, C = Energy,
  AB = Cyborg); zonder naam werkt de letter (`enemy_bc_light`). Lege cel = type + factie. Light heet in-game "grunt",
  behalve bij Organic ("spore"); de Organic heavy heet "scout".
- **Factie-oorlog:** `faction_war.gd`. Rekent alleen met getallen per kamer (owner, strength, attacker...). Regels: zijwaarts
  en een beetje omhoog, nooit omlaag; lagere driehoek komt alleen omhoog via door de speler geleegde kamers; hybrides alleen
  binnen een driehoek; geleegde kamers blijven `reoccupy_delay` leeg. Instellingen uit SSOT-rij `world`, standaarden in `DEFAULTS`.
  Driehoek per ring in `RING_TRIANGLE` (aanname: ring 1-3 ABC, 4-6 DEF, 7-9 GHI). Doet nog niets met de vijanden in een kamer:
  dat komt met de plaatsingspunten (`FactionWar.get_room_owner(ring, kamer)`).
- **Vijanden zonder voorkant:** `test_body.gd` heeft `faces_player`. Uit = tolt rond met eigen snelheid, treffers geven een zetje.
  Komt uit de SSOT-kolom `behavior_faces_player` (factie-rij of eigen vijand-rij; 1/0, leeg = Inspector). Factie A = 0.
- **Gedrag van vijanden** (`test_body.gd`, uit de SSOT; eigen rij `enemy_<factie>_<type>` gaat voor factie en type):
  `behavior_searching` = `hunt` (standaard: meteen op de speler af) of `wander` (zwerft tot alarm);
  `behavior_agro` = `chase` (standaard), `kamikaze` (ontploft bij de speler, raakt alles in `base_explosion_radius`,
  laat maar 10% loot vallen) of `keep_distance` (verkenner: blijft op afstand met de speler in zicht);
  `behavior_scan_radius` = kijkafstand, 0/leeg = blind. Wie de speler ziet slaat alarm voor zijn factie (geraakt: pas na `hit_alarm_delay` = 1,5 s, zodat stil uitschakelen kan)
  in die kamer (onthouden in RunState als `alarm_<factie>`). Niet-blinde, zwervende vijanden die een kogel zien,
  gaan kijken waar die vandaan kwam. Zicht = afstand + raycast (vijanden, loot en speler blokkeren niet).
  Organic: `enemy_a_light` = blinde kamikaze, `enemy_a_heavy` = verkenner (kijkafstand 450).
- **Speler** heeft nu `take_damage(amount)` (schild eerst, daarna HP, overlijden afgehandeld); botsingen en ontploffingen gebruiken die.
- **Fabriek:** veld heet `spawn_unit_type` (welk type hij maakt); eigen levens uit `unit_factory`. In `game_room.tscn`
  maakt spawner1 grunts (light) en spawner2 een verkenner (heavy).
- **Witte flits** werkt op alle zichtbare sprites van de vijand. Oude icoon-sprite uit `test_body.tscn` gehaald.
- Fabrieken staan standaard op Unit Type `light` (de sheet gebruikt light/heavy/factory, geen grunt).

## Opgeschoond op 17 november 2026

- `Player.gd`: het eerste schietblok dat `can_fire` negeerde is weg (full-auto vuurde elk frame),
  de dubbele herlaad-wachttijd is weg, en bij overlijden gaan nu ook Element 1 t/m 3 naar de kluis.
- `game_room.gd`: omhoog en omlaag komen niet meer altijd in kamer 0 uit, maar in de kamer boven of onder
  je (`_room_index_after_ring_change`).
- `hud.gd`: maakte in de skill tree elk frame een nieuw SaveSystem aan; dat wordt nu hergebruikt.
- `pre_menu.gd`: twee ongebruikte kopieën van functies uit SaveSystem verwijderd.
- Verwijderd (ongebruikt): `heavy_spawner.gd`, `Weapon.gd`, `Player/player_stats.gd`, `world_stats.gd`,
  `Overworld.gd/.tscn`, `player.tscn*.tmp`, `fg.txt`, de `.translation`-bestanden en drie wees-`.import`-bestanden;
  plus de ongebruikte functies `LevelManager.handle_room_transition`/`_load_current_room`,
  `Game.transfer_run_loot_to_meta_bank`/`load_and_force_continue_position`, `PlayerStats.get_calculated_speed`
  en `Game.debug_is_full_auto`.
- Vijanden worden groter of kleiner volgens `base_size` in de SSOT (heavy = 1.5). Geraakte verkenners slaan pas
  na `hit_alarm_delay` (1,5 s) alarm.

## Bekende problemen

- **`neutral_spawner.gd`** (bewust bewaard: wordt omgebouwd tot plaatsingspunt) gebruikt nog de oude controle via `current_run.json` en het oude `SaveSystem`.
  Nergens in een scene geplaatst.

- **Skills doen nog niets** in het spel; de skill-ID's in `SkillTree.tscn` komen niet overeen met de CSV.
- **Run-loot staat dubbel:** als meta op `Game` en in `run_loot_*` op de speler. `RunState.loot` telt mee maar is niet leidend.
- **Half beschadigde vijanden** worden door het oude `SaveSystem.save_current_run()` onder de verkeerde kamer weggezet
  (de LevelManager wijst dan al naar de nieuwe kamer). RunState doet dit nu goed; het oude deel kan weg.
- **`SaveSystem.gd.new()`** wordt op veel plekken aangemaakt en niet opgeruimd.

## Volgende stappen (in deze volgorde)

1. Run-loot, positie en HP van de speler overzetten naar `RunState`; daarna de oude `current_run.json` uitfaseren.
2. `SaveSystem` als autoload, alleen nog voor de kluis.
3. ~~MasterDatabase vervangen door `Ssot` + `StatCalc`~~ (klaar, 18 nov).
4. Skills koppelen (`SkillEffects`) en het verval (`SkillDecay`).
5. Het seed-systeem voor kamers.

## Toegevoegd op 18 november 2026

- **MasterDatabase weg.** De speler laadt zijn wapens via `SsotWeapon.from_ssot()` (`Player._load_weapon_stats`).
  Kolommen in de sheet: `base_damage`, `base_fire_rate`, `base_fire_range`, `base_bullet_speed`, `base_burst_count`
  (kogels per schot), `base_muzzle_count`, `base_bullet_spread` (graden), `weapon_type` ("auto" = full-auto), `base_size`.
  Skills tellen mee via `StatCalc.player_value`. Eén kogel met spreiding krijgt een willekeurige afwijking.
- **Loot uit de SSOT** (rij van het type of een eigen vijand-rij): `base_loot_drop` (minimum), `loot_drop_max`,
  `loot_drop_chance` (kans op telkens één extra). Light en heavy: 3 / 10 / 0.5, factory 0 (fabrieken droppen nog niets).
  Splatter: `base_loot_splatter` = maximale snelheid; leeg = standaard uit `loot_splatter.gd`.
- **Kamers vullen (seed + factie-oorlog).** `Systems/room_populator.gd` zet bij het laden van een kamer fabrieken
  neer (`Entities/Spawners/factory.tscn`). Eigenaar uit `FactionWar.get_room_owner`, plekken en type uit
  `RunState.room_seed(ring, kamer, generatie)`. De vaste testfabrieken in `game_room.tscn` zijn weg. RunState onthoudt
  per kamer `pop_owner`, `pop_gen`, `pop_count`; na leegmaken + herbezetting komt er een nieuwe generatie.
  Instellingen in SSOT-rij `world`: `room_factory_min/max`, `room_heavy_chance`, `room_grunts_per_factory`,
  `room_heavies_per_factory` (leeg = standaard in het script). Polen (ring 0 en de laatste) blijven leeg.
- **Seed:** `RunState.run_seed` (bewaard in de save); hoofdmenu heeft een veld "Seed" (leeg = willekeurig, tekst
  wordt een getal). F1 toont seed, ring, kamer en eigenaar.
- **Loot:** `Entities/Loot/loot_drops.gd` (LootDrops) voor vijanden én fabrieken. Kolom `loot_drop_type`
  (olrite, metal, ...). Fabrieken droppen Metal (5 / 15 / 0.5).
- **Wapens:** toetsen 1 t/m 0 = de wapens in SSOT-volgorde, `[` en `]` bladeren door alle wapens. Nieuwe rijen:
  railgun, raketwerper, zuursproeier, magneetkanon, stralingsmortier, stuiterbal, golfkanon (en laserbeam ingevuld).
  Homing, explosies, zuur/straling over tijd en stuiteren bestaan nog alleen als kolommen; de kogel doet er nog niets mee.

- **Loot klontert samen** (`loot_drop.gd`): blokjes van dezelfde grondstof drijven na `loot_merge_delay` langzaam
  (`loot_merge_speed`) naar elkaar toe binnen `loot_merge_radius` (rij `world`, leeg = standaard) en worden stenen,
  klompjes en losse blokjes. Groottes per grondstof: `loot_chunk_small` / `loot_chunk_large` (olrite 15/97, metal 8/90).
- **Muzzles:** de speler schiet uit `base_muzzle_count` lopen naast elkaar; F1 kan dat overschrijven (SSOT, 1, 2, 4).
- **Wapenvakken (run):** de speler begint met alleen het pistool. `RunState.weapon_slots` = 4 vakken (0 boven = altijd
  pistool, 1 rechts, 2 onder, 3 links), `weapon_selected`, bewaard in de run-save. Wisselen: scrollen of 1-4; het
  wapenwiel (`Systems/weapon_wheel.gd`) is dan even zichtbaar. Wapens op de grond: `Entities/Loot/weapon_pickup.tscn`
  (WeaponPickup.spawn). Leeg vak = meteen oppakken en kiezen; alles vol = F (gebruik-knop) ruilt het gekozen wapen
  (ook het pistool), het oude wapen blijft liggen (saveable). F1 heeft een knop per wapen die het naast de speler legt.
- **God Mode** (F1): geen schade, geen energieverbruik, en de speler vliegt door alle barrieres (RoomBounds en
  game_room laten hem eruit, ook als er nog vijanden zijn; de kamer telt dan niet als gehaald).
- **Testkamer** onder de startkamer (alleen met God Mode, via de onderkant van ring 0): `LevelManager.in_test_room`,
  ring blijft 0. `Systems/test_room.gd` (TestRoom) zet een TestDummy (`Entities/Objects/test_dummy.gd`: schade,
  damage type, schade/sec) neer, plus één object per vijandtype uit de SSOT (rijen `unit_<type>`, data_type `unit_type`;
  fabriek = factory.tscn, elk ander type voorlopig test_body.tscn) van één factie (`TestEnemyRespawner`, respawn na 1 s,
  `passive` op test_body en basic_spawner: niet aanvallen, geen vijanden maken, niet bewaren, wel loot). Een wisselvlak
  (erover vliegen) gaat naar de volgende factie (a, b, c, ab, bc, ca, later d-i). Niets in de testkamer wordt bewaard. Terug: omhoog vliegen. Kogels geven hun `damage_type` door via `on_hit_info()`.
- **Loot-vormen:** los blokje = vierkantje, klompje (`loot_chunk_small`) = cirkel ×1.7, steen (`loot_chunk_large`) =
  5-puntige ster ×2.6. Samenklonteren telt de hoeveelheid, dus klompjes + losse blokjes kunnen samen een steen worden.

- **24 nov (2):** de speler heeft GEEN botsvorm op zijn CharacterBody2D, alleen een Area2D (groep "player").
  Areas die de speler moeten zien (wapen-pickups, het factie-vlak in de testkamer) luisteren dus naar area_entered.
  Gebouwen = unit_types met base_speed 0 (factory, tower, hq): die gebruiken de fabriek-scene (basic_spawner.gd,
  building_type) en hun base_size telt vanaf een fabriek (1 = fabriekgrootte). Bewegende types tellen vanaf de grunt.
  Factie-oorlog: de wereld is bij de start al grotendeels gevuld (zie _fill_ring_at_start, instellingen
  start_empty_chance, start_empty_chance_lowest_ring en start_edge_strength in de SSOT-rij world).
  SSOT: grondstoffenrijen (data_type loot) met resource_kind en rarity_tier; element_1..3 heten in-game Biomass,
  Circuitry, Crystal (entry_id blijft tot de grondstoffenlijst in de code zit). Nieuwe rijen cryo, arc_coil, thermion,
  isotope, neutronium_core, void_shard worden nog niet door de code gebruikt.
- **24 nov (3): grondstoffenlijst.** Element 1-3 bestaan niet meer. Alle grondstoffen zijn rijen met data_type loot in de SSOT
  (olrite, metal, keepium, biomass, circuitry, crystal, cryo, arc_coil, thermion, isotope, neutronium_core, void_shard).
  Code: Systems/loot_resources.gd (LootResources). Kluis = MetaProgress.resources (id -> aantal, meta_data.json "resources");
  run-buit = RunState.loot. Einde run (dood, opgeven, nieuwe run): LootResources.bank_run_loot(). Oude saves
  (currency_1..6, element1, loot-type 1..6) worden bij het laden omgezet via LootResources.normalize().
  Speler en PlayerStats hebben geen currency-velden meer; Game.get_meta("run_loot_*") bestaat niet meer.
  HUD toont alleen grondstoffen met een aantal > 0. Skill-kosten: fill_costs_per_point "id:prijs".
  Loot-gedrag (loot_drop.gd): trekt naar dichtste niet-rakende buur, botst, draait, klontert pas als binnen
  loot_merge_circle genoeg ligt. Instellingen in de SSOT-rij world (loot_merge_*, loot_orbit_strength, loot_cluster_friction).
  Elke kolomkop in de SSOT heeft een notitie met uitleg.

## Toegevoegd op 24 november 2026 (audit)

- **Veiligheid:** saves zijn alleen JSON via `SaveSystem.read_json/write_json` (typecontrole, max grootte, atomisch
  schrijven). Nooit `.tres`/`.res` uit `user://` laden (kan code uitvoeren). Scene-paden uit een save: alleen
  `res://` (`game_room._is_safe_scene_path`). Slotnamen: `SaveSystem.is_valid_slot`. F1-menu alleen in debug-builds.
- **Speler** leest alles uit `player_base` (zie de kop van `Player.gd`). De stand gaat via Game-meta en
  `RunState.extra["player_status"]`.
- **Skills** worden toegepast door `SkillEffects.refresh_from_save()` (Player._ready). Verval: `SkillDecay`
  (Normal na de run, Hard tijdens de run, via RunState).
- **Snelheid:** `Ssot.get_number` cachet omgerekende getallen. Loot gebruikt een gedeeld rooster
  (`loot_drop._ensure_grid`) en `loot_max_pieces_per_drop`.
- **Kogels:** pierce, bounce, knockback en explosies in `weapon_output.gd`; vijandschilden in `EnemyShield`.
- `base_bullet_spread` = hoek naar elke kant (20 = waaier van 40°), voor speler en vijanden.

## Toegevoegd op 3 december 2026

- **Tabblad "Units"** in de sheet: alle unit-stats (unit_*, faction_*, enemy_*), gegroepeerd en gekleurd.
  SSoT rij 85-131 verwijst daarheen (`=IF(ISBLANK(Units!..),"",Units!..)`, ook kolom A en B). Units-rij en SSoT-rij lopen sinds 6 dec (10) niet meer gelijk op: zoek op entry_id.
  Daar tweaken, niet op SSoT. Nieuwe unit-rij of -kolom: op beide tabbladen zetten en koppelen.
- **Kleuren SSoT/Units:** per onderwerp een groepskleur (rij 1 = groepsnaam); `_modifier`-kolommen
  (en `loot_drop_multiplier`) een lichtere tint; rij 1-3 houden de basiskleur.
- **Factienamen** (gele vakjes, Open punten): A Vanguard, B Apex Frame, C Luminance, AB Cyborgs, BC Prism Corps,
  CA Bio-Flare, D Cryon, E Pyre, F Eddies, DE Thermocline, EF Coronal, FD Aurora, G Barycenter, H Parallax,
  I Sievert, GH Rift, HI Cherenkov, IG The Unbound. Override-rijen heten nu `enemy_<letter>_<type>`
  (enemy_a_light ...); `EnemyStats.enemy_row` zoekt eerst op letter, dan op naam.
- **Elementen** volgens de gele vakjes: B physical, C laser/radiation, I radiation; hybrides nemen de types van
  beide ouders (BC physical/laser/radiation, CA laser/radiation/acid). DamageCalc kan tot 4 types.
- **Alt fire** (`Player/alt_fire.gd`, L2 / rechtermuisknop): `weapon_alt_fire` = charge, charge_range,
  charge_big of detonate; getallen in `alt_fire_settings` ("charge_time:1.5/damage:3"). Opladen blokkeert gewoon
  schieten; `Player.fire_primary_weapon(overrides)`. Kogels kennen hun `weapon_id` (ook in de save).
  `beam` (laserbeam) is nog niet gebouwd. Detonate werkt alleen op kogels met base_explosion_damage/_radius.
- **SSoT-kolommen world:** start_text ... skilltree_background_dim staan nu in de sheet (na arena_team).
- CSV: 303 kolommen, laatste kolom KQ. Let op: "alleen opmaak plakken" zette een als datum opgeslagen tekst
  (grabber_size_classes "1/2") om in een getal; die cel is nu een formule `="1/2"`.

## Toegevoegd op 3 december 2026 (avond)

- **Prijzen als tekst** (`Systems/cost_text.gd`, CostText): kolom `cost_unlock` (eenmalig vrijspelen, skills en wapens)
  en `fill_costs_per_point` (per punt), bijvoorbeeld `olrite 20; metal 30; circuitry 10`. Ook `olrite:5` of alleen een getal
  (= olrite) werkt. Elke grondstof uit de loot-rijen mag. Een onbekende naam of kapot getal = niet te koop (nooit gratis).
  Leeg `cost_unlock` = oude losse kolommen (`cost_unlock_<id>` of `<id>`), die nu leeg zijn en weg mogen.
- **Kopen in stappen** in de skill tree: ×1/×10/×25/×50 (Q/E, L1/R1), onthouden als `buy_step` in meta_data.json.
- **Speler-sprite**: `Player/player_sprite.gd` (node "Ship"), sheets in `Player/Sprites`, aantal frames en fps in de bestandsnaam.
- **Damage types**: Luminance = laser/light, `damage_light` (was damage_fission); "fission" wordt gelezen als radiation.

## Toegevoegd op 4 december 2026

- **Scheepsmodules** (`Systems/ship_modules.gd`, ShipModules): één soort module per element-rij `damage_<type>` in de
  SSOT (niet physical). Module-id = rij-id (`damage_heat`). 4 modulevakken in `RunState.module_slots`, met
  `module_enabled` (aan/uit) en `module_selected`; bewaard in de run-save, begint leeg. Alle modules die aan staan
  werken tegelijk; dezelfde mag vaker. Per kogel heeft elke module kans `module_proc_chance` (kolom staat nog niet in
  de sheet: tot dan 0.25 uit `DEFAULT_CHANCE`); raak = het element VERVANGT het damage type (4× heat = 100% heat,
  zuursproeier + 2× heat = 50% heat / 50% acid).
  Besturing: Alt / L1 vasthouden = modulemodus; dan 1-4 / pijltjes / D-pad = vak kiezen, hetzelfde vak nog eens =
  aan/uit; Alt + G / L1 + vierkantje = gekozen module droppen; Alt + scrollen = bladeren. Acties `module_modifier`
  en `module_drop` (InputDevice). Op de grond via `WeaponPickup.spawn_module` (zelfde scene, `is_module = true`).
  Nog niet: laserbeam-straal (alt fire) en vijandkogels gebruiken geen modules; ruilen met F heeft geen controllerknop.
- **Testkamer:** links alle wapens (`weapon_base`) verticaal onder elkaar, rechts alle modules; oneindige voorraad
  (`WeaponPickup.endless`), wat je bij een ruil laat vallen komt ernaast (`drop_offset`).
- **Golfkanon = force push** (`Entities/Weapon Output/push_wave.gd`, PushWave): `weapon_type` "push" in de SSOT
  (`SsotWeapon.is_push`). Eén uitdijende taartpunt (slice van een cirkel), geen kogels; raakt alles één keer
  (schade + duw van de schutter af). `base_bullet_spread` = halve breedte (graden), `base_knockback_force` = duw (400),
  `base_fire_range` / `base_bullet_speed` = bereik / snelheid van de golf. Eén element per golf (modules rollen één
  keer). Werkt ook voor commando's (EnemyGun). Milestone-stats `bullet_push` (0..1: vijandkogels afremmen/wegduwen,
  `WeaponOutput.push_by_wave`) en `bullet_push_cooldown` (seconden, Player `_bullet_push_cooldown_left`).
- **Milestones met meerdere stats:** `skill_milestones` mag meerdere stats hebben, gescheiden door `;`
  (`SkillEffects._milestones`). Golfkanon (skill_weapon_wave_cannon):
  `bullet_spread:25=10/50=20/75=35/100=50/150=60;knockback_force:25=50/50=100/75=200/100=300/150=400;bullet_push:50=0.15/75=0.3/100=0.5/150=1;bullet_push_cooldown:150=1.5`
- **Asteroïden/kometen botsen relatief** (`neutral_body.gd`, `_impact_speed`): schade = hoe hard de steen op je af komt
  + maar `neutral_ram_factor` (nog geen kolom: 0.1) van hoe hard jij erop af vliegt; wegvliegen telt helemaal mee.
  Stilhangende steen of de achterkant: pas schade als je héél hard gaat. `rammed_by` komt nu vóór `push_from`.

## Toegevoegd op 5 december 2026

Volledige lijst: projectdocument `archief-besloten-en-gebouwd.md`. Kort, per systeem:

- **Opstart en instellingen:** taal → slot (`SaveSystem`, Slot_1..Slot_69) → moeilijkheid (alleen nieuw spel,
  `MetaProgress.difficulty`) → hoofdmenu. `GameSettings` (user://settings.json: taal, scherm, resolutie, vsync,
  volumes, screen_shake, show_fps, bindings), `SettingsMenu` (pagina Toetsen), `KeyBindings` (eigen toetsen voor
  toetsenbord/muis; controller vast), `Translations` + `Data/translations.json` (NL/EN; code via `tr()`).
- **Placeholders:** `PlaceholderArt.placeholder_path(soort, naam)` → `Sprites Models/Placeholders/<soort>/<naam>.png`.
  Maiks sprites gaan voor. Maak bij alles wat nieuw is meteen een placeholder als die nog niet bestaat (Daan).
- **Schermschudden:** `GameCamera.shake*` (zware treffer op de speler, elke explosie via explosion_flash.gd);
  world/screen_shake_*.
- **Schaduwen:** `DropShadow.attach(node, hoogte)`; alleen boven een planeet/nevel in het achtergrondplaatje (`DropShadow.set_surface`, masker uit de helderheid), niet in de gewone ruimte; asteroïden en wrakstukken tekenen hun schaduw zelf; world/shadow_*.
- **Itemvak:** `ItemSlots` (eenmalige items: `SINGLE_USE`, RunState.extra["item_slots"]) + `ItemSlotHud` (rechtsonder,
  actie `use_item` Q / R1; grijper daarom op R3). WeaponPickup met `is_item` gaat naar het vak.
- **Neutrals:** NeutralBody kind "wreck" (`Wreckage.shatter` bij dood van unit/fabriek, `Wreckage.spawn_random` voor
  het witte gat), `SpaceMine` (rij neutral_mine), `IonCloud` (rij neutral_ion_cloud), `WhiteHole`. Plaatsen in
  `NeutralPopulator`.
- **Overig:** pistool = root (`WeaponUnlocks.STARTER_WEAPON`), `ChaosItem`, `ShopRoom`, rangen (`EnemyRank`),
  pantser (`DamageCalc.armor_factor`), omlaag-sprong (RunState backtrack), dubbel wapen oprapen = energy + metal.
- **Sheet:** SSoT A4:LR131 is een Google-tabel; nieuwe kolommen een naam geven in rij 4. CSV = sheet controleren met
  SHA-256 (export heeft \r\n).
- **5 dec laat:** wrakstukken op asteroïde-maat (`NeutralBody.wreck_size_class`), rustig rondom wegvliegen, eerste
  0,8 s geen botsing met andere neutrals. Front: units vallen vijandige fabrieken aan (`_nearest_hostile_factory`),
  max `world/front_max_units_per_factory` units per fabriek, productie stopt als er geen vijandige fabriek meer is.
  Vijanden draaien hun neus naar hun doel (`facing.length_squared()`), wisselen naar een rivaal die dichterbij is
  dan de speler. Kogels: vaart van de schutter als vector × `world/shot_inherit_velocity`, maar minstens
  `MIN_INHERIT_FACTOR` vooruit in de mikrichting. Fabriek-placeholder per factie (`Buildings/<factie>_factory.png`).
  Schaduwen alleen boven het achtergrondplaatje (`DropShadow.set_surface`). R1 = item, R3 = grijper.
- **Valkuilen (5 dec):** bij het vervangen van code geen regels laten wegvallen; geen lokale variabelen met namen van
  Node-functies (show, hide, size, scale); geen `match` op constanten van andere klassen. Daan past ook zelf de sheet
  aan: vóór een sheet-wijziging eerst de CSV tab met Systems/ssot.csv vergelijken.

## Toegevoegd op 6 december 2026 (79c4451, db4730f)

- **Instellingen:** `GameSettings` kent `max_fps` (FPS_CHOICES, standaard 144, 0 = onbeperkt) en `set_values()`.
  Schermkeuzes (`DISPLAY_KEYS`: volledig scherm, resolutie, VSync, max FPS) gelden in `SettingsMenu` pas na
  "Toepassen"; daarna 10 s Houden/Terugzetten, anders (of bij sluiten) terug.
- **Kamerwissel:** Player bewaart draaiing en mikpunt in Game-meta `transit_rotation` / `transit_aim`
  (alleen gebruikt als `transit_health` er ook is); `Crosshair.preset_offset()`.
- **Achtergrondplaatje** (Zuidpool, winkel) staat op z -100 (`game_room.BACKGROUND_Z`). Stond op 0: schaduwen,
  gaten en wolkjes vielen erachter.
- **Wit gat:** stoot af met draaiing (rij neutral_white_hole: neutral_pull_radius/strength/swirl) en gebruikt de
  shader van het zwarte gat met `white_hole = true`. Shader heeft `swirl_speed` en `swirl_strength`.
- **Veilige kamers:** `NeutralPopulator.is_safe_room` (nu: winkel) = geen zwarte/witte gaten en geen mijnen.
- **Kogels:** projectiel met levens heeft altijd een healthbalkje; achteruit afgevuurd versnelt het naar zijn
  gewone snelheid (`_accel_to`, ROCKET_ACCEL), het bereik blijft het gewone bereik.
- **Golfkanon:** duw × `push_near_factor` (2,5) dichtbij tot × `push_far_factor` (0,1) op max bereik (nog geen kolommen).
- **Skill tree:** voorouders van gekochte skills zijn altijd zichtbaar (`_ancestors_of_discovered`).
- **DamagePopup** (`Entities/Effects/damage_popup.gd`): klein schadegetal; nu bij CorrosiveCloud.
- **Vijanden:** gealarmeerde units zoeken een rivaal tot de afstand van de speler. Escorte/terugtrekken
  (`_update_escort` in test_body.gd): kolommen `behavior_escort_unit/radius/min/rest/spawn_interval` (nog niet in
  de sheet; standaard aan voor organic heavy met "light").
- **Overig:** chevrons klein rechtsboven (RankBadge.CORNER), winkelvakken 330 px, rode rand om wrakstukken.
- **Valkuil:** int / int geeft een Godot-waarschuwing; schrijf `int(a / float(b))`.
- **6 dec (2), d43b0e8:** wapens uit de skill tree (`WeaponUnlocks.is_unlocked`) kosten nooit energy, ook de alt fire
  niet (`current_weapon_stats.from_skill_tree`). Ionenwolk zonder rand, plaatje nearest en niet gedraaid.
  `Player.shield_regen_blocked()` + `ShieldBlockFx` (rode bliksem om de ShieldBar). Gealarmeerde blinde units
  (spores) vallen alleen doorgegeven doelen aan (`_nearest_told_target`); units met ogen geven rivalen ook door
  tijdens de jacht. Scout trekt alleen terug naar een fabriek zonder gevaar ertussen (`_safe_factory`).
- **6 dec (3), 112d8e3 + 40e2c0f:** spelerkogels richten op `Crosshair.aim_point()` (elke loop) en hebben
  `aim_compensate`: zijwaartse vaart van het schip wordt weggewerkt, de kogel komt uit op het vizier.
  Accuracy: kans per losse kogel om precies te raken = StatCalc `accuracy` (nieuwe kolom `base_accuracy`, JL,
  na bullet_spread_modifier; player_base 0.25, skill_precision 0.0075 per level). Mis = willekeurig binnen de
  spreiding. Winkel: gewone vakken in een veelhoek (RING_RADIUS 340), zeldzame in het midden. Energy per wapen
  veel lager (energy_cost_per_dps). Let op: SSoT-kolommen vanaf JL schuiven één letter op (tabel A4:LS131, CSV 347 kolommen).
- **6 dec (4), geluid:** autoload `Sfx` (`Systems/sfx.gd`) met een vaste pool (32 wereld- en 8 UI-spelers),
  per id maximum tegelijk (`voices`), tussentijd (`gap`), toonhoogte-variatie en `fallback`. Echte bestanden in
  `Audio/SFX` en `Audio/Music` gaan voor de placeholders in `Audio/Placeholders/`. Varianten `<id>_1` t/m `_8`.
  Muziek met crossfade (`play_music` loopt door als dezelfde track al speelt). Alle knoppen krijgen vanzelf
  `ui_click`/`ui_hover` (`node_added`; uitzetten met meta `no_sfx`). Aangesloten: schieten (speler per wapen,
  vijanden lager/zachter in `enemy_gun.gd`), energy leeg, treffers (romp/schild) op vijanden, fabrieken en speler,
  dood per unit-zwaarte, kamikaze, fabriek kapot, speler dood, loot/wapen/module/item oppakken, skill kopen of
  te weinig loot, kamer leeggeschoten, muziek menu/kamer/winkel/testkamer. Volumes staan nog in de code
  (`CATALOG`); later een tabblad "Geluid" in de sheet.

## Toegevoegd op 6 december 2026 (5)

- **Namen:** Zuidpool = thuisplaneet, Noordpool = boss room (HUD, vertalingen, documenten). De winkel toont "Winkelplaneet".
- **Planeetteksten** (`StartMessage`): thuisplaneet = world/`start_text` (nu met `start_text_first_run_only` = 1: alleen de
  eerste keer per save), winkelplaneet = world/`planet_text_shop`, boss room = world/`planet_text_boss` (altijd alleen de
  eerste keer; `MetaProgress.planet_texts_seen`, bewaard in meta_data.json). `StartMessage.PLANET_COLUMNS`,
  `show_for_planet`, `reset_seen`. De teksten in de sheet zijn placeholders voor Maik, met de besturing als tutorial.
- **F1, sectie "Speciale kamers":** thuisplaneet, winkel, boss room, testkamer, Imperial Arena (die twee zetten God Mode
  aan) en "Planeetteksten opnieuw". Code: `Debug_Overlay._add_special_rooms` / `_jump_to`. Nieuwe speciale kamers hier toevoegen.
- **Eenmalige items** (`Systems/single_use_items.gd`, SingleUseItems): item_star (Nova, onkwetsbaar, `Player.make_invulnerable`),
  item_repair, item_shield_charge, item_energy_cell (`Player.refill`), item_event_horizon (tijdelijk zwart gat op het vizier).
  Nieuwe kolom `item_duration` (SSoT HJ, na item_reverse_floor). Alle eenmalige items met een `cost_unlock` kunnen in de winkel
  liggen; wrakstukken laten ze ook vallen. Placeholders in `Sprites Models/Placeholders/Items/`.
- **Torens hebben ogen** (`basic_spawner._watch`): gebouwen behalve de fabriek met `behavior_scan_radius` (unit_tower 450)
  slaan alarm als ze de speler zien en geven rivalen door (spores vallen die aan).
- **Geluid aangesloten:** ui_pause/ui_back (pauze), weapon_swap, module_swap, shield_down, item_use, hit_armor, ontploffing
  van orb bomb/raket, scout_alarm (scout en toren), shop_buy/deny, loops voor zwart/wit gat en ionenwolk, asteroïde/wrak
  geraakt en kapot, mijn piept en ontploft, game_over-stinger. Nieuwe placeholders in `Audio/Placeholders/`.
- **SSoT:** 350 kolommen (nieuw: planet_text_shop AL, planet_text_boss AM, item_duration HJ; alles daarna 2-3 letters
  opgeschoven, base_accuracy = JO, cost_unlock = LF, base_size = IT), 173 regels (rijen 172-176: de nieuwe items).

## Toegevoegd op 6 december 2026 (6)

- **Rode laarzen** (item_home, "no place like home"): `SingleUseItems._go_home` bewaart de kamer en gaat naar ring 0
  met coming_from = up (aan de bovenrand, schip gerepareerd). `SingleUseItems.can_use`: niet op de thuisplaneet en niet in
  de testkamer; dan blijft het item in het vak (ItemSlots.use vraagt can_use vóór het weghalen). Geluid `teleport_home`.
- **Reparatiekit / Schildlading / Energiecel** geven `item_power` (nieuwe SSoT-kolom HK, na item_duration; 0.25) van de balk
  terug via `Player.restore(hp, schild, energy)` (was: helemaal vol).
- **Tekstvakken permanent wegklikken:** in een StartMessage-vak Backspace/Delete of vierkantje = GameSettings
  `show_planet_texts` uit (alle saves). Instellingen > "Tekstvakken op planeten" en F1 > Planeetteksten opnieuw zetten het terug.
- **F1:** één knop "Eenmalig item" die bij elke klik het volgende item (alfabetisch op naam) in het itemvak legt.
- **SSoT:** 351 kolommen (cost_unlock nu LG), 174 regels (rij 177 = item_home). CSV tab heeft 5 lege reservekolommen erbij.

## Toegevoegd op 6 december 2026 (7)

- **Rode laarzen** op de thuisplaneet brengen je naar de boss room (binnenkomen aan de onderrand); elders naar de thuisplaneet.
- **Vloek "Onrust"** (item_curse_drift, `Systems/curse_teleport.gd`, CurseTeleport): gaat niet in het itemvak maar werkt meteen
  (ItemSlots.add), de rest van de run (RunState.extra["curse_drift"]). Per kamer na item_duration (60) s naar een willekeurige
  kamer (niet thuisplaneet/boss room), de laatste item_power (5) s elke seconde `curse_beep`. game_room roept CurseTeleport.attach aan.
- **Dropkansen per item** (`Systems/item_drops.gd`, ItemDrops): kolom `drop_weight` (HL, na item_power; leeg = 10) en
  `rarity_tier` (FU, vanaf welke driehoek; leeg = 1). Gebruikt door wrakstukken (wapens tellen als gewicht 10) en de winkel.
- **SSoT:** 352 kolommen (cost_unlock nu LH), 175 regels (rij 178 = item_curse_drift).

## Toegevoegd op 6 december 2026 (8)

- **Vloek Onrust:** echt willekeurige kamer (ook thuisplaneet en boss room). Opheffen: item **Zuivering** (item_cleanse) of de
  fontein op de **Engelenplaneet** (`Systems/sanctuary_room.gd` SanctuaryRoom + `sanctuary_fountain.gd`): veilige kamer, 1 per
  run (world/sanctuary_rooms_per_run, sinds 6 dec (9); was per driehoek), nooit op een winkelplek, achtergrond `Backgrounds/safe_angel.png`. `CurseTeleport.clear_all`.
- **Items:** Sluier (item_invisibility, `Player.make_hidden`/`is_hidden`: test_body._can_see en torens zien je niet) en
  Flitsgranaat (item_flashbang, `test_body.blind`, straal base_explosion_radius).
- **Alarm vergeten:** test_body `_unseen` loopt op zolang een gealarmeerde unit de speler niet ziet; bij world/alarm_forget_time
  (20 s) `_forget_alarm` (ook de kamer-vlag alarm_<factie> uit). Nieuwe doorgegeven plek of on_alarm zet de teller op 0.
- **Tweelingen:** fabriek maakt met kans world/factory_twin_chance (0.015) meteen een tweede unit (eindige voorraad +1).
- **Easter eggs** (`Systems/easter_egg_flyby.gd`): Roadster, Laika, Spoetnik drijven soms (world/easter_egg_chance 0.03) over de
  achtergrond van een gewone kamer. Plaatjes in `Placeholders/EasterEggs/`.
- **SSoT:** 356 kolommen (factory_twin_chance BM, sanctuary_rooms_per_run BT, alarm_forget_time DL, easter_egg_chance EW;
  cost_unlock nu LL), 178 regels (rij 179-181: item_invisibility, item_flashbang, item_cleanse).

## Toegevoegd op 6 december 2026 (9) (9fbef3e)

- **Engelenplaneet:** 1 per run (`SanctuaryRoom._rooms`, world/sanctuary_rooms_per_run), willekeurige ring tussen de polen.
- **Sluier:** `Player.is_hidden_from(pos)`: toch te zien binnen item_power van item_invisibility (150 px) en
  HIDDEN_SHOT_REVEAL (1 s, nog geen kolom) na een schot. test_body._can_see en torens gebruiken dit.
- **Flitsgranaat:** verblinde units kiezen ook geen andere units als doel (`_update_unit_target`); de speler krijgt
  FLASH_SCREEN_SECONDS (1,2 s) een wit scherm (`SingleUseItems._white_screen`).
- **Lokdoel** (skill_decoy, voorlopig skill): `Entities/Objects/decoy.gd` (Decoy). Player._try_drop_decoy bij elke treffer
  (cooldown). Stats uit de mijlpalen: decoy_health, decoy_mode (0 lokken, 1 kamikaze, 2 schieten met jouw wapen +
  ontploffen bij weinig leven), decoy_blast, decoy_cooldown, decoy_lifetime. Groepen targets, player_allies, decoys;
  faction "player" (`Decoy.ALLY_SIDE`). Vijanden kiezen het dichtstbijzijnde lokdoel (`Decoy.nearest_lure`) en zien de
  speler niet zolang er een is (`test_body._lure_active`).
- **Liefdesdrankje** (item_love_potion): `test_body.charm()`: faction "player", uit enemies/saveable, in player_allies,
  roze. Volgt de speler (CHARM_FOLLOW_DISTANCE), valt facties aan. Kogels met shooter_faction "player" raken de speler
  niet; spelerkogels en botsingen gaan door player_allies heen (weapon_output, Player hitbox).
- **Boeggolf** (skill_bow_wave, passief): `Player._update_bow_wave`, stats bow_wave_push en bow_wave_damage (mijlpalen),
  BOW_MIN_SPEED 150, BOW_REACH 130, kegel 60°. Alleen vijanden, nog geen kogels.
- **Sprongpoort** (item_boss_jump): `SingleUseItems._travel(player, true)` (gedeeld met de rode laarzen).
- **Boss (besloten):** elke keer dat je de boss room binnenkomt begint de boss met volle levens.
- **Geluiden:** decoy_drop, love_potion, bow_wave (placeholders). Plaatjes: Items/item_love_potion.png, item_boss_jump.png;
  het lokdoel tekent zichzelf.
- **SSoT:** 356 kolommen, 182 regels (rij 182-185: skill_decoy, skill_bow_wave, item_love_potion, item_boss_jump).


## Toegevoegd op 6 december 2026 (10) (1fc60d2, 7f63cc3)

- **Gebouwen:** speler raakt een gebouw = alarm (`basic_spawner._alarm_from_player_hit`). Fabriek gaat maar één keer kapot
  (`_destruction_done`, geen stapel wrakstukken meer bij de shotgun). Pantser/ricochet van gebouwen werkt rondom
  (`DamageCalc._armor_side` = 1 voor gebouwen).
- **Wapens:** `weapon_type` "spray" (zuursproeier: druppels met willekeurige snelheid, bereik en grootte, SPRAY_*_RANGE in
  Player.gd). Kolom `bounce_damage_multiplier` (KK; stuiterbal 1.75 = elke stuit ×1,75). Raket heeft eigen plaatje
  (`Placeholders/Bullets/<wapen>.png`) en een healthbalk die niet meedraait.
- **Verval:** wapen met skill-level 0 is niet meer bruikbaar (`WeaponUnlocks.skill_level`). Skills buiten je zicht
  worden weer "?" (`skill_tree.gd`, `in_view`); voorouders van wat je bezit blijven zichtbaar.
- **Skill tree:** `SkillTreeLayout.build_tree` legt de boom ring voor ring: deuren zijn armen, tier 2/3 per arm-sector,
  parent = dichtstbijzijnde vrije lijn, nooit kruisend (30 pogingen, steeds iets ruimer). Bestaande saves krijgen een
  andere indeling. Placeholder-deuren skill_door_t1_b/c/d, skill_door_t2_b/c (skill_is_door 1).
- **Vijanden:** units met een wapen kijken altijd naar hun doel (geen tollen). Wapen per type: Units-kolom `weapon_pool`
  (`EnemyGun.pick_weapon(faction, unit_type)`), zie tabel in Open punten sectie 7. Sluier: `_chases_player` stopt;
  alleen units met ogen vergeten het alarm. Verkenner houdt afstand binnen zijn wapenbereik.
- **HUD:** `Systems/alarm_bar.gd` (AlarmBar) bovenaan: rood ALARM / oranje ZOEKEN... Wapenwiel linksonder, modulewiel
  rechtsonder (`weapon_wheel._wheel_center`).
- **Neutrals:** ionenwolk tekent alleen het gebruikte deel van het plaatje (rij grootte 4/4,5). Zwart/wit gat veel sterker
  in het midden (`BlackHole.INNER_BOOST`) en maken een donkere zone voor schaduwen (`DropShadow.add_dark_zone`).
- **Overig:** winkel 5 vakken (RING_RADIUS 390), Instellingen: Toepassen onderaan, resolutie uit in volledig scherm.
  Waarschuwingen weg (Debug_Overlay, skill_info_panel, death_screen). Zuurwolk flitst wit i.p.v. getallen.
- **Sheet:** SSoT 357 kolommen, 187 regels, elk rijtype in zijn eigen blok (items rij 20-32, skills/deuren na
  skill_grabber, neutrals na black_hole), kleuren gecontroleerd. CSV-hash 996e0369. Nieuw tabblad **Open punten**
  (gid 1478569054) per onderwerp: 1 testen (73-96 nieuw), 2 geluid, 3 sprites, 4 lore, 5 items, 6 skills, 7 vijanden,
  8 wapens (ideeën D-IG), 9 vragen, 10 balancing, 11 bouwen. Het oude staat als "Open punten (oud)".
- **Valkuilen sheet:** nooit twee bewerk-wachtrijen tegelijk (cellen schuiven door elkaar); rijen verplaatsen met
  Kopiëren + Plakken speciaal → Alleen waarden (gewoon Plakken/Ctrl+V werkt niet in de ingebouwde browser); hele rijen
  selecteren als "SSoT!172:175" (laatste kolom is MS, niet LT); tekst die met = begint wordt een formule.

## Toegevoegd op 6 december 2026 (11) (687482e)

- **Alarm:** `DamageCalc.PLAYER_SIDE` ("player") markeert treffers van de speler (kogels, golf, beam, rammen,
  boeggolf, lokdoel). Geen markering = neutraal: geen alarm meer bij mijnen, asteroïden of zuur van een andere
  factie. Gealarmeerde units jagen alleen op de speler als ze hem zien (`_chases_player`); anders volgen ze
  sporen (`_leads`). Eigen geluid `faction_alert` voor "vijandige factie gezien"; `scout_alarm` is nu kort piep-piep.
- **Schieten:** `test_body._can_shoot_at` negeert de groep "neutrals" (wrakken, asteroïden) in de zichtlijn.
- **Formaties** (test_body): `_compute_separation` (afstand tot factiegenoten, world/formation_spacing, standaard 90)
  en `_formation_point` (linie naast het doel, world/formation_spread, standaard 160). Nog geen kolommen.
- **DamageOverTime** (`Systems/damage_over_time.gd`): wapenkolom base_damage_over_time = dps, DEFAULT_SECONDS 2,
  ververst zonder stapelen. Zuursproeier als tuinslang (burst 4, 0,12 s, snel en klein) met DoT 4.
- **Zuurwolk bij slopen:** basic_spawner leest explosion_cloud_* en base_corrosive_damage via EnemyStats.text
  (gebouw-, factie-, typerij); ingevuld op faction_a (Units AG:AJ rij 13).
- **Mijnen:** vormen muur/boog/ring/veld (neutral_mine neutral_spawn_shapes, afstand neutral_orbit_size 160),
  kans 0.15, 10-24 mijnen. Ionenwolk 16-18 (kamers zijn 7680 × 4320).
- **Fabrieken:** world/factory_type_swap_chance 0.4 (grunts en heavy's door elkaar).
- **Bugs:** `Game.should_load_run` gaat uit na de eerste kamer (kamerwissel na Continue zette je op de oude
  save-plek); wrakstukken nemen de trefferflits niet meer over; itemnaam onder het vak niet afgekapt.
- **HUD:** AlarmBar volgt het LocationLabel (`follow`). Raket-placeholder in de stijl van de kogels
  (canvas 126 × 121, OWN_SPRITE_HEIGHT_FACTOR 1). Skill tree: kinderen van zichtbare skills staan als "?" (hint_ahead).

## Toegevoegd op 6 december 2026 (12) (e7410c5)

- **Wrakken kapotschieten:** units schieten op hun doel ook als er een wrak of asteroïde tussen ligt; de kogel
  raakt dan het wrak (kogels botsen met laag 2) en maakt de weg vrij.
- **Bouwtijd per unit:** basic_spawner kiest vooraf de volgende unit (`_pick_next_type`) en wacht de base_spawn_rate
  van die unit (`_type_interval`: vijand-rij, dan unit_<type>, dan de fabriek). Units: light 3, heavy 7, medium 9.
- **Mijnen:** muur/boog/ring zijn MINE_ROWS (2) rijen dik, zigzag (MINE_ROW_GAP 0.8); neutral_count_min/max = per rij
  (8-16). Groep "mines": units ontwijken ze (`test_body._mine_avoidance`, sterker dan de formatie). Mijnen gaan af
  door asteroïden/wrakstukken (laag 2) en door een kogel op de mijn zelf (HitBox, BULLET_HIT_RADIUS 18).
- **DoT-duur:** kolom damage_over_time_duration (na base_damage_over_time); zuursproeier 2.
- **Wrakken:** neutral_wreck faction_loot_chance 0.6.

## Toegevoegd op 7 december 2026 (13) (d759b56, 9b5f6c3)

- **Torens:** `RoomPopulator.place_defense_towers(parent, faction, center, amount, rng, placed)` (ring van
  TOWER_RING_DISTANCE 320 rond een gebouw; straks voor HQ's en outposts). Gewone kamer: world/room_tower_chance
  (standaard 0.06, nog geen kolom) één toren naast een fabriek.
- **Zwart/wit gat:** krachtlijnen tot ~85% van de trek-/duwafstand zichtbaar (`_visual_reach`, VISUAL_PULL_SHARE).
- **Mijnen:** golfkanon duwt ze weg zonder ontploffing (`SpaceMine.push_without_trigger`, plek niet bewaard).
- **Liefdesdrankje:** verliefde vijand houdt zijn stats: `test_body.stat_faction` (oude factie) en
  `DamageCalc.stats_faction_of(node)` voor zwaktes, weerstanden en damage type.
- **Boeggolf:** stat bow_wave_bullet_push (0..1) duwt vijandkogels; mijlpaal 150=0.5 (alleen met overcharge).
- **Muziek:** "front" (front-kamer: pop_second) en "boss" (laatste ring) met eigen placeholders; run_start-stinger.
- **Geluid aangesloten:** bullet_bounce, rocket_launch, push_hit, acid_hiss (DoT), room_enter, ion_zap, alt_fire,
  ui_slider, shield_regen, low_health, enemy_alert, spore_swarm_loop (max 3), loot_merge (-24 dB, heel zacht).
- **Besturing:** ruilen/kopen op vierkantje (JOY_BUTTON_X); met L1 erbij blijft het module droppen.
- **Winkel:** RING_RADIUS 540.
- **Floor Manager** (`Systems/floor_manager.gd`, item_floor_manager): werkt meteen en de hele run
  (RunState.extra["floor_manager"]); bij binnenkomen en kamer leeg: loot zonder afstandsgrens naar je toe
  (item_duration, standaard 4 s), wapens/modules/items naar een ring om je heen. Placeholder Items/item_floor_manager.png.
- **Uit Daans gedragstabel (Open punten):** tweede wapen dichtbij (kolom weapon_close), vluchten bij weinig leven
  (behavior_flee_health), behavior_searching "patrol" (Cyborgs en Bio-Flare heavy). Keuze Claude: tweede
  cooldown-zeshoek (oranje) voor skills.
- **Sheet (7 dec):** nieuwe kolommen damage_over_time_duration, weapon_close (Units AC), behavior_flee_health (Units AM),
  room_tower_chance, formation_spacing, formation_spread (met notities); rij item_floor_manager (SSoT rij 33).
  SSoT 363 kolommen; CSV = sheet (c6ebb44b). Apex-heavy (enemy_b_heavy) raket + gatling dichtbij, Cyborg-grunt vlucht onder 0.3.
- **Valkuil sheet:** een verborgen browsertabblad remt setTimeout tot ~1 per minuut: wacht in JS met een MessageChannel-slaap.

## Toegevoegd op 7 december 2026 (14, 15) (3a16f81 t/m bdb10a4)

- **Kleine feedback (14):** bordje WINKEL hoger (ShopRoom.SIGN_LIFT), kogels 26 px voor het schip (Player.MUZZLE_FORWARD),
  ionenwolk-placeholder 512 × 512 (pixels even klein), spores sneller (Units enemy_a_light base_speed 200).
- **ThrownItem** (`Entities/Effects/thrown_item.gd`): item dat eerst naar het vizier vliegt (base_speed van de itemrij),
  dan on_arrive. Flitsgranaat (900) en Event Horizon (220, "slome vuurpijl").
- **MagnetItems** (`Systems/magnet_items.gd`): resource/enemy/danger/neutral_magnet; werken meteen, stapelen, hele run
  (RunState.extra["magnets"]); kracht × magneetlevel van de speler. Run-iconen boven het itemvak (ItemSlotHud).
- **WeaponPickup.spread_all**: pick-ups schuiven uit elkaar (game_room, 4x per seconde).
- **FloorManager**: verzamelt ook nog na 0,7 / 1,6 / 3 s (dingen die na het unlocken vallen).
- **Spores** vergeten het alarm als de speler onzichtbaar is (Sluier) en verder dan item_power weg.
- **BowWaveFx** (`Player/bow_wave_fx.gd`): zichtbare boeggolf; waarden bow_wave_min_speed/reach/cone via mijlpalen.
- **Skills (CombatSkills, EnergyHarvest):** Energy-oogst, Life Steal, Rood-/Blauwverschuiving, Albedo/Zwarte straler,
  Zwaartekracht-immuniteit, Heat build-up (Player._update_heat). Alles via skill_milestones-stats.
- **TimeField** (`Entities/Effects/time_field.gd`): item Tijddilatatie; vijanden (test_body._slide) en vijandkogels trager.
- **ElementReactions** (`Systems/element_reactions.gd`, vanuit DamageCalc.scaled): stoom, plasma, supergeleiding;
  instellingen in world/element_reactions (één tekstcel).
- **Vertaling:** skill tree en infovak via tr() + Data/translations.json.
- **Sheet:** tabblad **Player** (player_base via INDEX/MATCH-formules op kolomnaam); nieuwe kolommen behavior_escort_*
  (ook Units AN-AR), item_side_seconds, element_reactions, push_near_factor/push_far_factor; 8 skillrijen en
  item_time_dilation. CSV tab had meer kolommen nodig (ARRAYFORMULA gaf #REF!). SSoT 372 kolommen; CSV = sheet (aa030b30).
- **Valkuil sheet:** de Name box springt bij een ander tabblad eerst naar A1; altijd controleren of de selectie klopt
  vóór Invoegen/Verwijderen (anders plak je over bestaande rijen).

## Toegevoegd op 7 december 2026 (16) (c805b45 t/m ffd55b6)

- **Debug_Overlay:** `_update_dashboard` bouwt uitgesteld (`_rebuild_dashboard.call_deferred`), weg met de fout
  "Parent node is busy setting up children".
- **Magneten:** op de grond wisselt het plaatje (WeaponPickup._cycle_magnet_icon, naam "Magneet (?)"); oppakken
  = willekeurige magneet; elke magneet werkt item_duration s (300). RunState.extra["magnets"] = {id: [seconden]}.
- **ElementStatus** (`Systems/element_status.gd`): ijs = alles trager (test_body._time_factor, Player cold),
  hitte = DoT (DamageOverTime heat), stroom = stun 1 s / vrij 2 s / stun 1 s, 5 s geen schild (EnemyShield._shocked,
  Player) en geen alarm. Instellingen world/element_effects.
- **ElementReactions** herschreven: 10 elementen, 45 paren (DEFAULT_TABLE, keuze Claude), 10 effecten; per paar
  te veranderen in world/element_reaction_table; vulnerable via DamageCalc.factor; suppress tijdens DoT-tikken.
- **Raket/orb bomb:** projectile_health = aantal treffers (elke kogel -1). Raket 2.
- **Zwart gat:** kracht × (closeness + core_boost × closeness⁶), swirl × (1-closeness)², vangen (Player.damp_drift)
  vanaf 70% naar binnen, schade aflopend tot 1,6× de kern; kolommen neutral_core_boost (12) en neutral_capture (4);
  base_damage 400. Player: duw dooft 4× sneller uit zodra er niets meer duwt (DRIFT_FREE_DECAY).
- **Hybrides:** FactionWar._hybrids_allowed, world/hybrid_start_minutes "4/8/12".
- **HUD:** itemvak midden onderin; modulewiel gespiegeld aan het wapenwiel (geen ITEM_SLOT_CLEARANCE meer).
- **Winkel/pick-ups:** WeaponPickup._layout_labels: naam groeit omhoog, knophint in een donker vakje eronder.
- **Blinde units** (scan_radius 0, spores) negeren blind() (flitsgranaat, stoom).
- **Sheet:** alle vijand-overrides (19 facties × 7 types, Units 34-166, SSoT 145-277 met directe formules naar Units),
  factie X Wild Aliens (Units 31, SSoT 143). Nieuwe kolommen hybrid_start_minutes, neutral_core_boost,
  neutral_capture, element_effects, element_reaction_table. CSV = sheet (91dddee3). Open punten: alle tests bij elkaar
  (nieuwste bovenaan), reactietabel bij 8 Wapens.
- **CSV gelijkzetten zonder de hele CSV door het gesprek:** regelhashes van de repo-CSV naar de browser, de browser
  geeft alleen nieuwe regels terug (ijl: alleen gevulde cellen), een Python-script bouwt de CSV en controleert de hash.

## Toegevoegd op 7 december 2026 (17) (d5ed338)

- **Munitie** (Daan): schieten kost geen energy meer. RunState "MUNITIE": extra["weapon_ammo"] = {id: [over, max]},
  geen regel = oneindig. full_ammo = SSoT base_ammo (KS; leeg/0 = oneindig). Gekocht (winkel) of vrijgespeeld (skill
  tree, startwapen) = oneindig. use_ammo: op = wapen uit het vak (geluid ammo_empty), alles leeg = startwapen terug;
  RunState roept zelf Player.on_weapons_changed aan (niemand luistert naar weapons_changed). WeaponPickup.ammo
  (AMMO_UNSET -2 = vol, -1 = oneindig) gaat mee bij ruilen en in de save; dubbel oprapen = munitie erbij
  (ammo_pickup). Player.spend_weapon_ammo (ook alt fire beam). HUD: AmmoRow = kopie van EnergyRow, oranje, "over / max".
  energy_cost_per_dps en SsotWeapon.energy_per_shot worden niet meer gebruikt.
- **Wild Aliens:** behavior_agro "skittish" (test_body._update_skittish): vlucht voor speler en facties binnen
  scan_radius, langs de rand; in het nauw (rand in de vluchtrichting en gevaar < behavior_cornered_distance) = op het
  gevaar af en bijten (contactschade). Units met escorte zitten in groep "escort_leaders"; schuwe units binnen hun
  escortestraal vechten gewoon (_leader_near, elke 0,2 s). Koningin = enemy_x_queen (geen unit_queen-rij; alles op de
  override), escorte light. F1 > Wild Aliens zet 6 aaseters + koningin neer. Spawnen in kamers: nog niet.
  Placeholders Units/x_light.png, x_queen.png.
- **ElementFx** (`Systems/element_fx.gd`): uiterlijk van elementen op het doel, aangemaakt in ElementStatus.apply.
  top_level-kind "ElementFx", hertekent 20×/s, max 80 tegelijk, ruimt zichzelf op.
- **Wit gat:** tabel vooral asteroid/wreck, white_hole_interval 1, white_hole_max 60 (alleen sheet).
- **Sheet:** Units kolom AN behavior_cornered_distance, rij 167 koningin; SSoT kolommen DG (behavior_cornered_distance,
  formules naar Units AN) en KS (base_ammo), rij 279 koningin (de tabel Table1 vult formules zelf aan bij een nieuwe rij).
  Wapenkolommen vanaf KS en gedragkolommen vanaf DG schuiven één letter op. CSV = sheet (2f03f9d8), 379 kolommen.
  Open punten: tests per onderwerp (Daan 7 dec), 167-175 nieuw.
- **Sheet-tip:** een tab wisselen met een echte klik (find + left_click) is betrouwbaarder dan een JS-klik; opmaak
  van een rij kopiëren lukt met Paint format (rij selecteren, knop, rijkop van de doelrij klikken).

## Toegevoegd op 7 december 2026 (18) (91db979 en verder)

- **Lokdoel/verliefde vijand (Decoy.ALLY_SIDE):** bommen (WeaponOutput._explode) en golven (PushWave) van hun kant raken
  de speler niet meer, en ook geen player_allies.
- **Itemvak:** ItemSlotHud.follow = CurrencyContainer; staat rechtsboven onder de loot-lijst (BELOW_LOOT_GAP).
- **RunState.full_ammo** is geen static meer (warning STATIC_CALLED_ON_INSTANCE).
- **Sheet, tabblad Player:** onder elkaar (A groep, B kolomnaam, C waarde, D uitleg), groepen met kleur. SSoT rij 6:
  `=IFERROR(IF(INDEX(Player!$C:$C,MATCH(X$4,Player!$B:$B,0))="","",INDEX(...)),"")`. Nieuwe stat = regel in de groep.
- **Brainstorm-tabblad** (gid 2142862482): elke ronde verwerken en leegmaken (kopregel blijft); verslag in het
  projectdocument brainstorm-verwerkt.md. Verwerkte opmerkingen in Open punten weghalen.
- **Sheet-tips:** opmaak meegeven met plakken: ClipboardEvent met `text/html` (tabel met inline background-color).
  Een "Invalid range"-venster (bereik groter dan het tabblad) blokkeert alles tot je OK klikt.
- CSV = sheet (c253c009). Daan: Hyper Overdrive +10% bereik per level; unit_medium/heavy levens 30/50; rij "Further"
  met dubbel id skill_range (vraag in Open punten; het spel neemt de laatste).

## Toegevoegd op 7 december 2026 (19) (0158836 en verder)

- **Koopregel skill tree:** kopen en vrijspelen = de skill is in zicht (`_in_view`, gevuld in
  update_skill_tree_visuals) en de parent is vrijgespeeld (`_parent_unlocked`); samen `_can_reach`. Punten in de
  skill ervoor zijn niet meer nodig (de oude `_has_paid_ancestor` is weg). Zicht komt nog steeds van skills met
  punten (en het midden). Deuren en tegenpolen gelden nog.
- **Tegenpolen doodlopend:** SkillTreeLayout.is_dead_end (kolom skill_exclusive_with ingevuld) = nooit parent
  (_best_parent, gewenste parent uit de sheet en de noodoplossing slaan ze over).
- **Skills per tier in paren** (Daan): ids met _t1/_t2 (Daan: skill_range_t1 Further, skill_range_t2 Hyper
  Overdrive). Nieuw tier 1 (keuze Claude, half zo sterk, ~40% van de prijs): skill_speed_t1, shield_t1,
  shield_regen_t1, fire_rate_t1, max_health_t1, health_regen_t1, shot_speed_t1, damage_t1, loot_magnet_t1,
  precision_t1, knockback_t1, handling_t1, energy_t1, sight_t1. Bestaande ids (skill_speed, skill_shield ...)
  bleven staan (saves en code), maar zijn tier 2 geworden met 2× het effect en ~1,5× de prijs.
- CSV = sheet (73ca71cd), 328 regels. Nieuwe skillrijen SSoT 108-121 (boven de deuren).

## Toegevoegd op 12 december 2026 (20) (9e28d3d t/m e8678ec)
- **Magazijn en herladen** (`Player/Player.gd` sectie "herladen", `Systems/run_state.gd` "MUNITIE EN MAGAZIJN", `Systems/hud.gd` `_update_ammo_row`): elk wapen heeft `clip_size` en `reload_time` (SsotWeapon, kolommen base_clip_size / base_reload_speed). Kogels in het magazijn: `extra["weapon_mag"]`; reserve van gevonden wapens: `extra["weapon_ammo"]` ([reserve, max]); geen regel = oneindig. HUD: "kogels / magazijn ∞" of "×N". Herladen: vanzelf bij leeg, of actie `reload` (R / driehoekje, `InputDevice.RELOAD`). Actief herladen: tweede druk in de sweet spot = klaar, anders trager (world/reload_settings).
- **Vijanden**: schieten alleen binnen hun schiethoek en al op 1,3× bereik (`EnemyGun.behavior`, world/enemy_behavior_settings: fire_cone, fire_reach, mark_forget, herd_radius). Magazijn per unit: Units weapon_clip_factor / weapon_reload_factor (SSoT-formules). Spore-markering: `test_body.gd` static `_marks` per factie.
- **Wild Aliens**: `NeutralPopulator._place_wild_aliens` (rij neutral_wild_aliens, spawn_entry_id "medium:1/light:3-6"), kudde-volgen in `_find_herd_leader`. `BasicSpawner.exit_blockers` telt factie x niet mee.
- **Personages**: `Systems/characters.gd`, `Systems/character_select.gd/.tscn` (na DifficultySelect). Rijen data_type character; buffs = base_/_modifier (als skill op level 1, Mods-bron "character:"), startwapen = kolom weapon_id. Save: MetaProgress.character.
- **Skill tree**: eerst selecteren, dan kopen; `Systems/skill_tree_tutorial.gd` (één keer per save, planet_texts_seen "skilltree"); fog of war `_fog_clear` (world/skilltree_fog_radius), alle lijnen zwak zichtbaar.
- **Wapens**: damage_limits "min/max" (golfkanon 1/5, PushWave), bounce_size_growth (stuiterbal), plakbom gaat af aan het eind van zijn bereik, ronde placeholder-kogels.
- Mijnen blijven in de kamer; vizier blijft in beeld (`Crosshair._room_on_screen`); wit gat 2% en spuwt ook mijnen; heat build-up minder vaak.
- Alle `print()` weggehaald (behalve Debug_Overlay); fouten gaan via push_warning.
- Volgende ronde: zie project-doc `claude/plan-ronde-21.md` en Open punten 11.

## Toegevoegd op 12 december 2026 (21) (ronde 21, t/m 9f7f889)
- **Piloot per run**: `Systems/character_picker.gd` (venster bij New Run in hoofdmenu en death screen). Keuze in `RunState.extra["character"]` (`RunState.run_character()`); MetaProgress.character = alleen de laatste keuze.
- **Schade**: StatCalc FLAT_AFTER_PERCENT (damage, explosion_damage) = basis × (1 + %) + vast. Schadeformule als uitleg onderaan tabblad Player. **Schade-afval**: WeaponOutput `_setup_falloff`/`fall_factor` (kolom damage_fall_of_range, world/bullet_settings min_damage en max_size).
- **Speciale wapens**: `Systems/special_weapons.gd` (weapon_type emp / mine, kolom special_settings); clustermortier in WeaponOutput (`cluster_count`, `cluster_damage`). EMP: `emp()` op test_body, Player en BossBody.
- **Supermijnen**: SpaceMine `kind` (normal/strong/push/flash/homing/emp/black_hole), gekozen in `NeutralPopulator._pick_mine_kind` (super_mine_chance, super_mine_table, super_mine_settings). Gelegde mijnen: `owner_side`. BlackHole `lifetime`.
- **Bazen**: `Entities/Bosses/` (BossBody basis, HippieBoss + WheelObstacle, CandyBoss + CandyBowl), `Systems/boss_room.gd`, `Systems/candy_room.gd`. SSoT-rijen boss_hippie / boss_candy (boss_settings, boss_loot).
- **Skill token**: grondstof skill_token (`Systems/skill_token.gd`, world/skill_token_drops). Skill tree: T / driehoekje op een geselecteerde skill (`_use_token`, MetaProgress.token_skills).
- **Zones**: `Entities/Neutrals/space_zone.gd` (wind, dust, nebula, radiation, heat, cold), rij neutral_zones. Speler in stof: `SpaceZone.player_dust_left` in Player.is_hidden_from.
- **Element-gedrag**: test_body `_element_style` (world/element_movement). Fronten nooit in ring 1, 4, 7 (RoomPopulator.RINGS_PER_TRIANGLE).
- **Skill tree**: T0,5 = skill_tier < 1 (SkillTreeLayout.is_half_tier, binnenste deel van ring 0). Startwaarden base_start_health/shield/energy (Player.\_restore_status).
- **Death screen**: oorzaak (`Player._death_cause`) en teruggelopen skillpunten (`SkillDecay.last_lost`).
- Let op sheet: de CSV tab moet genoeg kolommen hebben voor alle SSoT-kolommen (anders #REF!). Volgende ronde: project-doc `claude/plan-ronde-22.md`.

## Toegevoegd op 12 december 2026 (22) (ronde 22, t/m 52b0544 + afronding)
- **Skill token** (`skill_tree.gd`): skill met punten selecteren, T / △ = richten (gouden lijn + ring), schieten raakt de eerste skill op de lijn (`_token_target`). Mis = token blijft. Te weinig loot voor 1 level = ConfirmationDialog. De tak wordt getekend (`token_from` in skills_data, `_draw_token_lines`).
- **DeathCause** (`Systems/death_cause.gd`): elke bron die de speler raakt roept `DeathCause.note(target, tekst)` aan vóór de schade; `Player._death_cause()` leest `DeathCause.last()` (max 8 s oud).
- **CharacterPicker**: eigen dekkende achtergrond en `centered_column(..., layer + 1)` (stond eerst onder het menu).
- **Startwaarden**: tabblad Player, groep "Startwaarden (snel instellen)" bovenaan.
- **Eindscherm**: `Player.win_run()` (HippieBoss.on_death) → `_finish_run(true)`, `meta.boss_wins` +1, death_screen toont "BAAS VERSLAGEN!". Muziek-id `victory` valt terug op run_start.
- **IceBlock** (`Entities/Neutrals/ice_block.gd`): kou-units (`_element_style` "cold" → `_drop_ice`) leggen blokken neer; laag 2 (houdt kogels tegen), kapot te schieten, smelt, remt de speler af. Waarden in world/element_movement (`ice_interval/ice_max/ice_hp/ice_life/ice_radius/ice_drag`).
- **Front-regel** (`test_body._try_shoot`): een fabriek als doel buiten `scan_radius` → niet schieten (wel erheen vliegen).
- **Wapenwiel**: magazijn per vak ("12/12 ×3", "×∞").
- **Balans per factie**: tabel bij Open punten 10, voorstellen keuze Claude; na invullen naar Units.
- CSV-hash na ronde 22: e8d908d3.

## Toegevoegd op 12 december 2026 (23) (ronde 23)
- **Skill token**: geen gouden lijn meer na gebruik (Daan). Token is op, ook als je niets koopt; `_expire_tokens` haalt de tak bij level 0 weg.
- **Vuursnelheid per unit**: Units kolom AH `weapon_fire_interval` (seconden tussen schoten, voor elk wapen uit de pool) → SSoT kolom MK (formule). `EnemyGun.fire_interval` gebruikt hem als > 0, anders base_fire_rate × weapon_fire_interval_factor.
- **Max per piloot**: Player-tab "Max per piloot" (sleutels `pilot_<naam>_max_health/_shield/_energy`) → SSoT max_* op de character-rijen (formule). `Player._max_stat` gebruikt die als basis (`StatCalc.player_value_from`); bij de start krijg je ook wat skills/piloot bovenop de basis doen (`_above_base`).
- **Nooit een lege kamer**: `NeutralPopulator._filler` kiest asteroids/zone/wild (SSoT world `room_filler`) als geen enkele kansworp valt; `_rolls` herhaalt de eerste randf() van elke soort.
- **Pulsar** (`Entities/Neutrals/pulsar.gd`, rij neutral_pulsar, special_settings period/width/beams/tick): stralen vegen rond, stralingsschade; F1-knop "Pulsar-kamer"; telt als vulling.
- Warnings weg: ongebruikte variabelen in single_use_items, weapon_pickup, faction_war.
- CSV-hash na ronde 23: 029cdae8 (405 kolommen).

## Toegevoegd op 12 december 2026 (24) (ronde 24)
- **Bijzondere kamers** (`Systems/special_rooms.gd`, class SpecialRooms): hoogstens één soort per kamer, vaste worp per soort in volgorde KINDS (pulsar, magnetar, solar_flare, ring_planet, lagrange, supernova, dark_matter). SSoT-rijen `neutral_<soort>` (neutral_room_chance, neutral_min_ring, base_damage(_type), loot_drop_type, special_settings). `SpecialRooms.place` vanuit NeutralPopulator.populate; asteroïden/loot alleen bij het eerste bezoek. Kleurtint als placeholder-achtergrond (RoomTint). F1 > Speciale kamers: één knop per soort (`_go_to_special`).
- Scripts in `Entities/Neutrals/`: pulsar.gd (asteroïden houden de straal tegen en slijten), magnetar.gd, solar_flare.gd, ring_planet.gd, lagrange_mass.gd, supernova_remnant.gd, dark_matter.gd, room_tint.gd. Hulp: `SpecialRooms.blocker_between` (schuilen achter asteroïden), `player_protected` (module van hetzelfde element).
- **Factiefactoren wapens**: `EnemyGun.faction_factor` vermenigvuldigt weapon_fire_interval_factor / weapon_reload_factor / weapon_clip_factor met de waarde op de factie-rij (Units AE/AF/AG). Niet voor weapon_fire_interval (seconden per unit).
- Startwaarden-skills (skill_start_*) geven nu max levens/schild/energy (keuze Claude).
- CSV-hash na ronde 24: 017914dd.

## Toegevoegd op 12 december 2026 (25) (ronde 25)
- **Element pas als de module er is** (Daan): `SpecialRooms.element_ready(element, ring)` = driehoek van de ring ≥ `ShopRoom.module_tier("damage_"+element)` (driehoek van de factie met dat element; geen factie = altijd). Geldt voor bijzondere kamers (base_damage_type of DEFAULT_ELEMENTS) en voor gevarenzones (radiation/heat/cold in `_place_zones`).
- Modules beschermen ook tegen pulsar, zonnevlam en magnetar (`SpecialRooms.player_protected`).
- **Vormen**: `Systems/blob_shape.gd` (BlobShape) voor zones (grillige vlek, `contains`/`outline`); zonegrootte = `IonCloud.max_radius()` × size_min..size_max (zone_settings). IonCloud is ovaal (`_squash`, `_turn`, `contains`), grootte 6-18.
- **Wormhole** (`Systems/wormhole.gd`, `Entities/Neutrals/wormhole_portal.gd`): twee openingen per run-seed (andere driehoek; bij 1 driehoek andere ring), eenmalig (`RunState.extra["wormhole_used"]`). game_room: coming_from "wormhole" + meta wormhole_pos. F1-knop. Instellingen optioneel in rij neutral_wormhole (special_settings radius/min_distance).
- **Factiekolommen**: Units H `max_shield_modifier`, AZ `behavior_scan_radius_modifier` (procent op de factie-rij; EnemyStats.value gebruikt ze vanzelf). SSoT JO en DV.
- CSV-hash na ronde 25: 26ef9a3c (407 kolommen).

## Toegevoegd op 13 december 2026 (26) (ronde 26, feedback-tabblad 13 dec)
- Gevarenzones weer in elke driehoek (alleen SpecialRooms wacht op `element_ready`). Speciale kamers 1,5-2% per soort.
- Pulsar/zonnevlam/supernova raken de groep "targets" (units en gebouwen), met flits (supernova zonder).
- **HazardPointer** (`Systems/hazard_pointer.gd`): CanvasLayer met pijltjes aan de schermrand naar pulsar/magnetar/rode reus buiten beeld (SpecialRooms.POINTER_LABELS). Plaatje Placeholders/UI/hazard_arrow.png.
- **TargetPicker**: Wild Aliens (factie x) alleen als er geen ander doel is; in een frontkamer (`in_front_room`, pop_second) helemaal niet.
- **Aaseters**: `test_body._scavenge` – zonder gevaar naar het dichtste wrak (scavenge_radius) en knagen (scavenge_dps) in enemy_behavior_settings.
- **Kou-units**: `_combat_target`/`_combat_left` (gezet in `_try_shoot` binnen bereik); alleen dan cirkelen (cold_orbit_radius, cold_speed) en ijs leggen; zijwaarts schieten mag. IceBlock zet collision-exceptions voor units van de eigen factie (`_let_owners_pass`).
- **Ring-asteroïden** krijgen een cirkelbaan (orbit-dict zoals een komeet, ring_speed); NeutralBody volgt die en bewaart hem.
- Restore-fout: `_apply_unit_sprite()` na het laden van een andere factie/type (spore-plaatje bij aliens).
- Visueel: nevel alpha 0.78, zonnewind band + meer streepjes, ionenwolk LINEAR-filter. Nieuwe placeholders (hippie, auto zonder bestuurder als wrak, snoepje, koningin, planeet).
- CSV-hash na ronde 26: 5464a343.

## Toegevoegd op 13 december 2026 (27) (ronde 27)
- **F1-zoom**: `Debug_Overlay._toggle_classic_room` bewaart eerst de kamer en laadt dan met coming_from "stay" + meta wormhole_pos; game_room behandelt "stay" zoals "wormhole" (zelfde plek, kamer uit RunState).
- **Eigen element immuun**: `SpecialRooms.unit_immune(node, element)` (factie-rij base_damage_type). Gebruikt in pulsar, supernova_remnant en solar_flare.
- **Winkel**: weapon_pickup `_layout_labels` – in de winkel icoon ×1.6, tekst ×1.4, donkergrijs StyleBoxFlat-vlak (SHOP_*-constanten = opmaak, mag in code).
- **Wild Aliens en asteroïden** (test_body): `_eat_rock` (40% van de aliens eet een rots zonder wrak), `_try_hide` (op de vlucht en verder dan min(hide_distance, 0.6×scan) → in NeutralBody.nest, mark_dead), `_start_frenzy`/`join_frenzy` (in het nauw: hele factie binnen frenzy_radius valt samen aan, max 25 s). NeutralBody.nest wordt bewaard (get/apply_run_state, max 20) en `_release_nest` laat ze eruit bij `_break_apart`. NeutralPopulator: nest_chance per asteroïde (1-3 light). Instellingen in world/enemy_behavior_settings. Geluiden alien_hide, alien_nest_burst, alien_swarm (placeholders).
- `NeutralPopulator._spawn_body` geeft nu de NeutralBody terug.
- **Zones**: SpaceZone tekent Placeholders/Neutral/zone_<soort>.png op de BlobShape (UV's, TEXTURE_ALPHA); zonder plaatje de oude kleur. Gemaakt met $HOME/gen/clouds.py (fbm-ruis).
- **Sheet**: piloot-eigenschappen staan nu op Player rij 27-40 (pilot_<naam>_<kolom>); SSoT character-rijen lezen ze met dezelfde formule als de max-waarden. Schadeformule in één regel op Player rij 107-118 (C108 rekent na). Gecontroleerd: alle 87 Units-kolommen gaan via formules naar de SSoT; Units rij 6 (Convoy) heeft nog geen SSoT-rij (niet gebruikt in code).
- SSoT-kolommen herordenen: wacht op Daan (vraag in Open punten 9; met Apps Script `moveColumns` gaat het in één keer, alle verwijzingen gaan op kolomnaam dus breken niet).
- CSV-hash na ronde 27: 1343bc58.

## Toegevoegd op 13 december 2026 (28) (ronde 28)
- **Konvooien** (`Systems/convoy.gd`, class Convoy): `Convoy.place` vanuit NeutralPopulator.populate, één worp per kamer per run (RunState-key convoy_done), factie = eigenaar van de kamer of links/rechts ervan (FactionWar.get_room_owner). Rollen cargo (unit_type "convoy"), escort (escort_type), commando (commando_type). Instellingen SSoT rij neutral_convoy (neutral_room_chance, neutral_min_ring, special_settings). F1 > Konvooi = test (forced).
- test_body: `setup_convoy`, `_update_convoy` (eerste in de AI-keten), `_nearest_cargo`, `convoy_alarm` (via call_group "convoy_<id>" vanuit take_damage), `_leave_room` (mark_dead + uit de groepen). Bewaard in get_run_state ("convoy": [id, rol, exit_x, exit_y, paniek, jaagt]); apply_run_state controleert alles. Sprite-terugval `Units/<unit_type>.png` (Units/convoy.png).
- **Factiefactoren wapen**: `EnemyGun.apply_faction_factors` (weapon_damage_factor, weapon_range_factor, weapon_knockback_factor; unit-waarde × factie-factor, leeg = 1) in `_load_weapon` op hoofd- en dichtbij-wapen.
- **SSoT herordend** met een Apps Script (project "Untitled project" gekoppeld aan de sheet, functie ronde28; mag weg): groepen Naam & id | Wereld & beeld | Kamers & fabrieken | Neutrals | Loot drops | Grondstoffen | Pickup | Zicht | Verval | Health | Schild | Energie | Beweging | Schade | Wapen | Explosie | Sprites | Factie | Factie-oorlog | Gedrag | Spawner | Skill tree | Grijper | Skill-limieten. Unit-rijen staan nu 148-312 (unit_convoy op 151), neutral_convoy op 324. 410 kolommen.
- Lokale CSV gelijkzetten na herordenen: kop uit de sheet halen, kolommen op naam herordenen (`$HOME/gen/rebuild28.py`), per regel hashes vergelijken.
- Geluiden convoy_arrive, convoy_horn (placeholders). Momentopname van ijsblokken bewust overgeslagen: IceBlock is een script zonder scene en leeft maar 12 s.
- CSV-hash na ronde 28: c051a87b.

## Toegevoegd op 13 december 2026 (29) (ronde 29)
- **Instellingen > Besturing** (settings_menu.gd, pagina's "keys" en "pad", kolom 1100 breed): tabbladen Toetsenbord en muis / Controller, plaatje `Systems/controls_diagram.gd` (ControlsDiagram: toetsenbord en muis in code getekend, controller = placeholder UI/controls_pad.png met lijntjes naar PAD_ANCHORS), daaronder de lijst om te kiezen (gekleurd vakje = kleur op het plaatje).
- **Controllerknoppen kiezen**: KeyBindings.PAD_ORDER, rebind_pad, reset_pad, pad_text, pad_name, actions_on_pad_button; opgeslagen in GameSettings "pad_bindings". Vast: sticks, R2/L2, Options, ○, PS. □ mag zowel oppakken als module droppen (PAD_SHARED). PAD_TEXT bestaat niet meer: hint() leest de echte knop.
- **Infiltrator** (`Systems/infiltrator_overlay.gd`, kind van de speler, top_level): levensbalken (+schild) van enemies en factories binnen infiltrator_range; infiltrator_info (zwak/sterk), infiltrator_sight (zichtcirkel), factory_units_visible. Stats uit skill_milestones van skill_infiltrator.
- **Glitch drive** (`Systems/glitch_drive.gd`, kind van de speler): actie glitch_jump (V / touchpad, in Besturing te wijzigen). Stats glitch_rooms/chance/aim/rare/shock/enemies uit skill_milestones van skill_glitch_drive; special_settings cooldown/shock_radius/shock_force/invulnerable. Reist zoals de wormhole (coming_from "wormhole", zelfde plek); meta glitch_arrive = schok.
- **Zonnevlam** onthoudt zijn klok per kamer (RunState room change solar_flare_clock; ring/kamer vastgelegd in _ready).
- Geluiden glitch_jump, glitch_fail, glitch_shock (placeholders). Vertalingen in Data/translations.json.
- SSoT: rijen skill_infiltrator en skill_glitch_drive na skill_radar (rij 108-109). CSV-hash na ronde 29: 2a28edf3.

## Toegevoegd op 13 december 2026 (30) (ronde 30)
- **ReloadBar** (`Systems/reload_bar.gd`, kind van de speler, top_level): het herlaadbalkje met sweet spot staat onder het schip, breedte 2 × body_radius. De HUD-rij toont tijdens het herladen alleen "Herladen…".
- **Infiltrator 100**: NeutralBody.wreck_content() bepaalt de wrakinhoud één keer ("-", "w:<id>", "i:<id>"), bewaard in run state "content"; _drop_wreck_item gebruikt dat. Overlay toont het onder wrakken (infiltrator_wrecks). Stealth: InfiltratorOverlay.near_wreck (elke 0,15 s), wreck_hidden() in Player.is_hidden_from, note_shot() in fire_primary_weapon (infiltrator_stealth / hide_range / stealth_break).
- **Verkenner** (`Systems/room_scout.gd`, CanvasLayer 5, kind van de speler): teksten aan de schermranden over de buurkamers (scout_rooms / scout_detail / scout_strength uit skill_scout).
- Studionaam: "LJV studios" (menu_background.gd FOOTER_TEXT; Feedback-tab 13 dec).
- SSoT: skill_scout (rij 110), Infiltrator-mijlpalen 100-150. CSV-hash na ronde 30: 5398b8da.

## Toegevoegd op 13 december 2026 (31) (ronde 31)
- **Verstopt = doorzichtig** (Daan 13 dec): Player._update_hidden zet de alpha van "Ship": Sluier 0,35 / 0,6, stofwolk of wrak-stealth HIDDEN_ALPHA 0,5 (InfiltratorOverlay.stealth_active()). Zet alleen terug naar 1 als hij hem zelf veranderd had (_alpha_set).
- **Aegis** (`Systems/aegis_orbs.gd`, kind van de speler, top_level): aegis_orbs schildjes cirkelen (special_settings radius/spin/recharge/orb_size op skill_aegis); vangen vijandkogels (groep projectiles, from_enemy). Explosies en stralen (Daan: raken de schildjes ook): `AegisOrbs.absorbs(player, van_waar)` vóór player.take_damage in weapon_output._explode, space_mine en pulsar. Spelerkogels: Player._aegis_count, elke aegis_every-de kogel krijgt weapon_output.aegis_shield (ring, _check_aegis, bewaard als "aegis").
- Geluid aegis_block (placeholder). SSoT: skill_aegis (rij 111). CSV-hash na ronde 31: 30758a96.

## Werkafspraken (7 dec)
- Uitleg sheet → CSV → Godot voor Daan en Maik: tabblad **Handleiding SSoT** (gid 2118434341).
- Claude gebruikt de sheet zelf (alle tabbladen) in de ingebouwde browser; Godot kan hij niet starten, Daan test.
- Ideeën uit de tabellen in Open punten zijn van Daan/Maik; eigen voorstellen van Claude heten "keuze Claude, nog bekijken".
- Bij alles wat nieuw is: placeholder-sprite + rij voor Maik (Open punten sectie 3), placeholder-geluid + rij voor Karel (sectie 2).
- Co-op: alleen idee; als het doorgaat in één keer voor couch, LAN en online.

## Toegevoegd op 13 december 2026 (32) (355e642 t/m e6a8bfe)
- **Bijzondere kamers gegarandeerd** (Daan): SpecialRooms.kind_at = gewone worp, anders `_guaranteed()` (één keer per run
  uitgerekend, gecachet op run_seed + wereldgrootte). SSoT world.special_room_minimums "per_triangle:1/per_ring_in_triangles:2".
  Kans 0 in de sheet = soort uit, ook niet gegarandeerd.
- **Prestaties:** `Systems/spatial_grid.gd` (SpatialGrid): rooster per groep, één opbouw per physics-frame, CELL 160,
  MARGIN 48. Gebruikt in weapon_output (_check_bullet_contacts, _check_aegis: was N×N), aegis_orbs, test_body
  (_compute_separation, _look_around; die kijkt nu alleen naar spelerkogels), neutral_body._cohesion, WreckScanner.
- **Vaste opslag:** RunState.store_carried/restore_carried (extra["carried"]), aangeroepen in save() en bij kamerwissel.
  Carried: Player (herladen), AltFire (afkoelen + lading, `_resume_charge` als de knop ingedrukt blijft), AegisOrbs,
  GlitchDrive. game_room bewaart objecten zonder scene via "script" (`_restore_scripted`, alleen res://*.gd).
  Spelermijnen (SpaceMine met owner_side player) zijn nu saveable.
- **Toegankelijkheid:** GameSettings flash_strength, text_scale (0..1 = 100-200%, `font_px`, ook ThemeDB.fallback_font_size),
  colorblind_marks. Alle add_theme_font_size_override via font_px. ExplosionFlash en ElementFx (licht) × flash().
  `Systems/access_marks.gd` (AccessMarks): factieletters boven units, elementletters in ElementFx.
- **Discovery/bestiary:** `Systems/discovery.gd` (per slot discoveries.json; note/knows/scan_faction/pending/flush),
  hooks in RunState (loot/wapen/module), ItemSlots.add, bazen, game_room._note_neutrals, test_body._note_seen (1000 px),
  skill_tree (unlock). `Systems/new_finds_popup.gd` (death screen en hoofdmenu), `Systems/bestiary.gd` (knop in het hoofdmenu),
  `Systems/wreck_scanner.gd` (SSoT world.wreck_scan_settings "range:180/time:2", geluid wreck_scan). Faction-info na scan:
  vergelijking met het gemiddelde (levens, snelheid, schild, grootte) + SSoT bestiary_scan_text.
- **CSV-controlecode:** Ssot.csv_code (SHA-256 van de tekst, \n, één \n aan het eind, 16 tekens), in het F1-menu.
- **Sheet:** 3 nieuwe SSoT-kolommen (bestiary_scan_text, special_room_minimums, wreck_scan_settings), tabbladen Wapens,
  Skills, Items, Wereld, Loot & modules (formules `='Tab'!X3&""` in de SSoT), tabblad Controle + menu SSoT. 413 kolommen.
  CSV-code e9b0265d7e228391.
- Nog niet via de vaste opslag: spore-markering, EMP-timer, bazenfase, golfkanon-golf, burst-salvo.


## Toegevoegd op 13 december 2026 (33) (89b7975 t/m deze commit)
- **Bazen per driehoek** (Daan): `Systems/boss_order.gd` (BossOrder): SSoT world.boss_order "x_queen/boss_candy/boss_hippie".
  final_boss() = baas voor LevelManager.world_triangles (1 = koningin, 2 = snoepje, 3 = hippie); is_mini_boss(id) = al
  verslagen. BossRoom.build kiest via BossOrder. Koningin = test_body (factie x, type queen, naam boss_queen, meta
  "final_boss" -> win_run bij dood). CandyBoss.final_boss -> win_run. Mini-baas-kamers: CandyRoom (pas als mini-baas)
  en nieuw `Systems/queen_room.gd` (QueenRoom, world.queen_rooms_per_run). game_room, NeutralPopulator.is_safe_room en
  RoomScout kennen de koninginnekamer.
- Bestiary: vijanden alleen van facties die je al zag (Daan). Bazen-tab heeft ook de koningin.
- Opslaan: test_body bewaart t_emp (EMP + blind), AltFire bewaart het salvo (_pending_burst). Bewust niet bewaard:
  bazenfase (Daan 6 dec: baas begint elke keer met volle levens), spore-markering (vervalt na 3 s), golfkanon-golf (<1 s).
- Prestaties: space_zone en magnetar via SpatialGrid.
- Glitch drive: flikkering (positie + self_modulate van "Ship", × GameSettings.flash()) bij mislukken en aankomst.
- Sheet: SSoT kolommen boss_order, queen_rooms_per_run (Wereld GK, GL). 415 kolommen. CSV-code 3c96d7e80e4731a3.
- Fix (13 dec): in een `static func` geen `tr()` gebruiken (parse error "Cannot call non-static function"); gebruik `TranslationServer.translate(...)`. Hersteld in SpecialRooms.place.

## Toegevoegd op 13 december 2026 (34) (alle archiefpunten, voorstel Claude)
- **Testen zonder Godot-venster**: Claude draait nu Godot 4.7.2 headless in de VM (`$HOME/gd`, kopie van de repo in
  `$HOME/work`). `zz_check_all.gd` laadt alle scripts/scènes (parse-fouten), `r34_test.gd` is een rooktest die een
  run start en alles neerzet. Daan test nog steeds hoe het speelt.
- **RowSettings** (`Systems/row_settings.gd`): één parser voor "sleutel:waarde/..." (number/text/list/stat_list/cost).
- **ChoicePanel** (`Systems/choice_panel.gd`): pauzevenster met keuzes (focus, Esc sluit, keep_open, refresh).
- **Eindbaas 4**: `Entities/Bosses/final_boss.gd` (FinalBoss), rij boss_final. BossOrder: 4e id in boss_order, pas als
  boss_wins > wins nodig voor de grootste wereld (`beyond_max_wins`, gecachet per run). BossRoom case "boss_final".
- **Credits**: `Systems/credits_screen.gd/.tscn`; Player.win_run gaat nu naar credits (Game-meta credits_full) en daarna
  naar death_screen. Rij credits (description = namen "Rol: Naam; ...").
- **Outposts/HQ**: `Systems/outposts.gd` (FactionWar.start_offsets, bewaard als "offsets"), aangeroepen aan het eind van
  RoomPopulator.populate (niet bij late_front). EnemySpawner: outpost maakt units (produces_units), spawn_single_enemy
  doet niets meer voor gebouwen zonder productie. HQ kapot -> `Outposts.on_hq_destroyed` -> `HqHack` (`Systems/hq_hack.gd`,
  room changes hq_down/hq_pos/hq_hacked/hq_hack_progress).
- **Monoliet**: `Systems/monolith.gd` (NeutralPopulator.populate), rijen neutral_monolith + monolith_* (data_type monolith,
  "gain:stat=x/cost:stat=y"). RunState.extra["monolith"]; Monolith.restore() in SkillEffects (naast ReverseItem).
- **Safe-room-thema's**: `Systems/safe_room_themes.gd` (graveyard, wreckyard, cryo; rijen safe_room_*). In game_room en
  NeutralPopulator.is_safe_room. Cryo = Mods-bron "room:safe_theme" friction (weg bij _exit_tree).
- **Items vrijspelen + ruilbeurs**: `Systems/item_unlocks.gd` (item_unlocks.json per slot; ItemDrops.allowed; on_new_run
  in RunState.start_new_run), `Systems/home_terminal.gd` op ring 0 (game_room na NeutralPopulator).
- **Wapens**: weapon_beehive (cluster + `cluster_homing` = bijen, special_settings bee_homing/bee_range), weapon_ice_beam
  (alleen data: kou), weapon_drones (weapon_type "drones", `Systems/helper_drones.gd`, HelperDrones.attach in Player).
  Skill-rijen skill_weapon_beehive/ice_beam/drones.
- **Synergieën**: `Systems/synergies.gd`; stats pierce_fragments, bounce_seek, burst_resonance, singularity_every/_radius,
  needle_swarm (skill_milestones). weapon_output: fragments, seek_bounce, resonance, singularity.
- **Easter eggs**: dolphins (42), voyager, portal_ship -> `Systems/secret_room.gd` (RunState.extra["secret_room"], reis
  zoals de wormhole). EasterEggFlyby.spawn_egg.
- **Events**: `Systems/room_events.gd` (RoomEvents, mayday/search_destroy, rijen event_*), `Systems/event_beacon.gd`.
- **Factiebuffs**: `Systems/faction_buffs.gd`; special_settings op de factie-rijen (push_factor/regen/dodge/buff_name).
  test_body: apply_knockback/external_push, take_damage (dodge), _regen_buff.
- F1: knoppen Monoliet, Event x2, Easter egg, HQ hacken, Thuisterminal, Credits kort/lang (`_r34`).
- Sheet: 24 nieuwe rijen (Wereld, Wapens, Skills tab + SSoT), GEEN nieuwe kolommen (nog 415). Nieuwe data_types:
  monolith, event, safe_room, settings. Apps Script main() = ronde 34 (main33 = vorige).
- CSV-code na ronde 34: 2e39b8108e00271e (390 regels, 415 kolommen). Rooktests: Tools/headless/ (alles zonder fouten op 13 dec).

## Toegevoegd op 14 december 2026 (35) (feedback Daan op ronde 34)
- **HQ per factie** (Daan): ook hybrides. `Outposts.home_angle(trio, factie)`: basis k×120, hybride k×120+60 (tussen
  de ouders). HQ staat er zolang de factie die kamer in de bovenste ring bezit -> bij hybrides even 6 per driehoek.
  Outposts van hybrides rond dezelfde plek. Placeholders `Buildings/<factie>_hq.png` en `_outpost.png` (18 facties).
- **Monoliet gratis** (Daan): rijen monolith_* alleen nog "gain:..." (code leest "cost:" nog als het er staat).
- **Ruilbeurs op de ruilmaan** (Daan: niet op de thuisplaneet): `Systems/exchange_moon.gd` (ExchangeMoon, kans
  exchange.moon_chance per winkel, kamer + 1 in dezelfde ring). HomeTerminal heeft nu MODE_HOME (items vrijspelen,
  kluis) en MODE_EXCHANGE (ruilen met RUN-loot). CandyRoom, QueenRoom, SafeRoomThemes vermijden de ruilmaan;
  NeutralPopulator.is_safe_room en game_room kennen hem. F1-knop Ruilbeurs.
- **Events** (Daan: meerdere soorten, passend bij de ring): RoomEvents herschreven. Soorten via special_settings kind:
  protect, escort, pod (mayday) en beacons, commando, factories (zoek en vernietig). Rij events = kans, min_ring,
  per_ring, max_scale, intro. Tekst = description met {enemy} {ally} {ring} {count} {seconds}. Gewicht =
  neutral_room_chance. Niet twee keer dezelfde (RunState.extra last_event). `Systems/event_mark.gd` (EventMark).
- CSV-code na ronde 35: 1cdc2bc7ef6316cc (395 regels, 415 kolommen). Rooktest: Tools/headless/r35_test.gd.

## Toegevoegd op 14 december 2026 (36) (testrun Daan + Brainstorm/Feedback)
- **Warnings weg**: shadowing (row_settings, controls_diagram, credits_screen, final_boss) en ongebruikte delta.
- **Terminal op de winkelplaneet** (Daan: niets op de thuisplaneet): `Systems/shop_terminal.gd` (ShopTerminal, was
  HomeTerminal) via ShopRoom.build, OFFSET onder het midden. Ruilbeurs (run-loot) + items vrijspelen. ExchangeMoon weg.
- **Controller**: glitch = rondje (JOY_BUTTON_B), herladen = kruisje (A), skill token = driehoekje (Y). Rondje opent
  in het spel geen pauzemenu meer (pause_menu negeert B als het spel loopt). start_text bijgewerkt.
- **Zonnewind**: speler via `external_push(push, wind_max)` (Player: cap langs de duwrichting), bereik = hele kamer.
- **Vanguard scout** (enemy_a_heavy hunt/chase): `_count_escort` telt alle levende spores van de factie in de kamer;
  terugtrekken pas bij 0.
- **Wild Aliens schrikken**: `_scare` + scare_calm/scare_flee/fight_watch (enemy_behavior_settings). Na gevaar echt weg
  tot het rustig is; geen wrak kiezen waar facties zijn (`_wreck_is_quiet`, SpatialGrid).
- **Fabriekverhouding**: `EnemySpawner._balanced_type` met world.factory_mix (grunts_per_heavy, slack). Nieuwe kolom.
  factory_commando_chance 0.05. **CommandoMark** (`Entities/Objects/commando_mark.gd`): ring om elke "medium".
- **Torens**: unit_tower base_size 1.5 (ongeveer een heavy).
- **Easter eggs**: achtergrondstijl (klein, donker, wazig, parallax 0.3); portal_ship blijft voorgrond.
- **Transmissie**: RoomEvents._point_at = EventMark (kleur, naam, straal) + HazardPointer-pijltjes; weg bij _end.
- **Bestiary**: `Systems/bestiary_preview.gd` (BestiaryPreview): plaatje per vak, bij wapens salvo-animatie uit SSoT.
- **Maser** (idee Daan): weapon_maser + skill_weapon_maser; `WeaponOutput.target_factor` leest vs_neutral/vs_building
  uit special_settings (werkt voor elk wapen). Placeholders Weapons/weapon_maser.png, Bullets/maser.png, geluid shoot_maser.
- CSV-code na ronde 36: 7888bb327314a579 (397 regels, 416 kolommen; nieuw: world.factory_mix). Let op: setSmart_ herkent
  de Units-formules =IF(ISBLANK(Units!X),"",Units!X) niet; Units-waarden zijn met fixUnits36 op Units gezet.
- **Prestaties**: TargetPicker.pick en aoe_ok via SpatialGrid; schuwe aliens zoeken rivaal elke SIGHT_CHECK_SECONDS.
  Bench `Tools/headless/r36_bench.gd`: 60 units 6.4 -> 5.1 ms physics. Rooktest `r36_test.gd` (bestiary, maser).

## Toegevoegd op 18 december 2026 (37) (Brainstorm/Feedback Daan en Maik)
- **Zwart gat (freeze Maik)**: oorzaak = loot in het midden duwde elkaar weg (_resolve_collisions) en rekende N×N; het
  gat liep elke frame 5 groepen af. Nu: SpatialGrid, HORIZON (special_settings horizon × kern) waar alles behalve speler
  en bazen verdwijnt (`BlackHole._swallow`, `test_body.swallow()` telt als dood zonder loot), gevangen loot
  (`LootDrop.black_hole_capture`) botst/smelt niet meer, vanaf capture_start geen draaikolk en zijwaartse vaart afgeremd
  (tangent_damp). Wapen-pickups worden ook naar binnen geschoven. Rooktest `Tools/headless/r37_test.gd`: 300 loot weg in < 2 s.
- **Error decoy.gd:97**: botsvorm via `add_child.call_deferred`.
- **Commando-ring weg** (CommandoMark verwijderd); RankBadge (top_level) neemt modulate.a en visible van de unit over.
- **Zones**: alleen de wind tekent elke frame; stof-check elke dust_tick; schieten = shot_reveal s zichtbaar
  (EnemyGun.fire zet meta last_shot_msec); gevarenzones remmen (hazard_drag); `ZonePath.open` (0-1 BFS) zorgt dat je
  vanaf onder een andere deur haalt, met kans block_chance op max short_cross px door een vlek.
- **approach_share** (enemy_behavior_settings, 0.9): keep_distance/orbit nooit verder dan 90% van het bereik.
- **Skill tree**: WASD/pijltjes schuiven (`_pad_camera`), loadout altijd zichtbaar, `AchievementsPanel`-knop.
  Uitleg kwam steeds terug: SaveSystem filterde planet_texts_seen op PLANET_COLUMNS en gooide "skilltree" weg (opgelost),
  plus vinkje "Niet meer tonen" (SkillTreeTutorial).
- **Engelenplaneet**: fontein = `full_repair`, 1x per run (static _healed_seed). **Na de baas**: `Player.win_run` toont
  `RunExitPrompt`; `complete_win` doet de oude win (dood na boss_beaten = ook win).
- **Credits kort**: haperen (glitch_seconds, ruis volgt GameSettings.flash), zwart (black_seconds), "De wereld is gegroeid".
- **HUD**: `RoomClearMark` naast de locatie (game_room zet `RoomClearMark.room_clear`). **Tekstduur**:
  `GameSettings.text_seconds()` × world special_settings text_time_factor (2).
- **F1** in groepen (`_add_header`). **Wapen-level**: `RunState.level_up_weapon` (extra weapon_level), Player
  `_load_weapon_stats` past schade/vuursnelheid/bereik aan; `FloatNote` voor de melding.
- **Koningin**: `QueenRoom.build_cave` → `CaveLayout` (cellulaire automaat, nest, deuren vrij, alles verbonden + loops,
  StaticBody2D-rijen op laag 2, groep cave_walls: kogels stoppen in WeaponOutput), `AlienEgg` (komt uit bij nadering,
  mark_dead), kleine aanvallende aliens (`QueenBrain.spawn_alien`), `QueenBrain` 3 fasen, `AcidGlob` → CorrosiveCloud.
  Ook in de boss room als x_queen de baas is.
- **Zicht (T0,5)**: mijlpalen van skill_sight (sight_cursor, sight_flares, ...); `VisionLights` + `VisionFlare`; shader
  vision_fog met extra lichtjes (max 9). Actie drop_flare = C / L3.
- **Achievements**: `Achievements` (DEFAULTS, of rijen data_type achievement), MetaProgress.achievements,
  `AchievementToast`, `AchievementsPanel`. Haken: test_body._raise_alarm, game_room, Player, RunState, AlienEgg.
- Nieuwe geluiden (placeholders): weapon_level_up, queen_spit, queen_roar, egg_hatch, achievement, flare_drop,
  credits_glitch. Nieuwe placeholders: Neutral/cave_wall.png, Neutral/alien_egg.png.
- Sheet: alle nieuwe getallen in special_settings (world, neutral_black_hole, credits) en zone_settings /
  enemy_behavior_settings; geen nieuwe kolommen. Toren 0.75, bal-wapens half. CSV-code na ronde 37: **b087bede2a1f46d5**
  (397 regels, 416 kolommen).

## Toegevoegd op 18 december 2026 (38) (tweede feedback 18 dec)
- `RoomClearMark`: rechts van de gecentreerde locatie-tekst (label is schermbreed; meet de tekstbreedte).
- `CaveLayout._physics_process` (elke 0,2 s): speler in rots → `nearest_open` (BFS naar een vrij vakje).
- `test_body._rock_avoidance`: factie-units (niet X, niet kamikaze) duwen opzij van rotsen vóór hen;
  enemy_behavior_settings rock_avoid / rock_margin. Telt mee in `_compute_separation`.
- **Torens**: `TowerTurret` (Entities/Spawners/tower_turret.gd), door `EnemySpawner._add_turret` (deferred) op
  building_type "tower". `_watch` geeft het doel door (aim_at). Schiet met EnemyGun (weapon_pool van de factie,
  fire_cone, fire_interval); factions in unit_tower/special_settings mark_factions (a) markeren alleen:
  `EnemyGun.mark` / `tower_marked`, gelezen in test_body.is_marked. Sprite optioneel Buildings/tower_turret.png.
- Zwart gat: VISUAL_PULL_SHARE 1.0, SWIRL_SPEED -4.5, shader-vervaging vanaf 0,8 × swirl_reach (kracht gelijk).
- Apex Frame armor_ricochet_chance 0.75 (Units).
- Skill tree: `remembered` (unlocked of ontdekt) blijft in zicht op Easy/Normal; op Hard `forgotten` = "?" maar
  wel bereikbaar/koopbaar (current_meta.difficulty).
- CSV-code na ronde 38: **2eb212e6d0ccfde7**.

## Toegevoegd op 18 december 2026 (39) (derde feedback 18 dec)
- Zwart gat `_outer_pull`: speler tussen pull_radius en outer_reach × pull_radius krijgt outer_pull × kracht.
- Apex: faction_b armor_ricochet_chance 0.45; enemy_b_factory/tower/outpost/hq 0.3 (Units).
- Skill tree `_price_for` / `_milestone_factor`: prijs per level × (1 + milestone_cost_step × mijlpalen gehaald),
  per blok van milestone_every; overcharge daarbovenop. Popup: per_point = prijs van het volgende level,
  per_point_note "Vanaf level X: ×Y per level". Vergeten skills (Hard) geen slotje.
- test_body: sight_factor op scan_radius (factie-units), shoot_sight (niet verder schieten dan scan_radius),
  hit_react/hit_seek (geraakt → `_investigating` naar de bron), `_bullet_dodge` in `_compute_separation`,
  explore_chance/explore_speed in `_wander` (`_exploring`). Alles in enemy_behavior_settings.
- CSV-code na ronde 39: **f5bd908b3a27a592**.

## Toegevoegd op 18 december 2026 (40) (profiler-screenshots Maik: haperingen)
- Profiler: één frame 227 ms; Godot-physics maar 3 ms, scripts 138 ms. Grootste: NeutralBody._draw (~65 ms,
  draaiende stenen/wrakstukken tekenden elke frame opnieuw, een wrakstuk 10× per keer) en aaseters
  (_update_skittish → _scavenge → _wreck_is_quiet 870× per frame).
- NeutralBody (niet de komeet) tekent nu op twee kind-nodes `Art` en `ShadowArt` (`_build_art`, `_draw_art`,
  `_draw_wreck_on`): één keer getekend, draaien = rotation, schaduwplek/donkerte elke 0,25 s
  (`_update_shadow`, modulate). Opnieuw tekenen alleen via `_redraw_art` als de vorm verandert.
- test_body `_scavenge`: zocht elke frame opnieuw als er geen wrak was (klok werd overgeslagen). Nu alleen als
  de klok om is (gespreid), via SpatialGrid, gesorteerd op afstand en hooguit WRECK_CHECKS (4) rust-controles.
- Prestatietest `Tools/headless/r40_bench.gd` (40 wrakstukken bij een front, 60 stenen, 12 aaseters, 8
  factie-units): physics gemiddeld ~5-7 ms → ~3,7-4,4 ms. Tekenwerk meet headless niet (dummy-renderer).

## Toegevoegd op 18 december 2026 (41)
- Werkafspraak "zo bouwen we alles" bovenaan (Werkafspraken).
- DropShadow: bron/sterkte/richting/z elke CHECK (0,2 s, gespreid); elke frame alleen positie/draaiing;
  opnieuw tekenen alleen als `_look_key` (texture, frame, flip, region, offset) verandert; donkerte in self_modulate.
- Komeet: staart/beeld COMET_REDRAW (15) keer per seconde opnieuw tekenen.
- Aliens uit een kapotgeschoten asteroïde (`NeutralBody._release_nest`): `_enrage` na add_child → chase + on_alarm.

## Toegevoegd op 19 december 2026 (42) (speellog, testwerkwijze Daan 19 dec)
- **Speellog** (`Systems/play_log.gd`, class PlayLog, kind van Game; alleen als `OS.is_debug_build()`): JSON per regel
  in `Logs/speellog/speellog_<datum_tijd>.jsonl` (editor; staat in .gitignore, map heeft .gdignore) of
  `user://speellog/` (debug-export). Max 40 bestanden, 16 MB per bestand. Schrijft alleen bij kamerwissel, einde run
  en afsluiten (buffer). Regels: session, run_start, run_end, room, framedrop, skill_buy, death, error, warning,
  repeats. Elke regel heeft `god` (God Mode of testkamer = niet meetellen voor balancing).
- **room-regel**: seconds, cleared_after, player (health_lost, shield_lost, hits, by_source = DeathCause-tekst),
  kills per `<factie>_<type>` (n, ttk_avg/ttk_max = eerste treffer tot dood, by = wie), dps (attacker, target =
  "player" of factieletter, damage, units, seconds, dps; per unit van eerste tot laatste treffer, min 1 s),
  loot_dropped per bron (unit:/gebouw:/baas:/neutral:/kamer:/event/hq_hack/skill_token), loot_picked, perf
  (fps_avg/min, frame_ms_avg/max, load_ms, drops, max = hoogste aantal per groep en nodes), errors/warnings.
- **Haken**: `DamageCalc.mark_attacker(doel, factie, who)` met `who` = `PlayLog.key_of(node)` ("b_heavy#id") of
  `PlayLog.player_key(wapen)`; `DamageCalc.take_hit_who` leest hem uit. WeaponOutput `shooter_key` (EnemyGun en
  bazen zetten hem). `PlayLog.damage` in take_damage van test_body, basic_spawner, BossBody en Player (Player leest
  hit_by/who nu ook uit; met God Mode wordt de schade die je zou krijgen toch gelogd). `PlayLog.killed`,
  `PlayLog.loot_source(...)` vlak voor een drop (zelfde frame), `LootDrops.spawn` → `loot_dropped`,
  `RunState.add_loot` → `loot_picked`, game_room → `room_entered` / `room_cleared`, skill_tree._try_buy →
  `skill_bought` (SkillEffects.stat_bonuses voor en na), Player._finish_run → `set_result` en `player_died`.
- **Framedrop**: frame > max(50 ms, 2,5 × gemiddeld), niet in de eerste seconde van een kamer (laden); met physics-
  en scripttijd, aantallen en "recent" (doden, ontploffingen, kamer, god mode, fouten van de laatste 1,5 s).
- **Fouten**: `PlayLog.ErrorCatcher` (Godot `Logger`, OS.add_logger; Mutex, andere thread). Plek uit de script-backtrace.
- **F1 > TESTEN**: FPS in beeld (GameSettings show_fps), Speellog aan/uit, Speellog-map openen.
- Drempels in play_log.gd zijn keuze Claude (testgereedschap, niet in de SSoT). Rooktest `Tools/headless/r42_test.gd`.
- Headless schrijft de VM honderden "Not supported by this display server"-fouten; op Daans pc komen die niet.

## Toegevoegd op 19 december 2026 (43) (feedback Daan 19 dec)
- **Speellog-fout:** de hoofdscène `Systems/Game.tscn` gebruikt ook `Game.gd`. Die maakte een tweede PlayLog die bij de
  eerste scènewissel verdween en `_inst` op null zette: er werd niets gelogd. Nu maakt alleen de autoload (`/root/Game`)
  de FpsCounter en het PlayLog; PlayLog weigert een tweede; de session-regel komt een frame later (CSV-code bekend).
- **Skill tree koopregel:** `_parent_unlocked` = token of `_reached(parent)`. Bereikt = midden, punten, ooit gekocht/
  vrijgespeeld, of gratis + in zicht + deur open + voorouder bereikt (`_reached_cache`, per update leeg). Vroeger telde
  een gratis skill (leeg cost_unlock) altijd als vrijgespeeld; zo bleef Further te koop achter een "?" met slotje.
  `_view_state` (in zicht / vergeten) eerst voor alle skills, dan pas de koopregel.
- **Wapen oprapen:** `RunState.add_weapon` kiest het nieuwe wapen alleen als het gekozen vak leeg is.
- **Maser = straal:** weapon_type "beam" (`SsotWeapon.is_beam`, Player schiet dan geen kogels). De straal zit in AltFire
  (`_process_beam(delta, true)` op actie fire_primary, `_primary_beam`, `_beam_is_primary`). Focus-buff: special_settings
  focus_time / focus_max / focus_radius / still_speed (RowSettings); vs_neutral / vs_building via `_target_factor`.
  Geluid shoot_maser per tick, maser_focus bij volle buff.
- **Laserbeam:** base_damage 1, base_fire_rate 0.065 (sheet, Wapens-tab).
- **Grot van de koningin:** `QueenRoom.is_cave_room` (mini-baaskamer of boss room met x_queen) = NeutralPopulator zet
  niets neer. `AlienEgg` is nu een StaticBody2D op laag 2 in groep "shootables" (WeaponOutput en de straal raken die;
  vijandkogels niet), zweeft via position, egg_health / egg_float in world/special_settings. Kapot = niets uit (egg_break).
- **Herladen:** `start_reload(by_hand)`; reload_settings auto_grace (0.3): R binnen die tijd na vanzelf herladen wordt
  genegeerd. sweet_start 0.375 / sweet_width 0.3. ReloadBar: hoogte 12, breedte 3 × body_radius.
- **Nevel:** remt speler, enemies, targets, loot en neutrals (velocity), niet kometen, factie x of kogels (`_nebula_slows`).
- **Death screen:** `SkillDecay.last_affected / last_protected / last_seconds`; `_decay_text()` (vertalingen erbij).
- **Beschoten unit met ogen:** `_scouts_under_fire(origin)` (test_body): units met ogen van de factie binnen
  scout_call_radius → `scout_take_cover` (dekking achter een NeutralBody binnen cover_radius, anders naar de schutter),
  blinde units binnen spore_call_radius → `go_look_at` (geen alarm, geen markering). enemy_behavior_settings.
  test_body heeft geen class_name: andere units via has_method("scout_take_cover") en .get().
- **Zwart/wit gat:** shader-uniform `time` (BlackHole/WhiteHole._process, staat stil op pauze; menu gebruikt TIME).
  Spiraal = 3·hoek − 6·ln r − dir·tijd·|swirl_speed|: draait mee en schuift naar binnen (wit gat naar buiten).
  SWIRL_SPEED 4.5.
- Valkuil: weapon_output.gd heeft geen class_name (`WeaponOutput.` werkt niet buiten dat script).
- Sheet via Apps Script `main43` (+ `openPunten43_`): tests 403-414, geluiden egg_break / maser_focus, Brainstorm leeg.
  CSV-code na ronde 43: **a690a4227a850775** (397 regels). Rooktest `Tools/headless/r43_test.gd`.

## Toegevoegd op 19 december 2026 (44) (arena-feedback Daan + chevrons)
- **HUD-tekst:** `Hud.text_theme()` (Label/ProgressBar/Button: wit, zwarte rand TEXT_OUTLINE 4) op HUD_layout,
  ItemSlotHud en AlarmBar. Eigen kleuren blijven; de rand komt erom.
- **ChoicePanel scrollt:** opties in een ScrollContainer (`_scroll`, `_list`, follow_focus), hoogte = min(lijst,
  scherm − FRAME_SPACE 300); MAX_OPTIONS 60. Titel, uitleg en sluitknop blijven in beeld (Items vrijspelen liep weg).
- **Chevrons:** `EnemyRank.can_have_rank(unit_type)` = alleen "medium" (commando). Oude saves met rang op een gewone
  unit krijgen rang 0 (test_body._load_weapon).
- **Arena:** special_settings `arena_light_factor` op de factie-rij (faction_a 2.5) vermenigvuldigt het aantal light
  in ImperialArena._spawn_units (max ARENA_MAX_PER_TYPE).
- Sheet: reload_settings sweet_start 0.415 / sweet_width 0.22; neutral_black_hole neutral_pull_strength 1190 (−15%);
  enemy_c_heavy weapon_fire_interval 0.12 (Units AL).

## Toegevoegd op 19 december 2026 (45) (bouwronde)
- **Prestaties:** `SpatialGrid.near_groups(tree, groepen, plek, straal)` (zonder dubbelen en opgeruimde nodes). Gebruikt
  in WeaponOutput._explode, test_body._explode (spores), SpaceMine (ontploffen, duwen, flits, EMP), CorrosiveCloud.
  `_mine_avoidance` via SpatialGrid.near(&"mines").
- **Speellog:** elke DPS-regel heeft `busy_seconds` en `dps_busy` (schade / seconden waarin echt geraakt werd).
- **Valse vlag** (wapen, goedgekeurd 15 dec): weapon_false_flag, special_settings blame_seconds / search_seconds /
  immune_seconds / fury_seconds / fury_factor (`WeaponOutput.false_flag_settings`, cache). Treffer van de speler →
  `test_body.false_flag(settings)`: `_blame_target()` (dichtstbijzijnde vijandige factie via SpatialGrid, geen x of
  player, hybride niet uit eigen driehoek), `_flag_left` (negeert de speler in _chases_player, _can_see en
  _update_unit_target), daarna `_flag_immune_left` en `_fury_left` (_time_factor × fury_factor, alarm + lead naar de
  speler). Commando's (medium) en verliefde units: geen effect. FloatNote "?!", geluid false_flag. Niet bewaard.
  Skill skill_weapon_false_flag. Mijlpaal "Gestolen kleuren" nog niet.
- **Scherend langs** (skill_graze, goedgekeurd 15 dec): vijandkogels kijken (één afstand per frame, alleen met de
  skill) of ze binnen graze_radius van de speler komen; bij `_exit_tree` zonder de speler te raken → `Player.on_graze()`:
  graze_ammo in het magazijn, hooguit graze_per_second per seconde, niet tijdens herladen. Geluid graze.
- `_slide` in test_body: kijkt nu naar |_time_factor − 1| (ook sneller dan normaal, voor de fury).
- Placeholders: Weapons/weapon_false_flag.png; geluiden false_flag, graze, shoot_false_flag (→ shoot_default).
- Sheet via Apps Script `main45` + `openPunten45_`: rijen weapon_false_flag (Wapens), skill_weapon_false_flag en
  skill_graze (Skills), tests 415-425, balanstabel arena (sectie 10), nog-te-bouwen wapens/skills (sectie 8 en 6),
  sprite- en geluidsrijen. CSV-code na ronde 45: **b933d5cfb3472506** (399 regels). Rooktest `Tools/headless/r45_test.gd`.

## Toegevoegd op 19 december 2026 (46) (reactie Daan op de arena)
- **Valse vlag is geen wapen meer** (Daan 19 dec) maar een skill-effect: `Systems/false_flag.gd` (FalseFlag, kind van de
  speler via `FalseFlag.attach`). Actie `false_flag` (B / touchpad; in KeyBindings REBINDABLE/ORDER/PAD_ORDER). Mik op
  een factie-unit (SpatialGrid rond `crosshair.aim_point()`, aim_radius) → schip "Ship" onzichtbaar, Sprite2D
  "Disguise" met het plaatje en de factiekleur van die unit, false_flag_seconds lang. `FalseFlag.on_player_hit(body)`
  (WeaponOutput en de straal in AltFire) → `test_body.false_flag({blame_faction, blame, search, immune, fury,
  fury_factor, commandos})`; een unit van je eigen vermomming raken = ontmaskerd. Daarna false_flag_cooldown.
  Mijlpalen skill_false_flag: false_flag_seconds 6-14, false_flag_cooldown 45-25, stolen_colors 75 (Gestolen kleuren:
  `FalseFlag.ignored_by(factie)` in _can_see/_chases_player; `hated_by` → fury bij het zien), flag_commandos 100
  (commando's trappen erin). Static toestand blijft over kamerwissels; niet in de save. Geluiden false_flag_on/_off,
  false_flag (unit geeft de schuld). Rij weapon_false_flag en het wapenplaatje zijn weg; skill_weapon_false_flag heet
  nu skill_false_flag. `WeaponOutput.false_flag_settings` bestaat niet meer.
- **Flankaanval:** `test_body._flank_point(target)`: een doel met armor_front_factor en een voorkant (Apex) → vlieg naar
  flank_gap px achter zijn rug (enemy_behavior_settings flank_armor:1 / flank_gap:160). Alleen opnieuw opgezocht als
  het doel wisselt.
- Sheet (Apps Script `main46` + `openPunten46_`): factieloot-kans omhoog (unit_light 0.1, medium/heavy/convoy 0.35,
  tower 0.6, factory/outpost 0.75, neutral_wreck 0.7), enemy_c_light weapon_fire_interval 1.0, tests 426-429.
  Apex-heavy heeft al geen schild meer (Daan); nog te taai bij meerdere tests → max_health omlaag (Daan).
- CSV-code na ronde 46: **7ad5bd5d3a1e01e4** (398 regels). Rooktest `Tools/headless/r46_test.gd`.
