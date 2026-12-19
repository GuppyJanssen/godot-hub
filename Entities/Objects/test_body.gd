extends CharacterBody2D
# SSoT TEST-VIJAND: Geconsolideerd met Bewegings-AI, CSV-Geboorte & Loot-Explosies

# --- VARIABELEN (Gekoppeld aan de database) ---
var max_health: int = 50
var current_health: int = 50

# Bewegingsstats (Snelheid waarmee ze achter je aan jagen)
@export var movement_speed: float = 140.0
@export var rotation_speed: float = 4.0
## Versnellen en afremmen (pixels per seconde²). Komen uit de SSOT: base_acceleration en
## base_friction van het type (met _modifier van type en factie). Dit zijn de standaarden als die leeg zijn.
var acceleration: float = 400.0
var friction: float = 300.0
## Schild (max_shield, shield_regen_amount, shield_regen_delay in de SSOT). Zie EnemyShield.
var shield: EnemyShield = null

# Editor-keuze voor welk Excel-type deze vijand is
@export_range(1, 6) var test_body_type: int = 1

# --- FACTIE EN TYPE ---
# Samen bepalen ze welke waarden deze vijand krijgt (zie Systems/enemy_stats.gd).
# De fabriek vult ze in bij het maken. Voor een vijand die vast in de kamer staat,
# vul je ze in de Inspector in. Leeg = de oude manier via test_body_type.
@export var faction: String = ""
## Testvijand (testkamer): staat stil, valt niet aan en wordt niet onthouden (dropt wel loot).
@export var passive: bool = false
@export var unit_type: String = ""

# Hoe de stats in de SSOT heten (base_max_health, max_health_modifier, base_speed ...).
const STAT_HEALTH := "max_health"
const STAT_SPEED := "speed"

# --- DRAAIEN ---
## Aan: de vijand draait zijn voorkant naar de speler (zoals een schip).
## Uit: de vijand heeft geen voorkant en tolt rustig rond, zoals iets dat door de ruimte zweeft
## (bijvoorbeeld de organische spore). Zet dit per vijand-scene in de Inspector.
@export var faces_player: bool = true
## Bij tollen: de draaisnelheid wordt bij de geboorte willekeurig gekozen, tussen min en max
## (in radialen per seconde; 1 is ongeveer een zesde rondje per seconde). Linksom of rechtsom is ook willekeurig.
@export var tumble_speed_min: float = 0.3
@export var tumble_speed_max: float = 1.2
## Bij tollen: hoeveel een treffer de draai een zetje geeft.
@export var hit_spin_kick: float = 0.8

## De huidige draaisnelheid bij tollen (radialen per seconde, min = linksom).
var spin: float = 0.0
## Orbit: linksom (-1) of rechtsom (1), bij de geboorte gekozen.
var _orbit_side: float = 1.0 if randf() < 0.5 else -1.0
## Orbit zonder wapen: zoveel van de snelheid gaat opzij (de rest naar binnen). Gedrag, geen balans.
const ORBIT_SPIRAL_SIDE := 0.6

# --- GEDRAG (komt uit de SSOT, zie _load_behavior) ---
## Wat de vijand doet zolang hij de speler niet heeft opgemerkt (kolom behavior_searching):
##   "hunt"   = weet altijd waar de speler is en komt er meteen op af (standaard)
##   "wander" = zwerft langzaam rond, tot hij de speler ziet of het alarm gaat
##   "patrol" = draait rondjes om zijn eigen fabriek (zonder fabriek: zwerven), tot alarm of zicht
var behavior_searching: String = "hunt"
## Wat de vijand doet zodra hij gealarmeerd is (kolom behavior_agro):
##   "chase"         = op de speler af (standaard)
##   "kamikaze"      = snel op de speler af en ontploffen
##   "keep_distance" = op afstand blijven, met de speler in zicht (verkenner)
##   "orbit"         = om het doel heen draaien met de neus ernaartoe (Apex Frame, Daan 5 dec: hun
##                     pantser zit voorop en hun zwakte achterop). Met wapen: cirkelen op
##                     behavior_keep_distance × wapenbereik. Zonder wapen: in een spiraal naar binnen.
##   "skittish"      = schuw (Wild Aliens, Daan 7 dec (17)): vlucht voor de speler en voor andere facties
##                     binnen de kijkafstand. Alleen in een hoek gedreven (rand van de kamer in de
##                     vluchtrichting en het gevaar dichterbij dan behavior_cornered_distance) valt hij
##                     aan: bijten/krabben = contactschade (base_damage, physical). Bij een eigen
##                     koningin in de buurt (een unit met escorte, binnen haar behavior_escort_radius)
##                     is hij dapper en vecht hij gewoon mee.
var behavior_agro: String = "chase"
## Schuw: hoe dichtbij het gevaar moet zijn voordat een in het nauw gedreven dier aanvalt (pixels).
var _cornered_distance: float = 180.0
## Hoe ver de vijand kan kijken, in pixels (kolom behavior_scan_radius). 0 of leeg = blind:
## ziet de speler en voorbijvliegende kogels niet.
var scan_radius: float = 0.0
## Kamikaze: schade en straal van de ontploffing (kolommen base_explosion_damage en base_explosion_radius).
var explosion_damage: float = 25.0
var explosion_radius: float = 120.0

## Snelheden als deel van de gewone snelheid.
@export var wander_speed_factor: float = 0.35
@export var investigate_speed_factor: float = 0.6
@export var kamikaze_speed_factor: float = 2.5
## Kamikaze: op deze afstand van de speler ontploft hij.
@export var kamikaze_trigger_distance: float = 40.0
## Kamikaze: hoeveel loot hij laat vallen als hij zichzelf opblaast (0.1 = 10%).
@export var kamikaze_loot_factor: float = 0.1
## Verkenner: blijft op dit deel van zijn kijkafstand van de speler (0.7 = 70%).
@export var keep_distance_factor: float = 0.7
## Geraakt worden: zoveel seconden duurt het voor deze vijand alarm slaat.
## Schiet je hem binnen die tijd dood, dan gaat er geen alarm af (stil uitschakelen).
@export var hit_alarm_delay: float = 1.5

## Heeft deze vijand de speler opgemerkt (zelf gezien, of via het alarm)?
var alerted: bool = false
## Alarm vergeten (Daan, 6 dec): zolang een gealarmeerde unit de speler niet ziet (en niemand hem een
## nieuwe plek doorgeeft), loopt deze teller op. Bij world/alarm_forget_time (standaard 20 s) is het
## alarm weg en gaat hij terug naar zijn gewone gedrag.
const DEFAULT_ALARM_FORGET := 20.0
var _unseen: float = 0.0
## Flashbang (SingleUseItems): zolang dit > 0 is, ziet deze unit de speler niet.
var _blind_left: float = 0.0
## Liefdesdrankje (Daan, 6 dec): deze vijand helpt de speler tot hij dood is (zie charm()).
var _charmed: bool = false
const CHARM_FOLLOW_DISTANCE := 220.0

## Ongeveer hoe groot de vijand is, voor de kamergrenzen. Groeit mee met base_size.
var body_radius: float = 30.0

const SIGHT_CHECK_SECONDS := 0.2
## Tweede wapen: gebruiken binnen dit deel van zijn eigen bereik.
const CLOSE_WEAPON_SHARE := 0.9
## Waar een zwervende vijand naartoe mag: de kamer, met een rand van WANDER_MARGIN pixels.
const WANDER_MARGIN := 100.0

var _sight_timer: float = 0.0
## Formaties (Daan, 6 dec (11): geen kluitjes, iets slimmer). Twee eenvoudige regels:
##  1. Afstand houden: units van dezelfde factie binnen world/formation_spacing duwen elkaar zachtjes
##     opzij (_separation, elke SIGHT_CHECK_SECONDS opnieuw uitgerekend, niet elk frame).
##  2. Uitwaaieren: wie op een doel of spoor afgaat, mikt op een vaste plek naast het doel
##     (_formation_side × world/formation_spread, haaks op de vliegrichting). Zo komen ze in een
##     brede linie aan in plaats van in één rij. Dichtbij het doel valt dat weg (FORMATION_CLOSE).
## Nog geen kolommen in de sheet: standaarden hieronder (keuze Claude, nog bekijken).
const DEFAULT_FORMATION_SPACING := 90.0
const DEFAULT_FORMATION_SPREAD := 160.0
const FORMATION_PUSH := 0.6
const FORMATION_CLOSE := 260.0
var _separation: Vector2 = Vector2.ZERO
var _swarm_sound: bool = false
## Hooguit zoveel zoemende spores tegelijk (anders wordt het een brij).
const MAX_SWARM_SOUNDS := 3
var _formation_side: float = 0.0
## Loopt af na een treffer; bij 0 slaat de vijand alarm. -1 = er loopt niets.
var _hit_alarm_timer: float = -1.0
## Seconden tot het alarm van een andere vijand binnenkomt (communicatievertraging). -1 = niets onderweg.
var _pending_alarm: float = -1.0
var _wander_target: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0
var _investigating: bool = false
var _investigate_target: Vector2 = Vector2.ZERO
var _exploding: bool = false
# Doel van een ANDERE factie (unit of gebouw) waar deze vijand nu op aanvalt, of null = de speler.
# Gekozen door TargetPicker (zwakte in bereik), elke zoekronde opnieuw. Niet bewaard.
var _unit_target: Node2D = null
# Seconden tot deze vijand weer contactschade mag doen aan een unit van een andere factie.
var _contact_left: float = 0.0
# Terugstoot die nog doorwerkt (zie apply_knockback).
var _knockback: Vector2 = Vector2.ZERO
# Voor F1 "AI-labels": wat de vijand deze frame doet, en het label zelf.
var _ai_state: String = ""
var _ai_label: Label = null
# Iets speling bij "aanraken" van een andere unit (pixels), zodat duwen ook telt.
const CONTACT_SLACK := 6.0
# Jagers (behavior_searching "hunt") jagen alleen op de speler als ze hem zien (kijkafstand + zicht).
# Ziet een unit de speler, dan hoort de rest van zijn factie de plek, na de communicatievertraging,
# en wie niet in gevecht is gaat die kant op.
var _player_in_sight: bool = false
# Communicatie (Daan, 26 nov): berichten van de eigen factie komen na de communicatievertraging binnen.
# Meerdere berichten: eerst naar de dichtstbijzijnde.
#   _leads          plekken waar de speler gezien is (Vector2), hooguit MAX_LEADS
#   _told_targets   units/gebouwen van andere facties die een factiegenoot zag (bijv. scout -> spores)
#   _pending        berichten die nog onderweg zijn: [seconden_over, plek of node]
var _leads: Array[Vector2] = []
var _told_targets: Array = []
var _pending: Array = []
var _share_left: float = 0.0
var _share_unit_left: float = 0.0
const MAX_LEADS := 4
const MAX_PENDING := 8
# Veiligheidsgrenzen voor een momentopname uit een save (geen gameplaywaarden).
const SNAPSHOT_MAX_SPEED := 5000.0
const SNAPSHOT_MAX_TIMER := 600.0
# Hoe vaak een unit die de speler ziet de plek doorgeeft (seconden). Alleen om rekenwerk te sparen.
const SHARE_INTERVAL := 1.0
# Dichter dan dit bij de laatst bekende plek: aangekomen, de speler is er niet meer.
const LAST_SEEN_REACHED := 40.0
# De hoeveelste unit van een eeuwige fabriek (-1 = geen eeuwige fabriek). Zet de fabriek.
var factory_order: int = -1
## De fabriek waar deze unit vandaan komt (Vector2.INF = geen). Zonder iets te doen blijft hij in de
## buurt hangen en verdedigt hij die (Daan, 28 nov). Hersenloze units (kamikaze, zoals spores) niet.
## SSOT world: factory_guard_radius (pixels rond de fabriek).
var home_position: Vector2 = Vector2.INF
# Welke factie deze vijand het laatst raakte ("" = de speler of iets neutraals). Voor de loot.
var _last_hit_by: String = ""
var _loot_factor: float = 1.0

# --- WAPEN (commando's, zie EnemyGun) ---
## Het wapen van deze vijand (entry_id uit de SSOT). Leeg = geen wapen.
var weapon_id: String = ""
## Rang van een commando (EnemyRank, Daan 5 dec): 0 = gewoon, 1-3 chevrons, 4 = elite. -1 = nog niet gekozen.
var rank: int = -1
var _rank_badge: RankBadge = null
var _weapon: SsotWeapon = null
## Tweede wapen voor dichtbij (weapon_close), of null.
var _close_weapon: SsotWeapon = null
var _fire_cooldown: float = 0.0
var _weapon_label: Label = null

# --- TERUGTREKKEN EN ESCORTE MAKEN (Daan, 6 dec: Vanguard-scout) ---
# Een unit met behavior_escort_unit (bijv. de organic heavy = scout, met "light" = spores) houdt zijn
# escorte in de gaten. Zijn er geen escorte-units meer in de buurt, dan trekt hij terug: weg van het
# gevaar en richting een eigen fabriek. Na even rust maakt hij langzaam nieuwe escorte (1 per
# behavior_escort_spawn_interval seconden). Bij behavior_escort_min escorte doet hij weer gewoon.
# SSoT (factie-, type- of eigen vijand-rij; leeg = standaard):
#   behavior_escort_unit            unit-type van de escorte (leeg = uit; voorlopig standaard "light"
#                                   voor de organic heavy, tot de kolom in de sheet staat)
#   behavior_escort_radius          zo dichtbij telt een escorte-unit mee (450)
#   behavior_escort_min             zoveel escorte = weer normaal gedrag (2)
#   behavior_escort_rest            seconden rust (niet geraakt, speler niet dichtbij) voor het maken begint (3)
#   behavior_escort_spawn_interval  seconden per nieuwe escorte-unit (8)
const UNIT_SCENE := "res://Entities/Objects/test_body.tscn"
const ESCORT_CHECK_SECONDS := 0.5
## Zo dicht bij de eigen fabriek is hij "thuis" en blijft hij staan (pixels; gedrag, geen balans).
const ESCORT_HOME_REACHED := 160.0
var _escort_unit: String = ""
var _escort_radius: float = 450.0
var _escort_min: int = 2
var _escort_rest_needed: float = 3.0
var _escort_interval: float = 8.0
var _escort_count: int = 99
var _escort_check_left: float = 0.0
var _retreating: bool = false
var _escort_rest: float = 0.0
var _escort_spawn_left: float = 0.0
var _since_hit: float = 999.0
var _escort_dangers: Array = []
var _escort_home: Node2D = null

# Levens van de oude testvijanden zonder factie (test_body_type 1 en 2, uit de oude Master-CSV).
const LEGACY_TEST_HEALTH := {1: 50, 2: 80}


func _ready() -> void:
	# Bovenaanzicht: "floating". In de standaardstand (grounded, voor platformspellen) ziet Godot wat
	# eronder zit als vloer en neemt hij de snelheid van die "vloer" over, waardoor units naar beneden
	# schoten (Daan, 26 nov). Zo is er geen boven/onder meer.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_formation_side = randf_range(-1.0, 1.0)
	AccessMarks.attach(self)  # factieletters bij kleurenblind-stand (ronde 32; tekent niets als die uit staat)
	collision_mask |= 2  # ook tegen asteroïden en kometen (laag 2) botsen
	add_to_group("targets")
	add_to_group("enemies")
	if not passive:
		add_to_group("saveable")  # deze vijand wil onthouden worden (zie game_room.gd)
	
	# Eigen sprite per factie/type (SSOT: animation_idle), vóór het passend maken van de hitbox.
	_apply_unit_sprite()
	# Uitgerekende schaduw (DropShadow, world/shadow_*). Heavies zweven wat hoger.
	DropShadow.attach(self, 1.3 if unit_type == "heavy" else 1.0)
	# Rondkijken verspreid over de frames: niet alle units tegelijk op hetzelfde frame (framerate).
	_sight_timer = randf() * SIGHT_CHECK_SECONDS
	# Hitboxen passend bij de sprite (vóór de grootte uit de SSOT); body_radius volgt mee.
	var fitted: float = SpriteFit.fit(self)
	if fitted > 0.0:
		body_radius = fitted
	
	# 1. DATA LADEN UIT DE SINGLE SOURCE OF TRUTH (SSoT) CSV
	_load_stats()
	
	# Geen voorkant: begin in een willekeurige stand en kies een eigen draaisnelheid.
	if not faces_player:
		global_rotation = randf() * TAU
		spin = randf_range(tumble_speed_min, tumble_speed_max) * (1.0 if randf() < 0.5 else -1.0)
	
	# 2. SSoT GEBOORTE-CHECK (Voorkomt herrijzenis uit de dood)
	# Onzichtbaar tot we weten of dit object deze run al kapot is (anders zie je hem even flitsen).
	if passive:
		return  # testvijand: niets terugzetten of onthouden
	visible = false
	await get_tree().process_frame
	
	if RunState.is_dead(LevelManager.current_layer, LevelManager.current_room_index, name):
		queue_free()
		return
	visible = true
	
	# Was deze vijand er al toen je de kamer verliet? Zet dan zijn HP en zijn plek terug.
	var saved: Dictionary = RunState.get_saved_unit(LevelManager.current_layer, LevelManager.current_room_index, name)
	if not saved.is_empty():
		apply_run_state(saved)
	
	# Is er in deze kamer al alarm geslagen voor mijn factie? Dan begin ik meteen in de aanval.
	if not alerted and faction != "":
		if RunState.get_room_change(LevelManager.current_layer, LevelManager.current_room_index, "alarm_" + faction, false):
			alerted = true


# Laadt de waarden van deze vijand. Wordt aangeroepen bij de geboorte, en opnieuw
# als een bewaarde vijand zijn factie en type terugkrijgt.
func _load_stats() -> void:
	if faction != "" and unit_type != "" and EnemyStats.exists(faction, unit_type):
		# NIEUW: factie × type uit de SSOT.
		max_health = int(EnemyStats.value(faction, unit_type, STAT_HEALTH, max_health))
		movement_speed = EnemyStats.value(faction, unit_type, STAT_SPEED, movement_speed)
		_apply_size(EnemyStats.value(faction, unit_type, "size", 1.0))
		rotation_speed = maxf(0.0, EnemyStats.value(faction, unit_type, "rotation_speed", rotation_speed))
		acceleration = maxf(0.0, EnemyStats.value(faction, unit_type, "acceleration", acceleration))
		friction = maxf(0.0, EnemyStats.value(faction, unit_type, "friction", friction))
		if shield == null:
			shield = EnemyShield.create(self, faction, unit_type, body_radius + 8.0)
	else:
		# Geen factie of type ingevuld: een oude testvijand. De waarden kwamen vroeger uit de
		# oude Master-CSV (enemy_test_1 en _2); die zijn hier overgenomen tot alles een factie heeft.
		max_health = LEGACY_TEST_HEALTH.get(test_body_type, 50)
	
	# Heeft deze vijand een voorkant? Uit de SSOT (kolom behavior_faces_player, op de rij van de
	# factie of een eigen vijand-rij). 1 = ja, 0 = nee (tolt rond). Leeg = het vinkje in de Inspector telt.
	if faction != "":
		var faces: String = EnemyStats.text(faction, unit_type, "behavior_faces_player", "")
		if faces != "":
			var value: String = faces.replace(",", ".")
			if value.is_valid_float():
				faces_player = value.to_float() != 0.0
			else:
				faces_player = value.to_lower() in ["true", "waar", "ja", "yes"]
	
	_load_behavior()
	_load_weapon()
	# Wie een wapen draagt (commando) mikt altijd: neus naar zijn doel, ook als zijn factie geen
	# voorkant heeft en de rest rondtolt (Daan, 6 dec: Vanguard-commando bleef rondjes draaien).
	if _weapon != null and not faces_player:
		faces_player = true
		spin = 0.0
	
	# De kleur van de factie over de hele vijand. De witte flits bij een treffer zit op de
	# sprite zelf, dus die blijft gewoon werken.
	if faction != "":
		modulate = EnemyStats.color(faction)
	
	current_health = max_health


