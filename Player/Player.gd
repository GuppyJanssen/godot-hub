extends CharacterBody2D
class_name Player
## De speler: bewegen, draaien, schieten, schild/energie/levens en botsen.
##
## ALLE getallen komen uit de SSOT-rij PLAYER_ROW ("player_base"), met de skills erbovenop
## (StatCalc.player_value). Kolommen die gelezen worden:
##   max_health, max_shield, max_energy                     – maxima
##   base_health_regen, base_energy_regen                   – levens / energie per seconde
##   shield_regen_amount, shield_regen_delay                – schild per seconde, wachttijd na een treffer
##   shield_energy_cost                                     – energie per schildpunt bij herstellen
##   base_speed, base_acceleration, base_friction           – bewegen
##   base_rotation_speed                                    – draaien naar de muis (radialen per seconde)
##   base_damage, base_damage_type                          – rammen: schade aan de vijand en het type
##   base_knockback_force, base_recoil_force                – rammen: duw aan de vijand, terugstoot voor jezelf
## Wapens: zie SsotWeapon (energie per schot = energy_cost_per_dps × schade per schot).
##
## Ontwikkelaarsnotities:
## - Vroeger kwamen de stats uit user://<slot>/Player_Data.tres. Dat is weg: een .tres uit
##   user:// kan een script bevatten dat meteen wordt uitgevoerd (onveilig), en de waarden
##   stonden dubbel naast de sheet. De stand (HP/schild/energie) gaat nu via Game-meta
##   (kamerwissel) en RunState.extra["player_status"] (Continue).
## - Regeneratie gebruikt accumulators, zodat kommagetallen per seconde (0,02 HP/s) kloppen.

@export var weapon_output_scene: PackedScene = preload("res://Entities/Weapon Output/weapon_output.tscn")

var stats: PlayerStats = null
var can_fire: bool = true

var current_weapon_stats: Dictionary = {}
## Toetsen voor de vier wapenvakken: 1 = boven, 2 = rechts, 3 = onder, 4 = links.
const WEAPON_SLOT_KEYS: Array = [KEY_1, KEY_2, KEY_3, KEY_4]
var _weapon_wheel: Node = null
## De SSOT-rij met de stats van de speler.
const PLAYER_ROW := "player_base"
## Afstand tussen twee lopen, in pixels (vorm van het schip, geen balanswaarde).
const MUZZLE_SPACING := 14.0
## Hoe ver voor het midden van het schip de kogels verschijnen (pixels, schaalt mee met het schip).
## Daan 7 dec: de loop mocht verder naar voren (kogels kwamen uit het midden). Alleen uiterlijk, geen balans.
const MUZZLE_FORWARD := 26.0
## Ondergrens voor de tijd tussen schoten, ook met F1 of skills.
const MIN_FIRE_INTERVAL := 0.02
## Rand van de speler als de sprite ontbreekt; anders rekent SpriteFit hem uit (body_radius).
const BODY_RADIUS := 30.0
## Alleen dit deel van de omhullende rechthoek van het schip telt als raakbaar (vleugelpunten niet).
const HITBOX_SHRINK := 0.7
var body_radius: float = BODY_RADIUS
## Duw van buitenaf die blijft hangen en langzaam uitdooft (zwart gat): komt bovenop je eigen
## besturing, zodat de besturing hem niet meteen opeet. Zie external_push().
var _drift: Vector2 = Vector2.ZERO
## Botsingslagen (technisch): de speler botst alleen tegen neutrals (asteroïden, kometen), niet tegen
## vijanden (daarvoor is de hitbox). Laag 1 = vijanden/gebouwen, 2 = neutrals, 3 = speler.
const BODY_LAYER := 4
const NEUTRAL_LAYER := 2
const MAX_DRIFT := 1500.0
## Hoe lang een duw "vers" is (dan dooft hij langzaam), en hoeveel keer je afremming hij daarna uitdooft.
const DRIFT_FRESH_SECONDS := 0.15
const DRIFT_FREE_DECAY := 4.0
var _drift_fresh: float = 0.0

## Golfkanon: tijd tot een golf weer kogels kan wegduwen (telt alleen als het spel loopt).
## Tijd tot het schild weer mag laden (na een treffer).
var _shield_delay_left: float = 0.0
## Is het geluid 'schild laadt weer' al gespeeld sinds de laatste treffer?
var _shield_regen_sounded: bool = true
var _shield_accumulator: float = 0.0
var _health_accumulator: float = 0.0
var _energy_accumulator: float = 0.0
var _shield_energy_debt: float = 0.0
var _shot_ammo_debt: float = 0.0
## Vizier dichter bij de loop dan dit (pixels): gewoon in de kijkrichting schieten (geen rare hoeken).
const MIN_AIM_DISTANCE := 40.0
## Alleen als player_base geen base_accuracy heeft.
const DEFAULT_ACCURACY := 0.25
## EMP van een vijand (SpecialWeapons.emp_pulse, supermijn): schild leeg en laadt zo lang niet op.
var _emp_left: float = 0.0


func emp(seconds: float) -> void:
	_emp_left = maxf(_emp_left, clampf(seconds, 0.0, 120.0))
	if stats != null:
		stats.current_shield = 0
	Sfx.play_ui("shield_down")


## Loopt af na block_shield_regen (de ionenwolk roept dat elke frame aan). Alleen voor de HUD.
var _shield_blocked_left: float = 0.0
const SHIELD_BLOCK_SHOW := 0.15
var _dead: bool = false
var camera: GameCamera = null
## Het vizier; draaien en de camera volgen dit punt in plaats van de muis op het scherm.
var crosshair: Crosshair = null
## Tweede vuurknop (L2 / rechtermuisknop): opladen of laten ontploffen, per wapen. Zie alt_fire.gd.
var _alt_fire: AltFire = null
## Het schip in beeld (Player/player_sprite.gd): vliegen, weinig HP, ontploffen, schaduw.
var _visual: Node = null
## Onder deze fractie van de max HP knipperen de lampjes (SSOT player_base: low_health_fraction).
const LOW_HEALTH_FRACTION := 0.25


func _ready() -> void:
	# Meegenomen toestand (RunState, ronde 32): herladen gaat verder na een kamerwissel of laden.
	# Uitgesteld: het actieve wapen staat pas na _ready vast.
	add_to_group("carried_saveable")
	RunState.restore_carried.call_deferred(self)
	# Skills Infiltrator (levensbalken in een cirkel) en Glitch drive (sprong naar een andere kamer), ronde 29.
	InfiltratorOverlay.attach(self)
	ReloadBar.attach(self)  # herlaadbalkje onder het schip (ronde 30)
	WreckScanner.attach(self)  # wrakken scannen voor de bestiary (ronde 32)
	RoomScout.attach(self)
	AegisOrbs.attach(self)  # skill Aegis: schildjes om het schip (ronde 31)  # skill Verkenner: wat zit er in de kamers hiernaast (ronde 30)
	GlitchDrive.attach(self)
	FalseFlag.attach(self)  # ronde 46: skill Valse vlag (vermomming)
	HelperDrones.attach(self)  # drone helpers als weapon_drones in een vak zit (ronde 34)
	# Uitgerekende schaduw onder het schip (DropShadow, world/shadow_*). Uitgesteld: de sprite moet er zijn.
	(func() -> void: DropShadow.attach(self, 1.2)).call_deferred()
	# Bovenaanzicht: "floating". In de standaardstand (grounded, voor platformspellen) ziet Godot wat
	# eronder zit als vloer en neemt hij de snelheid van die "vloer" over, waardoor units naar beneden
	# schoten (Daan, 26 nov). Zo is er geen boven/onder meer.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if is_instance_valid(Game):
		Game.active_player = self
	# Asteroïde-grijper (skill_grabber): doet pas iets met punten in de skill. Zie asteroid_grabber.gd.
	var grabber := AsteroidGrabber.new()
	grabber.name = "AsteroidGrabber"
	grabber.player = self
	add_child(grabber)
	# Alt fire (weapon_alt_fire / alt_fire_settings in de SSOT).
	_alt_fire = AltFire.new()
	_alt_fire.name = "AltFire"
	_alt_fire.player = self
	add_child(_alt_fire)
	# Het schip in beeld (child "Ship"). Bouwt zijn animaties in zijn eigen _ready, dus die zijn er al.
	_visual = get_node_or_null("Ship")
	# Hitbox passend bij de sprite van het schip.
	var fitted: float = SpriteFit.fit(self, HITBOX_SHRINK)
	if fitted > 0.0:
		body_radius = fitted
	_add_body_shape()

	# 1. Skills (gekocht + run-punten) in Mods zetten, vóór de stats worden uitgerekend.
	SkillEffects.refresh_from_save()
	if not RunState.run_points_changed.is_connected(_on_run_points_changed):
		RunState.run_points_changed.connect(_on_run_points_changed)

	# 2. Stats uit de SSOT en de stand van deze run.
	stats = PlayerStats.new()
	_refresh_max_stats()
	_restore_status()

	# 3. Wachten tot de LevelManager en het SaveSystem klaar zijn.
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return

	# 4. Het wapen uit het gekozen wapenvak van deze run.
	Game.active_weapon_key = RunState.selected_weapon()
	_load_weapon_stats(Game.active_weapon_key)
	_weapon_wheel = load("res://Systems/weapon_wheel.gd").new()
	add_child(_weapon_wheel)
	# Camera (kijkt mee in de muisrichting, binnen de kamer) en vizier. Zie game_camera.gd en crosshair.gd.
	camera = GameCamera.new()
	add_child(camera)
	crosshair = Crosshair.new()
	add_child(crosshair)
	# Uit een kamerwissel: zelfde draaiing en mikpunt als in de vorige kamer (Daan, 6 dec: links mikken
	# en links de kamer uit gaf in de nieuwe kamer een mikpunt rechts van het schip).
	if Game.has_meta("transit_health") and Game.has_meta("transit_aim"):
		var aim: Variant = Game.get_meta("transit_aim")
		var rot: float = SaveSystem._safe_float(Game.get_meta("transit_rotation", global_rotation))
		if is_finite(rot):
			global_rotation = wrapf(rot, -PI, PI)
		if aim is Vector2 and (aim as Vector2).is_finite():
			crosshair.preset_offset(aim)

	if Game.should_load_run:
		call_deferred("_force_continue_position")

	# Uit een kamerwissel: het schild begint pas na de wachttijd te laden.
	if Game.has_meta("transit_health"):
		_shield_delay_left = _stat("shield_regen_delay", 3.0)


