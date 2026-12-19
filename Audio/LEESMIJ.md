# Geluid en muziek – afspraken en volledige lijst (stand 7 dec 2026, ronde 13)

Afspraken en de volledige lijst van geluiden. Zelfde inhoud staat in de repo als `Audio/LEESMIJ.md`; bij elk nieuw geluid beide bijwerken, plus de tabel "Geluiden die nog moeten" (sheet-tabblad **Open punten**, sectie 2 "Geluid en muziek (Karel)").

Werkafspraak (Daan, 6 dec): Claude maakt bij alles wat nieuw is meteen een geluid als dat nodig is (id in `Sfx.CATALOG`, aanroep in de code, placeholder of fallback) en zet een rij in Karels tabel.

**Karel** maakt of zoekt de echte muziek en geluiden. De placeholders van Claude blijven tot zijn versies er zijn. Zet in kolom C van zijn tabel "klaar" zodra je bestand erin staat.

Geschiedenis: 6 dec (5) pauze, wisselen, schild leeg, item gebruiken, pantser, ontploffingen, alarm, winkel, loops, asteroïden/wrakken, mijnen, game-over. (6/7) teleport_home, curse_beep. (8) flashbang, cleanse. (9) decoy_drop, love_potion, bow_wave. (11) scout_alarm korter (piep-piep), nieuw faction_alert. (13) alle stille geluiden kregen een placeholder en zijn aangesloten; muziek front, boss en run_start.

## Bestandsformaat

### Geluidseffecten (SFX)
- **WAV, 16-bit PCM, 44,1 kHz, mono.** Lange loops mogen ook Ogg Vorbis (.ogg) zijn.
- Mono, want het spel regelt zelf links/rechts en afstand. Alleen UI-geluiden mogen stereo.
- Kort: meestal onder 1 s, ontploffingen tot 2 s.
- Het geluid begint meteen (hooguit 5 ms stilte vooraan), met een korte fade-out aan het eind.
- Piek rond -3 dBFS, nooit clippen. Onderling ongeveer even luid maken; fijnregelen gebeurt in de code (kolom vol).
- Loops (id eindigt op `_loop`): naadloos, 2-10 s, zonder fade-in of fade-out.
- Varianten: `<id>_1.wav`, `<id>_2.wav` ... (tot 8). Het spel kiest er willekeurig één.

### Muziek
- **Ogg Vorbis (.ogg), 44,1 kHz, stereo**, kwaliteit 5-6 (ongeveer 160-192 kbps). Geen MP3.
- Naadloos te herhalen: het einde loopt over in het begin.
- Lengte 1-3 minuten (placeholders: menu 32 s, ambient_space 48 s, front en boss 40 s).
- Rond -16 LUFS, zodat de muziek onder de effecten blijft.
- Stingers (`game_over`, `run_start`): eenmalig, 2-8 s.

### Namen en rechten
- Kleine letters en underscores, precies het id uit de lijst. Geen spaties of hoofdletters.
- Alleen eigen werk of geluid dat commercieel gebruikt mag worden (bijvoorbeeld CC0). Bron en licentie in `Audio/CREDITS.md`.

## Mappen
| Map | Wat |
| --- | --- |
| `Audio/SFX/<id>.wav` | Echte geluiden. Gaan altijd voor de placeholder. |
| `Audio/Music/<id>.ogg` | Echte muziek. Gaat altijd voor de placeholder. |
| `Audio/Placeholders/SFX/` | Placeholders van Claude (blijven als reserve). |
| `Audio/Placeholders/Music/` | Placeholder-muziek van Claude. |

Een echt geluid erin zetten: bestand met de juiste naam in `Audio/SFX/` of `Audio/Music/`, daarna in Godot **Project > Reload Current Project**. Geen code nodig.