# Leest het gedrag uit de SSOT: eerst een eigen vijand-rij (enemy_a_light), dan de factie, dan het type.
# Staat er niets, dan blijft het standaardgedrag: meteen op de speler af.
func _load_behavior() -> void:
	if faction == "":
		return
	var searching: String = EnemyStats.text(faction, unit_type, "behavior_searching", "").to_lower()
	if searching in ["hunt", "wander", "patrol"]:  # patrol = rondjes om de eigen fabriek (7 dec)
		behavior_searching = searching
	var agro: String = EnemyStats.text(faction, unit_type, "behavior_agro", "").to_lower()
	if agro in ["chase", "kamikaze", "keep_distance", "orbit", "skittish"]:
		behavior_agro = agro
	scan_radius = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_scan_radius", 0.0))
	# Ronde 39 (Daan: railgun-units schoten over de halve kamer): factie-units zien minder ver
	# (enemy_behavior_settings sight_factor, keuze Claude 0.75). Wilde aliens niet.
	if faction != "" and faction != TargetPicker.WILD_FACTION:
		scan_radius *= clampf(EnemyGun.behavior("sight_factor"), 0.1, 2.0)
	explosion_damage = EnemyStats.value(faction, unit_type, "explosion_damage", explosion_damage)
	explosion_radius = EnemyStats.value(faction, unit_type, "explosion_radius", explosion_radius)
	# Gedrag-getallen uit de SSOT (type-rij, met _modifier van type en factie). Leeg = de Inspector-waarde.
	wander_speed_factor = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_wander_speed", wander_speed_factor))
	investigate_speed_factor = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_investigate_speed", investigate_speed_factor))
	keep_distance_factor = clampf(EnemyStats.value(faction, unit_type, "behavior_keep_distance", keep_distance_factor), 0.0, 1.0)
	kamikaze_speed_factor = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_kamikaze_speed", kamikaze_speed_factor))
	kamikaze_trigger_distance = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_kamikaze_trigger", kamikaze_trigger_distance))
	kamikaze_loot_factor = clampf(EnemyStats.value(faction, unit_type, "behavior_kamikaze_loot", kamikaze_loot_factor), 0.0, 1.0)
	hit_alarm_delay = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_alarm_delay", hit_alarm_delay))
	var escort_default: String = "light" if faction == "a" and unit_type == "heavy" else ""
	_escort_unit = EnemyStats.text(faction, unit_type, "behavior_escort_unit", escort_default).strip_edges().to_lower()
	if not _escort_unit.is_valid_identifier() or _escort_unit == unit_type:
		_escort_unit = ""
	_escort_radius = clampf(EnemyStats.value(faction, unit_type, "behavior_escort_radius", 450.0), 50.0, 3000.0)
	_escort_min = clampi(roundi(EnemyStats.value(faction, unit_type, "behavior_escort_min", 2.0)), 1, 10)
	_escort_rest_needed = clampf(EnemyStats.value(faction, unit_type, "behavior_escort_rest", 3.0), 0.0, 120.0)
	_escort_interval = clampf(EnemyStats.value(faction, unit_type, "behavior_escort_spawn_interval", 8.0), 1.0, 600.0)
	_escort_spawn_left = _escort_interval
	# Een unit met escorte (Vanguard-scout, alien-koningin) is een "leider": schuwe dieren eromheen worden dapper.
	if _escort_unit != "":
		add_to_group("escort_leaders")
	_cornered_distance = clampf(EnemyStats.value(faction, unit_type, "behavior_cornered_distance", _cornered_distance), 0.0, 2000.0)
	tumble_speed_min = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_tumble_min", tumble_speed_min))
	tumble_speed_max = maxf(tumble_speed_min, EnemyStats.value(faction, unit_type, "behavior_tumble_max", tumble_speed_max))
	hit_spin_kick = maxf(0.0, EnemyStats.value(faction, unit_type, "behavior_hit_spin", hit_spin_kick))
	if not faces_player:
		spin = randf_range(tumble_speed_min, tumble_speed_max) * (1.0 if spin >= 0.0 else -1.0)


# Geeft dit type een wapen uit de pool van de factie (SSOT: uses_weapon, weapon_pool).
# Heeft hij er al een (teruggezet uit de save), dan blijft dat wapen.
func _load_weapon() -> void:
	if weapon_id == "" and EnemyGun.uses_weapon(faction, unit_type):
		weapon_id = EnemyGun.pick_weapon(faction, unit_type)
	# Ronde 44 (Daan 19 dec): chevrons (rang) alleen bij commando's (unit_type medium), niet bij een gewone
	# unit die toevallig ook een wapen heeft (zoals Apex-grunts met orb bombs).
	if weapon_id != "" and rank < 0:
		rank = EnemyRank.roll() if EnemyRank.can_have_rank(unit_type) else 0
	elif rank > 0 and not EnemyRank.can_have_rank(unit_type):
		rank = 0  # oude save: gewone unit met een rang
	_weapon = SsotWeapon.from_ssot(weapon_id, false, EnemyRank.bonuses(weapon_id, rank)) if weapon_id != "" else null
	# Tweede wapen voor dichtbij (idee Daan uit de gedragstabel, gebouwd 7 dec; kolom weapon_close op de vijand-, factie- of
	# typerij, bijv. Apex-heavy: raketwerper ver weg, gatling dichtbij). Leeg = alleen het hoofdwapen.
	var close_id: String = EnemyStats.text(stat_faction, unit_type, "weapon_close", "").strip_edges()
	_close_weapon = SsotWeapon.from_ssot(close_id, false, {}) if _weapon != null and close_id != "" and Ssot.has_row(close_id) else null
	EnemyGun.apply_faction_factors(_weapon, stat_faction, unit_type)
	EnemyGun.apply_faction_factors(_close_weapon, stat_faction, unit_type)
	_update_rank_badge()
	if weapon_id == "":
		return
	# Met een wapen blaas je jezelf niet op: een gewapende vijand van een kamikaze-factie
	# (bijvoorbeeld een Organic-commando) houdt afstand en schiet.
	if behavior_agro == "kamikaze":
		behavior_agro = "keep_distance"
	# Klein naambordje met het wapen, alleen in de testkamer (in het gewone spel niet in beeld).
	if _weapon_label == null and LevelManager.in_test_room:
		_weapon_label = Label.new()
		_weapon_label.position = Vector2(-60, -body_radius - 30)
		_weapon_label.size = Vector2(120, 20)
		_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_weapon_label.add_theme_font_size_override("font_size", GameSettings.font_px(12))
		# Los van de draaiing van de vijand (anders draait de tekst mee); positie in _process.
		_weapon_label.top_level = true
		add_child(_weapon_label)
		GameCamera.fit_world_label(_weapon_label)
	if _weapon_label != null:
		_weapon_label.text = Ssot.get_text(weapon_id, "ingame_name", weapon_id) + ("" if rank <= 0 else " (" + EnemyRank.label(rank) + ")")


# Chevrons boven een commando met een rang (weg als hij geen wapen of rang heeft).
func _update_rank_badge() -> void:
	var has_rank: bool = weapon_id != "" and rank > 0
	if not has_rank:
		if _rank_badge != null:
			_rank_badge.queue_free()
			_rank_badge = null
		return
	if _rank_badge == null:
		_rank_badge = RankBadge.new()
		add_child(_rank_badge)
	_rank_badge.rank = rank
	_rank_badge.offset_y = body_radius


# Schiet op het doel (de speler of een unit van een andere factie) als hij een wapen heeft,
# het doel ziet en het binnen bereik is.
## Markering (Daan, 12 dec): ziet een unit met ogen de speler, dan is de speler "gemarkeerd" voor die
## factie. Zolang de markering vers is, vliegen de blinde spores van die factie recht op de speler af.
## world/enemy_behavior_settings mark_forget seconden nadat niemand van de factie je nog ziet, vergeten ze je (keuze
## Claude: 3). Per factie: tijdstip (msec) van de laatste keer gezien. Static = gedeeld door alle units.
static var _marks: Dictionary = {}


static func is_marked(for_faction: String) -> bool:
	if EnemyGun.tower_marked(for_faction):
		return true  # ronde 38: een Vanguard-toren ziet je
	if not _marks.has(for_faction):
		return false
	var forget_ms: float = clampf(EnemyGun.behavior("mark_forget"), 0.5, 60.0) * 1000.0
	return Time.get_ticks_msec() - int(_marks[for_faction]) <= forget_ms


## Magazijn van deze vijand: schoten per wapen-id sinds het laatste herladen, en herlaadtijd die nog loopt.
var _gun_shots: Dictionary = {}
var _gun_reload: float = 0.0


func _try_shoot(target: Node2D, distance: float, delta: float) -> void:
	if _weapon == null:
		return
	_fire_cooldown -= delta
	# Dichtbij het tweede wapen (als de unit er een heeft), anders het hoofdwapen.
	var gun: SsotWeapon = _weapon
	if _close_weapon != null and distance <= _close_weapon.weapon_range * CLOSE_WEAPON_SHARE:
		gun = _close_weapon
	if _gun_reload > 0.0:
		_gun_reload -= delta
		return
	if distance <= gun.weapon_range * EnemyGun.fire_reach():
		_combat_target = target  # kou-units cirkelen hierom en bouwen ijs (Daan 13 dec)
		_combat_left = COMBAT_MEMORY
	if _fire_cooldown > 0.0 or distance > gun.weapon_range * EnemyGun.fire_reach() or not _can_shoot_at(target):
		return
	# Ronde 39: niet verder schieten dan je kunt zien (shoot_sight × kijkafstand). Blinde units (0) niet beperkt.
	if scan_radius > 0.0 and distance > scan_radius * clampf(EnemyGun.behavior("shoot_sight"), 0.1, 5.0):
		return
	# Front-regel (Daan 12 dec): een vijandelijke fabriek kennen ze wel (ze vliegen erheen), maar ze
	# vallen hem pas aan als ze hem zelf zien (binnen hun kijkafstand).
	if target.is_in_group("factories") and scan_radius > 0.0 and distance > scan_radius:
		return
	# Alleen naar voren schieten (Daan, 12 dec): eerst de neus naar het doel draaien.
	# Uitzondering (Daan 13 dec): kou-units cirkelen om hun doel en mogen dus zijwaarts schieten.
	if faces_player and _move_style != "cold" and not EnemyGun.in_fire_cone(global_rotation, target.global_position - global_position):
		return
	# Bom of raket: friendly fire telt mee. Te veel eigen units bij het doel? Even wachten.
	if gun.explosion_radius > 0.0 and gun.explosion_damage > 0.0 \
			and not TargetPicker.aoe_ok(self, faction, target.global_position, gun.explosion_radius,
					gun.explosion_damage, gun.damage_type):
		_fire_cooldown = SIGHT_CHECK_SECONDS
		return
	_fire_cooldown = EnemyGun.fire_interval(gun, stat_faction, unit_type)
	EnemyGun.fire(self, gun, target.global_position, body_radius + 8.0)
	# Magazijn (Daan, 12 dec): ook vijanden moeten herladen. Hun magazijn en herlaadtijd komen van het
	# wapen, keer weapon_clip_factor en weapon_reload_factor van de unit (tabblad Units).
	var clip: int = EnemyGun.clip_size(gun, stat_faction, unit_type)
	if clip > 0:
		var used: int = int(_gun_shots.get(gun.id, 0)) + 1
		if used >= clip:
			_gun_shots.erase(gun.id)
			_gun_reload = EnemyGun.reload_time(gun, stat_faction, unit_type)
		else:
			_gun_shots[gun.id] = used


# --- VALSE VLAG (ronde 45, goedgekeurd door Daan 15 dec; ronde 46 een effect van de speler, FalseFlag) ---
# Geraakt terwijl de speler onder een valse vlag vaart (FalseFlag.on_player_hit): het doel geeft de factie van
# de vermomming de schuld (blame_faction: de dichtstbijzijnde unit of het gebouw daarvan) en laat de speler
# blame seconden met rust. Geen unit van die factie (of die is geen vijand): de dichtstbijzijnde andere
# vijandige factie; ook niets: search seconden zoeken op een verkeerde plek. Daarna immune seconden bestand
# tegen de truc en fury seconden feller op de speler (alles fury_factor sneller, en hij weet dat jij het was).
# Hybrides geven geen factie uit hun eigen driehoek de schuld; commando's (medium) trappen er pas op
# mijlpaal 100 in (settings "commandos").
# Verandert niets aan fronten, HQ's of kamerbezit (alleen het doel van deze ene unit).
# Ontwikkelaarsnotities: niet bewaard (een paar seconden); zoeken via SpatialGrid binnen FLAG_RADIUS.
const FLAG_RADIUS := 2500.0
## Gestolen kleuren: zolang een vijand van je vermomming je ziet, blijft hij zo lang feller (ververst).
const HATE_FURY_SECONDS := 1.0
const FLAG_WRONG_SPOT := 600.0
var _flag_left: float = 0.0
var _flag_immune_left: float = 0.0
var _fury_left: float = 0.0
var _fury_factor: float = 1.0
var _flag_target: Node2D = null
var _flag_settings: Dictionary = {}


func false_flag(settings: Dictionary) -> bool:
	if passive or _charmed or current_health <= 0 or faction == "" or _flag_left > 0.0 or _flag_immune_left > 0.0:
		return false
	if unit_type == "medium" and settings.get("commandos", false) != true:
		return false
	_flag_settings = settings
	_flag_target = _blame_target(str(settings.get("blame_faction", "")))
	if _flag_target == null:
		_flag_target = _blame_target("")
	_leads.clear()
	_player_in_sight = false
	if _flag_target != null:
		_flag_left = float(settings.get("blame", 5.0))
		_broadcast(_flag_target)  # de eigen factie hoort wie "het" was
	else:
		_flag_left = float(settings.get("search", 4.0))
		var away: Vector2 = Vector2.RIGHT.rotated(randf() * TAU)
		var player: Node2D = Game.active_player
		if is_instance_valid(player):
			away = (global_position - player.global_position).normalized().rotated(randf_range(-1.0, 1.0))
		go_look_at(global_position + away * FLAG_WRONG_SPOT)
	FloatNote.spawn(get_parent(), global_position, "?!")
	Sfx.play("false_flag", global_position)  # placeholder (Karel)
	PlayLog.note_event("valse vlag: %s geeft %s de schuld" % [_kind_of_self(), "?" if _flag_target == null else str(_flag_target.get("faction"))])
	return true


func _kind_of_self() -> String:
	return "%s_%s" % [faction, unit_type]