func _exit_tree() -> void:
	# Voor de volgende kamer (alleen gebruikt zolang er ook transit_health is, dus bij een kamerwissel).
	Game.set_meta("transit_rotation", global_rotation)
	if is_instance_valid(crosshair):
		Game.set_meta("transit_aim", crosshair.aim_offset)
	if RunState.run_points_changed.is_connected(_on_run_points_changed):
		RunState.run_points_changed.disconnect(_on_run_points_changed)


# ---------------------------------------------------------------- stats

## Een duw van buitenaf (bijvoorbeeld een zwart gat), in pixels per seconde erbij.
## cap (ronde 36, zonnewind): hoe ver de duw in zijn eigen richting hooguit oploopt (px/s); standaard
## MAX_DRIFT. Zo neemt wind je stevig mee zonder dat de snelheid eindeloos blijft groeien.
func external_push(push: Vector2, cap: float = MAX_DRIFT) -> void:
	if not push.is_finite() or push == Vector2.ZERO:
		return
	var dir: Vector2 = push.normalized()
	var along: float = _drift.dot(dir)
	var room_left: float = maxf(0.0, minf(cap, MAX_DRIFT) - along)
	_drift = (_drift + dir * minf(push.length(), room_left)).limit_length(MAX_DRIFT)
	_drift_fresh = DRIFT_FRESH_SECONDS


## Zwart gat (7 dec): remt de duw en de eigen snelheid af, behalve het deel dat naar 'inward' wijst.
## amount 0..1 = deel dat er deze frame af gaat.
func damp_drift(inward: Vector2, amount: float) -> void:
	if not inward.is_finite() or amount <= 0.0:
		return
	var a: float = clampf(amount, 0.0, 0.9)
	var keep_in: Vector2 = inward * maxf(0.0, _drift.dot(inward))
	_drift = keep_in + (_drift - keep_in) * (1.0 - a)
	var v_in: Vector2 = inward * maxf(0.0, velocity.dot(inward))
	velocity = v_in + (velocity - v_in) * (1.0 - a * 0.5)


## Een botsvorm voor het schip zelf, zodat je tegen asteroïden aan vliegt (en ze kunt duwen).
## Alleen tegen neutrals: met vijanden botsen gaat nog steeds via de hitbox (rammen).
func _add_body_shape() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			return
	var circle := CircleShape2D.new()
	circle.radius = maxf(4.0, body_radius * 0.8)
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	collision_layer = BODY_LAYER
	collision_mask = NEUTRAL_LAYER


func _stat(stat_name: String, fallback: float) -> float:
	return StatCalc.player_value(PLAYER_ROW, stat_name, fallback)


## Max levens/schild/energy per piloot (Daan 12 dec): staat er op de rij van de gekozen piloot een
## waarde in max_health / max_shield / max_energy, dan is dat zijn basis in plaats van player_base.
## Skills en de procenten van de piloot (bijv. Thomas max_health_modifier) komen er nog bovenop.
func _max_stat(stat_name: String, fallback: float) -> float:
	var pilot: String = RunState.run_character()
	if Characters.is_valid(pilot) and Ssot.has_value(pilot, stat_name):
		var own: float = clampf(Ssot.get_number(pilot, stat_name, fallback), 1.0, 100000.0)
		return StatCalc.player_value_from(PLAYER_ROW, stat_name, own)
	return _stat(stat_name, fallback)


## Hoeveel de echte max boven de basis-max ligt (basis = piloot-rij of player_base, zonder skills).
func _above_base(stat_name: String, fallback: float, current_max: int) -> float:
	var pilot: String = RunState.run_character()
	var row: String = pilot if Characters.is_valid(pilot) and Ssot.has_value(pilot, stat_name) else PLAYER_ROW
	return maxf(0.0, float(current_max) - Ssot.get_number(row, stat_name, fallback))


## Maxima uit de SSOT (met skills). Huidige waarden worden zo nodig begrensd.
func _refresh_max_stats() -> void:
	if stats == null:
		return
	stats.max_health = maxi(1, roundi(_max_stat("max_health", 100.0)))
	stats.max_shield = maxi(0, roundi(_max_stat("max_shield", 50.0)))
	stats.max_energy = maxi(0, roundi(_max_stat("max_energy", 100.0)))
	stats.current_health = clampi(stats.current_health, 0, stats.max_health)
	stats.current_shield = clampi(stats.current_shield, 0, stats.max_shield)
	stats.current_energy = clampi(stats.current_energy, 0, stats.max_energy)


## Zet HP, schild en energie: uit een kamerwissel, uit een Continue, of vol bij een nieuwe run.
func _restore_status() -> void:
	var source: Dictionary = {}
	if Game.has_meta("transit_health"):
		source = {
			"health": Game.get_meta("transit_health"),
			"shield": Game.get_meta("transit_shield", stats.max_shield),
			"energy": Game.get_meta("transit_energy", stats.max_energy),
		}
	elif Game.should_load_run:
		source = SaveSystem.dict_or_empty(RunState.extra.get("player_status"))

	if source.is_empty():
		# Begin van een run (Daan 12 dec): start_health / start_shield / start_energy op player_base
		# (plus skills uit de T0,5-laag). Leeg = vol.
		# Wat skills of de piloot bovenop de basis-max doen (bijv. Thomas +25% levens), krijg je bij de
		# start ook (Daan 12 dec: anders loopt het schild meteen vol en lijkt de startwaarde een fout).
		stats.current_health = clampi(roundi(_stat("start_health", float(stats.max_health)) + _above_base("max_health", 100.0, stats.max_health)), 1, stats.max_health)
		stats.current_shield = clampi(roundi(_stat("start_shield", float(stats.max_shield)) + _above_base("max_shield", 50.0, stats.max_shield)), 0, stats.max_shield)
		stats.current_energy = clampi(roundi(_stat("start_energy", float(stats.max_energy)) + _above_base("max_energy", 100.0, stats.max_energy)), 0, stats.max_energy)
		return
	stats.current_health = clampi(SaveSystem._safe_int(source.get("health", stats.max_health)), 1, stats.max_health)
	stats.current_shield = clampi(SaveSystem._safe_int(source.get("shield", stats.max_shield)), 0, stats.max_shield)
	stats.current_energy = clampi(SaveSystem._safe_int(source.get("energy", stats.max_energy)), 0, stats.max_energy)


## Thuisplaneet: alles vol (game_room roept dit aan als je van boven in de Zuidpool aankomt).
## --- EENMALIGE ITEMS (SingleUseItems, Daan 6 dec) ---
## Nova-ster: zo lang onkwetsbaar. Het schip knippert in regenboogkleuren (zie _update_invulnerable).
var _invulnerable_left: float = 0.0

## Onzichtbaarheid (item): vijanden en torens zien je niet. Het schip is dan half doorzichtig.
var _hidden_left: float = 0.0

func make_hidden(seconds: float) -> void:
	_hidden_left = maxf(_hidden_left, clampf(seconds, 0.0, 60.0))


func is_hidden() -> bool:
	return _hidden_left > 0.0


## Sluier (Daan, 6 dec): ben je vanaf 'from' te zien? Ook onzichtbaar word je gespot als een vijand
## dichterbij komt dan item_power van item_invisibility (pixels, standaard 150), of kort nadat je
## geschoten hebt (item_side_seconds van item_invisibility; leeg = HIDDEN_SHOT_REVEAL). Niet onzichtbaar = altijd te zien.
## Nevelwapen (weapon_type "spray"): verschil per druppel (factor op snelheid, bereik, grootte).
const SPRAY_SPEED_RANGE := Vector2(0.65, 1.15)
const SPRAY_RANGE_RANGE := Vector2(0.7, 1.1)
const SPRAY_SIZE_RANGE := Vector2(0.6, 1.1)
const HIDDEN_REVEAL_DISTANCE := 150.0
const HIDDEN_SHOT_REVEAL := 1.0
var _reveal_left: float = 0.0

func is_hidden_from(from: Vector2) -> bool:
	# Stofwolk (Daan 12 dec): in het stof zien vijanden je pas van dichtbij.
	if SpaceZone.player_dust_left > 0.0 and global_position.distance_to(from) > SpaceZone.setting("dust_reveal"):
		return true
	# Infiltrator 100+ (ronde 30): verstopt bij een wrak.
	if InfiltratorOverlay.wreck_hidden(self, from):
		return true
	if _hidden_left <= 0.0 or _reveal_left > 0.0:
		return false
	var reveal: float = clampf(Ssot.get_number("item_invisibility", "item_power", HIDDEN_REVEAL_DISTANCE), 0.0, 1000.0)
	return global_position.distance_to(from) > reveal


## Doorzichtig als je verstopt bent (Daan 13 dec, ronde 31): Sluier zoals altijd (0,35; net geschoten 0,6);
## in een stofwolk of verstopt bij een wrak (Infiltrator) half doorzichtig (HIDDEN_ALPHA). Alleen de alpha
## wordt gezet, zodat de regenboog van onkwetsbaar (_update_invulnerable, eerder in de frame) blijft.
const HIDDEN_ALPHA := 0.5
## Teller voor Aegis: hoeveel kogels sinds de laatste met een schildje.
var _aegis_count: int = 0
var _alpha_set: bool = false


func _update_hidden(delta: float) -> void:
	if _hidden_left > 0.0:
		_hidden_left = maxf(0.0, _hidden_left - delta)
		_reveal_left = maxf(0.0, _reveal_left - delta)
	var vis: CanvasItem = _visual as CanvasItem
	if vis == null:
		return
	if _hidden_left > 0.0:
		# Net geschoten: iets minder doorzichtig, zodat je ziet dat je even te spotten bent.
		vis.modulate.a = 0.6 if _reveal_left > 0.0 else 0.35
		_alpha_set = true
	elif SpaceZone.player_dust_left > 0.0 or InfiltratorOverlay.stealth_active():
		vis.modulate.a = HIDDEN_ALPHA
		_alpha_set = true
	elif _alpha_set:
		# Alleen terugzetten als wij hem veranderd hadden (andere effecten mogen de alpha ook gebruiken).
		vis.modulate.a = 1.0
		_alpha_set = false


func make_invulnerable(seconds: float) -> void:
	_invulnerable_left = maxf(_invulnerable_left, clampf(seconds, 0.0, 60.0))


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


## Reparatiekit / schildlading / energiecel: een deel (0..1) van de balk erbij, nooit boven het maximum.
## Daan 6 dec: 25% per item (SSoT item_power).
func restore(health_fraction: float, shield_fraction: float, energy_fraction: float) -> void:
	if stats == null or _dead:
		return
	_refresh_max_stats()
	stats.current_health = mini(stats.max_health, stats.current_health + roundi(stats.max_health * clampf(health_fraction, 0.0, 1.0)))
	stats.current_shield = mini(stats.max_shield, stats.current_shield + roundi(stats.max_shield * clampf(shield_fraction, 0.0, 1.0)))
	stats.current_energy = mini(stats.max_energy, stats.current_energy + roundi(stats.max_energy * clampf(energy_fraction, 0.0, 1.0)))
	_publish_status()