## Hoe het werkt (code)
- Autoload `Sfx` (`Systems/sfx.gd`): `Sfx.play(id, positie)` (wereld), `Sfx.play_ui(id)` (menu's), `Sfx.attach_loop(id, object)` (doorlopend), `Sfx.play_music(id)` (muziek, crossfade).
- Alle id's in `CATALOG` (effecten) en `MUSIC`, met volume, aantal tegelijk (voices), tussentijd (gap), toonhoogte-variatie en fallback.
- Geen bestand? Dan de fallback; geen fallback = stilte met één waarschuwing.
- Alle knoppen krijgen vanzelf `ui_click` en `ui_hover`.
- Volume: Instellingen Volume (alles), Muziek en Effecten.

## Lijst
Status: **P** = placeholder van Claude, **→ x** = nog geen bestand, gebruikt x, **–** = stil. Aangesloten = het spel roept het aan.

### Menu en HUD
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| ui_click | Knop indrukken | P | ja (alle knoppen) |
| ui_hover | Knop aanwijzen of focus | P | ja (alle knoppen) |
| ui_back | Terug / annuleren, pauzemenu dicht | P | ja |
| ui_error | Kan niet (te weinig loot) | P | ja |
| ui_buy | Gekocht (algemeen) | P | via fallback |
| ui_pause | Pauzemenu open | → ui_click | ja |
| ui_slider | Volumeschuif (tikje) | P | ja (7 dec) |
| skill_buy | Skill gekocht | → ui_buy | ja |

### Schieten
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| shoot_default | Reserve voor elk wapen | P | ja |
| shoot_pistol, shoot_gatling, shoot_laserbeam, shoot_orb_bomb, shoot_sticky_orb_bomb, shoot_railgun, shoot_missile, shoot_acid_sprayer, shoot_magnet_cannon, shoot_radiation_mortar, shoot_bouncy_ball | Schot per wapen | → shoot_default | ja |
| shoot_shotgun | Schot shotgun | P | ja |
| shoot_wave_cannon | Duwgolf | P | ja |
| alt_fire | Alt fire loslaten | P | ja (7 dec) |
| energy_empty | Reserve (schieten kost sinds 7 dec (17) geen energy meer) | → ui_error | ja |
| ammo_empty | Wapen leeg: munitie op, het wapen verdwijnt | P | ja (7 dec (17)) |
| ammo_pickup | Munitie erbij (hetzelfde wapen nog eens opgeraapt) | P | ja (7 dec (17)) |
| reload_start | Herladen begint (vanzelf of met R / driehoekje) | P | ja (12 dec (20)) |
| reload_done | Herladen klaar | P | ja (12 dec (20)) |
| reload_perfect | Actief herladen: precies op tijd (meteen klaar) | P | ja (12 dec (20)) |
| reload_fail | Actief herladen: mis gedrukt (duurt langer) | P | ja (12 dec (20)) |
| emp_pulse | EMP-puls (wapen en EMP-mijn) | P | ja (12 dec (21)) |
| mine_drop | Mijnenlegger legt een mijn | P | ja (12 dec (21)) |
| cluster_split | Clustermortier valt uiteen | P | ja (12 dec (21)) |
| mine_push | Duwmijn (strong/flash/homing/black_hole vallen terug op mine_explode) | P | ja (12 dec (21)) |
| boss_throw | Hippie gooit blikje of joint | P | ja (12 dec (21)) |
| boss_wheel_off | Wiel valt van de hippie-auto | P | ja (12 dec (21)) |
| boss_get_out | Hippie stapt uit zijn auto | P | ja (12 dec (21)) |
| boss_sleep | Hippie valt in slaap | P | ja (12 dec (21)) |
| boss_death | Baas verslagen | P | ja (12 dec (21)) |
| candy_shoot | Snoepjes-miniboss schiet | P | ja (12 dec (21)) |
| candy_shout | "You get in the bowl!" | P | ja (12 dec (21)) |
| skill_token | Skill token gebruikt | P | ja (12 dec (21)) |
| phase_jump | Phasing-unit springt | P | ja (12 dec (21)) |
| ice_block | Kou-unit legt een ijsblok neer | P | ja (12 dec (22)) |
| ice_break | Ijsblok kapot geschoten | P | ja (12 dec (22)) |
| pulsar_pulse | Pulsar-kamer: lage puls bij elke halve draai van de stralen | P | ja (12 dec (23)) |
| special_pulsar | Pulsar-kamer binnenkomen | P | ja (12 dec (24)) |
| special_magnetar | Magnetar-kamer: binnenkomen en elke 3 s een zacht brommen | P | ja (12 dec (24)) |
| special_solar_flare | Kamer met rode reus binnenkomen | P | ja (12 dec (24)) |
| special_ring_planet | Ringplaneet-kamer binnenkomen | P | ja (12 dec (24)) |
| special_lagrange | Lagrangepunten: binnenkomen / loot op de punten | P | ja (12 dec (24)) |
| special_supernova | Supernovarest binnenkomen | P | ja (12 dec (24)) |
| special_dark_matter | Donkere materie binnenkomen | P | ja (12 dec (24)) |
| flare_warning | Zonnevlam komt eraan (waarschuwing) | P | ja (12 dec (24)) |
| flare_wave | Hittegolf van de zonnevlam | P | ja (12 dec (24)) |
| wormhole_open | Kamer met een wormhole-opening binnenkomen | P | ja (12 dec (25)) |
| wormhole_travel | Door de wormhole vliegen | P | ja (12 dec (25)) |
| alien_hide | Wild Alien kruipt in een asteroïde | P | ja (13 dec (27)) |
| alien_nest_burst | Asteroïde vol aliens breekt open | P | ja (13 dec (27)) |
| alien_swarm | Wild Aliens vallen samen aan | P | ja (13 dec (27)) |
| convoy_arrive | Konvooi komt de kamer in | P | ja (13 dec (28)) |
| convoy_horn | Konvooi aangevallen: claxon, versnelt | P | ja (13 dec (28)) |
| glitch_jump | Glitch drive: sprong naar een andere kamer | P | ja (13 dec (29)) |
| glitch_fail | Glitch drive: sprong mislukt | P | ja (13 dec (29)) |
| glitch_shock | Glitch drive level 125: aankomstschok | P | ja (13 dec (29)) |
| aegis_block | Aegis-schildje vangt een treffer op | P | ja (13 dec (31)) |
| wreck_scan | Wrak gescand: factie-info in de bestiary | P | ja (13 dec (32)) |
| boss_phase | Eindbaas 4: nieuwe fase | P | ja (13 dec (34)) |
| world_grow | Credits: "De wereld groeit..." | P | ja (13 dec (34)) |
| hq_hack_tick | In de hackcirkel van een HQ | P | ja (13 dec (34)) |
| hq_hack_done | HQ gehackt | P | ja (13 dec (34)) |
| monolith_hum | Monoliet in de kamer | P | ja (13 dec (34)) |
| monolith_choose | Gave van de monoliet gekozen | P | ja (13 dec (34)) |
| portal_enter | Portal-schip in (geheime kamer) | P | ja (13 dec (34)) |
| transmission | Incoming transmission | P | ja (13 dec (34)) |
| event_success | Event gelukt | P | ja (13 dec (34)) |
| event_fail | Event mislukt | P | ja (13 dec (34)) |
| singularity | Heavy Rounds 100: trekt vijanden aan | P | ja (13 dec (34)) |
| drone_shot | Drone helper schiet | P | ja (13 dec (34)) |
| unit_dodge | Vijand ontwijkt (factiebuff) | P | ja (13 dec (34)) |
| shoot_beehive | Beehive | P | ja (13 dec (34)) |
| shoot_ice_beam | IJsstraal | P | ja (13 dec (34)) |
| shoot_drones | Drone-wapen op het vizier | P | ja (13 dec (34)) |
| shoot_maser | Maser schiet (microgolf-mijnlaser, idee Daan) | P | ja (14 dec (36)) |
| credits (muziek) | Onder de credits; nu terugval op menu | - | ja (13 dec (34)) |
| victory (muziek) | Eindbaas verslagen (kort, geen loop); nu terugval op run_start | - | nee |

Vijanden gebruiken hetzelfde wapengeluid, 15% lager en 4 dB zachter.

### Speler
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| player_hurt | Romp geraakt | P | ja |
| player_shield_hit | Alleen schild geraakt | → hit_shield | ja |
| shield_down | Schild leeg | P | ja |
| shield_regen | Schild laadt weer (één keer per keer) | P | ja (7 dec) |
| low_health | Onder low_health_fraction gezakt | P | ja (7 dec) |
| player_death | Speler dood | P | ja |
| weapon_swap / module_swap | Wisselen | → ui_click | ja |
| item_use | Item gebruiken (Q / R1), ook Floor Manager | P | ja |
| item_throw | Flitsgranaat / Event Horizon weggeschoten | P | ja (7 dec) |
| magnet_pickup | Magneet-item opgepakt | P | ja (7 dec) |
| energy_harvest | Energy erbij (Energy-oogst, zwarte straler) | P | ja (7 dec) |
| heat_burst | Heat build-up: salvo rondom | P | ja (7 dec) |
| time_field_loop | Tijddilatatie-veld (loop) | P | ja (7 dec) |
| reaction_blind_area, reaction_explosion, reaction_shield_break, reaction_acid_cloud, reaction_vulnerable, reaction_chain, reaction_blind, reaction_pull, reaction_push, reaction_slow_field | Elementreacties (één per soort effect) | → acid_hiss / explosion_small / hit_shield / acid_hiss / hit_armor / ion_zap / flashbang / push_hit / push_hit / time_field_loop | ja (7 dec) |
| teleport_home | Rode laarzen, Sprongpoort, vloek Onrust | P | ja |
| curse_beep | Vloek Onrust: piep vlak voor de teleport | P | ja |
| flashbang | Flitsgranaat | P | ja |
| cleanse | Vloek opgeheven | P | ja |
| decoy_drop | Lokdoel valt uit het schip | P | ja |
| love_potion | Liefdesdrankje | P | ja |
| bow_wave | Boeggolf duwt vijanden (en op 150 kogels) | P | ja |
| grabber_grab / grabber_throw | Grijper | – | nee |
| dash | Dash/boost (later) | – | nee |

### Raken en ontploffen
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| hit_enemy | Vijand of fabriek geraakt | P | ja |
| hit_shield | Treffer helemaal op een schild | P | ja |
| hit_armor | Kogel ketst af op pantser | P | ja |
| bullet_bounce | Kogel stuitert | P | ja (7 dec) |
| explosion_small | Kleine ontploffing | P | ja |
| explosion_big | Grote ontploffing | P | via fallback |
| enemy_death_light / _medium / _heavy | Unit dood | → explosion_small / explosion_big | ja |
| factory_destroyed | Fabriek kapot | → explosion_big | ja |
| rocket_launch | Raket gelanceerd | P | ja (7 dec) |
| rocket_explode | Raket ontploft | → explosion_small | ja |
| acid_hiss | Zuur sist (schade over tijd) | P | ja (7 dec) |
| push_hit | Golfkanon raakt iets | P | ja (7 dec) |

### Vijanden
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| scout_alarm | Speler gezien (scout, toren, gebouw geraakt): kort piep-piep | P | ja |
| faction_alert | Vijandige factie gezien: één zachte ping | P | ja (6 dec (11)) |
| enemy_alert | Gealarmeerde vijand krijgt je (weer) in zicht | P | ja (7 dec) |
| commando_charge | Commando laadt op | P | nee (gedrag bestaat nog niet) |
| spore_swarm_loop | Zoemende zwerm spores (max 3 tegelijk) | P | ja (7 dec) |

### Loot en winkel
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| loot_pickup | Loot oppakken | P | ja |
| loot_merge | Loot klontert samen (heel zacht, -24 dB) | P | ja (7 dec) |
| weapon_pickup | Wapen oppakken of ruilen | P | ja |
| module_pickup / item_pickup | Module / item oppakken | → weapon_pickup | ja |
| shop_buy / shop_deny | Winkel | → ui_buy / ui_error | ja |

### Wereld
| id | Wanneer | Status | Aangesloten |
| --- | --- | --- | --- |
| room_cleared | Kamer leeggeschoten | P | ja |
| room_enter | Kamer binnenkomen | P | ja (7 dec) |
| black_hole_loop / white_hole_loop | Zwart / wit gat, ook Event Horizon | P | ja |
| ion_cloud_loop | Ionenwolk (loop) | P | ja |
| ion_zap | Vonk als je in de ionenwolk zit | P | ja (7 dec) |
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
| safe_room | Safe rooms (ook de Engelenplaneet) | → ambient_space | ja |
| front | Front-kamer (twee facties) | P (40 s, gespannen) | ja (7 dec) |
| boss | Boss room | P (40 s, zwaar) | ja (7 dec) |
| game_over | Stinger bij doodgaan | P | ja |
| run_start | Stinger bij een nieuwe run | P (4 s) | ja (7 dec) |

## Ronde 37 (18 dec 2026), placeholders van Claude
weapon_level_up, queen_spit, queen_roar, egg_hatch, achievement, flare_drop, credits_glitch (Audio/Placeholders/SFX).

## Nieuw in ronde 43 (19 dec)
egg_break (ei van de koningin kapotgeschoten: knak, er komt niets uit), maser_focus (Maser-straal helemaal
gefocust door stil te staan: korte stijgende toon). Placeholders in Audio/Placeholders/SFX.

## Nieuw in ronde 45 (19 dec)
false_flag (Valse vlag: een unit geeft een andere factie de schuld, "huh?"), graze (Scherend langs: kogel net
gemist, kort zwiepje). Placeholders in Audio/Placeholders/SFX.

## Nieuw in ronde 46 (19 dec)
false_flag_on (Valse vlag aan: je schip neemt het uiterlijk van een factie-unit aan), false_flag_off (vermomming
voorbij of ontmaskerd). Valse vlag is geen wapen meer: shoot_false_flag is vervallen.