## De dichtstbijzijnde unit of het dichtstbijzijnde gebouw van een vijandige factie (niet de speler, geen
## lokdoel). Een hybride geeft geen factie uit zijn eigen driehoek de schuld.
## only_faction: alleen units/gebouwen van deze factie (de vermomming van de speler); "" = elke vijandige.
func _blame_target(only_faction: String) -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	var my_triangle: int = DamageCalc._triangle_of_letter(faction.left(1))
	var hybrid: bool = DamageCalc.is_hybrid(faction)
	for node in SpatialGrid.near_groups(get_tree(), ["targets"], global_position, FLAG_RADIUS):
		if node == self or not node is Node2D or not TargetPicker.is_hostile_to(faction, node):
			continue
		var theirs: String = str(node.get("faction"))
		if theirs == Decoy.ALLY_SIDE or theirs == TargetPicker.WILD_FACTION:
			continue
		if only_faction != "" and theirs != only_faction:
			continue
		if hybrid and DamageCalc._triangle_of_letter(theirs.left(1)) == my_triangle:
			continue
		var d: float = global_position.distance_squared_to((node as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _update_false_flag(delta: float) -> void:
	_flag_immune_left = maxf(0.0, _flag_immune_left - delta)
	_fury_left = maxf(0.0, _fury_left - delta)
	if _flag_left <= 0.0:
		return
	_flag_left -= delta
	if _flag_left > 0.0:
		return
	# Voorbij: bestand tegen de truc, en feller op de speler (hij weet nu wie het was).
	_flag_target = null
	_flag_immune_left = float(_flag_settings.get("immune", 12.0))
	_fury_left = float(_flag_settings.get("fury", 8.0))
	_fury_factor = float(_flag_settings.get("fury_factor", 1.3))
	var player: Node2D = Game.active_player
	if is_instance_valid(player):
		alerted = true
		_unseen = 0.0
		_leads = [_reachable(player.global_position)]


# Jaagt deze vijand nu op de speler? Jagers alleen als ze hem zien; de rest na het alarm.
func _chases_player() -> bool:
	if _flag_left > 0.0:
		return false  # valse vlag: denkt dat iemand anders het was
	if FalseFlag.ignored_by(faction) and _fury_left <= 0.0:
		return false  # Gestolen kleuren (mijlpaal 75): de speler lijkt een van ons
	if _charmed or _lure_active():
		return false  # verliefd, of er ligt een lokdoel: de speler is even vergeten
	# Sluier (Daan, 6 dec): ook een gealarmeerde vijand weet dan niet waar je bent; hij gaat alleen
	# nog naar de plekken waar je het laatst gezien bent (_leads).
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.has_method("is_hidden_from") and player.is_hidden_from(global_position):
		return false
	# 6 dec (11, Daan): alarm betekent niet meer dat ze weten waar je bent. Op de speler af vliegen
	# doen ze alleen als ze hem zelf zien. Anders gaan ze naar de plekken waar hij gezien is (_leads,
	# zelf gezien of doorgekregen van scouts en torens) en daarna zoeken (zwerven). Blinde units
	# (spores) zien zelf niets: die volgen alleen wat hun factie doorgeeft.
	if behavior_searching == "hunt" or alerted:
		return _player_in_sight
	return false


# Deze vijand ziet de speler: onthouden en (hooguit eens per SHARE_INTERVAL) doorgeven aan de eigen
# factie, met de communicatievertraging (alarm_communication_delay; alarm_instant_from = meteen).
func _remember_player(pos: Vector2) -> void:
	_unseen = 0.0
	if scan_radius > 0.0:
		_marks[faction] = Time.get_ticks_msec()  # gemarkeerd: de spores van deze factie weten waar je bent
	_leads = [_reachable(pos)]  # zelf gezien: dit is de nieuwste en beste plek
	_share_left -= SIGHT_CHECK_SECONDS
	if _share_left > 0.0:
		return
	_share_left = SHARE_INTERVAL
	_broadcast(pos)


# Stuurt een bericht (plek van de speler, of een vijandige unit) naar de eigen factie in deze kamer.
func _broadcast(message: Variant) -> void:
	if faction == "":
		return
	EnemySpawner.signal_activity(faction)  # er gebeurt iets: fabrieken van mijn factie even sneller
	var delay: float = maxf(0.0, Ssot.get_number("world", "alarm_communication_delay", 2.0))
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not other.has_method("hear_message") or not "faction" in other or other.faction != faction:
			continue
		var instant: bool = other.has_method("hears_alarm_instantly_from") and other.hears_alarm_instantly_from(unit_type)
		other.hear_message(message, 0.0 if instant else delay)


## Bericht van een factiegenoot: een Vector2 = daar is de speler gezien; een node = die vijandige unit
## of dat gebouw is gezien. Komt na 'delay' seconden binnen.
func hear_message(message: Variant, delay: float) -> void:
	if passive or current_health <= 0 or ElementStatus.shock_active(self):
		return
	if not (message is Vector2 or (message is Node2D and is_instance_valid(message))):
		return
	if delay <= 0.0:
		_receive(message)
		return
	if _pending.size() >= MAX_PENDING:
		_pending.pop_front()  # het oudste bericht valt weg
	_pending.append([delay, message])


func _tick_messages(delta: float) -> void:
	var still: Array = []
	for entry in _pending:
		entry[0] -= delta
		if entry[0] <= 0.0:
			_receive(entry[1])
		else:
			still.append(entry)
	_pending = still


# Een bericht is binnen. Wie in gevecht is met een andere factie, negeert berichten over de speler.
func _receive(message: Variant) -> void:
	if message is Vector2:
		_unseen = 0.0  # een factiegenoot zag de speler net: alarm blijft
		if is_instance_valid(_unit_target):
			return
		for lead in _leads:
			if lead.distance_to(message) < LAST_SEEN_REACHED * 2.0:
				return  # al bekend
		if _leads.size() >= MAX_LEADS:
			_leads.remove_at(0)
		_leads.append(_reachable(message))
	elif is_instance_valid(message) and TargetPicker.is_hostile_to(faction, message) and not _told_targets.has(message):
		if _told_targets.size() >= MAX_LEADS:
			_told_targets.remove_at(0)
		_told_targets.append(message)


# Een plek waar deze vijand echt kan komen (binnen het zwerfgebied). Een spoor vlak bij de rand
# (de speler verliet de kamer daar) bleef anders onbereikbaar: de vijand drukte dan eindeloos tegen de
# wand ("vallende" units, Daan 26 nov).
static func _reachable(pos: Vector2) -> Vector2:
	var area: Rect2 = _wander_area()
	return Vector2(clampf(pos.x, area.position.x, area.end.x), clampf(pos.y, area.position.y, area.end.y))


# De dichtstbijzijnde plek waar de speler gezien is (index in _leads), of -1.
func _nearest_lead() -> int:
	var best: int = -1
	var best_d: float = INF
	for k in _leads.size():
		var d: float = global_position.distance_squared_to(_leads[k])
		if d < best_d:
			best_d = d
			best = k
	return best


# De dichtstbijzijnde nog levende vijand die een factiegenoot doorgaf, of null.
func _nearest_hostile_factory() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for node in get_tree().get_nodes_in_group("factories"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not node is EnemySpawner:
			continue
		if node.is_destroyed or not TargetPicker.is_hostile_to(faction, node):
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _nearest_told_target() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	var alive: Array = []
	for node in _told_targets:
		# Een doorgegeven doel kan intussen kapot zijn: eerst controleren, dan pas doorgeven
		# (een vrijgegeven object in een getypeerde parameter laat Godot crashen).
		if not is_instance_valid(node) or not TargetPicker.is_hostile_to(faction, node):
			continue
		alive.append(node)
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	_told_targets = alive
	return best


# Kamikaze: alleen ontploffen als het de moeite is (friendly fire, zie TargetPicker.aoe_ok).
# Kamikaze: bij aanraking van de speler of een vijand ALTIJD meteen ontploffen (Daan, 26 nov).
# De friendly-fire-afweging (TargetPicker.aoe_ok) geldt alleen voor bommen en raketten.
func _try_explode() -> bool:
	_explode()
	return true


## De speler raakt deze vijand aan. Een kamikaze ontploft dan meteen (zonder eerst te botsen).
## Geeft true terug als hij ontploft is; dan doet de speler geen ramschade of terugstoot.
func explode_on_contact() -> bool:
	if behavior_agro != "kamikaze" or _exploding or current_health <= 0 or passive:
		return false
	_explode()
	return true


# Kiest of deze vijand een unit/gebouw van een andere factie aanvalt (_unit_target) of de speler (null).
# Volgorde (Daan, 26 nov):
#   1. Een doel van een andere factie onder target_finish_health (7%) eerst afmaken, ook vóór de speler.
#   2. De speler gaat voor, zodra deze vijand van hem weet (alarm, of hij jaagt altijd: "hunt").
#   3. Anders: TargetPicker kiest in de buurt, met wissel naar een zwakte (resistance of schild).
func _update_unit_target(player: Node2D) -> void:
	if faction == "" or passive:
		_unit_target = null
		return
	# Flitsgranaat (Daan, 6 dec): verblind = ziet ook geen andere units, en valt dus niemand aan.
	if _blind_left > 0.0:
		_unit_target = null
		return
	# Valse vlag (ronde 45): de factie die de schuld kreeg is het doel (of niemand: dan zoekt hij).
	if _flag_left > 0.0:
		_unit_target = _flag_target if is_instance_valid(_flag_target) and TargetPicker.is_hostile_to(faction, _flag_target) else null
		return
	# Lokdoel: alle vijanden (niet de verliefde) gaan op het dichtstbijzijnde lokdoel af.
	if not _charmed:
		var lure: Node2D = Decoy.nearest_lure(get_tree(), global_position)
		if lure != null:
			_unit_target = lure
			return
	if is_instance_valid(_unit_target) and TargetPicker.is_hostile_to(faction, _unit_target) \
			and TargetPicker.should_finish(_unit_target) \
			and global_position.distance_to(_unit_target.global_position) <= _fight_radius() * 1.5:
		return
	if is_instance_valid(player) and _chases_player():
		# Jaagt op de speler (Daan, 5 dec): facties werken niet samen tegen de speler. Komt er een unit
		# of gebouw van een andere factie dichterbij dan de speler (er vliegt er een tussen), dan valt hij
		# die aan. Zit de speler ertussen (dichterbij), dan blijft de speler het doel.
		var to_player: float = global_position.distance_to(player.global_position)
		var rival: Node2D = TargetPicker.pick(self, faction, _attack_damage_type(), _rival_radius())
		if rival != null and scan_radius > 0.0:
			# Zelf gezien (scout, toren ...): doorgeven aan de factie, ook tijdens de jacht op de speler.
			_share_unit_left -= SIGHT_CHECK_SECONDS
			if _share_unit_left <= 0.0:
				_share_unit_left = SHARE_INTERVAL
				_broadcast(rival)
		# Alarm geldt ook voor de vijand (Daan, 6 dec), maar een blinde unit (spore) ziet zelf niets:
		# hij valt alleen aan wat zijn factiegenoten met ogen (scouts, torens) doorgaven.
		if rival == null and alerted:
			rival = _nearest_told_target()
		if rival != null and global_position.distance_to(rival.global_position) < to_player:
			_unit_target = rival
		else:
			_unit_target = null
		return
	var seen: Node2D = TargetPicker.pick(self, faction, _attack_damage_type(), _rival_radius())
	if seen != null:
		# Zelf gezien: doorgeven aan de factie (bijv. de scout aan de spores), niet vaker dan nodig.
		_share_unit_left -= SIGHT_CHECK_SECONDS
		if seen != _unit_target or _share_unit_left <= 0.0:
			_share_unit_left = SHARE_INTERVAL
			if seen != _unit_target and scan_radius > 0.0:
				# Eigen geluid voor "vijandige factie gezien" (Daan, 6 dec (11)): anders dan het
				# alarm over de speler (scout_alarm), zodat je hoort wie er alarm slaat.
				Sfx.play("faction_alert", global_position)
			_broadcast(seen)
		_unit_target = seen
		return
	# Niets in de buurt: dan het dichtstbijzijnde doel dat een factiegenoot doorgaf.
	_unit_target = _nearest_told_target()
	# Front (Daan, 5 dec): facties weten altijd waar de fabrieken van de ander staan en vallen die aan.
	# In een kamer met maar één factie is er geen vijandige fabriek, dus dit geldt vanzelf alleen
	# aan het front. Kamikaze en units die hun fabriek verdedigen doen dit ook.
	if _unit_target == null:
		_unit_target = _nearest_hostile_factory()


# Met welk damage type valt deze vijand aan? Het wapen, of anders base_damage_type van zijn rij.
func _attack_damage_type() -> String:
	if _weapon != null:
		return DamageCalc.normalize(_weapon.damage_type)
	return DamageCalc.attack_type(self)


# Hoe ver kijkt deze vijand naar units van andere facties? Zijn kijkafstand; een blinde kamikaze
# merkt alleen wat hij bijna aanraakt (dan ontploft hij).
func _fight_radius() -> float:
	if behavior_agro == "kamikaze":
		return maxf(scan_radius, kamikaze_trigger_distance + body_radius)
	return scan_radius


# Hoe ver ziet deze vijand units en gebouwen van ANDERE facties? Zijn kijkafstand keer
# faction_sight_multiplier (SSOT world, standaard 3; Daan 4 dec 2026: zo begint het gevecht tussen
# facties meteen als de speler binnenkomt en voelt de oorlog levendiger). Op de speler blijft de
# gewone kijkafstand gelden. Een blinde kamikaze merkt nog steeds alleen wat hij bijna aanraakt.
func _rival_radius() -> float:
	if behavior_agro == "kamikaze":
		return _fight_radius()
	return scan_radius * clampf(Ssot.get_number("world", "faction_sight_multiplier", 3.0), 1.0, 10.0)


# Contactschade aan een unit van een andere factie als hij hem aanraakt (alleen zonder wapen en
# geen kamikaze), hooguit eens per contact_damage_interval seconden (SSOT world).
func _touch_unit(target: Node2D, distance: float, delta: float) -> void:
	_contact_left -= delta
	if _weapon != null or behavior_agro == "kamikaze" or _contact_left > 0.0:
		return
	if distance > body_radius + _target_radius(target) + CONTACT_SLACK or not target.has_method("take_damage"):
		return
	_contact_left = maxf(0.1, Ssot.get_number("world", "contact_damage_interval", 1.0))
	DamageCalc.mark_attacker(target, faction, PlayLog.key_of(self))
	DeathCause.note(target, DeathCause.name_of(self) + tr(" (beet)"))
	target.take_damage(DamageCalc.scaled(get_contact_damage(), DamageCalc.attack_type(self), target),
			true, (target.global_position - global_position).normalized())


# Straal van een ander doel (unit: body_radius; gebouw zonder body_radius: een ruwe schatting).
static func _target_radius(target: Node) -> float:
	if "body_radius" in target:
		return float(target.body_radius)
	return 60.0


# --- ONTHOUDEN: de drie functies voor de groep "saveable" ---

# De naam waaraan deze vijand herkend wordt binnen de kamer.
func get_run_id() -> String:
	return str(name)


# Wat deze vijand wil bewaren als je de kamer verlaat of naar het hoofdmenu gaat.
func get_run_state() -> Dictionary:
	if current_health <= 0:
		return {}  # dood: niet bewaren, de dodenlijst regelt dat
	return {
		"keep_name": true,
		"faction": faction,
		"unit_type": unit_type,
		"hp": current_health,
		"x": global_position.x,
		"y": global_position.y,
		"rot": global_rotation,
		"spin": spin,
		"alerted": alerted,
		"weapon": weapon_id,
		"rank": rank,
		"shield": shield.current if shield != null else 0.0,
		"order": factory_order,
		"home": [home_position.x, home_position.y] if home_position.is_finite() else [],
		# Momentopname (pauze/opslaan mag geen cheatknop zijn): vaart, lopende wachttijden en
		# beslissingen. Berichten over vijandige units (nodes) kunnen niet bewaard worden; die
		# komen na het laden vanzelf opnieuw binnen.
		"vx": velocity.x,
		"vy": velocity.y,
		"t_alarm": _pending_alarm,
		"t_hit": _hit_alarm_timer,
		"t_fire": _fire_cooldown,
		"t_contact": _contact_left,
		"t_sight": _sight_timer,
		"t_emp": _emp_left,  # EMP loopt door na een kamerwissel of laden (ronde 33)
		"inv": _investigating,
		"inv_x": _investigate_target.x,
		"inv_y": _investigate_target.y,
		"wan_x": _wander_target.x,
		"wan_y": _wander_target.y,
		"t_wan": _wander_timer,
		"leads": _leads.map(func(v: Vector2) -> Array: return [v.x, v.y]),
		"msgs": _pending.filter(func(e: Array) -> bool: return e[1] is Vector2).map(
				func(e: Array) -> Array: return [e[0], e[1].x, e[1].y]),
		# Konvooi (ronde 28): rol, id, uitgang, paniek en of de commando jaagt. Leeg = geen konvooi.
		"convoy": [convoy_id, convoy_role, convoy_exit.x, convoy_exit.y, _convoy_panic_left, _convoy_hunting] \
				if convoy_role != "" else [],
	}


# Zet de bewaarde gegevens terug.
func apply_run_state(data: Dictionary) -> void:
	# Konvooi terugzetten (een aangepaste save kan van alles bevatten: alles controleren).
	var saved_convoy: Variant = data.get("convoy", [])
	if saved_convoy is Array and (saved_convoy as Array).size() == 6:
		var c: Array = saved_convoy
		var exit := Vector2(SaveSystem._safe_float(c[2]), SaveSystem._safe_float(c[3]))
		if str(c[0]).length() <= 40 and str(c[1]) in Convoy.ROLES and exit.is_finite():
			setup_convoy(str(c[0]), str(c[1]), exit.clamp(Vector2.ZERO, RoomBounds.size()))
			_convoy_panic_left = clampf(SaveSystem._safe_float(c[4]), 0.0, 60.0)
			_convoy_hunting = c[5] == true
	# Eerst factie en type terug, zodat de juiste waarden (max HP, snelheid, kleur) geladen worden.
	# Het wapen eerst, zodat _load_stats() geen nieuw wapen kiest.
	rank = clampi(SaveSystem._safe_int(data.get("rank", rank)), -1, EnemyRank.MAX_RANK)
	var saved_weapon: String = str(data.get("weapon", weapon_id))
	# Alleen een wapen dat in de SSOT bestaat (een aangepaste save kan van alles bevatten).
	if saved_weapon != "" and not Ssot.has_row(saved_weapon):
		saved_weapon = ""
	if saved_weapon != weapon_id:
		weapon_id = saved_weapon
		_load_weapon()
	elif weapon_id != "":
		_load_weapon()  # zelfde wapen, maar de rang uit de save moet meetellen
	var saved_faction: String = str(data.get("faction", faction))
	var saved_type: String = str(data.get("unit_type", unit_type))
	if saved_faction != faction or saved_type != unit_type:
		faction = saved_faction
		unit_type = saved_type
		_load_stats()
		# Daan 13 dec: na terugkomen hadden Wild Aliens (F1) het plaatje van een spore, omdat het plaatje
		# al in _ready was gekozen voor de standaardfactie. Opnieuw kiezen voor de bewaarde factie/type.
		_apply_unit_sprite()
	current_health = clampi(SaveSystem._safe_int(data.get("hp", max_health)), 1, max_health)
	if shield != null:
		shield.restore(SaveSystem._safe_float(data.get("shield", shield.max_value)))
	global_position = Vector2(float(data.get("x", global_position.x)), float(data.get("y", global_position.y)))
	global_rotation = float(data.get("rot", global_rotation))
	spin = float(data.get("spin", spin))
	alerted = bool(data.get("alerted", alerted))
	factory_order = clampi(SaveSystem._safe_int(data.get("order", factory_order)), -1, 1000000)
	var home: Variant = data.get("home", [])
	if home is Array and home.size() == 2:
		home_position = _snap_point(home[0], home[1], Vector2.INF)
	_apply_snapshot(data)


# Zet de momentopname terug (zie get_run_state). Alles begrensd: een aangepaste save kan van alles
# bevatten. Ontbreekt een veld (oude save), dan blijft de standaardwaarde staan.
func _apply_snapshot(data: Dictionary) -> void:
	var v := Vector2(_snap_num(data, "vx", 0.0), _snap_num(data, "vy", 0.0))
	velocity = v.limit_length(SNAPSHOT_MAX_SPEED)
	_pending_alarm = clampf(_snap_num(data, "t_alarm", _pending_alarm), -1.0, SNAPSHOT_MAX_TIMER)
	_hit_alarm_timer = clampf(_snap_num(data, "t_hit", _hit_alarm_timer), -1.0, SNAPSHOT_MAX_TIMER)
	_fire_cooldown = clampf(_snap_num(data, "t_fire", _fire_cooldown), 0.0, SNAPSHOT_MAX_TIMER)
	_contact_left = clampf(_snap_num(data, "t_contact", _contact_left), 0.0, SNAPSHOT_MAX_TIMER)
	_sight_timer = clampf(_snap_num(data, "t_sight", _sight_timer), 0.0, SIGHT_CHECK_SECONDS)
	_emp_left = clampf(_snap_num(data, "t_emp", 0.0), 0.0, 120.0)
	_blind_left = maxf(_blind_left, _emp_left)  # EMP = ook blind, zoals in emp()
	_investigating = bool(data.get("inv", _investigating))
	_investigate_target = _snap_point(data.get("inv_x"), data.get("inv_y"), _investigate_target)
	_wander_target = _snap_point(data.get("wan_x"), data.get("wan_y"), _wander_target)
	_wander_timer = clampf(_snap_num(data, "t_wan", _wander_timer), 0.0, SNAPSHOT_MAX_TIMER)
	var leads: Variant = data.get("leads", [])
	if leads is Array:
		_leads.clear()
		for entry in leads.slice(0, MAX_LEADS):
			if entry is Array and entry.size() == 2:
				_leads.append(_reachable(_snap_point(entry[0], entry[1], global_position)))
	var msgs: Variant = data.get("msgs", [])
	if msgs is Array:
		_pending.clear()
		for entry in msgs.slice(0, MAX_PENDING):
			if entry is Array and entry.size() == 3:
				var t: float = clampf(SaveSystem._safe_float(entry[0]), 0.0, SNAPSHOT_MAX_TIMER)
				_pending.append([t, _snap_point(entry[1], entry[2], global_position)])


static func _snap_num(data: Dictionary, key: String, fallback: float) -> float:
	if not data.has(key):
		return fallback
	var n: float = SaveSystem._safe_float(data[key])
	return n if is_finite(n) else fallback


# Een punt uit de save, binnen (of vlak naast) de kamer; anders de fallback.
static func _snap_point(x: Variant, y: Variant, fallback: Vector2) -> Vector2:
	if x == null or y == null:
		return fallback
	var p := Vector2(SaveSystem._safe_float(x), SaveSystem._safe_float(y))
	var room := Rect2(Vector2(-200.0, -200.0), RoomBounds.size() + Vector2(400.0, 400.0))
	return p if p.is_finite() and room.has_point(p) else fallback


# Het naambordje van het wapen blijft recht boven de vijand hangen.
func _process(_delta: float) -> void:
	if _weapon_label != null:
		_weapon_label.global_position = global_position + Vector2(-60, -body_radius - 30)
	_update_ai_label()


# F1 "AI-labels": wat deze vijand nu doet en hoe hard hij gaat, boven zijn hoofd (alleen om te testen).
func _update_ai_label() -> void:
	if not Game.debug_ai_labels:
		if _ai_label != null:
			_ai_label.queue_free()
			_ai_label = null
		return
	if _ai_label == null:
		_ai_label = Label.new()
		_ai_label.top_level = true
		_ai_label.z_index = 100
		_ai_label.size = Vector2(220, 20)
		_ai_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ai_label.add_theme_font_size_override("font_size", GameSettings.font_px(12))
		add_child(_ai_label)
		GameCamera.fit_world_label(_ai_label)
	_ai_label.text = "%s %s | %s | v %d" % [faction, unit_type, _ai_state, roundi(velocity.length())]
	_ai_label.global_position = global_position + Vector2(-110, body_radius + 10)


# --- 3. GEDRAG EN BEWEGING (60x per seconde) ---
## move_and_slide, maar trager in een TimeField (velocity tijdelijk geschaald, daarna terug).
var _time_factor: float = 1.0

func _slide() -> void:
	if absf(_time_factor - 1.0) < 0.001:
		move_and_slide()
		return
	var saved: Vector2 = velocity
	velocity = saved * _time_factor
	move_and_slide()
	velocity = velocity / maxf(_time_factor, 0.01)


func _physics_process(delta: float) -> void:
	if _exploding:
		return
	# Tijddilatatie (7 dec): in een TimeField gaat alles van deze vijand trager (beweging, wapens, timers).
	# IJs (ElementStatus, 7 dec (16)): ook trager in alles, net als de tijdveld-factor.
	_time_factor = TimeField.factor_at(global_position) * ElementStatus.slow_factor(self)
	if _fury_left > 0.0:
		_time_factor *= _fury_factor  # valse vlag voorbij: feller (sneller in alles)
	delta *= _time_factor
	_update_false_flag(delta)
	_hit_react_left = maxf(0.0, _hit_react_left - delta)
	# Stroom: even "onreactief". Niet sturen, niet schieten, niet draaien; alleen uitglijden.
	if ElementStatus.is_stunned(self) and not passive:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		_slide()
		RoomBounds.apply(self, body_radius, true)
		return
	_blind_left = maxf(0.0, _blind_left - delta)
	_emp_left = maxf(0.0, _emp_left - delta)
	if _pending_alarm >= 0.0:
		_pending_alarm -= delta
		if _pending_alarm < 0.0 and not alerted and current_health > 0:
			on_alarm()
	if not _pending.is_empty():
		_tick_messages(delta)
	if shield != null and _emp_left <= 0.0:
		shield.update(delta)
	
	# Geen voorkant: gewoon doortollen. In de ruimte remt niets het draaien af.
	if not faces_player:
		global_rotation += spin * delta
	
	# Testvijand: niet bewegen of aanvallen, alleen uitrollen na een zetje.
	if passive:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		_slide()
		RoomBounds.apply(self, body_radius, true)
		return
	
	var player = Game.active_player
	if not is_instance_valid(player):
		# Rem rustig af tot stilstand als de speler dood of onzichtbaar is
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		_slide()
		RoomBounds.apply(self, body_radius, true)
		return
	
	# Na een treffer: even schrikken, dan pas alarm slaan.
	if _hit_alarm_timer >= 0.0:
		_hit_alarm_timer -= delta
		if _hit_alarm_timer < 0.0 and current_health > 0:
			_raise_alarm()
	
	# Rondkijken, niet elk frame (dat scheelt rekenwerk).
	_sight_timer -= delta
	if _sight_timer <= 0.0:
		_sight_timer = SIGHT_CHECK_SECONDS
		_look_around(player)
		var saw_before: bool = _player_in_sight
		_player_in_sight = (behavior_searching == "hunt" or alerted) and _can_see(player)
		# Gestolen kleuren (mijlpaal 75, Daan 19 dec): vijanden van je vermomming die je zien, vallen je feller aan.
		if _player_in_sight and FalseFlag.hated_by(faction):
			_fury_left = maxf(_fury_left, HATE_FURY_SECONDS)
			_fury_factor = maxf(_fury_factor, FalseFlag.setting("fury_factor", 1.3, 1.0, 3.0))
		# Blinde spore met een verse markering: weet precies waar je bent (behalve met een cloak).
		var marked_spore: bool = scan_radius <= 0.0 and behavior_agro == "kamikaze" and alerted and not passive
		if marked_spore and is_marked(faction) and _blind_left <= 0.0 \
				and not (player.has_method("is_hidden_from") and player.is_hidden_from(global_position)):
			_player_in_sight = true
		if _player_in_sight and not saw_before and alerted and not passive:
			Sfx.play("enemy_alert", global_position)  # een gealarmeerde vijand krijgt je (weer) in zicht
		# Spores: zoemende zwerm zodra ze achter de speler aan gaan (één keer per spore).
		if behavior_agro == "kamikaze" and not _swarm_sound and not passive and (alerted or not _leads.is_empty()) \
				and get_tree().get_nodes_in_group("swarm_sound").size() < MAX_SWARM_SOUNDS:
			_swarm_sound = true
			add_to_group("swarm_sound")
			Sfx.attach_loop("spore_swarm_loop", self)
		if _player_in_sight:
			_remember_player(player.global_position)
		elif alerted and scan_radius > 0.0:
			# Alleen units met ogen vergeten het alarm. Een blinde unit (spore) die je achterna zit
			# blijft dat doen tot hij kapot is of naar een nieuwe plek wordt geroepen (Daan, 6 dec).
			_unseen += SIGHT_CHECK_SECONDS
			if _unseen >= _forget_time():
				_forget_alarm()
		elif marked_spore and not is_marked(faction):
			# Markering verlopen (niemand van de factie ziet je nog): de spores vergeten je.
			_forget_alarm()
		elif alerted and player.has_method("is_hidden_from") and player.is_hidden_from(global_position):
			# Daan 7 dec: een blinde unit (spore) blijft je volgen tot je een cloak (Sluier) gebruikt.
			# Dan raakt hij je kwijt en zwerft hij weer rond tot het volgende alarm.
			_forget_alarm()
		_update_unit_target(player)
		_separation = _compute_separation()
		_note_seen(player)
	
	var to_player: Vector2 = player.global_position - global_position
	var distance: float = to_player.length()
	var direction: Vector2 = to_player.normalized()
	var facing: Vector2 = direction
	
	# Een kamikaze (spore) ontploft altijd als de speler hem aanraakt, ook als hij nog geen
	# alarm heeft (dan merkt hij de speler pas op het laatste moment op).
	if behavior_agro == "kamikaze" and current_health > 0 and not _charmed \
			and distance <= maxf(kamikaze_trigger_distance, body_radius + _player_radius(player) + CONTACT_SLACK):
		if _try_explode():
			return
	
	# Aanvallen op een unit of gebouw van een andere factie (zie _update_unit_target).
	var target: Node2D = player
	var fighting_unit: bool = is_instance_valid(_unit_target)
	if fighting_unit:
		target = _unit_target
		distance = global_position.distance_to(target.global_position)
		direction = (target.global_position - global_position).normalized()
		facing = direction
		if behavior_agro == "kamikaze" and distance <= maxf(kamikaze_trigger_distance, body_radius + _target_radius(target) + CONTACT_SLACK):
			if _try_explode():
				return
		_touch_unit(target, distance, delta)
	
	_ai_state = ""
	_since_hit += delta
	_regen_buff(delta)
	if _update_convoy(fighting_unit, target, distance, delta):
		facing = velocity
	elif _update_skittish(player, delta):
		facing = velocity
	elif _update_flee(player, target, delta):
		facing = velocity
	elif _update_escort(player, delta):
		facing = velocity
	elif fighting_unit or _chases_player():
		_ai_state = ("doel: " + str(target.name)) if fighting_unit else "jaagt op speler"
		match behavior_agro:
			"kamikaze":
				if distance <= kamikaze_trigger_distance and _try_explode():
					return
				_steer(direction * movement_speed * kamikaze_speed_factor, kamikaze_speed_factor, delta)
			"orbit":
				var side: Vector2 = direction.orthogonal() * _orbit_side
				var orbit_velocity: Vector2
				if _weapon != null:
					var ring: float = _weapon.weapon_range * minf(keep_distance_factor, EnemyGun.approach_share())
					var radial: float = clampf((distance - ring) / 80.0, -1.0, 1.0)
					orbit_velocity = (direction * radial + side).normalized() * movement_speed
				else:
					orbit_velocity = (direction * (1.0 - ORBIT_SPIRAL_SIDE) + side * ORBIT_SPIRAL_SIDE).normalized() * movement_speed
				_steer(orbit_velocity, 1.0, delta)
			"keep_distance":
				# Met een wapen: afstand houden binnen het bereik van dat wapen (anders schoot een
				# zuursproeier nooit: hij bleef verder weg dan zijn bereik). Zonder wapen: kijkafstand.
				var keep: float = (scan_radius if scan_radius > 0.0 else 400.0) * keep_distance_factor
				if _weapon != null and not _weapon.is_push:
					keep = minf(keep, _weapon.weapon_range * 0.85)
				elif _weapon != null:
					keep = minf(keep, _weapon.weapon_range * 0.6)
				# Ronde 37 (Maik): de bovenkant van de marge mag niet boven approach_share × bereik komen.
				var band: float = 40.0
				if _weapon != null:
					band = clampf(_weapon.weapon_range * EnemyGun.approach_share() - keep, 0.0, 40.0)
				var target_velocity: Vector2 = Vector2.ZERO
				if distance > keep + band or not _can_shoot_at(target):
					target_velocity = direction * movement_speed       # dichterbij, of terug in zicht
				elif distance < keep - 40.0:
					target_velocity = -direction * movement_speed      # te dichtbij: afstand nemen
				_steer(target_velocity, 1.0, delta)
			_:
				# Ronde 46 (Daan 19 dec): een gepantserd doel met een voorkant (Apex) is zwak aan de achterkant:
				# dan vliegen units eromheen naar achteren (_flank_point) in plaats van recht op de neus af.
				var aim: Vector2 = _formation_point(_flank_point(target)) - global_position
				_steer(aim.normalized() * movement_speed, 1.0, delta)
		if behavior_agro != "kamikaze":
			_try_shoot(target, distance, delta)
	elif _charmed:
		# Verliefd en niemand om aan te vallen: in de buurt van de speler blijven.
		var to_friend: Vector2 = player.global_position - global_position
		_ai_state = "volgt de speler"
		_steer(to_friend.normalized() * movement_speed if to_friend.length() > CHARM_FOLLOW_DISTANCE else Vector2.ZERO, 1.0, delta)
		facing = velocity
	elif not _leads.is_empty():
		# Plek waar de speler gezien is (zelf of doorgekregen): eerst de dichtstbijzijnde.
		var lead: int = _nearest_lead()
		var to_seen: Vector2 = _leads[lead] - global_position
		_ai_state = "spoor (%d)" % _leads.size()
		if to_seen.length() < LAST_SEEN_REACHED:
			_leads.remove_at(lead)
		var to_spot: Vector2 = _formation_point(_leads[lead]) - global_position if lead < _leads.size() else to_seen
		_steer(to_spot.normalized() * movement_speed, 1.0, delta)
		facing = velocity
	elif _investigating:
		# Een kogel gezien: kijken waar hij vandaan kwam.
		var to_target: Vector2 = _investigate_target - global_position
		_ai_state = "onderzoekt"
		if to_target.length() < 30.0:
			_investigating = false
		_steer(to_target.normalized() * movement_speed * investigate_speed_factor, 1.0, delta)
		facing = velocity
	else:
		_wander(delta)
		_ai_state = "zwerft"
		facing = velocity
	
	# Draai de neus van de vijand mee (alleen als hij een voorkant heeft).
	# (Een richting is lengte 1; snelheid is groter. Alleen een nulvector telt niet. Eerst stond hier
	# > 1.0, waardoor een vijand die aanviel zijn neus nooit naar het doel draaide.)
	if faces_player and facing.length_squared() > 0.0001:
		global_rotation = rotate_toward(global_rotation, facing.angle(), rotation_speed * delta)
	
	# Terugstoot (kogels, rammen) bovenop de eigen beweging, zodat de besturing hem niet meteen opeet.
	velocity += _knockback
	var pre_slide: Vector2 = velocity
	_slide()
	NeutralPopulator.push_neutrals(self, pre_slide, acceleration)
	velocity -= _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, maxf(friction, 1.0) * delta)
	# Kamikaze die toch tegen de speler of een vijand botst: meteen ontploffen.
	if behavior_agro == "kamikaze":
		for i in get_slide_collision_count():
			var other: Object = get_slide_collision(i).get_collider()
			if (other == player and not _charmed) or (other is Node and TargetPicker.is_hostile_to(faction, other)):
				_explode()
				return
	# Dezelfde bewegingsruimte als de speler (Systems/room_bounds.gd).
	RoomBounds.apply(self, body_radius, true)


## Terugtrekken en escorte maken (zie de uitleg bij _escort_unit). Geeft true als dit de beweging
## deze frame regelt; anders doet de unit gewoon wat hij altijd doet.
func _update_escort(player: Node2D, delta: float) -> bool:
	if _escort_unit == "" or faction == "" or _charmed:
		return false
	_escort_check_left -= delta
	if _escort_check_left <= 0.0:
		_escort_check_left = ESCORT_CHECK_SECONDS
		_escort_count = _count_escort()
		_escort_dangers = _find_dangers(player)
		_escort_home = _safe_factory(_escort_dangers)
		if _escort_count == 0:
			_retreating = true
		elif _escort_count >= _escort_min:
			_retreating = false
	if not _retreating:
		_escort_rest = 0.0
		return false
	# Gevaar: de speler en vijandige units dichtbij (elke ESCORT_CHECK_SECONDS opnieuw bepaald).
	# Weg van het gevaar, en naar een eigen fabriek alleen als er geen gevaar tussen of achter zit
	# (Daan, 6 dec: ligt de fabriek achter de speler of een vijand, dan niet die kant op).
	var danger_near: bool = not _escort_dangers.is_empty()
	var wanted: Vector2 = Vector2.ZERO
	var home: Node2D = _escort_home if is_instance_valid(_escort_home) else null
	if home != null and global_position.distance_to(home.global_position) > ESCORT_HOME_REACHED:
		wanted = (home.global_position - global_position).normalized()
	for danger in _escort_dangers:
		var away: Vector2 = global_position - (danger as Vector2)
		if away.length_squared() > 1.0:
			wanted += away.normalized() * 1.5
	_steer(wanted.normalized() * movement_speed if wanted != Vector2.ZERO else Vector2.ZERO, 1.0, delta)
	# Rust: niet geraakt en geen speler dichtbij. Dan langzaam escorte maken.
	if danger_near or _since_hit < _escort_rest_needed:
		_escort_rest = 0.0
	else:
		_escort_rest += delta
	if _escort_rest >= _escort_rest_needed:
		_escort_spawn_left -= delta
		if _escort_spawn_left <= 0.0:
			_escort_spawn_left = _escort_interval
			_spawn_escort()
	_ai_state = "trekt terug (%d/%d)" % [_escort_count, _escort_min]
	return true


## Ronde 36 (Daan: "de scouts volgen de player helemaal niet meer ... terugtrekken doen ze als de spores
## kapot zijn"): eerst telden alleen spores binnen behavior_escort_radius. Maar spores vliegen op de
## speler af, dus de scout zag "0 escorte" en trok zich terug terwijl zijn spores nog leefden. Nu telt
## elke levende spore van de factie in de kamer. Terugtrekken = pas als ze echt allemaal kapot zijn.
func _count_escort() -> int:
	var count: int = 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node.get("faction") != faction or node.get("unit_type") != _escort_unit:
			continue
		if node.get("current_health") is float and float(node.get("current_health")) <= 0.0:
			continue
		count += 1
	return count


## Plekken van gevaar in de buurt: de speler en units/gebouwen van andere facties binnen kijkafstand
## (of 400 voor een blinde unit).
func _find_dangers(player: Node2D) -> Array:
	var out: Array = []
	var reach: float = scan_radius if scan_radius > 0.0 else 400.0
	var reach_sq: float = reach * reach
	if is_instance_valid(player) and global_position.distance_squared_to(player.global_position) < reach_sq:
		out.append(player.global_position)
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion():
			continue
		if not TargetPicker.is_hostile_to(faction, node):
			continue
		if global_position.distance_squared_to(node.global_position) < reach_sq:
			out.append(node.global_position)
			if out.size() >= 8:
				break
	return out


## Gevaar ligt "in de weg" als het binnen deze hoek van de richting naar de fabriek ligt en dichterbij is
## dan de fabriek zelf (of er net achter). Gedrag, geen balans.
const ESCORT_BLOCK_ANGLE := 1.0  # ~57 graden naar elke kant

## De dichtstbijzijnde eigen fabriek die nog staat en waar geen gevaar tussen of vlak achter zit, of null.
func _safe_factory(dangers: Array) -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for node in get_tree().get_nodes_in_group("factories"):
		if not is_instance_valid(node) or not node is EnemySpawner or node.is_destroyed:
			continue
		if node.get("faction") != faction:
			continue
		var to_home: Vector2 = node.global_position - global_position
		var blocked: bool = false
		for danger in dangers:
			var to_danger: Vector2 = (danger as Vector2) - global_position
			if to_danger.length() < to_home.length() + 200.0 and absf(to_home.angle_to(to_danger)) < ESCORT_BLOCK_ANGLE:
				blocked = true
				break
		if blocked:
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _spawn_escort() -> void:
	var parent: Node = get_parent()
	var packed: PackedScene = load(UNIT_SCENE) as PackedScene
	if parent == null or packed == null:
		return
	var unit: Node2D = packed.instantiate() as Node2D
	if unit == null:
		return
	unit.set("faction", faction)
	unit.set("unit_type", _escort_unit)
	unit.name = "%s_escort_%d" % [name, randi()]
	unit.position = global_position + Vector2.from_angle(randf() * TAU) * (body_radius + 24.0)
	parent.add_child(unit)
	_escort_count += 1


## Sturen naar een gewenste snelheid (Daan, 29 nov: elke vijand heeft last van en gebruikt friction).
## Versnellen gaat met acceleration. Afremmen of bijsturen (de gewenste snelheid is lager of een andere
## kant op) krijgt de friction erbij als extra grip. Weinig friction = de vijand glijdt door in bochten en
## schiet voorbij; veel friction = scherp draaien. Per factie in de SSoT via friction_modifier op de
## factie-rij (EnemyStats.value telt type + factie op).
func _steer(target_velocity: Vector2, accel_scale: float, delta: float) -> void:
	target_velocity = _element_style(target_velocity, delta)
	# Formatie-regel 1: zachtjes afstand houden van factiegenoten (geen kluitjes).
	if _separation != Vector2.ZERO:
		target_velocity += _separation * movement_speed * FORMATION_PUSH
	var rate: float = acceleration * accel_scale
	if velocity.dot(target_velocity) < velocity.length_squared():
		rate += friction
	velocity = velocity.move_toward(target_velocity, rate * delta)


## GEDRAG PER ELEMENT (Daan, Brainstorm 12 dec). Op basis van het damage type van de unit:
##   phasing   geen gewoon vliegen maar kleine teleport-sprongetjes
##   heat      met een booster vooruitschieten, dan afremmen (en daarna weer)
##   electric  korte snelle sprints in een bliksem-zigzag, dan even stil om te mikken
##   cold      staat nooit stil: blijft rondjes vliegen (ijsbarrière volgt later)
## Instellingen: world/element_movement (keuze Claude, nog bekijken), bijv.
##   "heat_boost:2.2/heat_cycle:1.5/zig_angle:50/zig_flip:0.3/zig_cycle:1.5/phase_jump:140/phase_interval:1.2/cold_orbit:0.6"
## Kamikaze (spores), schuwe units en gebouwen doen niet mee.
const STYLE_DEFAULTS := {"heat_boost": 2.2, "heat_cycle": 1.5, "zig_angle": 50.0, "zig_flip": 0.3, "zig_cycle": 1.5,
	"phase_jump": 140.0, "phase_interval": 1.2, "cold_orbit": 0.6, "ice_interval": 1.5, "ice_max": 6.0,
	"cold_speed": 1.8, "cold_orbit_radius": 380.0}
var _move_style: String = "-"
var _style_time: float = 0.0
## Laatste doel waar deze unit op schoot (of binnen bereik had), en hoe lang hij dat nog onthoudt.
const COMBAT_MEMORY := 2.0
var _combat_target: Node2D = null
var _combat_left: float = 0.0
var _phase_left: float = 0.0


## IJsbarrière (Daan 12 dec): kou-units leggen tijdens het vliegen ijsblokken neer (IceBlock).
## element_movement: ice_interval (s tussen twee blokken), ice_max (per unit tegelijk).
var _ice_left: float = 0.0
var _ice_blocks: Array = []


func _drop_ice(delta: float) -> void:
	_ice_left -= delta
	if _ice_left > 0.0 or not is_inside_tree():
		return
	_ice_left = maxf(0.3, style_setting("ice_interval"))
	_ice_blocks = _ice_blocks.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	if _ice_blocks.size() >= roundi(style_setting("ice_max")):
		return
	var block := IceBlock.new()
	block.owner_faction = faction
	block.position = global_position - velocity.normalized() * (body_radius + 20.0)
	get_parent().call_deferred("add_child", block)
	_ice_blocks.append(block)


static func style_setting(key: String) -> float:
	var out: float = float(STYLE_DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text("world", "element_movement", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	return clampf(out, 0.0, 10000.0)


func _element_style(target_velocity: Vector2, delta: float) -> Vector2:
	if _move_style == "-":
		_move_style = ""
		if not (behavior_agro in ["kamikaze", "skittish"]) and movement_speed > 0.0 and not passive:
			var element: String = DamageCalc.normalize(_attack_damage_type())
			if element in ["phasing", "heat", "electric", "cold"]:
				_move_style = element
	if _move_style == "" or _charmed:
		return target_velocity
	_style_time += delta
	match _move_style:
		"heat":
			var cycle: float = maxf(0.2, style_setting("heat_cycle"))
			var boost: bool = fmod(_style_time, cycle) < cycle * 0.4
			return target_velocity * (style_setting("heat_boost") if boost else 0.25)
		"electric":
			var cycle: float = maxf(0.2, style_setting("zig_cycle"))
			if fmod(_style_time, cycle) > cycle * 0.75:
				return Vector2.ZERO  # even stil om te mikken
			var flip: float = 1.0 if fmod(_style_time, maxf(0.05, style_setting("zig_flip")) * 2.0) < style_setting("zig_flip") else -1.0
			return target_velocity.rotated(deg_to_rad(style_setting("zig_angle")) * flip) * 1.6
		"cold":
			# Daan 13 dec: alleen tijdens een aanval ijs bouwen, dan snel rondjes om het doel draaien.
			_combat_left -= delta
			if _combat_left <= 0.0 or not is_instance_valid(_combat_target):
				return target_velocity
			_drop_ice(delta)
			var from_target: Vector2 = global_position - _combat_target.global_position
			var dist: float = maxf(1.0, from_target.length())
			var radius: float = clampf(style_setting("cold_orbit_radius"), 60.0, 3000.0)
			var tangent: Vector2 = from_target.orthogonal() / dist
			var inward: Vector2 = -from_target / dist * clampf((dist - radius) / radius, -1.0, 1.0)
			return (tangent + inward).normalized() * movement_speed * clampf(style_setting("cold_speed"), 0.2, 6.0)
		"phasing":
			_phase_left -= delta
			if _phase_left <= 0.0 and target_velocity.length_squared() > 1.0:
				_phase_left = maxf(0.2, style_setting("phase_interval"))
				global_position += target_velocity.normalized() * style_setting("phase_jump")
				Sfx.play("phase_jump", global_position)
			return target_velocity * 0.2
	return target_velocity


## Vluchten bij weinig leven (idee Daan uit de gedragstabel, gebouwd 7 dec: Cyborg-grunt "bij weinig
## health terugtrekken + alarm"). Kolom behavior_flee_health = deel van de levens (0.25 = onder 25%);
## leeg/0 = nooit. De unit vliegt weg van zijn doel, naar zijn fabriek als die er nog is, iets trager
## (FLEE_SPEED_FACTOR), en roept één keer zijn factie te hulp (geeft het doel door). Geeft true als
## dit deze frame de beweging regelt.
const FLEE_SPEED_FACTOR := 0.85
var _flee_called: bool = false

func _update_flee(player: Node2D, threat: Node2D, delta: float) -> bool:
	if _charmed or passive or behavior_agro == "kamikaze" or max_health <= 0:
		return false
	var share: float = clampf(EnemyStats.value(stat_faction, unit_type, "behavior_flee_health", 0.0), 0.0, 1.0)
	if share <= 0.0 or float(current_health) > float(max_health) * share:
		return false
	if not is_instance_valid(threat):
		threat = player
	if not is_instance_valid(threat):
		return false
	if not _flee_called:
		_flee_called = true
		if threat == player:
			if _player_in_sight:
				_broadcast(player.global_position)
		else:
			_broadcast(threat)
	var away: Vector2 = (global_position - threat.global_position).normalized()
	if home_position.is_finite() and global_position.distance_to(home_position) > 80.0:
		var to_home: Vector2 = (home_position - global_position).normalized()
		if to_home.dot(away) > -0.2:
			away = (away + to_home * 1.5).normalized()  # naar huis, als dat niet recht op het gevaar af is
	_ai_state = "vlucht"
	_steer(away * movement_speed * FLEE_SPEED_FACTOR, 1.0, delta)
	if _weapon != null:
		_try_shoot(threat, global_position.distance_to(threat.global_position), delta)  # schiet terug
	return true


## Schuw gedrag (behavior_agro "skittish", zie de uitleg bij behavior_agro). Geeft true als dit deze
## frame de beweging regelt; false = gewoon gedrag (dapper bij een koningin, verliefd of testvijand).
## Lookahead en wandmarge zijn gedrag, geen balans (keuze Claude, nog bekijken).
const SKITTISH_LOOKAHEAD := 260.0
const SKITTISH_WALL_MARGIN := 60.0
var _leader_check_left: float = 0.0
var _leader_close: bool = false

var _skittish_rival: Node2D = null
var _skittish_rival_left: float = 0.0

func _update_skittish(player: Node2D, delta: float) -> bool:
	if behavior_agro != "skittish" or _charmed or passive:
		return false
	_leader_check_left -= delta
	if _leader_check_left <= 0.0:
		_leader_check_left = SIGHT_CHECK_SECONDS  # niet elk frame zoeken (prestaties)
		_leader_close = _leader_near()
		_herd_leader = _find_herd_leader()
	if _leader_close:
		return false  # koningin dichtbij: vechten zoals een gewone unit (chase + bijten)
	var reach: float = scan_radius if scan_radius > 0.0 else 400.0
	var threat: Node2D = null
	var best: float = reach
	if is_instance_valid(player) and not (player.has_method("is_hidden_from") and player.is_hidden_from(global_position)):
		var d: float = global_position.distance_to(player.global_position)
		if d < best or (alerted and d < reach * 1.5):
			best = d
			threat = player
	# Ronde 36 (prestaties): de dichtstbijzijnde rivaal niet elke frame zoeken, maar elke SIGHT_CHECK_SECONDS.
	_skittish_rival_left -= delta
	if _skittish_rival_left <= 0.0 or (_skittish_rival != null and not is_instance_valid(_skittish_rival)):
		_skittish_rival_left = SIGHT_CHECK_SECONDS
		_skittish_rival = TargetPicker.pick(self, faction, _attack_damage_type(), reach)
	var rival: Node2D = _skittish_rival if is_instance_valid(_skittish_rival) else null
	if rival != null and global_position.distance_to(rival.global_position) < best:
		best = global_position.distance_to(rival.global_position)
		threat = rival
	# Samen aanvallen (Daan 13 dec): zit één alien in het nauw, dan vallen alle aliens in de buurt de
	# aanvaller tegelijk aan tot hij dood is (_frenzy_target, zie _start_frenzy).
	if _frenzy_active():
		_ai_state = "valt samen aan"
		var to_enemy: Vector2 = _frenzy_target.global_position - global_position
		_steer(to_enemy.normalized() * movement_speed, 1.0, delta)
		if _frenzy_target != player:
			_touch_unit(_frenzy_target, to_enemy.length(), delta)
		return true
	var to_herd: Vector2 = Vector2.ZERO
	if is_instance_valid(_herd_leader):
		to_herd = _herd_leader.global_position - global_position
	if threat != null:
		_scare(threat.global_position)
	elif _scared_left > 0.0:
		# Ronde 36 (Daan: "nu blijven ze op een afstandje piekeren ... ziet er dom uit"): na gevaar niet
		# aan de rand van de kijkafstand blijven hangen, maar echt weg tot het rustig is.
		_scared_left -= delta
		var from_scare: Vector2 = global_position - _scare_pos
		if from_scare.length() < clampf(EnemyGun.behavior("scare_flee"), 200.0, 6000.0):
			_ai_state = "gevlucht, wacht op rust (%.0f s)" % _scared_left
			_steer(_wall_safe(from_scare.normalized() if from_scare.length_squared() > 1.0 else Vector2.RIGHT) * movement_speed, 1.0, delta)
		else:
			_ai_state = "wacht op rust (%.0f s)" % _scared_left
			_wander(delta)
		return true
	if threat == null:
		if to_herd.length() > HERD_KEEP:
			_ai_state = "volgt de kudde"
			_steer(to_herd.normalized() * movement_speed * 0.6, 1.0, delta)
		elif _scavenge(delta):
			pass  # op weg naar een wrak, of eraan aan het knagen
		else:
			_ai_state = "zwerft (schuw)"
			_wander(delta)
		return true
	var away: Vector2 = global_position - threat.global_position
	away = away.normalized() if away.length_squared() > 0.01 else Vector2.from_angle(randf() * TAU)
	# Ruimte in de vluchtrichting? Een rand vlak voor je neus: langs de rand glijden.
	var room: Vector2 = RoomBounds.size()
	var margin: float = body_radius + SKITTISH_WALL_MARGIN
	var ahead: Vector2 = global_position + away * SKITTISH_LOOKAHEAD
	var escape: Vector2 = away
	if ahead.x < margin or ahead.x > room.x - margin:
		escape.x = 0.0
	if ahead.y < margin or ahead.y > room.y - margin:
		escape.y = 0.0
	# Uit het zicht van het gevaar en tegen een asteroïde aan: erin kruipen (Daan 13 dec).
	if faction == TargetPicker.WILD_FACTION and best > minf(EnemyGun.behavior("hide_distance"), reach * 0.6) and _try_hide():
		return true
	if escape.length() < 0.35 and best < _cornered_distance:
		# In het nauw: aanvallen. Bijten = contactschade (de speler krijgt die bij een botsing).
		_start_frenzy(threat)
		_ai_state = "in het nauw: bijt"
		_steer((threat.global_position - global_position).normalized() * movement_speed, 1.0, delta)
		if threat != player:
			_touch_unit(threat, best, delta)
		return true
	if escape.length() < 0.35:
		# Rand, maar het gevaar is nog ver: langs de rand weg.
		var side: Vector2 = away.orthogonal()
		escape = side if velocity.dot(side) >= 0.0 else -side
	# Kudde (Daan, 12 dec): de kleintjes vluchten een beetje mee met de grotere.
	if to_herd.length() > HERD_KEEP:
		escape = escape.normalized() + to_herd.normalized() * HERD_PULL
	_ai_state = "vlucht (schuw)"
	_steer(escape.normalized() * movement_speed, 1.0, delta)
	return true


## Schrikken (ronde 36): gevaar gezien = scare_calm seconden wegblijven van die plek (elke nieuwe schrik
## zet de klok opnieuw). Ook als er bij het wrak gevochten wordt (zie _wreck_is_quiet).
var _scared_left: float = 0.0
var _scare_pos: Vector2 = Vector2.ZERO

func _scare(at: Vector2) -> void:
	_scare_pos = at
	_scared_left = clampf(EnemyGun.behavior("scare_calm"), 0.0, 120.0)


## Vluchtrichting die niet recht tegen de kamerrand in gaat (dan langs de rand).
func _wall_safe(dir: Vector2) -> Vector2:
	var room: Vector2 = RoomBounds.size()
	var margin: float = body_radius + SKITTISH_WALL_MARGIN
	var ahead: Vector2 = global_position + dir * SKITTISH_LOOKAHEAD
	var out: Vector2 = dir
	if ahead.x < margin or ahead.x > room.x - margin:
		out.x = 0.0
	if ahead.y < margin or ahead.y > room.y - margin:
		out.y = 0.0
	if out.length() < 0.35:
		var side: Vector2 = dir.orthogonal()
		out = side if velocity.dot(side) >= 0.0 else -side
	return out.normalized()


## Is het rustig bij dit wrak? Niet als er units van facties (geen aliens) dichtbij zijn: daar wordt
## (bijna altijd) gevochten. Via SpatialGrid, dus goedkoop.
func _wreck_is_quiet(wreck: Node2D) -> bool:
	var watch: float = clampf(EnemyGun.behavior("fight_watch"), 0.0, 5000.0)
	if watch <= 0.0:
		return true
	for node in SpatialGrid.near(get_tree(), &"enemies", wreck.global_position, watch):
		if not is_instance_valid(node) or node == self or not node is Node2D:
			continue
		var other_faction: Variant = node.get("faction")
		if other_faction is String and other_faction != "" and other_faction != faction and other_faction != TargetPicker.WILD_FACTION:
			if (node as Node2D).global_position.distance_to(wreck.global_position) <= watch:
				return false
	return true


## Aaseters (Daan 13 dec): zonder gevaar zoeken Wild Aliens wrakken op en knagen ze kapot (scavengen;
## het wrak laat dan gewoon zijn loot vallen). enemy_behavior_settings: scavenge_radius (hoe ver ze
## zoeken), scavenge_dps (schade per seconde aan het wrak). Zoeken elke SIGHT_CHECK_SECONDS (prestaties).
var _wreck: Node2D = null
var _wreck_check_left: float = 0.0
## Ronde 40: hooguit zoveel dichtstbijzijnde wrakken controleren op rust (layout/prestaties, geen spelwaarde).
const WRECK_CHECKS := 4

func _scavenge(delta: float) -> bool:
	_wreck_check_left -= delta
	# Ronde 40 (haperingen Maik): alleen zoeken als de klok om is. Vroeger zocht een alien ZONDER wrak elke
	# frame opnieuw (de klok werd dan overgeslagen), en keek hij bij elk wrak of het rustig was. Nu: de
	# wrakken op afstand sorteren en alleen de dichtstbijzijnde controleren tot er een rustig is.
	if _wreck_check_left <= 0.0 or (_wreck != null and not is_instance_valid(_wreck)):
		_wreck_check_left = SIGHT_CHECK_SECONDS * 3.0 * randf_range(0.8, 1.2)  # gespreid over de frames
		# Begint er bij ons wrak een gevecht: schrikken en weg (terug na scare_calm seconden rust).
		if is_instance_valid(_wreck) and not _wreck_is_quiet(_wreck):
			_scare(_wreck.global_position)
			_wreck = null
			return false
		_wreck = null
		var search: float = clampf(EnemyGun.behavior("scavenge_radius"), 0.0, 10000.0)
		var found: Array = []
		for node in SpatialGrid.near(get_tree(), &"neutrals", global_position, search):
			if is_instance_valid(node) and node is NeutralBody and (node as NeutralBody).kind == "wreck" \
					and not node.is_queued_for_deletion():
				var d: float = global_position.distance_squared_to((node as Node2D).global_position)
				if d < search * search:
					found.append([d, node])
		found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for i in mini(found.size(), WRECK_CHECKS):
			if _wreck_is_quiet(found[i][1]):
				_wreck = found[i][1]
				break
	if not is_instance_valid(_wreck):
		return _eat_rock(delta)
	var to_wreck: Vector2 = _wreck.global_position - global_position
	var reach: float = body_radius + NeutralBody.BASE_RADIUS * float((_wreck as NeutralBody).size) + 30.0
	if to_wreck.length() > reach:
		_ai_state = "zoekt een wrak"
		_steer(to_wreck.normalized() * movement_speed, 1.0, delta)
	else:
		_ai_state = "knaagt aan een wrak"
		_steer(Vector2.ZERO, 1.0, delta)
		_wreck.call("take_damage", clampf(EnemyGun.behavior("scavenge_dps"), 0.0, 1000.0) * delta, false)
	return true


## --- Konvooi (Daan, plan-kamers-vullen 5 dec; gebouwd ronde 28) ---
## Gezet door Convoy.place via setup_convoy. Vracht (cargo) vliegt naar de uitgang en verdwijnt daar;
## escorte volgt de vracht en schiet alleen op andere facties; de commando valt de speler aan zodra die
## het konvooi aanvalt (dan gewone AI). Elke treffer op een lid: convoy_alarm voor de hele groep
## "convoy_<id>" (vracht versnelt). Zie Systems/convoy.gd voor de instellingen.
const CONVOY_EXIT_REACH := 90.0
const CONVOY_LEADER_CHECK := 1.0
var convoy_id: String = ""
var convoy_role: String = ""
var convoy_exit: Vector2 = Vector2.INF
var _convoy_panic_left: float = 0.0
var _convoy_hunting: bool = false
var _convoy_leader: Node2D = null
var _convoy_check_left: float = 0.0


func setup_convoy(id: String, role: String, exit: Vector2) -> void:
	if not role in Convoy.ROLES or id == "" or not exit.is_finite():
		return
	if convoy_id != "" and convoy_id != id:
		remove_from_group("convoy_" + convoy_id)
	convoy_id = id
	convoy_role = role
	convoy_exit = exit
	add_to_group("convoy_" + id)


func _update_convoy(fighting_unit: bool, target: Node2D, distance: float, delta: float) -> bool:
	if convoy_role == "" or _charmed:
		return false
	if convoy_role == "commando" and _convoy_hunting:
		return false  # verdedigt het konvooi: gewone aanval
	_convoy_panic_left = maxf(0.0, _convoy_panic_left - delta)
	var speed: float = movement_speed * (Convoy.setting("panic_speed") if _convoy_panic_left > 0.0 else 1.0)
	if convoy_role == "cargo":
		var to_exit: Vector2 = convoy_exit - global_position
		if to_exit.length() <= CONVOY_EXIT_REACH:
			_leave_room()
			return true
		_ai_state = "konvooi: vlucht" if _convoy_panic_left > 0.0 else "konvooi"
		_steer(to_exit.normalized() * speed, 1.0, delta)
		return true
	# Escorte en commando: bij de vracht blijven (naast en iets achter het dichtste vrachtschip).
	_convoy_check_left -= delta
	if _convoy_check_left <= 0.0 or not is_instance_valid(_convoy_leader):
		_convoy_check_left = CONVOY_LEADER_CHECK
		_convoy_leader = _nearest_cargo()
	var want: Vector2
	if is_instance_valid(_convoy_leader):
		var lead_raw: Variant = _convoy_leader.get("velocity")
		var lead_vel: Vector2 = lead_raw if lead_raw is Vector2 else Vector2.ZERO
		var heading: Vector2 = lead_vel.normalized() if lead_vel.length_squared() > 1.0 else (convoy_exit - _convoy_leader.global_position).normalized()
		var spacing: float = Convoy.setting("spacing")
		var spot: Vector2 = _convoy_leader.global_position + heading * -0.4 * spacing + heading.orthogonal() * _formation_side * spacing
		want = lead_vel + (spot - global_position).limit_length(speed)
		_ai_state = "escorte"
	else:
		# Geen vracht meer (weg of kapot): ook de kamer uit.
		var to_exit: Vector2 = convoy_exit - global_position
		if to_exit.length() <= CONVOY_EXIT_REACH:
			_leave_room()
			return true
		want = to_exit.normalized() * speed
		_ai_state = "escorte: vertrekt"
	_steer(want.limit_length(speed * 1.5), 1.0, delta)
	# Schieten alleen op andere facties (de escorte laat de speler met rust).
	if fighting_unit and is_instance_valid(target) and target != Game.active_player:
		_try_shoot(target, distance, delta)
	return true


func _nearest_cargo() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for node in get_tree().get_nodes_in_group("convoy_" + convoy_id):
		if node != self and is_instance_valid(node) and str(node.get("convoy_role")) == "cargo":
			var d: float = global_position.distance_squared_to((node as Node2D).global_position)
			if d < best_d:
				best_d = d
				best = node
	return best


## Iemand raakt een lid van het konvooi: vracht versnelt, de commando gaat de speler te lijf.
func convoy_alarm(by_player: bool) -> void:
	if current_health <= 0:
		return
	if _convoy_panic_left <= 0.0 and convoy_role == "cargo":
		Sfx.play("convoy_horn", global_position)
	_convoy_panic_left = Convoy.setting("panic_seconds")
	if by_player and convoy_role == "commando" and not _convoy_hunting:
		_convoy_hunting = true
		if not alerted:
			on_alarm()


## De kamer uit: weg, en komt niet terug (ook niet uit de save).
func _leave_room() -> void:
	RunState.mark_dead(LevelManager.current_layer, LevelManager.current_room_index, name)
	for group in ["targets", "enemies", "saveable", "convoy_" + convoy_id]:
		if is_in_group(group):
			remove_from_group(group)
	queue_free()


## --- Wild Aliens en asteroïden (Daan 13 dec) ---
## - Niet bang en geen wrak: sommige aliens (ROCK_EATER_SHARE, vast per unit) gaan op een asteroïde zitten
##   en eten hem langzaam op (halve scavenge_dps).
## - Op de vlucht, verder dan hide_distance van het gevaar en tegen een asteroïde aan: erin kruipen. De
##   unit verdwijnt en telt als "dood" voor deze kamer (wordt niet opnieuw neergezet); de asteroïde
##   onthoudt hem (NeutralBody.nest). Schiet je de asteroïde kapot, dan komen ze eruit.
## - In het nauw: alle aliens van de factie binnen frenzy_radius vallen de aanvaller samen aan tot hij
##   dood is (of na FRENZY_MAX seconden).
## Instellingen in world/enemy_behavior_settings: hide_distance, nest_max, frenzy_radius (keuze Claude).
const ROCK_EATER_SHARE := 0.4
const FRENZY_MAX := 25.0
var _eats_rocks: int = -1  # -1 = nog niet bepaald
var _rock: Node2D = null
var _frenzy_target: Node2D = null
var _frenzy_left: float = 0.0


func _eat_rock(delta: float) -> bool:
	if _eats_rocks < 0:
		_eats_rocks = 1 if randf() < ROCK_EATER_SHARE else 0
	if _eats_rocks == 0:
		return false
	if not is_instance_valid(_rock):
		_rock = null
		var best: float = clampf(EnemyGun.behavior("scavenge_radius"), 0.0, 10000.0) * 0.5
		for node in get_tree().get_nodes_in_group("neutrals"):
			if node is NeutralBody and is_instance_valid(node) and (node as NeutralBody).kind == "asteroid" \
					and (node as NeutralBody).orbit.is_empty():
				var d: float = global_position.distance_to((node as Node2D).global_position)
				if d < best:
					best = d
					_rock = node
	if not is_instance_valid(_rock):
		return false
	var to_rock: Vector2 = _rock.global_position - global_position
	var reach: float = body_radius + NeutralBody.BASE_RADIUS * float((_rock as NeutralBody).size) + 10.0
	if to_rock.length() > reach:
		_ai_state = "zoekt een asteroïde om te eten"
		_steer(to_rock.normalized() * movement_speed * 0.6, 1.0, delta)
	else:
		_ai_state = "eet een asteroïde"
		_steer(Vector2.ZERO, 1.0, delta)
		_rock.call("take_damage", clampf(EnemyGun.behavior("scavenge_dps"), 0.0, 1000.0) * 0.5 * delta, false)
	return true


func _try_hide() -> bool:
	var max_nest: int = clampi(roundi(EnemyGun.behavior("nest_max")), 0, 20)
	if max_nest <= 0:
		return false
	for node in get_tree().get_nodes_in_group("neutrals"):
		if not node is NeutralBody or not is_instance_valid(node) or (node as NeutralBody).kind != "asteroid":
			continue
		var rock: NeutralBody = node
		var reach: float = body_radius + NeutralBody.BASE_RADIUS * rock.size + 12.0
		if global_position.distance_to(rock.global_position) <= reach and rock.nest.size() < max_nest:
			rock.nest.append(unit_type)
			Sfx.play("alien_hide", global_position)
			RunState.mark_dead(LevelManager.current_layer, LevelManager.current_room_index, name)
			remove_from_group("saveable")
			remove_from_group("enemies")
			remove_from_group("targets")
			queue_free()
			return true
	return false


func _frenzy_active() -> bool:
	if _frenzy_target == null:
		return false
	_frenzy_left -= get_physics_process_delta_time()
	if not is_instance_valid(_frenzy_target) or _frenzy_left <= 0.0 or TargetPicker.health_fraction(_frenzy_target) <= 0.0 \
			or (_frenzy_target == Game.active_player and "_dead" in _frenzy_target and bool(_frenzy_target.get("_dead"))):
		_frenzy_target = null
		return false
	return true


func _start_frenzy(aggressor: Node2D) -> void:
	if _frenzy_target == aggressor:
		return  # al bezig: niet elke frame opnieuw iedereen oproepen (prestaties)
	Sfx.play("alien_swarm", global_position)
	var radius: float = clampf(EnemyGun.behavior("frenzy_radius"), 0.0, 5000.0)
	for unit in get_tree().get_nodes_in_group("enemies"):
		if unit is Node2D and is_instance_valid(unit) and "faction" in unit and str(unit.faction) == faction \
				and (unit as Node2D).global_position.distance_to(global_position) <= radius and unit.has_method("join_frenzy"):
			unit.join_frenzy(aggressor)


func join_frenzy(aggressor: Node2D) -> void:
	if is_instance_valid(aggressor) and _frenzy_target != aggressor:
		_frenzy_target = aggressor
		_frenzy_left = FRENZY_MAX


## Kudde (Daan, 12 dec): een schuwe unit volgt de dichtstbijzijnde GROTERE schuwe unit van zijn eigen
## factie binnen herd_radius uit world/enemy_behavior_settings (keuze Claude: 600). Zo blijven de kleintjes (light) bij de grote
## aaseter (medium). Wie het grootst is, heeft geen leider. HERD_KEEP: dichterbij dan dit hoeft hij
## niet te volgen; HERD_PULL: hoe sterk de kudde trekt tijdens het vluchten (gedrag, geen balans).
const HERD_KEEP := 140.0
const HERD_PULL := 0.6
var _herd_leader: Node2D = null


func _find_herd_leader() -> Node2D:
	var radius: float = clampf(EnemyGun.behavior("herd_radius"), 0.0, 3000.0)
	var best: Node2D = null
	var best_d: float = radius
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not node is Node2D or not is_instance_valid(node) or node.get("faction") != faction:
			continue
		if node.get("behavior_agro") != "skittish" or float(node.get("body_radius")) <= body_radius + 0.5:
			continue
		var d: float = global_position.distance_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


## Is er een eigen "leider" (unit met escorte, zoals de alien-koningin) dichtbij? Binnen haar escortestraal.
## Vecht de leider (alarm), dan krijgen wij ook alarm.
func _leader_near() -> bool:
	for node in get_tree().get_nodes_in_group("escort_leaders"):
		if node == self or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node.get("faction") != faction:
			continue
		var radius_value: Variant = node.get("_escort_radius")
		var radius: float = float(radius_value) if radius_value != null else 450.0
		if (node as Node2D).global_position.distance_squared_to(global_position) <= radius * radius:
			if node.get("alerted") == true:
				alerted = true
			return true
	return false


## Formatie-regel 1: richting weg van factiegenoten die te dichtbij zijn (lengte 0..1 per buur, max 1).
func _compute_separation() -> Vector2:
	# Mijnen tellen sterker mee (tot MINE_AVOID_STRENGTH) dan factiegenoten (tot 1).
	var mine_push: Vector2 = _mine_avoidance().limit_length(MINE_AVOID_STRENGTH) + _rock_avoidance() + _bullet_dodge()
	if faction == "" or behavior_agro == "kamikaze":
		return mine_push  # spores mogen zwermen, maar ontwijken wel mijnen
	var spacing: float = clampf(Ssot.get_number("world", "formation_spacing", DEFAULT_FORMATION_SPACING), 0.0, 600.0)
	if spacing <= 0.0:
		return mine_push
	var reach: float = spacing + body_radius
	var push := Vector2.ZERO
	for other in SpatialGrid.near(get_tree(), &"enemies", global_position, reach):
		if other == self or not is_instance_valid(other) or not other is Node2D or not "faction" in other or other.faction != faction:
			continue
		var away: Vector2 = global_position - (other as Node2D).global_position
		var d: float = away.length()
		if d < 0.01 or d > reach:
			continue
		push += away / d * (1.0 - d / reach)
	return push.limit_length(1.0) + mine_push


## Ronde 39 (Daan): net geraakt (hit_react seconden)? Dan kogels ontwijken die op de unit afkomen:
## dwars op de vliegrichting van de kogel wegduwen. Alleen vijandige kogels binnen dodge_radius.
var _hit_react_left: float = 0.0

func _bullet_dodge() -> Vector2:
	if _hit_react_left <= 0.0 or faction == "" or behavior_agro == "kamikaze":
		return Vector2.ZERO
	var reach: float = clampf(EnemyGun.behavior("dodge_radius"), 0.0, 1000.0)
	var push := Vector2.ZERO
	for b in SpatialGrid.near(get_tree(), &"projectiles", global_position, reach):
		if not is_instance_valid(b) or not b is Node2D or b.is_queued_for_deletion():
			continue
		var own: bool = b.get("from_enemy") == true and str(b.get("shooter_faction")) == faction
		if own:
			continue
		var to_me: Vector2 = global_position - (b as Node2D).global_position
		var d: float = to_me.length()
		var dir: Vector2 = (b as Node2D).global_transform.x.normalized()
		if d < 0.01 or d > reach or dir.dot(to_me) <= 0.0:
			continue  # vliegt van de unit weg
		var side: Vector2 = to_me - dir * to_me.dot(dir)
		side = side.normalized() if side.length() > 0.5 else dir.orthogonal()
		push += side * (1.0 - d / reach)
	return push.limit_length(1.0) * clampf(EnemyGun.behavior("dodge_strength"), 0.0, 10.0)


## Ronde 38 (Daan): factie-units vliegen een beetje om asteroïden heen. Alleen rotsen VOOR de unit
## (in de vliegrichting) tellen; die duwen opzij en weg. Sterkte en marge: enemy_behavior_settings
## rock_avoid (1.5) en rock_margin (140), keuze Claude. Wilde aliens (eten rotsen) en spores niet.
func _rock_avoidance() -> Vector2:
	if faction == "" or faction == TargetPicker.WILD_FACTION or behavior_agro == "kamikaze":
		return Vector2.ZERO
	var strength: float = clampf(EnemyGun.behavior("rock_avoid"), 0.0, 10.0)
	if strength <= 0.0:
		return Vector2.ZERO
	var margin: float = clampf(EnemyGun.behavior("rock_margin"), 0.0, 1000.0)
	var heading: Vector2 = velocity.normalized() if velocity.length() > 5.0 else Vector2.ZERO
	var push := Vector2.ZERO
	for rock in SpatialGrid.near(get_tree(), &"neutrals", global_position, margin + body_radius + 300.0):
		if not is_instance_valid(rock) or not rock is NeutralBody or (rock as NeutralBody).kind == "comet":
			continue
		var away: Vector2 = global_position - (rock as Node2D).global_position
		var d: float = away.length()
		var reach: float = (rock as NeutralBody).radius() + body_radius + margin
		if d < 0.01 or d > reach:
			continue
		var dir_away: Vector2 = away / d
		if heading != Vector2.ZERO and heading.dot(-dir_away) < 0.0:
			continue  # de rots ligt achter de unit
		# Opzij: de kant waar de unit al naast het midden van de rots zit (dwars op de vliegrichting).
		var side: Vector2 = dir_away
		if heading != Vector2.ZERO:
			side = dir_away - heading * dir_away.dot(heading)
			side = side.normalized() if side.length() > 0.05 else heading.orthogonal()
		push += (dir_away * 0.6 + side * 0.4) * (1.0 - d / reach)
	return push.limit_length(1.0) * strength


## Mijnen ontwijken (Daan, 6 dec (11)): vijanden weten dat een mijn pijn doet. Binnen de afstand waarop
## de mijn afgaat + MINE_AVOID_MARGIN duwt elke mijn de unit stevig weg (sterker dan de formatie).
const MINE_AVOID_MARGIN := 90.0
const MINE_AVOID_STRENGTH := 2.0

func _mine_avoidance() -> Vector2:
	var push := Vector2.ZERO
	# Ronde 45 (prestaties): elke unit keek elke frame naar ALLE mijnen; nu alleen mijnen in de buurt.
	var reach: float = maxf(10.0, Ssot.get_number("neutral_mine", "behavior_kamikaze_trigger", 90.0)) + body_radius + MINE_AVOID_MARGIN
	for mine in SpatialGrid.near(get_tree(), &"mines", global_position, reach):
		if not is_instance_valid(mine) or not mine is Node2D:
			continue
		var away: Vector2 = global_position - (mine as Node2D).global_position
		var d: float = away.length()
		if d < 0.01 or d > reach:
			continue
		push += away / d * (1.0 - d / reach) * MINE_AVOID_STRENGTH
	return push


## Ronde 46 (Daan 19 dec: "de facties begrijpen niet dat de zwakte van Apex aan de achterkant zit").
## Heeft het doel pantser met een voor- en achterkant (armor_front_factor, een unit die een voorkant heeft),
## dan is het punt achter het doel (flank_gap pixels achter zijn rug) het doel om naartoe te vliegen.
## enemy_behavior_settings: flank_armor (1 = aan, 0 = uit), flank_gap (keuze Claude: 1 en 160).
## Prestaties: of een doel gepantserd is wordt alleen opnieuw opgezocht als het doel wisselt.
var _flank_id: int = 0
var _flank_armored: bool = false


func _flank_point(target: Node2D) -> Vector2:
	if not is_instance_valid(target) or EnemyGun.behavior("flank_armor") <= 0.0 or target == Game.active_player:
		return target.global_position
	var id: int = target.get_instance_id()
	if id != _flank_id:
		_flank_id = id
		_flank_armored = "unit_type" in target and not ("faces_player" in target and not bool(target.get("faces_player"))) \
				and DamageCalc._armor_value(target, "armor_front_factor", -1.0) >= 0.0
	if not _flank_armored:
		return target.global_position
	var behind: Vector2 = -Vector2.from_angle(target.global_rotation)
	return _reachable(target.global_position + behind * (_target_radius(target) + clampf(EnemyGun.behavior("flank_gap"), 0.0, 1000.0)))


## Formatie-regel 2: het punt waar deze unit naartoe vliegt, iets naast het doel (brede linie).
func _formation_point(goal: Vector2) -> Vector2:
	var to_goal: Vector2 = goal - global_position
	var d: float = to_goal.length()
	if d < FORMATION_CLOSE or d < 0.01:
		return goal
	var spread: float = clampf(Ssot.get_number("world", "formation_spread", DEFAULT_FORMATION_SPREAD), 0.0, 1000.0)
	var fade: float = clampf((d - FORMATION_CLOSE) / FORMATION_CLOSE, 0.0, 1.0)
	return goal + to_goal.orthogonal() / d * spread * _formation_side * fade


## Factiebuff "regen" (ronde 34): levens terug, maar pas REGEN_WAIT seconden na de laatste treffer.
## Halve punten worden opgespaard (levens zijn hele getallen).
const REGEN_WAIT := 3.0
var _regen_store: float = 0.0


func _regen_buff(delta: float) -> void:
	if current_health >= max_health or _since_hit < REGEN_WAIT or passive:
		return
	var rate: float = FactionBuffs.value(faction, "regen")
	if rate <= 0.0:
		return
	_regen_store += rate * delta
	if _regen_store >= 1.0:
		var whole: int = int(_regen_store)
		_regen_store -= whole
		current_health = mini(max_health, current_health + whole)


## Een duw (pixels per seconde) die uitdooft met de friction van deze vijand. Kogels en rammen.
func apply_knockback(push: Vector2) -> void:
	if push.is_finite():
		push = FactionBuffs.push(faction, push)  # factiebuff (ronde 34)
		_knockback = (_knockback + push).limit_length(SNAPSHOT_MAX_SPEED)


# Maakt de vijand groter of kleiner (kolom base_size in de SSOT, 1 = normaal, 1.5 = anderhalf keer zo groot).
# We schalen de onderdelen (sprite, botsvorm, hitbox) en niet de vijand zelf, want Godot
# rekent niet goed met een geschaald physics-lichaam.
func _apply_size(size: float) -> void:
	if size <= 0.0 or is_equal_approx(size, 1.0) or has_meta("size_applied"):
		return
	set_meta("size_applied", true)
	body_radius *= size
	for child in get_children():
		if child is Node2D:
			child.scale *= size


# Rustig rondzwerven: steeds een nieuw punt in de kamer kiezen.
const PATROL_STEP := 0.7
var _patrol_angle: float = randf() * TAU

func _wander(delta: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0 or global_position.distance_to(_wander_target) < 20.0:
		_wander_target = Vector2(
				randf_range(_wander_area().position.x, _wander_area().end.x),
				randf_range(_wander_area().position.y, _wander_area().end.y))
		# Patrouille (idee Daan uit de gedragstabel, gebouwd 7 dec; behavior_searching "patrol"): rondjes om de eigen fabriek,
		# met stappen van PATROL_STEP radialen. Zonder fabriek gewoon zwerven.
		if behavior_searching == "patrol" and _guards_home():
			var patrol_radius: float = maxf(80.0, Ssot.get_number("world", "factory_guard_radius", 300.0))
			_patrol_angle += PATROL_STEP
			_wander_target = _reachable(home_position + Vector2.from_angle(_patrol_angle) * patrol_radius)
		# Bewaker: blijf bij de eigen fabriek, zolang die er nog is (hersenloze units zwerven gewoon).
		elif _guards_home() and randf() >= _explore_chance():
			var guard: float = maxf(40.0, Ssot.get_number("world", "factory_guard_radius", 300.0))
			_wander_target = _reachable(home_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(guard * 0.3, guard))
			_exploring = false
		else:
			# Ronde 39 (Daan): factie-units verkennen meer als ze niets te doen hebben: soms een verre plek
			# in de kamer, en sneller (explore_chance / explore_speed, keuze Claude).
			_exploring = faction != "" and faction != TargetPicker.WILD_FACTION
		_wander_timer = randf_range(3.0, 6.0) * (1.6 if _exploring else 1.0)
	var to_target: Vector2 = (_wander_target - global_position).normalized()
	var speed_factor: float = wander_speed_factor * (clampf(EnemyGun.behavior("explore_speed"), 0.1, 5.0) if _exploring else 1.0)
	_steer(to_target * movement_speed * minf(speed_factor, 1.0), 1.0, delta)


# Sprite uit de SSOT (kolom animation_idle: pad naar het plaatje, bijv. res://Sprites Models/Enemies/
# cyborg_grunt.png), op de vijand-rij, de factie of het type. Leeg of niet gevonden = het Godot-icoon
# als placeholder (Daan, 28 nov), zodat je ziet welke units nog een sprite nodig hebben.
func _apply_unit_sprite() -> void:
	if faction == "":
		return
	var path: String = EnemyStats.text(faction, unit_type, "animation_idle", "").strip_edges()
	# Nog geen sprite van Maik in de sheet: de placeholder voor deze factie en dit type (Claude, 5 dec).
	if path == "":
		path = PlaceholderArt.placeholder_path("Units", faction.to_lower() + "_" + unit_type.to_lower())
		if path == "":
			path = PlaceholderArt.placeholder_path("Units", unit_type.to_lower())  # één plaatje voor alle facties (konvooi)
		if path == "":
			return  # geen placeholder: het plaatje uit de scene blijft staan
	var texture: Texture2D = PlaceholderArt.load_texture(path)
	if texture == null:
		return
	for child in get_children():
		if child is Sprite2D:
			# Even groot houden als het plaatje uit de scène: een ander plaatje (of het 128 px
			# Godot-icoon) mag de unit niet groter maken dan bedoeld (Daan, 28 nov: B-units waren
			# groter dan fabrieken). Schaal op de langste zijde.
			var old: Texture2D = child.texture
			if old != null and old != texture:
				var old_side: float = maxf(old.get_width(), old.get_height())
				var new_side: float = maxf(texture.get_width(), texture.get_height())
				if old_side > 0.0 and new_side > 0.0:
					child.scale *= old_side / new_side
			child.texture = texture
			return


# Verdedigt deze unit zijn fabriek? Alleen als hij er een heeft, die er nog staat, en hij niet
# hersenloos is (kamikaze).
func _guards_home() -> bool:
	if not home_position.is_finite() or behavior_agro == "kamikaze":
		return false
	for node in get_tree().get_nodes_in_group("targets"):
		if node is EnemySpawner and not node.is_destroyed and node.faction == faction \
				and node.global_position.distance_to(home_position) < 5.0:
			return true
	home_position = Vector2.INF  # fabriek kapot: voortaan vrij zwerven
	return false


# Kijkt of de vijand de speler ziet, of een kogel voorbij ziet komen. Blinde vijanden doen niets.
func _look_around(player: Node2D) -> void:
	if scan_radius <= 0.0 or alerted:
		return
	if _can_see(player):
		_raise_alarm()
		return
	if behavior_searching == "hunt":
		return
	# Een kogel van de speler binnen kijkafstand? Ga kijken waar hij vandaan kwam.
	for bullet in SpatialGrid.near(get_tree(), &"projectiles", global_position, scan_radius):
		# Alleen kogels van de speler (ronde 32: eerst keken ze ook naar hun eigen kogels).
		if not is_instance_valid(bullet) or not bullet is Node2D or bullet.get("from_enemy") == true:
			continue
		var bullet_pos: Vector2 = bullet.global_position
		if bullet_pos.distance_to(global_position) > scan_radius or not _has_line_of_sight(bullet_pos, null):
			continue
		var flight: Vector2 = bullet.global_transform.x.normalized()
		var travelled: float = float(bullet.get("traveled_distance")) if "traveled_distance" in bullet else scan_radius
		var origin: Vector2 = bullet_pos - flight * travelled
		_investigate_target = Vector2(
				clampf(origin.x, _wander_area().position.x, _wander_area().end.x),
				clampf(origin.y, _wander_area().position.y, _wander_area().end.y))
		_investigating = true
		return


# --- BESCHOTEN SCOUTS (ronde 43, Daan 19 dec) ---
# "Wanneer de scouts beschoten worden, gaan alle dichtbijzijnde scouts meteen af op waar de kogels vandaan
# kwamen, maar ze nemen zichzelf in bescherming indien mogelijk. Zien ze hun doel nog niet, dan sturen ze
# wel de spores die richting op, maar markeren ze het doel nog niet."
# - Waar de kogel vandaan kwam: de plek van de speler (de schutter), een beetje onnauwkeurig (SHOT_GUESS).
# - Wie telt als scout: een unit met ogen (behavior_scan_radius > 0); bij Vanguard zijn dat de scouts
#   (heavy), de spores zijn blind (keuze Claude: geldt zo ook voor kijkers van andere facties).
# - Units met ogen binnen scout_call_radius (zelfde factie, niet al in alarm) krijgen die plek.
#   Elke scout gaat naar dekking: een steen of wrak binnen cover_radius, aan de kant van de schutter
#   bekeken achter de steen. Geen steen = rechtstreeks, en kogels ontwijken (hit_react).
# - Spores (blind, zonder ogen) van de factie binnen spore_call_radius gaan die kant op kijken, zonder
#   alarm en zonder markering. Pas als een scout de speler echt ziet, volgen alarm en markering zoals altijd.
# Prestaties: alleen bij een treffer, via SpatialGrid (geen groepsscan); max SCOUT_CALL_MAX units.
const SHOT_GUESS := 80.0
const SCOUT_CALL_MAX := 24
const COVER_GAP := 30.0


func _shot_origin(hit_dir: Vector2) -> Vector2:
	var shooter: Node2D = Game.active_player
	var origin: Vector2 = shooter.global_position if is_instance_valid(shooter) \
			else global_position - hit_dir.normalized() * clampf(EnemyGun.behavior("hit_seek"), 0.0, 3000.0)
	return _reachable(origin + Vector2(randf_range(-SHOT_GUESS, SHOT_GUESS), randf_range(-SHOT_GUESS, SHOT_GUESS)))


func _scouts_under_fire(origin: Vector2) -> void:
	if not is_inside_tree():
		return
	scout_take_cover(origin)
	var tree: SceneTree = get_tree()
	var called: int = 0
	var scout_reach: float = clampf(EnemyGun.behavior("scout_call_radius"), 0.0, 8000.0)
	var spore_reach: float = clampf(EnemyGun.behavior("spore_call_radius"), 0.0, 8000.0)
	for node in SpatialGrid.near(tree, &"enemies", global_position, maxf(scout_reach, spore_reach)):
		if called >= SCOUT_CALL_MAX:
			break
		# Alleen units met dit script (test_body heeft geen class_name): herkend aan scout_take_cover.
		if not is_instance_valid(node) or node == self or not node.has_method("scout_take_cover"):
			continue
		var unit: Node2D = node as Node2D
		if str(unit.get("faction")) != faction or unit.get("passive") == true or unit.get("alerted") == true \
				or int(unit.get("current_health")) <= 0:
			continue
		var d: float = unit.global_position.distance_to(global_position)
		if float(unit.get("scan_radius")) > 0.0 and d <= scout_reach:
			unit.call("scout_take_cover", origin)
			called += 1
		elif float(unit.get("scan_radius")) <= 0.0 and d <= spore_reach:
			unit.call("go_look_at", origin)  # spore: wel die kant op, geen alarm, geen markering
			called += 1
	if called > 0:
		PlayLog.note_event("scouts beschoten: %d units reageren" % called)


## Naar de schutter toe, via dekking als er een steen of wrak in de buurt is.
func scout_take_cover(origin: Vector2) -> void:
	if alerted or current_health <= 0:
		return
	_hit_react_left = maxf(_hit_react_left, clampf(EnemyGun.behavior("hit_react"), 0.0, 30.0))
	var cover: Vector2 = _cover_from(origin)
	go_look_at(cover if cover != Vector2.INF else origin)


## Gaat kijken bij 'point' (zonder alarm en zonder de speler te markeren).
func go_look_at(point: Vector2) -> void:
	if alerted or current_health <= 0 or passive:
		return
	_investigate_target = _reachable(point)
	_investigating = true


## Een plek achter een steen of wrak (vanaf de schutter gezien), binnen cover_radius. Vector2.INF = geen.
func _cover_from(origin: Vector2) -> Vector2:
	var reach: float = clampf(EnemyGun.behavior("cover_radius"), 0.0, 3000.0)
	if reach <= 0.0:
		return Vector2.INF
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	for node in SpatialGrid.near(get_tree(), &"neutrals", global_position, reach):
		if not is_instance_valid(node) or not node is NeutralBody:
			continue
		var rock: NeutralBody = node as NeutralBody
		if rock.kind == "comet":
			continue
		var away: Vector2 = (rock.global_position - origin).normalized()
		var spot: Vector2 = rock.global_position + away * (rock.radius() + body_radius + COVER_GAP)
		var d: float = global_position.distance_squared_to(spot)
		if d < best_d:
			best_d = d
			best = spot
	return best


# Ziet de vijand de speler? Binnen kijkafstand, en niets ertussen.
func _can_see(player: Node2D) -> bool:
	if scan_radius <= 0.0 or _blind_left > 0.0:
		return false
	if player.has_method("is_hidden_from") and player.is_hidden_from(global_position):
		return false  # sluier: alleen te zien van dichtbij of net na een schot
	# Verliefd, of er ligt een lokdoel: de SPELER is even vergeten (andere doelen, zoals het lokdoel
	# zelf, zien ze gewoon).
	if player == Game.active_player and (_charmed or _lure_active() or _flag_left > 0.0 \
			or (FalseFlag.ignored_by(faction) and _fury_left <= 0.0)):
		return false
	if global_position.distance_to(player.global_position) > scan_radius:
		return false
	return _has_line_of_sight(player.global_position, player)


## Mag deze vijand op 'target' schieten? Zoals _can_see, maar wrakstukken en asteroïden (groep
## "neutrals") houden een schot niet tegen: dan schiet hij er gewoon doorheen of maakt hij ze kapot
## (Daan, 6 dec (11): units bleven stilstaan als er een wrak tussen lag). Muren houden het wel tegen.
func _can_shoot_at(target: Node2D) -> bool:
	if _blind_left > 0.0 or not is_instance_valid(target):
		return false
	if target == Game.active_player:
		if target.has_method("is_hidden_from") and target.is_hidden_from(global_position):
			return false
		if _charmed or _lure_active():
			return false
	return _has_line_of_sight(target.global_position, target, true)


# Een denkbeeldige lijn van de vijand naar een punt. Andere vijanden, loot en de speler zelf
# blokkeren het zicht niet; al het andere (asteroïden, wrakstukken) wel, behalve met
# ignore_neutrals (voor schieten).
func _has_line_of_sight(point: Vector2, target: Node, ignore_neutrals: bool = false) -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	for _attempt in 8:
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, point)
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var collider = hit.get("collider")
		if target != null and collider == target:
			return true
		if collider is Node and (collider == Game.active_player or collider.is_in_group("enemies")
				or collider.is_in_group("targets") or collider.is_in_group("loot")
				or (ignore_neutrals and collider.is_in_group("neutrals"))):
			exclude.append(hit.get("rid"))
			continue
		return false
	return true


# Deze vijand heeft de speler gezien: alle vijanden van zijn factie in deze kamer gaan in de aanval,
# na de communicatievertraging (SSOT world: alarm_communication_delay). Een vijand die het van dit
# type meteen hoort (alarm_instant_from, bijv. organic grunt van heavy en toren) gaat direct.
func _raise_alarm() -> void:
	if alerted or ElementStatus.shock_active(self) or _emp_left > 0.0:
		return  # stroom (7 dec): zolang het effect loopt slaat hij geen alarm
	alerted = true
	_investigating = false
	if faction == "":
		return
	if not passive:
		Achievements.on_spotted()  # ronde 37: achievement "Schim"
	if not passive:
		Sfx.play("scout_alarm", global_position)  # max 1x per 0,5 s (gap), ook als er meer tegelijk alarm slaan
	# Onthouden voor deze kamer, ook voor vijanden die de fabriek hierna nog maakt.
	RunState.set_room_change(LevelManager.current_layer, LevelManager.current_room_index, "alarm_" + faction, true)
	EnemySpawner.signal_activity(faction)  # fabrieken van mijn factie maken even sneller units
	var delay: float = maxf(0.0, Ssot.get_number("world", "alarm_communication_delay", 2.0))
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != self and other.has_method("on_alarm") and "faction" in other and other.faction == faction:
			if delay <= 0.0 or (other.has_method("hears_alarm_instantly_from") and other.hears_alarm_instantly_from(unit_type)):
				other.on_alarm()
			elif other.has_method("on_alarm_delayed"):
				other.on_alarm_delayed(delay)
			else:
				other.on_alarm()


## Hoort deze vijand het alarm van dit unit-type meteen? (SSOT: alarm_instant_from, types met /.)
func hears_alarm_instantly_from(sender_type: String) -> bool:
	var list: String = EnemyStats.text(stat_faction, unit_type, "alarm_instant_from", "")
	for part in list.split("/", false):
		if part.strip_edges().to_lower() == sender_type.to_lower():
			return true
	return false


## Het alarm komt over 'delay' seconden binnen (communicatievertraging). Een eerder bericht wint.
func on_alarm_delayed(delay: float) -> void:
	if alerted or ElementStatus.shock_active(self):
		return
	if _pending_alarm < 0.0 or delay < _pending_alarm:
		_pending_alarm = delay


# Een andere vijand van mijn factie heeft alarm geslagen.
func on_alarm() -> void:
	if ElementStatus.shock_active(self):
		return  # stroom: hoort het alarm niet
	alerted = true
	_investigating = false
	_unseen = 0.0


## Alarm vergeten: de speler is al te lang niet gezien. Ook de kamer onthoudt het alarm dan niet meer,
## zodat nieuwe units van deze factie weer gewoon zwerven.
func _forget_alarm() -> void:
	alerted = false
	_unseen = 0.0
	_leads.clear()
	if faction != "":
		RunState.set_room_change(LevelManager.current_layer, LevelManager.current_room_index, "alarm_" + faction, false)


func _forget_time() -> float:
	return maxf(1.0, Ssot.get_number("world", "alarm_forget_time", DEFAULT_ALARM_FORGET))


## Voor de alarmbalk in de HUD: -1 = geen alarm, 1 = ziet je nu (of blinde jager), daartussen = hoe
## lang het nog duurt voor hij het alarm vergeet (1 = net gezien, bijna 0 = bijna vergeten).
func alarm_level() -> float:
	if not alerted or _charmed or passive or current_health <= 0:
		return -1.0
	if _player_in_sight:
		return 1.0
	if scan_radius <= 0.0:
		# Blind (spore): telt alleen mee zolang hij een spoor volgt, als "zoeken" (half balkje).
		return 0.5 if not _leads.is_empty() else -1.0
	return clampf(1.0 - _unseen / _forget_time(), 0.0, 1.0)


## EMP (Daan, 12 dec): schild leeg en laadt niet op, geen zicht (radar) en geen alarm, zo lang als
## 'seconds' (EMP-wapen 60 s, EMP-mijn 30 s).
var _emp_left: float = 0.0


func emp(seconds: float) -> void:
	_emp_left = maxf(_emp_left, clampf(seconds, 0.0, 120.0))
	if shield != null:
		shield.current = 0.0
	if alerted:
		_forget_alarm()
	_blind_left = maxf(_blind_left, _emp_left)
	_unit_target = null


## Een duw van buitenaf (duwmijn): telt op bij de terugstoot.
func external_push(push: Vector2) -> void:
	if push.is_finite():
		push = FactionBuffs.push(faction, push)  # factiebuff (ronde 34): bijv. Barycenter onwrikbaar
		_knockback += push.limit_length(2000.0)


## Flashbang: een paar seconden de speler én andere units niet zien (zie _update_unit_target).
func blind(seconds: float) -> void:
	# Daan 7 dec: een unit zonder ogen (spore, scan_radius 0) is al blind; een flits doet daar niets.
	if scan_radius <= 0.0:
		return
	_blind_left = maxf(_blind_left, clampf(seconds, 0.0, 60.0))
	_unit_target = null


## Ligt er een lokdoel in de kamer? (Goedkoop: alleen de groep tellen.)
func _lure_active() -> bool:
	return is_inside_tree() and get_tree().get_node_count_in_group("decoys") > 0


## Liefdesdrankje (Daan, 6 dec): vanaf nu hoort deze vijand bij de speler tot hij dood is.
## - Faction wordt "player" (Decoy.ALLY_SIDE): hij valt alle facties aan, zij vallen hem aan,
##   zijn kogels raken de speler niet en jouw kogels gaan door hem heen (weapon_output).
## - Uit de groep "enemies" (houdt de uitgang niet dicht, telt niet als vijand) en uit "saveable":
##   verlaat je de kamer, dan is hij weg (hij komt ook niet terug als vijand).
## - Roze getint, zodat je ziet wie er aan jouw kant staat.
## Let op: zijn stats komen nu van factie "player"; EnemyStats valt dan terug op zijn type.
func charm() -> bool:
	if _charmed or passive or current_health <= 0 or is_queued_for_deletion():
		return false
	_charmed = true
	# Oude stats houden (Daan, 7 dec): de factie voor stats blijft de oude, alleen de kant wisselt.
	_original_faction = faction
	faction = Decoy.ALLY_SIDE
	alerted = false
	_leads.clear()
	_unit_target = null
	_escort_unit = ""
	remove_from_group("enemies")
	remove_from_group("saveable")
	remove_from_group("save_only_on_quit")
	add_to_group("player_allies")
	modulate = Color(1.0, 0.55, 0.85)
	return true


## De factie waar de stats van komen: de oude factie bij een verliefde vijand, anders gewoon faction.
var _original_faction: String = ""
var stat_faction: String:
	get:
		return _original_faction if _charmed and _original_faction != "" else faction


func is_charmed() -> bool:
	return _charmed


# Kamikaze: ontploffen. Raakt alles binnen de straal: de speler, andere vijanden en fabrieken.
func _explode() -> void:
	if _exploding:
		return
	_exploding = true
	var center: Vector2 = global_position
	Sfx.play("explosion_small", center)
	
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	if flash_script != null:
		var flash: Node2D = Node2D.new()
		flash.set_script(flash_script)
		flash.set("radius", explosion_radius)
		get_tree().current_scene.add_child(flash)
		flash.global_position = center
	
	var victims: Array = []
	# Ronde 45 (prestaties): spores ontploffen vaak tegelijk; alleen wat in de buurt is (SpatialGrid).
	for node in SpatialGrid.near_groups(get_tree(), ["targets", "enemies", "neutrals"], center, explosion_radius):
		if node == self or victims.has(node) or not node is Node2D or not node.has_method("take_damage"):
			continue
		if node.global_position.distance_to(center) <= explosion_radius:
			victims.append(node)
	var player = Game.active_player
	if is_instance_valid(player) and player.has_method("take_damage") and not _charmed:
		if player.global_position.distance_to(center) <= explosion_radius:
			victims.append(player)
	
	for victim in victims:
		var push: Vector2 = (victim.global_position - center).normalized()
		# Speellog (ronde 42): ook de speler krijgt de aanvaller mee; de factie alleen bij een andere factie.
		var other_side: bool = "faction" in victim and str(victim.faction) != faction
		DamageCalc.mark_attacker(victim, faction if other_side else "", PlayLog.key_of(self))
		DeathCause.note(victim, DeathCause.name_of(self) + tr(" (ontploffing)"))
		victim.take_damage(DamageCalc.scaled(explosion_damage, DamageCalc.attack_type(self), victim), true, push)
	
	# Spore: een corrosive wolkje blijft hangen (SSOT: explosion_cloud_duration, explosion_cloud_radius,
	# base_corrosive_damage). Leeg of 0 = geen wolkje.
	var cloud_radius: float = EnemyStats.value(stat_faction, unit_type, "explosion_cloud_radius", explosion_radius)
	CorrosiveCloud.spawn(get_tree().current_scene, center,
			EnemyStats.value(stat_faction, unit_type, "explosion_cloud_duration", 0.0),
			cloud_radius if cloud_radius > 0.0 else explosion_radius,
			EnemyStats.value(stat_faction, unit_type, "corrosive_damage", 0.0),
			EnemyStats.value(stat_faction, unit_type, "explosion_cloud_growth", 3.0))
	
	# Zelf dood, en maar een fractie van de loot.
	_loot_factor = kamikaze_loot_factor
	current_health = 0
	call_deferred("_deferred_death", Vector2.ZERO)


# --- 4. SCHADE-AFHANDELING EN ARCADE-FLITS ---
## Schade die de speler krijgt als hij tegen deze vijand aan vliegt: base_damage van het type
## (met _modifier van type en factie). Leeg = 10.
func get_contact_damage() -> float:
	return maxf(0.0, EnemyStats.value(stat_faction, unit_type, "damage", 10.0))


func take_damage(amount: int, flash: bool = true, hit_dir: Vector2 = Vector2.ZERO) -> void:
	if current_health <= 0: 
		return
	# Factiebuff "dodge" (ronde 34): alleen kogeltreffers met een richting, niet zuur/straling.
	if hit_dir != Vector2.ZERO and amount > 0 and FactionBuffs.dodges(faction):
		Sfx.play("unit_dodge", global_position)
		return
		
	# Het schild vangt eerst op; alleen de rest gaat van de levens af.
	var through: int = amount
	if shield != null:
		through = roundi(shield.absorb(amount, DamageCalc.shield_factor_for(self)))
	var health_before: int = current_health
	current_health = max(0, current_health - through)
	# Geluid: helemaal door het schild opgevangen = schildtik, anders een treffer.
	Sfx.play("hit_shield" if through <= 0 and amount > 0 else "hit_enemy", global_position)
	
	# Geraakt worden is een duidelijk teken: een vijand die kan kijken, weet zo dat de speler er is.
	# Hij slaat pas alarm na hit_alarm_delay seconden, zodat je hem nog stil kunt uitschakelen.
	# Een treffer van een andere factie of van iets neutraals (mijn, asteroïde, zuurwolk) zegt niets
	# over de speler: dan geen alarm (6 dec (11)).
	var hit_by_faction: String = DamageCalc.take_hit_by(self)
	_last_hit_by = hit_by_faction
	# Speellog (ronde 42): wat er echt van schild en levens af ging, en door wie.
	PlayLog.damage(self, mini(through, health_before), amount - through, hit_by_faction, DamageCalc.take_hit_who(self))
	_since_hit = 0.0
	if convoy_id != "" and is_inside_tree():
		get_tree().call_group("convoy_" + convoy_id, "convoy_alarm", hit_by_faction == DamageCalc.PLAYER_SIDE)
	if hit_by_faction == DamageCalc.PLAYER_SIDE and not passive and scan_radius > 0.0 and not alerted and not _exploding and _hit_alarm_timer < 0.0:
		_hit_alarm_timer = hit_alarm_delay
	
	# Een treffer geeft een tollende vijand een zetje, linksom of rechtsom.
	if not faces_player:
		spin = clampf(spin + randf_range(-1.0, 1.0) * hit_spin_kick, -tumble_speed_max * 2.0, tumble_speed_max * 2.0)
	
	if flash and has_method("flash_white"):
		call("flash_white")
	elif flash:
		_flash_white()
	
	# Ronde 39 (Daan): geraakt = zelfbescherming. Kogels ontwijken (hit_react seconden, zie _bullet_dodge)
	# en, als hij niets anders te doen heeft, gaan kijken waar het schot vandaan kwam (hit_seek pixels terug).
	if hit_dir != Vector2.ZERO and current_health > 0 and faction != "" and not passive:
		_hit_react_left = clampf(EnemyGun.behavior("hit_react"), 0.0, 30.0)
		if not alerted and not _chases_player():
			_investigate_target = global_position - hit_dir.normalized() * clampf(EnemyGun.behavior("hit_seek"), 0.0, 3000.0)
			_investigating = true
	# Ronde 43 (Daan 19 dec): een scout die door de speler beschoten wordt, roept meteen (ook als hij dit
	# niet overleeft) de scouts in de buurt; die gaan naar waar de kogels vandaan kwamen, via dekking.
	if hit_by_faction == DamageCalc.PLAYER_SIDE and hit_dir != Vector2.ZERO and scan_radius > 0.0 \
			and faction != "" and not passive and not _charmed:
		_scouts_under_fire(_shot_origin(hit_dir))

	if current_health <= 0:
		call_deferred("_deferred_death", hit_dir)


## Ronde 37 (Maik): in de horizon van een zwart gat verdwijnen, zonder loot en zonder wrakstukken.
## Telt wel als dood (kamer en oorlog), anders blijft de kamer dicht. Gebouwen (torens, HQ, fabrieken)
## staan vast en worden niet opgezogen. Geeft true als de unit weg is.
func swallow() -> bool:
	if current_health <= 0 or TestEnemyRespawner.is_building_type(unit_type) or has_meta("final_boss") or not is_inside_tree():
		return false
	current_health = 0
	PlayLog.killed(self, "zwart gat")
	if is_in_group("targets"): remove_from_group("targets")
	if is_in_group("enemies"): remove_from_group("enemies")
	remove_from_group("saveable")
	if not passive:
		RunState.mark_dead(LevelManager.current_layer, LevelManager.current_room_index, name)
		var war: Node = get_node_or_null("/root/FactionWar")
		if war != null:
			war.on_enemy_killed(LevelManager.current_layer, LevelManager.current_room_index)
	queue_free()
	return true


# GECORRIGEERD: Smijt de grunt direct uit de groepen zodat de deuren per direct openvliegen!
func _deferred_death(hit_dir: Vector2) -> void:
	# Uitgestelde dood terwijl de kamer al weg is (bijvoorbeeld: de speler gaat dood door een zwerm
	# spores en de scène wisselt in hetzelfde frame). Dan niets meer onthouden of laten vallen:
	# de kamer bestaat niet meer (Daan, 26 nov: crash op get_tree() == null).
	if not is_inside_tree():
		queue_free()
		return
	# BINGO: Haal de node direct administratief uit de actieve groepen.
	# Dit voorkomt dat queue_free() de deurenteller in game_room.gd een frame lang gijzelt!
	if is_in_group("targets"): remove_from_group("targets")
	if is_in_group("enemies"): remove_from_group("enemies")
	PlayLog.killed(self, _last_hit_by)  # speellog (ronde 42)
	# Geluid per zwaarte (enemy_death_light/medium/heavy; zonder eigen bestand een ontploffing).
	var death_sound: String = "enemy_death_" + unit_type.trim_prefix("unit_")
	Sfx.play(death_sound if Sfx.CATALOG.has(death_sound) else "explosion_small", global_position)
	# Life steal (7 dec): levens terug als de speler de laatste treffer gaf.
	if _last_hit_by == DamageCalc.PLAYER_SIDE:
		CombatSkills.on_enemy_killed_by_player()
	
	# Testvijand: niets onthouden en geen oorlog, wel loot (om loot en samenklonteren te testen).
	if passive:
		_drop_specific_loot(hit_dir)
		queue_free()
		return
	
	# Onthoud in RunState dat deze vijand dood is. RunState bewaart dat voor de hele run.
	RunState.mark_dead(LevelManager.current_layer, LevelManager.current_room_index, name)
	if name == QueenRoom.QUEEN_NAME and not has_meta("final_boss"):
		Achievements.unlock("queen_slayer")  # mini-baas; als eindbaas telt Player.complete_win
		if not RunState.extra.get("egg_hatched", false):
			Achievements.unlock("egg_free")
	# Eindbaas (alien-koningin in de boss room, BossOrder): verslaan = run gewonnen.
	if has_meta("final_boss"):
		Discovery.note("boss", QueenRoom.ID)
		var winner: Node = Game.active_player
		if is_instance_valid(winner) and winner.has_method("win_run"):
			winner.call_deferred("win_run")
	# De factie-oorlog: de factie in deze kamer wordt iets zwakker.
	var war: Node = get_node_or_null("/root/FactionWar")
	if war != null:
		war.on_enemy_killed(LevelManager.current_layer, LevelManager.current_room_index)

	_drop_specific_loot(hit_dir)
	# Wrakstukken: echte stukken van deze unit (Wreckage, world/wreck_pieces per unit_type).
	Wreckage.shatter(self, get_parent(), faction, unit_type, hit_dir)
	queue_free()


# --- 5. SAPPIGE LOOT EXPLOSIE ---
func _drop_specific_loot(hit_dir: Vector2) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	# Het wapen van een commando kan vallen (SSOT: weapon_drop_chance op de type-rij).
	if weapon_id != "" and randf() < clampf(EnemyStats.value(faction, unit_type, "weapon_drop_chance", 0.0), 0.0, 1.0):
		WeaponPickup.spawn(get_tree().current_scene, weapon_id, global_position)
	# Aantal, soort en splatter uit de SSOT (zie Entities/Loot/loot_drops.gd).
	var total_drops: int = LootDrops.roll_count(faction, unit_type)

	# Minder loot: opgeblazen kamikaze (_loot_factor), de zoveelste unit van een eeuwige fabriek
	# (loot_factory_falloff ^ volgnummer) en gedood door een andere factie (loot_other_faction_factor).
	# Bij 0,3 blokje is er 30% kans op 1 blokje.
	var extra: float = _loot_scale_extra()
	var factor: float = _loot_factor * extra
	if factor < 1.0:
		var scaled: float = total_drops * factor
		total_drops = int(floor(scaled)) + (1 if randf() < scaled - floor(scaled) else 0)

	# Oude testvijanden zonder factie houden hun grondstof uit test_body_type.
	var resource: String = LootDrops.resource_id(faction, unit_type, LootResources.normalize(test_body_type))
	PlayLog.loot_source("unit:" + PlayLog._kind_of(self))  # speellog: loot per bron (ronde 42)
	LootDrops.spawn(get_tree().current_scene, global_position, hit_dir, total_drops, resource, LootDrops.splatter_settings(faction, unit_type))
	# Factie-loot (biomass, circuitry ...) bovenop de gewone loot. Een opgeblazen kamikaze geeft geen factie-loot.
	if _loot_factor >= 1.0 and (extra >= 1.0 or randf() < extra):
		LootDrops.spawn_faction_loot(get_tree().current_scene, global_position, hit_dir, faction, unit_type, LootDrops.splatter_settings(faction, unit_type))
		LootDrops.spawn_bonus_loot(get_tree().current_scene, global_position, hit_dir, faction, unit_type, LootDrops.splatter_settings(faction, unit_type))
	# Skill token (Daan 12 dec): de alien-koningin (en later andere minibosses).
	SkillToken.maybe_drop(get_tree().current_scene, global_position, faction + "_" + unit_type)


# Extra loot-factor (1 = alles): eeuwige fabriek en dader. Waarden uit SSOT world, begrensd 0..1.
func _loot_scale_extra() -> float:
	var f: float = 1.0
	if factory_order > 0:
		var falloff: float = clampf(Ssot.get_number("world", "loot_factory_falloff", 1.0), 0.0, 1.0)
		f *= pow(falloff, float(mini(factory_order, 1000)))
	if _last_hit_by != "" and _last_hit_by != faction and _last_hit_by != DamageCalc.PLAYER_SIDE:
		f *= clampf(Ssot.get_number("world", "loot_other_faction_factor", 1.0), 0.0, 1.0)
	return f


# Laat ALLE plaatjes van de vijand even wit oplichten. Eerst werd alleen het eerste plaatje
# met "Sprite" in de naam gebruikt; sinds de nieuwe sprite was dat het oude icoon dat eronder ligt.
func _flash_white() -> void:
	var sprites: Array = []
	for child in find_children("*", "", true, false):
		if (child is Sprite2D or child is AnimatedSprite2D) and child.visible:
			sprites.append(child)
	for s in sprites:
		s.modulate = Color(4.0, 4.0, 4.0, 1.0)
	await get_tree().create_timer(0.055, false).timeout
	for s in sprites:
		if is_instance_valid(s):
			s.modulate = Color.WHITE


## De kamer (RoomBounds.size), met een rand van WANDER_MARGIN.
var _exploring: bool = false

func _explore_chance() -> float:
	if faction == "" or faction == TargetPicker.WILD_FACTION:
		return 0.0
	return clampf(EnemyGun.behavior("explore_chance"), 0.0, 1.0)


static func _wander_area() -> Rect2:
	var room: Vector2 = RoomBounds.size()
	return Rect2(WANDER_MARGIN, WANDER_MARGIN, room.x - 2.0 * WANDER_MARGIN, room.y - 2.0 * WANDER_MARGIN)


## Straal van het schip van de speler (passend bij zijn sprite), voor aanraken.
static func _player_radius(player: Node) -> float:
	if "body_radius" in player:
		return float(player.body_radius)
	return Player.BODY_RADIUS


# --- Bestiary (ronde 32): deze vijand is gezien zodra hij binnen SEEN_DISTANCE van de speler komt ---
const SEEN_DISTANCE := 1000.0
var _seen_noted: bool = false


func _note_seen(player: Node2D) -> void:
	if _seen_noted or faction == "" or unit_type == "" or not is_instance_valid(player):
		return
	if global_position.distance_to(player.global_position) > SEEN_DISTANCE:
		return
	_seen_noted = true
	Discovery.note("faction", faction)
	Discovery.note("unit", "%s:%s" % [faction, unit_type])
	if faction == TargetPicker.WILD_FACTION:
		Discovery.note("neutral", "neutral_wild_aliens")
	elif unit_type == Convoy.CARGO_TYPE:
		Discovery.note("neutral", Convoy.ROW)