func _update_invulnerable(delta: float) -> void:
	if _invulnerable_left <= 0.0:
		return
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	var vis: CanvasItem = _visual as CanvasItem
	if vis == null:
		return
	if _invulnerable_left <= 0.0:
		vis.modulate = Color.WHITE
	else:
		# Regenboog; de laatste 1,5 s knippert hij als waarschuwing dat het bijna op is.
		var hue: float = fmod(Time.get_ticks_msec() / 400.0, 1.0)
		var blink: bool = _invulnerable_left < 1.5 and int(Time.get_ticks_msec() / 100.0) % 2 == 0
		vis.modulate = Color.WHITE if blink else Color.from_hsv(hue, 0.55, 1.0)


func full_repair() -> void:
	if stats == null:
		return
	_refresh_max_stats()
	stats.current_health = stats.max_health
	stats.current_shield = stats.max_shield
	stats.current_energy = stats.max_energy
	_publish_status()


func _on_run_points_changed(_skill_id: String, _total: float) -> void:
	SkillEffects.refresh_from_save()
	_refresh_max_stats()
	reload_weapon_stats()


# ---------------------------------------------------------------- elk frame

func _physics_process(delta: float) -> void:
	if not is_inside_tree() or get_tree() == null or get_tree().paused or _dead:
		return
	_shield_blocked_left = maxf(0.0, _shield_blocked_left - delta)
	_update_invulnerable(delta)
	_update_hidden(delta)
	_decoy_cooldown_left = maxf(0.0, _decoy_cooldown_left - delta)
	_update_bow_wave(delta)
	MagnetItems.tick(self, delta)  # magneet-items (7 dec), rekent zelf maar 20x per seconde
	EnergyHarvest.tick(self, velocity.length(), _stat("speed", 300.0), delta)  # zonnewind (Energy-oogst)
	_update_heat(delta)

	# Element-effecten op de speler (ElementStatus, 7 dec (16)): ijs = alles trager (draaien, vliegen,
	# schieten), stroom = even onreactief (niet sturen, draaien of schieten).
	var cold: float = ElementStatus.slow_factor(self)
	var stunned: bool = ElementStatus.is_stunned(self)

	# 1. Draaien naar de muis, met de draaisnelheid uit de SSOT.
	var turn_speed: float = 0.0 if stunned else _stat("rotation_speed", 10.0) * cold
	# Naar waar je met de muis heen wil mikken; het vizier zelf draait met het schip mee.
	var aim_at: Vector2 = crosshair.target_point() if is_instance_valid(crosshair) else get_global_mouse_position()
	var target_angle: float = (aim_at - global_position).angle()
	global_rotation = rotate_toward(global_rotation, target_angle, maxf(0.0, turn_speed) * delta)

	# 2. Bewegen (ijs/schaatsen): versnellen naar de topsnelheid, afremmen zonder invoer.
	# WASD of de linker stick (move_*, zie InputDevice). De stick is analoog: half = halve kracht.
	# De pijltjes kiezen wapens, dus die sturen niet meer.
	var input_dir: Vector2 = Vector2.ZERO if stunned else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()
	_update_visual(input_dir != Vector2.ZERO)

	var current_accel: float = _stat("acceleration", 1600.0) * Game.debug_acceleration_multiplier
	var current_friction: float = _stat("friction", 300.0) * Game.debug_friction_multiplier
	var current_max_speed: float = _stat("speed", 450.0) * Game.debug_max_speed_multiplier * cold
	current_accel *= cold
	if input_dir != Vector2.ZERO:
		velocity = velocity.move_toward(input_dir * current_max_speed, current_accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, current_friction * delta)
	velocity += _drift
	var pre_slide: Vector2 = velocity
	move_and_slide()
	velocity -= _drift
	# De duw van buitenaf dooft uit: zolang hij nog duwt half zo snel als je eigen afremming, en zodra er
	# niets meer duwt (je bent uit het zwarte/witte gat) veel sneller (Daan 7 dec: het effect bleef te
	# lang doorwerken).
	_drift_fresh = maxf(0.0, _drift_fresh - delta)
	var drift_decay: float = 0.5 if _drift_fresh > 0.0 else DRIFT_FREE_DECAY
	_drift = _drift.move_toward(Vector2.ZERO, maxf(current_friction, 1.0) * drift_decay * delta)
	# Tegen een asteroïde aan vliegen duwt hem weg (zwaardere bewegen minder).
	NeutralPopulator.push_neutrals(self, pre_slide, current_accel)

	# 3. Herstel: schild, levens en energie. En de cooldown van kogels wegduwen (golfkanon).
	_regenerate(delta)

	# 4. Kamergrenzen (Systems/room_bounds.gd).
	if is_instance_valid(LevelManager):
		# Zelfde regel als de deuren (Daan, 4 dec 2026): units, en fabrieken die nog produceren.
		var enemies_alive: bool = EnemySpawner.exit_blockers(get_tree()) > 0
		RoomBounds.apply(self, body_radius, enemies_alive)

	# 5. Herladen en schieten (full-auto: knop vasthouden, semi: per klik). Niet tijdens het opladen van alt fire.
	if not stunned:
		_update_reload(delta)
	var alt_charging: bool = is_instance_valid(_alt_fire) and _alt_fire.is_charging()
	# Ronde 43: een straalwapen (Maser) schiet geen kogels; de straal zit in AltFire.
	var weapon_is_beam: bool = float(current_weapon_stats.get("is_beam", 0.0)) == 1.0
	if can_fire and not alt_charging and not stunned and not weapon_is_beam:
		var weapon_is_auto: bool = float(current_weapon_stats.get("is_full_auto", 0.0)) == 1.0
		if weapon_is_auto:
			if Input.is_action_pressed("fire_primary"):
				fire_primary_weapon()
		elif Input.is_action_just_pressed("fire_primary"):
			fire_primary_weapon()

	# 6. De stand doorgeven: aan Game (kamerwissel) en RunState (Continue).
	_publish_status()


func _regenerate(delta: float) -> void:
	if stats == null:
		return
	var god: bool = Game.debug_is_invincible

	# Schild: na de wachttijd 'shield_regen_amount' per seconde, zolang er energie is.
	if _emp_left > 0.0:
		_emp_left -= delta  # EMP: schild uit en laadt niet op
	elif _shield_delay_left > 0.0:
		_shield_delay_left -= delta
	elif ElementStatus.shock_active(self):
		pass  # stroom: het schild laadt niet op zolang het effect loopt
	elif stats.current_shield < stats.max_shield and (stats.current_energy > 0 or god):
		# Geluid: het schild begint weer te laden (één keer per keer, niet elke frame).
		if not _shield_regen_sounded:
			_shield_regen_sounded = true
			Sfx.play_ui("shield_regen")
		_shield_accumulator += maxf(0.0, _stat("shield_regen_amount", 5.0)) * delta
		var points: int = mini(int(_shield_accumulator), stats.max_shield - stats.current_shield)
		if points > 0:
			_shield_accumulator -= points
			stats.current_shield += points
			if not god:
				_shield_energy_debt += points * maxf(0.0, _stat("shield_energy_cost", 0.1))
				var energy_cost: int = int(_shield_energy_debt)
				if energy_cost > 0:
					_shield_energy_debt -= energy_cost
					stats.current_energy = maxi(0, stats.current_energy - energy_cost)
	else:
		_shield_accumulator = 0.0

	# Levens per seconde (0 = geen herstel).
	if stats.current_health < stats.max_health:
		_health_accumulator += maxf(0.0, _stat("health_regen", 0.0)) * delta
		var hp: int = int(_health_accumulator)
		if hp > 0:
			_health_accumulator -= hp
			stats.current_health = mini(stats.max_health, stats.current_health + hp)
	else:
		_health_accumulator = 0.0

	# Energie per seconde.
	if stats.current_energy < stats.max_energy:
		_energy_accumulator += maxf(0.0, _stat("energy_regen", 0.0)) * delta
		var en: int = int(_energy_accumulator)
		if en > 0:
			_energy_accumulator -= en
			stats.current_energy = mini(stats.max_energy, stats.current_energy + en)
	else:
		_energy_accumulator = 0.0


func _publish_status() -> void:
	if stats == null:
		return
	Game.set_meta("transit_health", stats.current_health)
	Game.set_meta("transit_shield", stats.current_shield)
	Game.set_meta("transit_energy", stats.current_energy)
	if RunState.active:
		RunState.extra["player_status"] = {
			"health": stats.current_health,
			"shield": stats.current_shield,
			"energy": stats.current_energy,
		}


# ---------------------------------------------------------------- wapens

# Scrollen bladert door de vakken met een wapen, 1 t/m 4 of de pijltjes/D-pad (boven, rechts, onder,
# links) kiezen een vak. Het wiel is dan even zichtbaar.
# Scheepsmodules (zie ShipModules): Alt of L1 vasthouden = modulemodus. Dan kiezen 1-4 / de pijltjes /
# de D-pad een modulevak (nog een keer hetzelfde vak = aan/uit), en G / vierkantje dropt de gekozen module.
# Alt + scrollen bladert door de modules. Het wiel toont dan de modules.
func _unhandled_input(event: InputEvent) -> void:
	if InputDevice.is_module_drop(event):
		drop_selected_module()
		get_viewport().set_input_as_handled()
		return
	if InputDevice.is_module_modifier_press(event):
		on_modules_changed()  # Alt / L1 net ingedrukt: laat de modules even zien (niet afgehandeld)
	var modules_mode: bool = InputDevice.module_modifier_held()
	var arrow_slot: int = InputDevice.weapon_slot_for(event)
	if arrow_slot >= 0 and modules_mode:
		RunState.press_module_slot(arrow_slot)
		on_modules_changed()
		get_viewport().set_input_as_handled()
		return
	if arrow_slot >= 0:
		RunState.select_weapon_slot(arrow_slot)
		on_weapons_changed()
		get_viewport().set_input_as_handled()
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if mouse_event != null and mouse_event.pressed:
		var scroll: int = 0
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll = 1
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll = -1
		# Zijwaarts scrollen (kantelwiel) met Alt telt ook.
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			scroll = 1 if mouse_event.alt_pressed else 0
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			scroll = -1 if mouse_event.alt_pressed else 0
		if scroll != 0 and mouse_event.alt_pressed:
			RunState.cycle_module(scroll)
			on_modules_changed()
			get_viewport().set_input_as_handled()
			return
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			RunState.cycle_weapon(1)
			on_weapons_changed()
			get_viewport().set_input_as_handled()
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			RunState.cycle_weapon(-1)
			on_weapons_changed()
			get_viewport().set_input_as_handled()
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo:
		var slot: int = WEAPON_SLOT_KEYS.find(key_event.keycode)
		if slot >= 0 and modules_mode:
			RunState.press_module_slot(slot)
			on_modules_changed()
			get_viewport().set_input_as_handled()
		elif slot >= 0:
			RunState.select_weapon_slot(slot)
			on_weapons_changed()
			get_viewport().set_input_as_handled()


