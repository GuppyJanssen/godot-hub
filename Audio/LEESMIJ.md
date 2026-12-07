# Geluid en muziek – Last Sojourner

Afspraken en de volledige lijst van geluiden (Claude, 6 dec 2026). Zelfde inhoud als het projectdocument `claude/plan-geluid.md`.

**Karel** maakt of zoekt de echte muziek en geluiden (Daan, 6 dec). De placeholders van Claude blijven tot zijn versies er zijn.
Bijhouden wat nog moet: tabel "Geluiden die nog moeten" op het tabblad **Open punten** van de SSOT-sheet ("VOOR KAREL", rij 336; tabel vanaf rij 344). Zet in kolom C "klaar" zodra je bestand erin staat. Dezelfde tabel staat in het projectdocument `open-punten.md`.

## Bestandsformaat

### Geluidseffecten (SFX)
- **WAV, 16-bit PCM, 44,1 kHz, mono.** Lange loops mogen ook Ogg Vorbis (.ogg) zijn.
- Mono, want het spel regelt zelf links/rechts en afstand. Alleen UI-geluiden mogen stereo.
- Kort: meestal onder 1 s, ontploffingen tot 2 s.
- Het geluid begint meteen (hooguit 5 ms stilte vooraan), met een korte fade-out aan het eind.
- Piek rond -3 dBFS, nooit clippen. Onderling ongeveer even luid maken; fijnregelen gebeurt in de code (kolom vol).
- Loops (id eindigt op `_loop`): naadloos, 2-10 s, zonder fade-in of fade-out.
- Varianten: `<id>_1.wav`, `<id>_2.wav` ... (tot 8). Het spel kiest er willekeurig één. Aanrader voor schieten, treffers en loot, dan klinkt het minder herhalend.

### Muziek
- **Ogg Vorbis (.ogg), 44,1 kHz, stereo**, kwaliteit 5-6 (ongeveer 160-192 kbps). Geen MP3.
- Naadloos te herhalen: het einde loopt over in het begin, geen stilte vooraan of achteraan.
- Lengte 1-3 minuten (de placeholders zijn 32 en 48 s).
- Rond -16 LUFS, zodat de muziek onder de effecten blijft.
- Stingers (`game_over`, `run_start`): eenmalig, 2-8 s.

### Namen en rechten
- Kleine letters en underscores, precies het id uit de lijst hieronder. Geen spaties of hoofdletters.
- Alleen eigen werk of geluid dat commercieel gebruikt mag worden (bijvoorbeeld CC0). Zet bron en licentie in `Audio/CREDITS.md`.

## Mappen
| Map | Wat |
| --- | --- |
| `Audio/SFX/<id>.wav` | Echte geluiden. Gaan altijd voor de placeholder. |
| `Audio/Music/<id>.ogg` | Echte muziek. Gaat altijd voor de placeholder. |
| `Audio/Placeholders/SFX/` | Placeholders van Claude (blijven staan als reserve). |
| `Audio/Placeholders/Music/` | Placeholder-muziek van Claude. |

Een echt geluid erin zetten: het bestand met de juiste naam in `Audio/SFX/` of `Audio/Music/` zetten, daarna in Godot **Project > Reload Current Project**. Er hoeft geen code te veranderen.

## Hoe het werkt (code)
- Autoload `Sfx` (`Systems/sfx.gd`). `Sfx.play(id, positie)` voor de wereld, `Sfx.play_ui(id)` voor menu's, `Sfx.attach_loop(id, object)` voor doorlopend geluid, `Sfx.play_music(id)` voor muziek.
- Alle id's staan in `CATALOG` (effecten) en `MUSIC` in dat script, met volume, maximaal aantal tegelijk en een fallback.
- Geen bestand? Dan klinkt de fallback (bijvoorbeeld `shoot_gatling` → `shoot_default`). Geen fallback: stilte, met één waarschuwing in de uitvoer.
- Alle knoppen in menu's krijgen vanzelf `ui_click` en `ui_hover`.
- Volume: instellingen Volume (alles), Muziek en Effecten (bussen Master, Music, SFX).

## Lijst
Status: **P** = placeholder van Claude staat erin, **→ x** = nog geen bestand, gebruikt x, **–** = nog geen bestand (stil). Aangesloten = het spel roept het nu al aan.

### Menu en HUD
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| ui_click | Knop indrukken | P | ja (alle knoppen) |
| ui_hover | Knop aanwijzen of focus | P | ja (alle knoppen) |
| ui_back | Terug / annuleren (rondje), pauzemenu dicht | P | ja (pauze dicht) |
| ui_error | Kan niet (te weinig loot) | P | ja (skill tree) |
| ui_buy | Gekocht (algemeen) | P | via fallback |
| ui_pause | Pauzemenu open | → ui_click | ja |
| ui_slider | Volume-schuif (voorbeeldgeluid) | → ui_hover | nee |
| skill_buy | Skill gekocht | → ui_buy | ja |