## Na een moduleswissel, een nieuwe module of een ruil: toon het wiel met de modules.
## (Er hoeft niets herladen te worden: elke kogel kijkt zelf welke modules aan staan.)
func on_modules_changed() -> void:
	if is_instance_valid(_weapon_wheel):
		_weapon_wheel.show_wheel(true)


## Laat de gekozen module op de grond vallen, waar het schip nu is. Je kunt hem weer oppakken
## (eerst even wegvliegen en terugkomen: zie WeaponPickup.PICKUP_DELAY).
func drop_selected_module() -> void:
	var module_id: String = RunState.remove_selected_module()
	if module_id == "":
		return
	var pickup: Node2D = WeaponPickup.spawn_module(get_tree().current_scene, module_id, global_position) as Node2D
	if pickup != null:
		pickup.global_position = global_position
	on_modules_changed()


## Laadt de stats van het huidige wapen opnieuw (bijvoorbeeld na een F1-instelling of skill).
func reload_weapon_stats() -> void:
	_load_weapon_stats(Game.active_weapon_key)


## Na een wissel, een nieuw wapen of een ruil: laad het gekozen wapen en toon het wiel.
func on_weapons_changed() -> void:
	var weapon: String = RunState.selected_weapon()
	if weapon != Game.active_weapon_key:
		Game.active_weapon_key = weapon
		_load_weapon_stats(weapon)
	if is_instance_valid(_weapon_wheel):
		_weapon_wheel.show_wheel()


## Vult current_weapon_stats uit de SSOT (via SsotWeapon, met skills).
## De sleutels blijven hetzelfde, want de kogel en het F1-scherm lezen ze.
func _load_weapon_stats(weapon_key: String) -> void:
	if not Ssot.has_row(weapon_key):
		push_warning("PLAYER: wapen '%s' staat niet in de SSOT; terug naar het startwapen." % weapon_key)
		weapon_key = RunState.STARTER_WEAPON
	var w: SsotWeapon = SsotWeapon.from_ssot(weapon_key, true)
	# Wapens kosten geen energy meer (Daan, 7 dec (17)). Een opgeraapt wapen heeft munitie (RunState,
	# kolom base_ammo); uit de winkel of de skill tree: oneindig. Zie RunState "MUNITIE".
	var from_tree: bool = WeaponUnlocks.is_unlocked(weapon_key, SaveSystem.new().get_loaded_meta_progress())
	current_weapon_stats = {
		"from_skill_tree": from_tree,
		"damage": w.damage,
		"base_fire_rate": w.fire_interval,
		"weapon_range": w.weapon_range,
		"bullet_speed": w.projectile_speed,
		"size_multiplier": w.size,
		"is_full_auto": 1.0 if w.full_auto else 0.0,
		"bullet_per_shot": w.bullets_per_shot,
		"muzzle_count": w.muzzle_count,
		"bullet_spread": w.spread_degrees,
		"damage_type": w.damage_type,
		"pierce_count": w.pierce_count,
		"clip_size": w.clip_size,
		"damage_min": w.damage_min,
		"damage_max": w.damage_max,
		"reload_time": w.reload_time,
		"bounce_count": w.bounce_count,
		"bounce_damage_multiplier": w.bounce_damage_multiplier,
		"damage_over_time": w.damage_over_time,
		"damage_over_time_seconds": w.damage_over_time_seconds,
		"knockback_force": w.knockback_force,
		"explosion_damage": w.explosion_damage,
		"explosion_radius": w.explosion_radius,
		"is_push": 1.0 if w.is_push else 0.0,
		"special": w.special,
		"cluster_count": w.cluster_count,
		"cluster_damage": w.cluster_damage,
		"is_spray": 1.0 if w.is_spray else 0.0,
		"is_beam": 1.0 if w.is_beam else 0.0,
		"bullet_push": w.bullet_push,
		"bullet_push_cooldown": w.bullet_push_cooldown,
		"homing_turn": w.homing_turn,
		"bullet_shield": w.bullet_shield,
		"shield_break": w.shield_break,
		"projectile_health": w.projectile_health,
		"sticky": 1.0 if w.sticky else 0.0,
	}
	# Ronde 37: wapen-level (dubbel gevonden gekocht wapen): meer schade, sneller vuren, verder.
	var lvl: int = RunState.weapon_level(weapon_key)
	if lvl > 0:
		var dmg: float = 1.0 + lvl * RowSettings.number("world", "weapon_level_damage", 0.15, 0.0, 5.0)
		for key in ["damage", "damage_min", "damage_max", "explosion_damage", "cluster_damage"]:
			current_weapon_stats[key] = current_weapon_stats[key] * dmg
		current_weapon_stats["base_fire_rate"] = current_weapon_stats["base_fire_rate"] / (1.0 + lvl * RowSettings.number("world", "weapon_level_fire_rate", 0.1, 0.0, 5.0))
		current_weapon_stats["weapon_range"] = current_weapon_stats["weapon_range"] * (1.0 + lvl * RowSettings.number("world", "weapon_level_range", 0.1, 0.0, 5.0))
	# F1 Weapon Mode: 1 = altijd auto, 2 = altijd semi, 0 = wat het wapen in de SSOT heeft.
	if Game.debug_weapon_mode == 1:
		current_weapon_stats["is_full_auto"] = 1.0
	elif Game.debug_weapon_mode == 2:
		current_weapon_stats["is_full_auto"] = 0.0


## overrides (alleen alt fire, zie AltFire): single = één kogel uit één loop zonder spreiding;
## damage_mult, speed_mult, range_mult, size_mult = vermenigvuldigers voor dit ene schot.
func fire_primary_weapon(overrides: Dictionary = {}) -> void:
	InfiltratorOverlay.note_shot()  # schieten verbreekt de stealth bij wrakken even (ronde 30)
	if not weapon_output_scene or stats == null:
		return

	# Munitie: een opgeraapt wapen kost per schot munitie (de alt fire met een vermenigvuldiger meer).
	var damage_mult: float = maxf(0.0, float(overrides.get("damage_mult", 1.0)))
	var speed_mult: float = maxf(0.0, float(overrides.get("speed_mult", 1.0)))
	var range_mult: float = maxf(0.0, float(overrides.get("range_mult", 1.0)))
	var size_mult: float = maxf(0.0, float(overrides.get("size_mult", 1.0)))
	var single: bool = bool(overrides.get("single", false))
	# Magazijn (Daan, 12 dec): tijdens herladen niet schieten; leeg = vanzelf herladen.
	if is_reloading():
		return
	if _clip() > 0 and RunState.mag_left(str(Game.active_weapon_key), _clip()) <= 0:
		start_reload()
		return

	can_fire = false
	_heat_time = 0.0  # Heat build-up: schieten laat de warmte weglopen
	if _hidden_left > 0.0:
		# schieten verraadt je, ook met de sluier (item_invisibility, kolom item_side_seconds, 7 dec)
		_reveal_left = clampf(Ssot.get_number("item_invisibility", "item_side_seconds", HIDDEN_SHOT_REVEAL), 0.0, 10.0)

	var bullets_to_spawn: int = 1 if single else maxi(1, int(current_weapon_stats.get("bullet_per_shot", 1)))
	var spread_rad: float = 0.0 if single else deg_to_rad(maxf(0.0, float(current_weapon_stats.get("bullet_spread", 0.0))))
	var dmg: float = float(current_weapon_stats.get("damage", 1.0)) * damage_mult
	var muzzles: int = 1 if single else (Game.debug_muzzle_count if Game.debug_muzzle_count > 0 else maxi(1, int(current_weapon_stats.get("muzzle_count", 1))))
	var side: Vector2 = global_transform.y.normalized()
	var forward: Vector2 = global_transform.x * MUZZLE_FORWARD  # neus van het schip (met schaal)

	# Golfkanon (weapon_type "push"): één waaier van duwkracht in plaats van kogels.
	# EMP en mijnenlegger (Daan, 12 dec): geen kogels (SpecialWeapons).
	var special: String = str(current_weapon_stats.get("special", ""))
	if special == "emp":
		SpecialWeapons.emp_pulse(self, str(Game.active_weapon_key),
				float(current_weapon_stats.get("weapon_range", 600.0)) * range_mult, DamageCalc.PLAYER_SIDE)
		bullets_to_spawn = 0
	elif special == "mine":
		SpecialWeapons.drop_mine(self, SsotWeapon.from_ssot(str(Game.active_weapon_key), true), DamageCalc.PLAYER_SIDE)
		bullets_to_spawn = 0
	elif special == "drones":
		# Drone helpers (ronde 34): de drones vuren op het vizier, het schip zelf niet.
		HelperDrones.focus(self, crosshair.aim_point() if is_instance_valid(crosshair) else global_position + global_transform.x * 400.0)
		bullets_to_spawn = 0
	var is_push: bool = float(current_weapon_stats.get("is_push", 0.0)) == 1.0
	if is_push:
		_fire_push_wave(dmg, speed_mult, range_mult, size_mult, float(overrides.get("bullet_push", 0.0)))
		bullets_to_spawn = 0  # geen kogels; de rest (energie, wachttijd) gaat gewoon door

	# Mikken (Daan, 6 dec): de kogel komt uit op de plek waar het vizier stond toen je schoot, ook als je
	# vliegt. Elke loop richt op het vizier; de kogel compenseert de vaart van het schip (aim_compensate).
	var aim_target: Vector2 = crosshair.aim_point() if is_instance_valid(crosshair) else Vector2.INF
	# Accuracy (Daan, 6 dec): kans per schot dat een losse kogel precies op het vizier uitkomt. Mis =
	# een willekeurige afwijking binnen de spreiding van het wapen. player_base base_accuracy + de skill
	# Precisie (base_accuracy per level). Een waaier (shotgun) blijft een waaier.
	var accuracy: float = clampf(_stat("accuracy", DEFAULT_ACCURACY), 0.0, 1.0)
	var is_spray: bool = float(current_weapon_stats.get("is_spray", 0.0)) == 1.0
	for shot in range(bullets_to_spawn * muzzles):
		var i: int = shot % bullets_to_spawn
		var m: int = floori(float(shot) / bullets_to_spawn)
		var muzzle_offset: Vector2 = forward + side * ((m - (muzzles - 1) / 2.0) * MUZZLE_SPACING)
		var bullet = weapon_output_scene.instantiate()

		var final_spread: float = 0.0
		var spray_speed: float = 1.0
		var spray_range: float = 1.0
		var spray_size: float = 1.0
		if is_spray:
			# Zuursproeier (Brainstorm 12 dec): blijft altijd sproeien, ook met hoge accuracy. Accuracy telt
			# hier bewust niet mee; alleen bullet_spread van het wapen bepaalt hoe breed de nevel is.
			# Nevel: elk druppeltje ergens binnen de spreiding, iets sneller/trager, verder/korter, groter/kleiner.
			final_spread = randf_range(-spread_rad, spread_rad)
			spray_speed = randf_range(SPRAY_SPEED_RANGE.x, SPRAY_SPEED_RANGE.y)
			spray_range = randf_range(SPRAY_RANGE_RANGE.x, SPRAY_RANGE_RANGE.y)
			spray_size = randf_range(SPRAY_SIZE_RANGE.x, SPRAY_SIZE_RANGE.y)
		elif bullets_to_spawn > 1:
			# Meerdere kogels: een waaier over de hele spreiding.
			final_spread = lerpf(-spread_rad, spread_rad, float(i) / float(bullets_to_spawn - 1))
		elif spread_rad > 0.0 and randf() >= accuracy:
			final_spread = randf_range(-spread_rad, spread_rad)

		# Vóór add_child, want de kogel rekent in _ready verder.
		bullet.speed = float(current_weapon_stats.get("bullet_speed", bullet.speed)) * speed_mult * spray_speed
		bullet.weapon_id = Game.active_weapon_key
		# De gekozen scheepsmodule kan per kogel een element toevoegen (ShipModules.roll).
		bullet.damage_type = ShipModules.roll(str(current_weapon_stats.get("damage_type", "")))
		bullet.size_scale = float(current_weapon_stats.get("size_multiplier", 1.0)) * size_mult * spray_size
		bullet.damage = dmg
		var base_range: float = float(current_weapon_stats.get("weapon_range", -1.0))
		bullet.range_override = base_range * range_mult * spray_range if base_range > 0.0 else base_range
		bullet.pierce_left = int(current_weapon_stats.get("pierce_count", 0))
		bullet.bounce_left = int(current_weapon_stats.get("bounce_count", 0))
		bullet.bounce_damage_multiplier = float(current_weapon_stats.get("bounce_damage_multiplier", 1.0))
		bullet.damage_over_time = float(current_weapon_stats.get("damage_over_time", 0.0))
		bullet.damage_over_time_seconds = float(current_weapon_stats.get("damage_over_time_seconds", DamageOverTime.DEFAULT_SECONDS))
		bullet.knockback_force = float(current_weapon_stats.get("knockback_force", 0.0))
		bullet.explosion_damage = float(current_weapon_stats.get("explosion_damage", 0.0))
		bullet.explosion_radius = float(current_weapon_stats.get("explosion_radius", 0.0))
		bullet.cluster_count = int(current_weapon_stats.get("cluster_count", 0))
		bullet.cluster_damage = float(current_weapon_stats.get("cluster_damage", 0.0)) * damage_mult
		bullet.homing_turn = float(current_weapon_stats.get("homing_turn", 0.0))
		bullet.bullet_shield = int(current_weapon_stats.get("bullet_shield", 0))
		# Beehive (ronde 34): de stukjes na de ontploffing zijn bijen die zelf een doel zoeken.
		var weapon_key: String = str(Game.active_weapon_key)
		bullet.cluster_homing = SpecialWeapons.setting(weapon_key, "bee_homing") if Ssot.has_row(weapon_key) else 0.0
		# Synergie-mijlpalen (ronde 34, Synergies): fragmentatie, hoekschot, resonantie, zwerm, singulariteit.
		Synergies.apply_to_bullet(bullet, self)
		# Aegis (ronde 31): elke aegis_every-de kogel krijgt een schildje (0 = skill niet zo hoog).
		var aegis_every: int = clampi(roundi(Mods.flat_total("aegis_every")), 0, 100)
		if aegis_every > 0:
			_aegis_count += 1
			if _aegis_count >= aegis_every:
				_aegis_count = 0
				bullet.aegis_shield = true
		bullet.shield_break = float(current_weapon_stats.get("shield_break", 1.0))
		bullet.projectile_health = float(current_weapon_stats.get("projectile_health", 0.0))
		bullet.sticky = float(current_weapon_stats.get("sticky", 0.0)) == 1.0
		bullet.global_position = global_position + muzzle_offset
		var base_angle: float = global_rotation
		if aim_target.is_finite() and bullet.global_position.distance_to(aim_target) > MIN_AIM_DISTANCE:
			base_angle = (aim_target - bullet.global_position).angle()
			bullet.aim_compensate = true
		bullet.global_rotation = base_angle + final_spread
		bullet.shooter_velocity = velocity
		# Lock-on op het maximale level: de kogel stuurt bij naar het doel (draaisnelheid speler).
		if Mods.flat_total("homing") >= 1.0 and is_instance_valid(crosshair) and crosshair.locked_target != null:
			bullet.homing_target = crosshair.locked_target
			bullet.homing_turn_speed = maxf(0.0, _stat("rotation_speed", 10.0))
		get_tree().current_scene.add_child(bullet)

	# Geluid (Claude, 6 dec): één per schot, per wapen "shoot_<wapen>" (zonder eigen bestand: shoot_default).
	Sfx.play("shoot_" + str(Game.active_weapon_key).trim_prefix("weapon_"), global_position)

	spend_weapon_ammo(maxf(1.0, damage_mult))
	if _clip() > 0 and RunState.mag_left(str(Game.active_weapon_key), _clip()) <= 0:
		start_reload()  # laatste kogel weg: meteen herladen

	var fire_rate: float = float(current_weapon_stats.get("base_fire_rate", 0.5))
	# F1 Fire Rate: 2x = twee keer zo snel schieten (de wachttijd wordt gedeeld).
	if Game.debug_fire_rate_multiplier > 0.0:
		fire_rate /= Game.debug_fire_rate_multiplier
	fire_rate = maxf(fire_rate, MIN_FIRE_INTERVAL)
	# IJs: trager schieten (de wachttijd wordt langer).
	fire_rate /= maxf(0.05, ElementStatus.slow_factor(self))

	await get_tree().create_timer(fire_rate).timeout
	can_fire = true


## Golfkanon: één PushWave vanaf het schip, in de kijkrichting. De scheepsmodules rollen één keer:
## de hele golf heeft één element. Waarden uit current_weapon_stats (SSOT + skills + milestones);
## de F1-vermenigvuldigers voor schade, bereik, snelheid en grootte gelden ook (net als bij kogels).
## bullet_push > 0 alleen via de alt fire van de golfkanon (Daan, 5 dec): de gewone golf duwt vijanden,
## de alt-fire-golf duwt ook kogels weg (met cooldown, die regelt AltFire).
func _fire_push_wave(dmg: float, speed_mult: float, range_mult: float, size_mult: float, bullet_push: float = 0.0) -> void:
	var wave: PushWave = PushWave.new()
	wave.bullet_push = clampf(bullet_push, 0.0, 1.0)
	var debug_damage: float = Game.debug_damage_multiplier if Game.debug_damage_multiplier > 0.0 else 1.0
	var debug_range: float = Game.debug_range_multiplier if Game.debug_range_multiplier > 0.0 else 1.0
	var debug_speed: float = Game.debug_bullet_speed_multiplier if Game.debug_bullet_speed_multiplier > 0.0 else 1.0
	var debug_size: float = Game.debug_bullet_size_multiplier if Game.debug_bullet_size_multiplier > 0.0 else 1.0
	wave.damage = dmg * debug_damage
	wave.damage_min = float(current_weapon_stats.get("damage_min", 0.0))
	wave.damage_max = float(current_weapon_stats.get("damage_max", 0.0)) * debug_damage
	wave.damage_type = ShipModules.roll(str(current_weapon_stats.get("damage_type", "")))
	wave.push_force = maxf(0.0, float(current_weapon_stats.get("knockback_force", 0.0)))
	wave.half_angle = deg_to_rad(maxf(0.0, float(current_weapon_stats.get("bullet_spread", 0.0))))
	wave.max_range = maxf(1.0, float(current_weapon_stats.get("weapon_range", 250.0))) * range_mult * debug_range
	wave.speed = maxf(1.0, float(current_weapon_stats.get("bullet_speed", 600.0))) * speed_mult * debug_speed
	wave.size_scale = float(current_weapon_stats.get("size_multiplier", 1.0)) * size_mult * debug_size
	wave.global_position = global_position
	wave.global_rotation = global_rotation
	get_tree().current_scene.add_child(wave)


## Voor het mikkruis (cooldown-zeshoek): 0..1, 1 = alt fire klaar (of dit wapen heeft er geen).
## Cooldown van skills met een eigen wachttijd (nu: Lokdoel), 0..1 (1 = klaar), voor de tweede zeshoek
## om het vizier (Crosshair). Later ook andere skills en items met een cooldown.
var _decoy_cooldown_total: float = 0.0

func skill_cooldown() -> float:
	if _decoy_cooldown_total <= 0.0 or _decoy_cooldown_left <= 0.0:
		return 1.0
	return clampf(1.0 - _decoy_cooldown_left / _decoy_cooldown_total, 0.0, 1.0)


func alt_fire_cooldown() -> float:
	return _alt_fire.cooldown_fraction() if is_instance_valid(_alt_fire) else 1.0


## Schoten uit het magazijn halen (gewone schoten en de alt fire beam). amount mag een kommagetal zijn:
## de rest wordt bewaard. Geeft false als het magazijn leeg is (dan begint het herladen).
## Geen magazijn (clip 0) of God Mode: kost niets.
func spend_weapon_ammo(amount: float) -> bool:
	var weapon_key: String = str(Game.active_weapon_key)
	var clip: int = _clip()
	if amount <= 0.0 or Game.debug_is_invincible or clip <= 0:
		return true
	if is_reloading():
		return false
	if RunState.mag_left(weapon_key, clip) <= 0:
		start_reload()
		return false
	_shot_ammo_debt += amount
	var whole: int = int(_shot_ammo_debt)
	if whole > 0:
		_shot_ammo_debt -= whole
		RunState.use_shots(weapon_key, clip, whole)
	return true