### Schieten
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| shoot_default | Reserve voor elk wapen | P | ja |
| shoot_pistol, shoot_gatling, shoot_laserbeam, shoot_orb_bomb, shoot_sticky_orb_bomb, shoot_railgun, shoot_missile, shoot_acid_sprayer, shoot_magnet_cannon, shoot_radiation_mortar, shoot_bouncy_ball | Schot per wapen | → shoot_default | ja |
| shoot_shotgun | Schot shotgun | P | ja |
| shoot_wave_cannon | Duwgolf | P | ja |
| alt_fire | Alt fire (eigen geluid) | → shoot_default | nee |
| energy_empty | Schieten zonder energy | → ui_error | ja |

Vijanden gebruiken hetzelfde wapengeluid, 15% lager en 4 dB zachter.

### Speler
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| player_hurt | Romp geraakt | P | ja |
| player_shield_hit | Alleen schild geraakt | → hit_shield | ja |
| shield_down | Schild leeg | P | ja |
| shield_regen | Schild laadt weer | – | nee |
| low_health | Weinig leven (waarschuwing) | – | nee |
| player_death | Speler dood | P | ja |
| weapon_swap / module_swap | Wisselen | → ui_click | ja |
| item_use | Item gebruiken (Q / R1) | P | ja |
| teleport_home | Rode laarzen en de vloek Onrust: teleport | P | ja |
| curse_beep | Vloek Onrust: piep elke seconde vlak voor de teleport | P | ja |
| flashbang | Flitsgranaat | P | ja |
| cleanse | Vloek opgeheven (Zuivering, fontein Engelenplaneet) | P | ja |
| decoy_drop | Lokdoel valt uit het schip | P | ja |
| love_potion | Liefdesdrankje (roze flits) | P | ja |
| bow_wave | Boeggolf duwt vijanden opzij | P | ja |
| grabber_grab / grabber_throw | Grijper | – | nee |
| dash | Dash/boost (later) | – | nee |

### Raken en ontploffen
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| hit_enemy | Vijand of fabriek geraakt | P | ja |
| hit_shield | Treffer helemaal op een schild | P | ja |
| hit_armor | Kogel ketst af op pantser (Apex Frame) | P | ja |
| bullet_bounce | Kogel stuitert | → hit_shield | nee |
| explosion_small | Kleine ontploffing (kamikaze-spore) | P | ja |
| explosion_big | Grote ontploffing | P | via fallback |
| enemy_death_light / _medium / _heavy | Unit dood | → explosion_small / explosion_big | ja |
| factory_destroyed | Fabriek kapot | → explosion_big | ja |
| rocket_launch / rocket_explode | Raket (ontploffen: ook orb bomb en sticky via explosion_small) | → shoot_missile / explosion_small | launch nee, explode ja |
| acid_hiss | Zuurwolk | – | nee |
| push_hit | Golfkanon raakt | → hit_enemy | nee |

### Vijanden
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| scout_alarm | Speler gezien (scout, toren, gebouw geraakt): kort piep-piep | P | ja |
| faction_alert | Vijandige factie gezien: één zachte ping (6 dec (11)) | P | ja |
| enemy_alert | Vijand ziet de speler | – | nee |
| commando_charge | Commando laadt op | – | nee |
| spore_swarm_loop | Zwerm spores (loop) | – | nee |

### Loot en winkel
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| loot_pickup | Loot oppakken | P | ja |
| loot_merge | Loot klontert samen | – | nee |
| weapon_pickup | Wapen oppakken of ruilen | P | ja |
| module_pickup / item_pickup | Module / item oppakken | → weapon_pickup | ja |
| shop_buy / shop_deny | Winkel | → ui_buy / ui_error | ja |

### Wereld
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| room_cleared | Kamer leeggeschoten, deuren open | P | ja |
| room_enter | Kamer binnenkomen | – | nee |
| black_hole_loop / white_hole_loop | Zwart / wit gat (loop), ook Event Horizon | P | ja |
| ion_cloud_loop / ion_zap | Ionenwolk | P / – | loop ja, zap nee |
| asteroid_hit / asteroid_break | Asteroïde (break ook komeet en wrakstuk) | → hit_enemy / explosion_small | ja |
| mine_beep / mine_explode | Mijn | P / → explosion_small | ja |
| wreck_hit | Wrakstuk geraakt | → hit_shield | ja |

### Muziek
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| menu | Hoofdmenu en menu's | P (32 s) | ja |
| ambient_space | Gewone kamers, testkamer | P (48 s) | ja |
| shop | Winkelplaneet | → ambient_space | ja |
| combat | Gevecht (later wisselend) | → ambient_space | nee |
| safe_room | Safe rooms | → ambient_space | nee |
| front | Front-kamer | → ambient_space | nee |
| boss | Eindbaas | → ambient_space | nee |
| game_over | Stinger bij doodgaan (game-over-scherm) | P | ja |
| run_start | Stinger bij nieuwe run | – | nee |