# ---------------------------------------------------------------- herladen (Daan, 12 dec)
## Magazijn leeg of R / kruisje: herladen in reload_time seconden. Tijdens het herladen loopt een
## balkje op (HUD). Druk je NOG EEN KEER op herladen precies in het gele stukje (sweet spot), dan is het
## meteen klaar; te vroeg of te laat = het duurt langer (fail_penalty × de herlaadtijd erbij). Eén poging
## per keer herladen. Instellingen: SSoT world/reload_settings, bijv.
##   sweet_start:0.45/sweet_width:0.15/fail_penalty:0.5
## Wisselen van wapen breekt het herladen af (het magazijn blijft zoals het was).
const RELOAD_ACTION := "reload"
## auto_grace (ronde 43, Daan 19 dec): begint het herladen vanzelf (magazijn leeg) en druk je binnen zoveel
## seconden toch nog op R, dan telt die druk niet als poging (je wilde zelf herladen, geen straf).
const RELOAD_DEFAULTS := {"sweet_start": 0.45, "sweet_width": 0.15, "fail_penalty": 0.5, "auto_grace": 0.3}
## Wanneer het herladen vanzelf begon (Time-seconden), of -1 als je het zelf startte.
var _reload_auto_at: float = -1.0
var _reload_left: float = 0.0
var _reload_total: float = 0.0
var _reload_weapon: String = ""
var _reload_tried: bool = false
static var _reload_text: String = "-"
static var _reload_settings: Dictionary = {}


static func reload_setting(key: String) -> float:
	var text: String = Ssot.get_text("world", "reload_settings", "")
	if text != _reload_text:
		_reload_text = text
		_reload_settings = RELOAD_DEFAULTS.duplicate()
		for part in text.split("/", false):
			var kv: PackedStringArray = part.split(":", false)
			if kv.size() == 2 and RELOAD_DEFAULTS.has(kv[0].strip_edges()) and kv[1].strip_edges().is_valid_float():
				_reload_settings[kv[0].strip_edges()] = clampf(kv[1].strip_edges().to_float(), 0.0, 10.0)
	return float(_reload_settings.get(key, RELOAD_DEFAULTS.get(key, 0.0)))


func _clip() -> int:
	return int(current_weapon_stats.get("clip_size", 0))


# --- Meegenomen toestand (RunState, ronde 32) ---
func carried_id() -> String:
	return "player_reload"


func carried_state() -> Dictionary:
	if not is_reloading():
		return {"weapon": ""}
	return {"weapon": _reload_weapon, "left": _reload_left, "total": _reload_total, "tried": _reload_tried}


func apply_carried_state(data: Dictionary) -> void:
	var weapon: String = str(data.get("weapon", ""))
	if weapon == "" or weapon != str(Game.active_weapon_key):
		return  # niet aan het herladen, of intussen ander wapen
	_reload_total = clampf(SaveSystem._safe_float(data.get("total", 0.0)), 0.05, 600.0)
	_reload_left = clampf(SaveSystem._safe_float(data.get("left", 0.0)), 0.0, _reload_total)
	_reload_tried = data.get("tried", false) == true
	_reload_weapon = weapon


func is_reloading() -> bool:
	return _reload_weapon != ""


## 0..1 hoe ver het herladen is, of -1 als je niet herlaadt (voor de HUD).
func reload_progress() -> float:
	if not is_reloading() or _reload_total <= 0.0:
		return -1.0
	return clampf(1.0 - _reload_left / _reload_total, 0.0, 1.0)


## Het gele stukje op het balkje: (begin, breedte) als deel van de balk; leeg na een poging.
func reload_sweet_spot() -> Vector2:
	if _reload_tried:
		return Vector2.ZERO
	return Vector2(reload_setting("sweet_start"), reload_setting("sweet_width"))


## by_hand = de speler drukte zelf op herladen; anders begint het vanzelf (magazijn leeg).
func start_reload(by_hand: bool = false) -> void:
	var weapon_key: String = str(Game.active_weapon_key)
	var clip: int = _clip()
	if is_reloading() or not RunState.can_reload(weapon_key, clip):
		return
	_reload_auto_at = -1.0 if by_hand else Time.get_ticks_msec() / 1000.0
	_reload_total = maxf(0.05, float(current_weapon_stats.get("reload_time", 1.0)))
	_reload_left = _reload_total
	_reload_weapon = weapon_key
	_reload_tried = false
	Sfx.play("reload_start", global_position)


## Ronde 45: skill Scherend langs (idee goedgekeurd door Daan 15 dec). Een vijandkogel die net langs je
## schiet (WeaponOutput, graze_radius) stopt graze_ammo kogels in je magazijn, hooguit graze_per_second
## keer per seconde. Niet tijdens het herladen, niet boven het magazijn, niet bij een wapen zonder magazijn.
## Stats via skill_milestones van skill_graze (CombatSkills.stat).
var _graze_second: int = -1
var _graze_count: int = 0


func on_graze() -> void:
	if _dead or not is_inside_tree():
		return
	var amount: int = roundi(CombatSkills.stat("graze_ammo"))
	var per_second: int = roundi(CombatSkills.stat("graze_per_second"))
	if amount <= 0 or per_second <= 0 or is_reloading():
		return
	var second: int = floori(Time.get_ticks_msec() / 1000.0)
	if second != _graze_second:
		_graze_second = second
		_graze_count = 0
	if _graze_count >= per_second:
		return
	var weapon_key: String = str(Game.active_weapon_key)
	var clip: int = _clip()
	if clip <= 0:
		return
	var left: int = RunState.mag_left(weapon_key, clip)
	if left < 0 or left >= clip:
		return
	_graze_count += 1
	RunState.set_mag(weapon_key, mini(clip, left + amount))
	Sfx.play("graze", global_position)  # placeholder (Karel)
	PlayLog.note_event("scherend langs: +%d" % amount)


## De herlaadknop: niet aan het herladen = beginnen; wel = de poging op het juiste moment.
func _press_reload() -> void:
	if not is_reloading():
		start_reload(true)
		return
	if _reload_tried:
		return
	# Net vanzelf begonnen? Dan was deze druk bedoeld om te herladen, niet als poging: negeren.
	if _reload_auto_at >= 0.0 and Time.get_ticks_msec() / 1000.0 - _reload_auto_at < reload_setting("auto_grace"):
		return
	_reload_tried = true
	var progress: float = reload_progress()
	var start: float = reload_setting("sweet_start")
	if progress >= start and progress <= start + reload_setting("sweet_width"):
		_reload_left = 0.0  # precies goed: meteen klaar
		Sfx.play("reload_perfect", global_position)
	else:
		_reload_left += _reload_total * reload_setting("fail_penalty")
		_reload_total += _reload_total * reload_setting("fail_penalty")
		Sfx.play("reload_fail", global_position)


func _update_reload(delta: float) -> void:
	if InputMap.has_action(RELOAD_ACTION) and Input.is_action_just_pressed(RELOAD_ACTION):
		_press_reload()
	if not is_reloading():
		return
	if _reload_weapon != str(Game.active_weapon_key):
		_reload_weapon = ""  # ander wapen gekozen: afgebroken
		return
	_reload_left -= delta * ElementStatus.slow_factor(self)
	if _reload_left <= 0.0:
		RunState.finish_reload(_reload_weapon, _clip())
		_reload_weapon = ""
		Sfx.play("reload_done", global_position)


# ---------------------------------------------------------------- botsen en schade

# Tegen een vijand of gebouw aan vliegen: jij krijgt zijn contactschade, hij jouw ramschade.
func _on_player_hitbox_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body) or _dead:
		return
	if not (body.is_in_group("enemies") or body.is_in_group("targets")):
		return
	if body.is_in_group("player_allies"):
		return  # lokdoel of verliefde vijand: hoort bij jou, geen botsschade
	# Een kamikaze (spore) ontploft meteen bij aanraking; dan geen botsing of ramschade.
	if body.has_method("explode_on_contact") and body.explode_on_contact():
		return

	# 1. Schade aan de speler: base_damage van die vijand (zie get_contact_damage).
	var incoming: float = _stat("damage", 10.0)
	if body.has_method("get_contact_damage"):
		incoming = float(body.get_contact_damage())
	DeathCause.note(self, tr("botsing met %s") % DeathCause.name_of(body))
	if take_damage(DamageCalc.scaled(incoming, DamageCalc.attack_type(body), self)):
		return

	# 2. Schade aan de vijand / het gebouw (rammen), zonder wapenskills.
	if body.has_method("take_damage"):
		var ram_damage: float = StatCalc.value(PLAYER_ROW, "damage", 10.0)
		var ram_type: String = SsotWeapon.normalize_damage_type(Ssot.get_text(PLAYER_ROW, "base_damage_type", "physical"))
		var hit_direction: Vector2 = (body.global_position - global_position).normalized()
		if body.has_method("on_hit_info"):
			body.on_hit_info(ram_damage, ram_type)
		DamageCalc.mark_attacker(body, DamageCalc.PLAYER_SIDE, PlayLog.player_key("rammen"))
		body.take_damage(DamageCalc.scaled(ram_damage, ram_type, body), true, hit_direction)

	# 3. Terugstoot voor jezelf, duw voor de vijand.
	var knockback_dir: Vector2 = (global_position - body.global_position).normalized()
	velocity = knockback_dir * StatCalc.value(PLAYER_ROW, "recoil_force", 350.0)
	if body.has_method("apply_knockback"):
		body.apply_knockback(-knockback_dir * StatCalc.value(PLAYER_ROW, "knockback_force", 250.0))
	elif "velocity" in body:
		body.velocity = -knockback_dir * StatCalc.value(PLAYER_ROW, "knockback_force", 250.0)


## Schade aan de speler, met schild-absorptie. Geeft true terug als de speler hierdoor sterft.
## Energie bijvullen met een deel van max_energy (dubbel wapen oprapen, Daan 5 dec). Geeft hoeveel erbij kwam.
func add_energy_fraction(fraction: float) -> int:
	if stats == null or fraction <= 0.0 or not is_finite(fraction):
		return 0
	var before: int = stats.current_energy
	stats.current_energy = mini(stats.max_energy, stats.current_energy + roundi(stats.max_energy * minf(fraction, 1.0)))
	_publish_status()
	return stats.current_energy - before


## Levens erbij in losse punten (life steal, CombatSkills). Halve punten worden bewaard.
var _heal_accumulator: float = 0.0

func heal_points(points: float) -> void:
	if stats == null or _dead or points <= 0.0 or not is_finite(points) or stats.current_health >= stats.max_health:
		return
	_heal_accumulator += minf(points, 100000.0)
	var whole: int = int(_heal_accumulator)
	if whole <= 0:
		return
	_heal_accumulator -= whole
	stats.current_health = mini(stats.max_health, stats.current_health + whole)
	_publish_status()


## Energy erbij in losse punten (Energy-oogst, EnergyHarvest). Halve punten worden bewaard tot er een heel
## punt is. Geeft hoeveel hele punten er nu bij kwamen.
var _harvest_accumulator: float = 0.0

func add_energy_points(points: float) -> int:
	if stats == null or points <= 0.0 or not is_finite(points) or stats.current_energy >= stats.max_energy:
		return 0
	_harvest_accumulator += minf(points, 100000.0)
	var whole: int = int(_harvest_accumulator)
	if whole <= 0:
		return 0
	_harvest_accumulator -= whole
	var before: int = stats.current_energy
	stats.current_energy = mini(stats.max_energy, stats.current_energy + whole)
	_publish_status()
	return stats.current_energy - before


## Ionenwolk (IonCloud): zolang dit elk frame wordt aangeroepen, laadt het schild niet op.
func block_shield_regen() -> void:
	_shield_delay_left = maxf(_shield_delay_left, 0.1)
	_shield_blocked_left = SHIELD_BLOCK_SHOW


## Kan het schild nu niet opladen door iets van buiten (ionenwolk)? Voor de rode bliksem in de HUD.
func shield_regen_blocked() -> bool:
	return _shield_blocked_left > 0.0


func take_damage(amount: float, _flash: bool = true, _hit_dir: Vector2 = Vector2.ZERO) -> bool:
	# Wie raakte (speellog, ronde 42): altijd uitlezen, zodat er geen oude markering blijft hangen.
	var hit_side: String = DamageCalc.take_hit_by(self)
	var hit_who: String = DamageCalc.take_hit_who(self)
	# God Mode: geen schade, maar het speellog hoort wel wat je geraakt zou hebben (Claude speelt met God Mode).
	if Game.debug_is_invincible and stats != null and not _dead:
		PlayLog.damage(self, maxf(0.0, amount), 0.0, hit_side, hit_who)
	if stats == null or Game.debug_is_invincible or _dead or _invulnerable_left > 0.0:
		return false
	var incoming_damage: int = maxi(0, roundi(amount))
	if incoming_damage == 0:
		return false
	if LevelManager.current_layer == LevelManager.LAYER_WIDTHS.size() - 1:
		RunState.extra["boss_room_hp_lost"] = true  # ronde 37: achievement "Onaantastbaar"
	# Zware treffer (schild meegeteld): beeld schudt (GameCamera.shake_for_player_damage).
	GameCamera.shake_for_player_damage(float(incoming_damage), float(stats.max_health))

	# Het schild laadt pas weer na de wachttijd.
	_shield_delay_left = maxf(0.0, _stat("shield_regen_delay", 3.0))
	_shield_accumulator = 0.0
	_shield_regen_sounded = false
	var health_before: int = stats.current_health

	# Sommige damage types zijn sterker tegen schilden (DamageCalc.shield_factor_for).
	var shield_factor: float = maxf(0.01, DamageCalc.shield_factor_for(self))
	# Stroom (7 dec (16)): het schild vangt niets op zolang het effect loopt.
	var shield_hit: int = 0 if ElementStatus.shock_active(self) else mini(stats.current_shield, roundi(incoming_damage * shield_factor))
	stats.current_shield -= shield_hit
	incoming_damage = maxi(0, incoming_damage - roundi(shield_hit / shield_factor))
	PlayLog.damage(self, mini(incoming_damage, health_before), shield_hit, hit_side, hit_who)
	if incoming_damage > 0:
		stats.current_health = maxi(0, stats.current_health - incoming_damage)
		Sfx.play("player_hurt", global_position)
	elif shield_hit > 0:
		Sfx.play("player_shield_hit", global_position)
	_try_drop_decoy()
	# Weinig leven: waarschuwing op het moment dat je onder low_health_fraction zakt.
	var low: int = roundi(stats.max_health * clampf(_stat("low_health_fraction", LOW_HEALTH_FRACTION), 0.0, 1.0))
	if health_before > low and stats.current_health <= low and stats.current_health > 0:
		Sfx.play_ui("low_health")
	# Schild net leeg geraakt (was er nog iets, nu 0): eigen waarschuwingsgeluid.
	if shield_hit > 0 and stats.current_shield <= 0:
		Sfx.play_ui("shield_down")
	_publish_status()

	if stats.current_health <= 0:
		_die()
		return true
	return false


## Waardoor ging je dood? (Death screen, Daan 12 dec; keuze Claude: de dichtstbijzijnde vijand of baas
## binnen DEATH_CAUSE_REACH, anders "de ruimte zelf": een mijn, gat, zone of botsing.)
const DEATH_CAUSE_REACH := 900.0


func _death_cause() -> String:
	# Eerst wat de speler echt als laatste raakte (DeathCause, Daan 12 dec); anders een schatting.
	var noted: String = DeathCause.last()
	if noted != "":
		return noted
	var best: Node2D = null
	var best_d: float = DEATH_CAUSE_REACH
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node2D and is_instance_valid(node) and not node.is_in_group("player_allies"):
			var d: float = global_position.distance_to((node as Node2D).global_position)
			if d < best_d:
				best_d = d
				best = node
	if best == null:
		return tr("de ruimte zelf (mijn, gat, zone of botsing)")
	if best is BossBody:
		return Ssot.get_text(str(best.row), "ingame_name", tr("een baas"))
	var faction: String = str(best.get("faction"))
	var unit: String = str(best.get("unit_type"))
	var faction_name: String = Ssot.get_text(EnemyStats.faction_row(faction), "ingame_name", faction)
	var unit_name: String = Ssot.get_text(EnemyStats.enemy_row(faction, unit), "ingame_name", "")
	return unit_name if unit_name != "" else "%s %s" % [faction_name, unit]


func _die() -> void:
	# Ronde 37: baas al verslagen en daarna toch dood (bij het buit oppakken)? Dan telt de run als gewonnen.
	if boss_beaten and not _dead:
		complete_win()
		return
	_dead = true
	Sfx.play("player_death", global_position)
	_finish_run(false)
	_play_death_then_leave()


## Eindbaas verslagen (Daan 12 dec, plan ronde 22): de run is gewonnen. Bossoverwinning erbij (de wereld
## groeit daarmee bij de volgende run), buit naar de kluis, daarna het eindscherm (death_screen met won).
const WIN_DELAY := 3.0


## Ronde 37 (Daan): na de baas niet meteen weg, want dan kun je de buit niet oppakken. Er komt een knop
## "Run afsluiten" (RunExitPrompt); pas daarmee eindigt de run als gewonnen (complete_win).
var boss_beaten: bool = false

func win_run() -> void:
	if _dead or boss_beaten:
		return
	boss_beaten = true
	Sfx.play_music("victory", 0.3)
	RunExitPrompt.show_for(self)


func complete_win() -> void:
	if _dead:
		return
	Achievements.on_boss_won(BossOrder.final_boss())
	_dead = true  # niets meer raken of geraakt worden
	# Credits (ronde 34): na eindbaas 4 helemaal, anders kort ("De wereld groeit...").
	Game.set_meta("credits_full", BossOrder.is_last(BossOrder.final_boss()))
	var save_system := SaveSystem.new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress()
	meta.boss_wins = clampi(meta.boss_wins + 1, 0, SaveSystem.MAX_BOSS_WINS)
	save_system.save_meta_progress(meta)
	_finish_run(true)
	if is_inside_tree():
		await get_tree().create_timer(WIN_DELAY, false).timeout
	if is_inside_tree():
		get_tree().call_deferred("change_scene_to_file", "res://Systems/credits_screen.tscn")


## Run afsluiten (dood of gewonnen): samenvatting, buit naar de kluis, save weg.
func _finish_run(won: bool) -> void:
	# Samenvatting voor het eindscherm (vóór end_run, dat de buit en de tijd wist).
	Game.set_meta("last_run_summary", {
		"seconds": RunState.run_seconds,
		"loot": RunState.loot.duplicate(),
		"difficulty": RunState.difficulty,
		"ring": LevelManager.current_layer if is_instance_valid(LevelManager) else 0,
		"cause": "" if won else _death_cause(),
		"won": won,
	})
	PlayLog.set_result(won, RunState.loot)  # speellog (ronde 42): buit vóór de kluis
	if not won:
		PlayLog.player_died(_death_cause(), global_position)
	LootResources.bank_run_loot()
	Game.should_load_run = false
	Game.remove_meta("transit_health")
	Game.remove_meta("transit_shield")
	Game.remove_meta("transit_energy")
	SaveSystem.new().delete_current_run_save()
	RunState.end_run()
	if is_instance_valid(LevelManager):
		LevelManager.reset_manager_for_new_run()


## Ontploffing laten zien, daarna pas het game-over-scherm. De run is dan al netjes afgesloten
## (buit in de kluis, save weg), dus stoppen tijdens de animatie kost niets.
func _play_death_then_leave() -> void:
	# Een wrak raakt niets meer en wordt niet meer geraakt.
	var hitbox: Area2D = get_node_or_null("Area2D") as Area2D
	if hitbox != null:
		hitbox.set_deferred("monitoring", false)
		hitbox.set_deferred("monitorable", false)
	var wait: float = 0.0
	if is_instance_valid(_visual) and _visual.has_method("play_death"):
		wait = clampf(float(_visual.play_death()), 0.0, MAX_DEATH_WAIT)
	if wait > 0.0 and is_inside_tree():
		# false = de timer staat stil zolang het spel op pauze staat.
		await get_tree().create_timer(wait, false).timeout
	if is_inside_tree():
		get_tree().call_deferred("change_scene_to_file", "res://Systems/death_screen.tscn")


## Langste wachttijd voor de ontploffing (veiligheidsgrens bij een rare sheet).
const MAX_DEATH_WAIT := 5.0


## Animatie van het schip bijwerken: vlammen bij gas geven, lampjes bij weinig HP.
func _update_visual(thrusting: bool) -> void:
	if not is_instance_valid(_visual) or stats == null or not _visual.has_method("update_state"):
		return
	var fraction: float = float(stats.current_health) / float(maxi(1, stats.max_health))
	var threshold: float = clampf(_stat("low_health_fraction", LOW_HEALTH_FRACTION), 0.0, 1.0)
	_visual.update_state(thrusting, fraction, threshold)


## Schaduw onder het schip aan/uit (boven een planeet of nevel). Nog nergens aangeroepen.
func set_shadow(on: bool) -> void:
	if is_instance_valid(_visual) and _visual.has_method("set_shadow"):
		_visual.set_shadow(on)


# ---------------------------------------------------------------- opslaan en Continue

## Hoogste vaart die een momentopname terug mag zetten (veiligheidsgrens, geen gameplaywaarde).
const SNAPSHOT_MAX_SPEED := 5000.0


func _force_continue_position() -> void:
	# Bugfix 6 dec (11): Continue geldt alleen voor de eerste kamer. should_load_run bleef eerst de hele
	# sessie aan, waardoor elke kamerwissel de speler naar de oude save-plek zette (Daan: "ik kom steeds
	# linksboven uit", en Center/Mirror deed niets meer).
	Game.should_load_run = false
	var run_data: Dictionary = SaveSystem.read_json(SaveSystem.slot_file(SaveSystem.RUN_FILE))
	if not (run_data.has("player_x") and run_data.has("player_y")):
		return
	var found_pos := Vector2(SaveSystem._safe_float(run_data["player_x"]), SaveSystem._safe_float(run_data["player_y"]))
	# Alleen een plek binnen (of vlak naast) de kamer overnemen.
	if found_pos != Vector2.ZERO and Rect2(Vector2(-200.0, -200.0), RoomBounds.size() + Vector2(400.0, 400.0)).has_point(found_pos):
		global_position = found_pos
		# Vaart en draaiing terug (begrensd: een aangepaste save mag het schip niet wegschieten).
		var saved_velocity := Vector2(SaveSystem._safe_float(run_data.get("player_vx", 0.0)), SaveSystem._safe_float(run_data.get("player_vy", 0.0)))
		if saved_velocity.is_finite():
			velocity = saved_velocity.limit_length(SNAPSHOT_MAX_SPEED)
		var saved_rot: float = SaveSystem._safe_float(run_data.get("player_rot", global_rotation))
		if is_finite(saved_rot):
			global_rotation = wrapf(saved_rot, -PI, PI)


## Schrijft de plek van de speler naar current_run.json (bij "terug naar hoofdmenu").
func save_live_run_state_to_disk() -> void:
	if stats == null:
		return
	_publish_status()
	var full_path: String = SaveSystem.slot_file(SaveSystem.RUN_FILE)
	if full_path == "":
		return
	var run_data: Dictionary = SaveSystem.read_json(full_path)
	run_data["current_layer"] = LevelManager.current_layer
	run_data["current_room_index"] = LevelManager.current_room_index
	run_data["player_x"] = global_position.x
	run_data["player_y"] = global_position.y
	# Pauze = momentopname: ook vaart en draaiing, zodat stoppen en verdergaan niets oplevert.
	run_data["player_vx"] = velocity.x
	run_data["player_vy"] = velocity.y
	run_data["player_rot"] = global_rotation
	SaveSystem.write_json(full_path, run_data)


# ---------------------------------------------------------------- lokdoel en boeggolf (Daan, 6 dec)

## Lokdoel (skill_decoy): word je geraakt en is de cooldown voorbij, dan valt er een lokdoel.
## Zonder de skill is decoy_health 0 en gebeurt er niets. Waarden uit de mijlpalen (zie decoy.gd).
var _decoy_cooldown_left: float = 0.0

func _try_drop_decoy() -> void:
	if _decoy_cooldown_left > 0.0 or _stat("decoy_health", 0.0) <= 0.0:
		return
	_decoy_cooldown_left = clampf(_stat("decoy_cooldown", 0.0), 1.0, 120.0) if _stat("decoy_cooldown", 0.0) > 0.0 else Decoy.DEFAULT_COOLDOWN
	_decoy_cooldown_total = _decoy_cooldown_left
	Decoy.spawn(self, Callable(self, "_stat"))


## Boeggolf (skill_bow_wave, passief): vlieg je snel genoeg, dan duw je vijanden voor je neus opzij
## (bow_wave_push = kracht); op hogere levels doet dat ook schade (bow_wave_damage, hooguit eens per
## BOW_HIT_INTERVAL per vijand). Kijkt BOW_TICK keer per seconde, niet elk frame (rekenwerk).
## Alleen vijanden in de groep "enemies" (dus geen verliefde vijanden of lokdoelen).
const BOW_TICK := 0.1
const BOW_MIN_SPEED := 150.0
const BOW_REACH := 130.0
const BOW_CONE_DOT := 0.5   # cos 60°: alles binnen 60° van je vliegrichting
const BOW_HIT_INTERVAL := 0.5
var _bow_tick_left: float = 0.0
var _bow_hit_at: Dictionary = {}
var _bow_fx: BowWaveFx = null

## Een stat uit de skill-mijlpalen, of de standaard als hij 0 / leeg is (stats tellen op vanaf 0).
## HEAT BUILD-UP (skill_heat_buildup; Daan 3 dec, gebouwd 7 dec). Schiet je heat_buildup_seconds niet,
## dan ontlaadt het schip vanzelf: één salvo van heat_burst_count kogels rondom (360°), met de kogels en het
## element van je huidige wapen. Blijf je niet schieten, dan herhaalt het. Het schip gloeit op naarmate de
## warmte stijgt. Golfkanon: geen salvo (geen kogels). Kost geen energy (het is restwarmte).
## Stats uit de mijlpalen; 0 = skill niet actief.
const HEAT_GLOW := Color(1.0, 0.55, 0.25)
var _heat_time: float = 0.0

var _heat_seconds_cache: float = 0.0
var _heat_cache_left: float = 0.0

func _update_heat(delta: float) -> void:
	# De stat maar twee keer per seconde opzoeken (prestaties: dit loopt elk frame).
	_heat_cache_left -= delta
	if _heat_cache_left <= 0.0:
		_heat_cache_left = 0.5
		_heat_seconds_cache = _stat("heat_buildup_seconds", 0.0)
	var seconds: float = _heat_seconds_cache
	var vis: CanvasItem = _visual as CanvasItem
	if seconds <= 0.0:
		if vis != null and vis.self_modulate != Color.WHITE:
			vis.self_modulate = Color.WHITE
		return
	seconds = clampf(seconds, 0.5, 60.0)
	_heat_time += delta
	if vis != null:
		vis.self_modulate = Color.WHITE.lerp(HEAT_GLOW, clampf(_heat_time / seconds, 0.0, 1.0))
	if _heat_time < seconds:
		return
	_heat_time = 0.0
	if float(current_weapon_stats.get("is_push", 0.0)) == 1.0 or weapon_output_scene == null:
		return
	var count: int = clampi(roundi(_stat("heat_burst_count", 8.0)), 3, 64)
	for i in count:
		var bullet = weapon_output_scene.instantiate()
		bullet.speed = float(current_weapon_stats.get("bullet_speed", bullet.speed))
		bullet.weapon_id = Game.active_weapon_key
		bullet.damage_type = str(current_weapon_stats.get("damage_type", ""))
		bullet.size_scale = float(current_weapon_stats.get("size_multiplier", 1.0))
		bullet.damage = float(current_weapon_stats.get("damage", 1.0))
		bullet.range_override = float(current_weapon_stats.get("weapon_range", -1.0))
		bullet.global_position = global_position
		bullet.global_rotation = TAU * float(i) / float(count)
		bullet.shooter_velocity = velocity
		get_tree().current_scene.add_child(bullet)
	Sfx.play("heat_burst", global_position)


func _stat_or(stat_name: String, fallback: float, lo: float, hi: float) -> float:
	var v: float = _stat(stat_name, 0.0)
	return clampf(v if v > 0.0 else fallback, lo, hi)


func _update_bow_wave(delta: float) -> void:
	_bow_tick_left -= delta
	if _bow_tick_left > 0.0:
		return
	_bow_tick_left = BOW_TICK
	var push: float = clampf(_stat("bow_wave_push", 0.0), 0.0, 5000.0)
	var speed: float = velocity.length()
	# 7 dec: snelheid, bereik en kegel ook uit de mijlpalen (bow_wave_min_speed, bow_wave_reach,
	# bow_wave_cone in graden); 0 / leeg = de standaard BOW_* hieronder.
	var min_speed: float = _stat_or("bow_wave_min_speed", BOW_MIN_SPEED, 10.0, 2000.0)
	var reach: float = _stat_or("bow_wave_reach", BOW_REACH, 20.0, 1000.0)
	var cone_dot: float = cos(deg_to_rad(_stat_or("bow_wave_cone", rad_to_deg(acos(BOW_CONE_DOT)), 5.0, 180.0)))
	if push <= 0.0 or speed < min_speed:
		if _bow_fx != null:
			_bow_fx.set_state(false, Vector2.RIGHT, 0.0, 0.0, 0.0)
		return
	var direction: Vector2 = velocity / speed
	var damage: float = clampf(_stat("bow_wave_damage", 0.0), 0.0, 10000.0)
	# Zichtbare golven (Daan 7 dec), alleen uiterlijk: Player/bow_wave_fx.gd.
	if _bow_fx == null:
		_bow_fx = BowWaveFx.new()
		add_child(_bow_fx)
	_bow_fx.reach = reach
	_bow_fx.cone_degrees = rad_to_deg(acos(cone_dot))
	_bow_fx.set_state(true, direction, push, damage, clampf(_stat("bow_wave_bullet_push", 0.0), 0.0, 1.0))
	var now: float = Time.get_ticks_msec() / 1000.0
	var hit_any: bool = false
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion():
			continue
		var offset: Vector2 = (node as Node2D).global_position - global_position
		var distance: float = offset.length()
		if distance > reach or distance < 1.0 or offset.dot(direction) < distance * cone_dot:
			continue
		if node.has_method("apply_knockback"):
			node.apply_knockback(offset / distance * push)
			hit_any = true
		var id: int = node.get_instance_id()
		if damage > 0.0 and node.has_method("take_damage") and now - float(_bow_hit_at.get(id, -99.0)) >= BOW_HIT_INTERVAL:
			_bow_hit_at[id] = now
			DamageCalc.mark_attacker(node, DamageCalc.PLAYER_SIDE, PlayLog.player_key("boeggolf"))
			node.take_damage(roundi(damage), true, offset / distance)
	# Vijandkogels wegduwen (Daan, 7 dec): niet standaard, misschien op level 150. Stat
	# bow_wave_bullet_push (0..1, zoals bullet_push van het golfkanon) uit de skill-mijlpalen.
	var bullet_push: float = clampf(_stat("bow_wave_bullet_push", 0.0), 0.0, 1.0)
	if bullet_push > 0.0:
		for bullet in get_tree().get_nodes_in_group("projectiles"):
			if not is_instance_valid(bullet) or not bullet is Node2D or not bool(bullet.get("from_enemy")) \
					or not bullet.has_method("push_by_wave"):
				continue
			var b_offset: Vector2 = (bullet as Node2D).global_position - global_position
			var b_distance: float = b_offset.length()
			if b_distance > reach or b_distance < 1.0 or b_offset.dot(direction) < b_distance * cone_dot:
				continue
			bullet.push_by_wave(b_offset / b_distance, bullet_push)
			hit_any = true
	if hit_any:
		Sfx.play("bow_wave", global_position)
	if _bow_hit_at.size() > 64:
		_bow_hit_at.clear()  # oude vijanden niet eeuwig onthouden
