extends CharacterBody2D
class_name EnemySpawner
# ÉÉN script voor ALLE fabrieken, van elke factie en elk type.
# Wat een fabriek anders maakt, stel je in de Inspector in, niet in de code:
#   - Enemy Scene  : welke vijand-scene hij maakt
#   - Faction      : "a", "b", "c", later "ab", "d" ...  -> welke factie
#   - Spawn Unit Type : "light" of "heavy"                -> welk type vijand hij maakt
#   - Sprite Scale : hoe groot de fabriek getekend wordt (1.0 = normaal, 1.5 = heavy)
# Het plaatje zelf kies je op de Sprite2D-node van de fabriek.
#
# Factie en type gaan mee naar elke vijand die hij maakt. De vijand haalt daarmee zijn
# waarden uit de SSOT (zie Systems/enemy_stats.gd).


@export var enemy_scene: PackedScene = null

# --- WAT VOOR FABRIEK IS DIT? ---
@export var faction: String = "a"
## Welk type vijand deze fabriek MAAKT (light = grunts, heavy = zware). De fabriek zelf is altijd
## van het type "factory": zijn levens komen uit de SSOT-rij unit_factory (plus de factie-modifier).
@export var spawn_unit_type: String = "light"
## Welk gebouw dit is: "factory", of een ander gebouw-type uit de SSOT (tower, hq ...).
## Levens, grootte en loot komen uit de rij unit_<building_type>. Alleen een fabriek maakt vijanden.
@export var building_type: String = "factory"
@export var sprite_scale: float = 1.0
## Testfabriek (testkamer): maakt geen vijanden en wordt niet onthouden (dropt wel loot).
@export var passive: bool = false

# --- CONFIGURATIE OPTIES ---
@export var spawner_max_health: float = 150.0  # Hoeveel schade kan deze fabriek hebben?
@export var total_enemies_to_spawn: int = -1    # -1 = Oneindig doorgaan tot hij kapot is
@export var spawn_interval_seconds: float = 3.0
@export var spawn_on_start: bool = true
## Vijanden per keer (base_spawn_amount in de SSOT). De Inspector-waarde geldt als de SSOT leeg is.
@export var spawn_per_wave: int = 1

## Productieboost (Daan, 28 nov): krijgt de factie een signaal dat er activiteit is of gevochten
## wordt (alarm of een bericht over een gespotte vijand), dan maken haar fabrieken in deze kamer een
## tijdje sneller units. SSOT world: factory_alert_boost (x sneller), factory_alert_duration (seconden).
## Per factie, voor alle fabrieken in de kamer (static, wordt bij een kamerwissel vanzelf oud).
static var _alert_until: Dictionary = {}

## UITGANG EN LEGE KAMER (Daan, 4 dec 2026):
## - Gebouwen hoeven niet kapot om de kamer uit te kunnen. Alleen een fabriek die nog units gaat
##   maken houdt de deuren dicht (blocks_exit). Een fabriek met een voorraad kun je uitzitten;
##   een eindeloze fabriek (factory_unit_total = -1) stopt nooit en moet dus kapot.
## - Zijn er geen units meer in de kamer, dan produceert een fabriek factory_empty_room_boost
##   keer zo snel (SSOT world, standaard 3), zodat uitzitten niet eeuwig duurt.
## - Boven elke producerende fabriek staat een FactoryIndicator (ring + getal, of rood ∞).
const EMPTY_CHECK_SECONDS := 0.25
## Of de kamer nu zonder units is: één keer per physics-frame bepaald, gedeeld door alle fabrieken.
static var _empty_frame: int = -1
static var _empty_cached: bool = false
var _empty_check_left: float = 0.0
var _room_was_empty: bool = false
var _indicator: Node2D = null
## Klaar met produceren: de fabriek is grijs gemaakt (één keer).
var _shown_done: bool = false
## Grijstint van een fabriek die klaar is: puur beeld, daarom niet in de SSOT.
const DONE_TINT := Color(0.45, 0.45, 0.45, 1.0)

# Interne variabelen
var spawner_current_health: float = 150.0
var enemies_spawned_count: int = 0
var spawn_timer: Timer = null
var active_scene: Node = null
var my_id: String = ""
var room_key: String = ""
var room_layer: int = 0
var room_index: int = 0
var is_destroyed: bool = false
var _destruction_done: bool = false
## Front: zoveel eigen units mogen er tegelijk leven (als world/front_max_units_per_factory leeg is).
const DEFAULT_FRONT_MAX_UNITS := 6
var restored_timer_left: float = 0.0  # resterende tijd tot de volgende vijand, na het laden
var last_hit_dir: Vector2 = Vector2.ZERO  # richting van de laatste treffer, voor de loot-splatter
## Schild uit de SSOT (max_shield ... op de gebouw-rij, bijvoorbeeld unit_hq). Zie EnemyShield.
var shield: EnemyShield = null
## Straal van een fabriek (size 1) in pixels, voor de schildring.
const BUILDING_RADIUS := 62.0

@onready var sprite: Sprite2D = find_child("*Sprite*", true, false) as Sprite2D


func _ready() -> void:
	# Uitgerekende schaduw (DropShadow): gebouwen staan laag, dus een korte schaduw.
	(func() -> void: DropShadow.attach(self, 0.4)).call_deferred()
	# 1. DOELWIT REGISTRATIE
	add_to_group("targets")
	_add_turret.call_deferred()  # ronde 38: toren met draaiende loop
	if not passive:
		add_to_group("saveable")  # deze fabriek wil onthouden worden (zie game_room.gd)
		add_to_group("factories")  # game_room.gd telt hiermee welke fabrieken de uitgang dicht houden
	# Placeholder-gebouw (Claude, 5 dec) zolang de scene nog het Godot-icoon heeft. Vóór SpriteFit,
	# zodat de hitbox bij het nieuwe plaatje past; de grootte blijft gelijk.
	if is_instance_valid(sprite) and sprite.texture != null and sprite.texture.resource_path == PlaceholderArt.ICON_PATH:
		# Eerst per factie (Buildings/<factie>_factory.png, elke factie een eigen vorm), anders algemeen.
		var building_path: String = PlaceholderArt.placeholder_path("Buildings", faction.to_lower() + "_" + building_type.to_lower())
		if building_path == "":
			building_path = PlaceholderArt.placeholder_path("Buildings", building_type.to_lower())
		if building_path != "":
			PlaceholderArt.swap_keep_size(sprite, load(building_path) as Texture2D)
	# Hitbox passend bij de sprite (vóór de grootte uit de SSOT).
	SpriteFit.fit(self)
	# Levens van de fabriek uit de SSOT (rij unit_factory, plus de factie-modifier).
	# Staat dat er niet, dan telt Spawner Max Health uit de Inspector.
	spawner_max_health = EnemyStats.value(faction, building_type, "max_health", spawner_max_health)
	# Tempo uit de SSOT: base_spawn_rate = seconden tussen twee keer, base_spawn_amount = vijanden per keer.
	spawn_interval_seconds = maxf(0.2, EnemyStats.value(faction, building_type, "spawn_rate", spawn_interval_seconds))
	_factory_interval = spawn_interval_seconds
	# Bouwtijd per unit (Daan, 6 dec (11): een grunt is sneller klaar dan een heavy). De fabriek kiest
	# vooraf welke unit hij nu bouwt (_next_unit_type) en wacht dan de base_spawn_rate van die unit
	# (eigen vijand-rij, anders unit_<type>, anders de fabriek zelf).
	_next_unit_type = _pick_next_type()
	spawn_interval_seconds = _type_interval(_next_unit_type)
	spawn_per_wave = maxi(1, roundi(EnemyStats.value(faction, building_type, "spawn_amount", spawn_per_wave)))
	spawner_current_health = spawner_max_health
	# Grootte uit de SSOT (base_size). Voor gebouwen telt die vanaf een fabriek: 1 = even groot als een fabriek.
	var building_size: float = EnemyStats.value(faction, building_type, "size", 1.0)
	_apply_size(building_size)
	shield = EnemyShield.create(self, faction, building_type, BUILDING_RADIUS * maxf(0.1, building_size) + 8.0)
	
	# Onzichtbaar tot we weten of dit object deze run al kapot is (anders zie je hem even flitsen).
	visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	
	if enemy_scene == null:
		var safe_path = "res://Entities/Objects/test_body.tscn"
		if ResourceLoader.exists(safe_path):
			enemy_scene = load(safe_path)
			
	if not is_inside_tree() or get_tree() == null: return
	active_scene = get_tree().current_scene
	
	room_key = "L" + str(LevelManager.current_layer) + "_R" + str(LevelManager.current_room_index)
	room_layer = LevelManager.current_layer
	room_index = LevelManager.current_room_index
	
	# GECORRIGEERD: De fabriek krijgt nu het unieke voorvoegsel 'Spawner_' 
	# Dit voorkomt dat hij dezelfde naam draagt als de eerste vijand!
	my_id = get_run_id()
	
	# Teken de fabriek op de ingestelde grootte.
	if is_instance_valid(sprite) and not is_equal_approx(sprite_scale, 1.0):
		sprite.scale = Vector2(sprite_scale, sprite_scale)
	
	# De kleur van de factie over de hele fabriek. De witte flits bij een treffer zit op de
	# sprite zelf, dus die blijft gewoon werken.
	modulate = EnemyStats.color(faction)
	
	# Testfabriek: niets terugzetten en geen vijanden maken.
	if passive:
		visible = true
		return
	
	# Is deze fabriek deze run al gesloopt? RunState weet het.
	var spawner_already_destroyed: bool = RunState.is_dead(room_layer, room_index, my_id)
		
	if spawner_already_destroyed:
		queue_free()
		return
	visible = true
	_create_indicator()
		
	# Stond deze fabriek er al toen je de kamer verliet? Zet dan zijn HP en zijn teller terug.
	# De grunts die nog leefden, zet de kamer zelf terug (zie game_room.gd).
	var saved: Dictionary = RunState.get_saved_unit(room_layer, room_index, my_id)
	var was_restored: bool = not saved.is_empty()
	if was_restored:
		apply_run_state(saved)
	
	if spawn_on_start and not was_restored:
		spawn_single_enemy()
		
	if total_enemies_to_spawn > 1 or total_enemies_to_spawn == -1:
		_setup_spawn_timer()


func _setup_spawn_timer() -> void:
	spawn_timer = Timer.new()
	spawn_timer.wait_time = spawn_interval_seconds
	spawn_timer.autostart = true
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	add_child(spawn_timer)
	# Na het laden: ga verder met de tijd die er nog op de klok stond.
	if restored_timer_left > 0.0:
		spawn_timer.start(restored_timer_left)
		restored_timer_left = 0.0


# --- ONTHOUDEN: de drie functies voor de groep "saveable" ---

# De naam waaraan deze fabriek herkend wordt: gebaseerd op zijn plek in de kamer.
func get_run_id() -> String:
	return "Spawner_" + faction + "_" + spawn_unit_type + "_" + str(int(global_position.x)) + "_0_" + str(int(global_position.y)) + "_0"


# Wat deze fabriek wil bewaren.
func get_run_state() -> Dictionary:
	if is_destroyed:
		return {}  # kapot: niet bewaren, de dodenlijst regelt dat
	var timer_left: float = 0.0
	if is_instance_valid(spawn_timer):
		timer_left = spawn_timer.time_left
	return {
		"hp": spawner_current_health,
		"count": enemies_spawned_count,
		"timer_left": timer_left,
		"shield": shield.current if shield != null else 0.0,
		# Wie en waar: nodig om een fabriek terug te zetten die niet opnieuw door de RoomPopulator
		# wordt neergezet (een leeggemaakte kamer met een fabriek die klaar was, Daan 4 dec).
		"faction": faction,
		"unit_type": spawn_unit_type,
		"building": building_type,
		"total": total_enemies_to_spawn,
		"x": int(global_position.x),
		"y": int(global_position.y),
	}


## Wordt door game_room.gd aangeroepen VOORDAT een bewaarde fabriek de kamer in gaat, zodat _ready
## meteen de juiste factie, het type en de plek heeft (en daarmee dezelfde run-id).
## Veiligheid: alles uit de save wordt gecontroleerd; een onbekende factie of een raar type
## valt terug op de standaard van de scene.
func prepare_from_run_state(data: Dictionary) -> void:
	var f: String = str(data.get("faction", faction))
	if RoomPopulator._is_known_faction(f):
		faction = f
	var u: String = str(data.get("unit_type", spawn_unit_type))
	if u in ["light", "heavy", "medium"]:
		spawn_unit_type = u
	var b: String = str(data.get("building", building_type))
	if b.length() <= 24 and b.is_valid_identifier():
		building_type = b
	total_enemies_to_spawn = clampi(int(SaveSystem._safe_float(data.get("total", total_enemies_to_spawn))), -1, 200)
	if total_enemies_to_spawn == 0:
		total_enemies_to_spawn = 1
	var area: Rect2 = Rect2(Vector2.ZERO, RoomBounds.size())
	position = Vector2(
		clampf(roundf(SaveSystem._safe_float(data.get("x", position.x))), area.position.x, area.end.x),
		clampf(roundf(SaveSystem._safe_float(data.get("y", position.y))), area.position.y, area.end.y))


# Zet de bewaarde gegevens terug.
func apply_run_state(data: Dictionary) -> void:
	spawner_current_health = clampf(SaveSystem._safe_float(data.get("hp", spawner_max_health)), 1.0, spawner_max_health)
	if shield != null:
		shield.restore(SaveSystem._safe_float(data.get("shield", shield.max_value)))
	enemies_spawned_count = int(data.get("count", 0))
	restored_timer_left = float(data.get("timer_left", 0.0))


func _physics_process(delta: float) -> void:
	if shield != null and not is_destroyed:
		shield.update(delta)
	# Toren (en elk ander gebouw met ogen, behalve de fabriek): kijkt rond en geeft door (Daan, 6 dec).
	if not is_destroyed and not passive and building_type != "factory":
		_watch(delta)
	if not _shown_done and produces_units() and not is_destroyed and not blocks_exit():
		_show_done()
	if is_destroyed or passive or not is_instance_valid(spawn_timer) or spawn_timer.is_stopped():
		return
	# Niet elk frame: een paar keer per seconde kijken of de kamer leeg is geworden (of weer niet).
	_empty_check_left -= delta
	if _empty_check_left > 0.0:
		return
	_empty_check_left = EMPTY_CHECK_SECONDS
	var empty: bool = _room_has_no_units()
	if empty == _room_was_empty:
		return
	# De lege-kamer-boost gaat aan of uit: de klok die nog loopt schaalt mee.
	var old_interval: float = _interval_for(_room_was_empty)
	_room_was_empty = empty
	var new_interval: float = _interval_for(empty)
	if old_interval > 0.0 and spawn_timer.time_left > 0.0:
		spawn_timer.start(maxf(0.05, spawn_timer.time_left * new_interval / old_interval))


## Zijn er geen units (van welke factie dan ook) meer in de kamer? Eén telling per physics-frame,
## gedeeld door alle fabrieken (scheelt werk bij veel fabrieken).
func _room_has_no_units() -> bool:
	var frame: int = Engine.get_physics_frames()
	if frame != _empty_frame:
		_empty_frame = frame
		_empty_cached = get_tree().get_nodes_in_group("enemies").is_empty()
	return _empty_cached


# --- UITGANG: wat game_room.gd en FactoryIndicator vragen ---

## Maakt dit gebouw units? Een fabriek of een outpost (ronde 34), geen testfabriek.
func produces_units() -> bool:
	return not passive and (building_type == "factory" or building_type == "outpost")


## Stopt deze fabriek nooit (factory_unit_total = -1)?
func is_endless() -> bool:
	return total_enemies_to_spawn == -1


## Hoeveel units maakt deze fabriek nog? -1 = eindeloos.
func units_left() -> int:
	if is_endless():
		return -1
	return maxi(0, total_enemies_to_spawn - enemies_spawned_count)


## Houdt deze fabriek de deuren dicht? Ja zolang hij nog units gaat maken (eindeloos: altijd).
func blocks_exit() -> bool:
	if is_destroyed or not produces_units() or is_queued_for_deletion():
		return false
	return is_endless() or units_left() > 0


## Hoe ver de klok tot de volgende unit is (0 = net begonnen, 1 = nu). 0 als er geen klok loopt.
func next_unit_progress() -> float:
	if not is_instance_valid(spawn_timer) or spawn_timer.is_stopped() or spawn_timer.wait_time <= 0.0:
		return 0.0
	return clampf(1.0 - spawn_timer.time_left / spawn_timer.wait_time, 0.0, 1.0)


## Hoeveel fabrieken en units houden de uitgang van de kamer nu dicht? Units (groep "enemies")
## tellen altijd; gebouwen alleen als het een fabriek is die nog produceert (Daan, 4 dec 2026).
static func exit_blockers(tree: SceneTree) -> int:
	if tree == null:
		return 0
	var count: int = 0
	for node in tree.get_nodes_in_group("enemies"):
		# Wild Aliens (achtergrondleven, Daan 12 dec) houden de uitgangen niet dicht.
		if is_instance_valid(node) and node.get("faction") != NeutralPopulator.WILD_FACTION:
			count += 1
	for node in tree.get_nodes_in_group("factories"):
		if is_instance_valid(node) and node.has_method("blocks_exit") and node.blocks_exit():
			count += 1
	return count


## Klaar met produceren: de factiekleur gaat over in grijs (de ring toont ZZzzz).
func _show_done() -> void:
	_shown_done = true
	var c: Color = EnemyStats.color(faction)
	var grey: float = (c.r + c.g + c.b) / 3.0
	modulate = Color(grey, grey, grey, c.a) * DONE_TINT


func _create_indicator() -> void:
	if not produces_units() or is_instance_valid(_indicator):
		return
	var parent: Node = get_parent()
	if parent == null:
		return
	var ring: FactoryIndicator = FactoryIndicator.new()
	parent.add_child(ring)
	var size: float = maxf(0.1, EnemyStats.value(faction, building_type, "size", 1.0))
	ring.setup(self, BUILDING_RADIUS * size)
	_indicator = ring


## Een unit van 'for_faction' meldt activiteit (alarm, gevecht): de boost gaat (opnieuw) in.
static func signal_activity(for_faction: String) -> void:
	if for_faction == "":
		return
	var duration: float = clampf(Ssot.get_number("world", "factory_alert_duration", 0.0), 0.0, 600.0)
	_alert_until[for_faction] = Time.get_ticks_msec() + int(duration * 1000.0)


## De tijd tussen twee keer produceren, met de boost als die loopt.
func _current_interval() -> float:
	return _interval_for(_room_was_empty)


## Tijd tussen twee keer produceren. Twee boosts kunnen gelden: alarm (factory_alert_boost) en
## lege kamer (factory_empty_room_boost); de grootste telt, ze stapelen niet.
func _interval_for(room_empty: bool) -> float:
	var boost: float = 1.0
	var alert: float = clampf(Ssot.get_number("world", "factory_alert_boost", 1.0), 1.0, 10.0)
	if alert > 1.0 and Time.get_ticks_msec() < int(_alert_until.get(faction, 0)):
		boost = alert
	if room_empty:
		boost = maxf(boost, clampf(Ssot.get_number("world", "factory_empty_room_boost", 3.0), 1.0, 10.0))
	if boost > 1.0:
		return maxf(0.2, spawn_interval_seconds / boost)
	return spawn_interval_seconds


## Bouwtijd van de fabriek zelf (base_spawn_rate op unit_factory); de unit-rijen gaan voor.
var _factory_interval: float = 3.0
## De unit die de fabriek nu aan het bouwen is (light, heavy of medium).
var _next_unit_type: String = "light"


## Welke unit wordt de volgende? Meestal het type van de fabriek, met world/factory_type_swap_chance het
## andere (light <-> heavy) en met world/factory_commando_chance een commando, als die types bestaan.
func _pick_next_type() -> String:
	var t: String = spawn_unit_type
	var balanced: String = _balanced_type()
	if balanced != "":
		t = balanced
	elif randf() < clampf(Ssot.get_number("world", "factory_type_swap_chance", 0.0), 0.0, 1.0):
		var other: String = "heavy" if spawn_unit_type == "light" else ("light" if spawn_unit_type == "heavy" else "")
		if other != "" and EnemyStats.exists(faction, other):
			t = other
	if randf() < clampf(Ssot.get_number("world", "factory_commando_chance", 0.0), 0.0, 1.0) \
			and EnemyStats.exists(faction, "medium"):
		t = "medium"
	return t


## Verhouding bewaken (ronde 36, Daan: "zijn er steeds veel heavy's over, dan meer grunts maken, en
## vice versa; ongeveer 1 heavy op 3 of 4 grunts"). Telt de levende units van de eigen factie in de
## kamer. SSoT world/factory_mix: "grunts_per_heavy:3.5/slack:1" (leeg = deze standaard; 0 = uit).
## Te veel heavy's (grunts < heavy's × verhouding − slack): grunt. Te veel grunts (grunts > heavy's ×
## verhouding + slack, of nog geen heavy): heavy. Anders "" = de gewone keuze.
## Ontwikkelaarsnotities: één groepsscan per gebouwde unit (seconden uit elkaar), dus goedkoop.
func _balanced_type() -> String:
	var per_heavy: float = RowSettings.number("world", "grunts_per_heavy", 3.5, 0.0, 50.0, "factory_mix")
	if per_heavy <= 0.0 or not EnemyStats.exists(faction, "light") or not EnemyStats.exists(faction, "heavy"):
		return ""
	var slack: float = RowSettings.number("world", "slack", 1.0, 0.0, 20.0, "factory_mix")
	var grunts: int = 0
	var heavies: int = 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.get("faction") != faction:
			continue
		match node.get("unit_type"):
			"light":
				grunts += 1
			"heavy":
				heavies += 1
	if grunts + heavies == 0:
		return ""
	var wanted: float = float(heavies) * per_heavy
	if float(grunts) < wanted - slack:
		return "light"
	if float(grunts) > wanted + slack:
		return "heavy"
	return ""


## Bouwtijd (seconden) voor dit unit-type: eigen vijand-rij, dan unit_<type>, dan de fabriek.
func _type_interval(unit_type: String) -> float:
	for row in [EnemyStats.enemy_row(faction, unit_type), EnemyStats.unit_row(unit_type)]:
		if StatCalc.applies(row, "spawn_rate"):
			return maxf(0.2, StatCalc.value(row, "spawn_rate", _factory_interval))
	return maxf(0.2, _factory_interval)


func _on_spawn_timer_timeout() -> void:
	if is_destroyed: return
	# Na het laden liep de klok één keer korter; bij een productieboost loopt hij sneller.
	var wanted: float = _current_interval()
	if is_instance_valid(spawn_timer) and not is_equal_approx(spawn_timer.wait_time, wanted):
		spawn_timer.start(wanted)
	if total_enemies_to_spawn != -1 and enemies_spawned_count >= total_enemies_to_spawn:
		if is_instance_valid(spawn_timer): spawn_timer.stop()
		return
	# Front (eindeloze fabriek, Daan 5 dec):
	# - Is er geen fabriek van een andere factie meer in de kamer, dan is het front voorbij en stopt
	#   de productie (de fabriek is dan "klaar": ZZzzz, houdt de uitgang niet meer dicht).
	# - Nooit meer dan front_max_units_per_factory eigen units tegelijk (world, standaard 6), zodat
	#   units zich niet eindeloos opstapelen (ook goed voor de framerate).
	if is_endless():
		if not _hostile_factory_left():
			total_enemies_to_spawn = enemies_spawned_count
			if is_instance_valid(spawn_timer): spawn_timer.stop()
			return
		if _own_units_alive() >= maxi(1, roundi(Ssot.get_number("world", "front_max_units_per_factory", DEFAULT_FRONT_MAX_UNITS))):
			return  # wacht tot er weer plek is; de klok loopt gewoon door
	for _i in spawn_per_wave:
		spawn_single_enemy()
		# Tweeling (Daan, 6 dec): kleine kans (world/factory_twin_chance, 1,5%) dat er meteen nog één
		# komt. Telt bij een eindige fabriek extra (de voorraad wordt één groter), zodat namen en
		# dodenlijst blijven kloppen.
		if randf() < clampf(Ssot.get_number("world", "factory_twin_chance", DEFAULT_TWIN_CHANCE), 0.0, 1.0):
			if total_enemies_to_spawn != -1:
				total_enemies_to_spawn += 1
			spawn_single_enemy()


## Staat er nog een (niet kapotte) fabriek van een andere factie in de kamer?
func _hostile_factory_left() -> bool:
	for node in get_tree().get_nodes_in_group("factories"):
		if node == self or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node is EnemySpawner and not node.is_destroyed and node.faction != faction:
			return true
	return false


## Hoeveel units van deze fabriek leven er nog (eigen factie, met deze fabriek als thuis)?
func _own_units_alive() -> int:
	var count: int = 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or str(node.get("faction")) != faction:
			continue
		var home: Variant = node.get("home_position")
		if home is Vector2 and (home as Vector2).is_finite() and (home as Vector2).distance_to(global_position) < 5.0:
			count += 1
	return count


func spawn_single_enemy() -> void:
	if is_destroyed or not enemy_scene or not is_instance_valid(active_scene): return
	if not produces_units(): return  # torens en HQ maken geen units (ronde 34: ook als iets het vraagt)
	
	var inst = enemy_scene.instantiate()
	
	# GECORRIGEERD: De grunts behouden de pure 'Enemy_' prefix voor de SSoT database!
	var enemy_base_name = "Enemy_" + faction + "_" + spawn_unit_type + "_" + str(int(global_position.x)) + "_0_" + str(int(global_position.y)) + "_0"
	
	if total_enemies_to_spawn == 1:
		inst.name = enemy_base_name
	else:
		# Sla de vijanden over die deze run al gedood zijn, zodat de fabriek verdergaat waar hij was.
		while RunState.is_dead(room_layer, room_index, enemy_base_name + "_" + str(enemies_spawned_count)):
			enemies_spawned_count += 1
		if total_enemies_to_spawn != -1 and enemies_spawned_count >= total_enemies_to_spawn:
			inst.free()
			return
		inst.name = enemy_base_name + "_" + str(enemies_spawned_count)
		
	# Geef factie en type mee, VOORDAT de vijand in de kamer komt. Zo laadt hij meteen
	# de juiste waarden.
	if "faction" in inst:
		inst.faction = faction
	if "unit_type" in inst:
		# De unit die al gekozen was (_pick_next_type: soms het andere type of een commando).
		inst.unit_type = _next_unit_type
	# Eeuwige fabriek: de hoeveelste unit dit is, voor minder loot per unit (loot_factory_falloff).
	if total_enemies_to_spawn == -1 and "factory_order" in inst:
		inst.factory_order = enemies_spawned_count
	
	inst.global_position = global_position + Vector2(randf_range(-20, 20), randf_range(20, 40))
	if "home_position" in inst:
		inst.home_position = global_position  # zonder iets te doen: de fabriek verdedigen
	active_scene.add_child(inst)
	
	inst.add_to_group("targets")
	inst.add_to_group("enemies")
	enemies_spawned_count += 1
	# Meteen de volgende kiezen; de klok loopt dan op de bouwtijd van die unit.
	_next_unit_type = _pick_next_type()
	spawn_interval_seconds = _type_interval(_next_unit_type)
	if is_instance_valid(spawn_timer) and not spawn_timer.is_stopped():
		spawn_timer.start(_current_interval())


## Schade die de speler krijgt als hij tegen dit gebouw aan vliegt (base_damage). Leeg = 10.
func get_contact_damage() -> float:
	return maxf(0.0, EnemyStats.value(faction, building_type, "damage", 10.0))


# --- SCHADE OPVANGEN EN PERMANENTE VERNIETIGING ---
## Kwam de laatste treffer van de speler? (Energy-oogst: alleen wat jij sloopt.)
var _last_hit_player: bool = false

## Speellog (ronde 42): de kant die het laatst raakte ("player", factie of "" = neutraal).
var _last_hit_side: String = ""


func take_damage(amount: int, flash: bool = true, hit_dir: Vector2 = Vector2.ZERO) -> void:
	if is_destroyed or spawner_current_health <= 0: return
	# Wie raakte? Elke schutter markeert zichzelf (DamageCalc.mark_attacker); de speler als PLAYER_SIDE,
	# geen markering = iets neutraals. Alleen de speler laat de factie alarm slaan (Daan, 6 dec (11)).
	var hit_side: String = DamageCalc.take_hit_by(self)
	var hit_who: String = DamageCalc.take_hit_who(self)
	_last_hit_side = hit_side
	_last_hit_player = hit_side == DamageCalc.PLAYER_SIDE
	if _last_hit_player:
		_alarm_from_player_hit()
	if hit_dir != Vector2.ZERO:
		last_hit_dir = hit_dir
	
	var through: float = float(amount)
	if shield != null:
		through = shield.absorb(through, DamageCalc.shield_factor_for(self))
	PlayLog.damage(self, minf(through, float(spawner_current_health)), float(amount) - through, hit_side, hit_who)  # speellog
	spawner_current_health = max(0, spawner_current_health - through)
	Sfx.play("hit_shield" if through <= 0.0 and amount > 0 else "hit_enemy", global_position)
	
	# Arcade flits-effect op de fabriek zelf
	if flash and sprite:
		sprite.modulate = Color(4.0, 4.0, 4.0, 1.0)
		await get_tree().create_timer(0.055, false).timeout
		sprite.modulate = Color.WHITE
		
	# Alleen de EERSTE keer kapot afhandelen. Bij een shotgun wachten meerdere treffers tegelijk op
	# hun witte flits (await hierboven); zonder deze controle riep elk daarvan de vernietiging aan en
	# kwamen er meerdere keren wrakstukken en loot uit één fabriek (Daan, 6 dec).
	if spawner_current_health <= 0 and not is_destroyed:
		is_destroyed = true
		_alarm_from_player_hit()
		call_deferred("_deferred_destruction")


func _deferred_death(_hit_dir: Vector2) -> void:
	# Fallback: Mocht een kogel per ongeluk _deferred_death aanroepen in plaats van take_damage
	take_damage(999, false)


# GECORRIGEERD: Smijt de spawner direct uit de groepen zodat de barrières direct openvliegen!
func _deferred_destruction() -> void:
	if _destruction_done:
		return  # nooit twee keer (zie take_damage)
	_destruction_done = true
	PlayLog.killed(self, _last_hit_side)  # speellog (ronde 42)
	Sfx.play("factory_destroyed", global_position)
	if _last_hit_player:
		EnergyHarvest.on_destroyed("building", global_position)  # skill Energy-oogst (7 dec)
	
	# BINGO: Haal de node direct administratief uit de groepen. 
	# Hierdoor ziet game_room.gd per direct 0 vijanden en zakken de muren direct in!
	if is_in_group("targets"): remove_from_group("targets")
	if is_in_group("enemies"): remove_from_group("enemies")
	
	# Onthoud in RunState dat deze fabriek kapot is (een testfabriek niet).
	if not passive:
		RunState.mark_dead(room_layer, room_index, my_id)
		# Gesloopt HQ: hackzone (ronde 34, Outposts/HqHack).
		if building_type == "hq":
			Outposts.on_hq_destroyed(self, faction, room_layer, room_index)
				
	if is_instance_valid(spawn_timer):
		spawn_timer.stop()
	if is_in_group("factories"): remove_from_group("factories")
	
	# Loot uit de SSOT (rij unit_factory): soort, aantal en splatter. Standaard Metal.
	var count: int = LootDrops.roll_count(faction, building_type)
	var resource: String = LootDrops.resource_id(faction, building_type, "metal")
	if is_instance_valid(active_scene):
		PlayLog.loot_source("gebouw:" + PlayLog._kind_of(self))  # speellog: loot per bron
		LootDrops.spawn(active_scene, global_position, last_hit_dir, count, resource, LootDrops.splatter_settings(faction, building_type))
		LootDrops.spawn_faction_loot(active_scene, global_position, last_hit_dir, faction, building_type, LootDrops.splatter_settings(faction, building_type))
		LootDrops.spawn_bonus_loot(active_scene, global_position, last_hit_dir, faction, building_type, LootDrops.splatter_settings(faction, building_type))
		# Wrakstukken: echte stukken van dit gebouw (Wreckage, world/wreck_pieces "building").
		Wreckage.shatter(self, active_scene, faction, "building", last_hit_dir)
		# Zuurwolk bij het slopen (Daan, 6 dec (11): Vanguard-gebouwen). Zelfde kolommen als de spore:
		# explosion_cloud_duration / _radius / _growth en base_corrosive_damage, gezocht op de gebouwrij,
		# dan de factierij (faction_a), dan het type (EnemyStats.text). Leeg of 0 = geen wolk.
		CorrosiveCloud.spawn(active_scene, global_position,
				_cloud_number("explosion_cloud_duration", 0.0),
				_cloud_number("explosion_cloud_radius", 160.0),
				_cloud_number("base_corrosive_damage", 0.0),
				_cloud_number("explosion_cloud_growth", 3.0))
		
	# Wis de node nu veilig aan de start van het volgende frame
	queue_free()


## Getal voor de zuurwolk: gebouwrij, factierij of typerij (eerste die iets invult). Begrensd,
## zodat een typfout in de sheet geen kamervullende wolk van een uur maakt.
func _cloud_number(column: String, fallback: float) -> float:
	var raw: String = EnemyStats.text(faction, building_type, column, "").strip_edges().replace(",", ".")
	if not raw.is_valid_float():
		return fallback
	return clampf(raw.to_float(), 0.0, 5000.0)


# Maakt het gebouw groter of kleiner. We schalen de onderdelen (sprite, botsvorm) en niet het
# gebouw zelf, want Godot rekent niet goed met een geschaald physics-lichaam (net als test_body.gd).
func _apply_size(size: float) -> void:
	if size <= 0.0 or is_equal_approx(size, 1.0) or has_meta("size_applied"):
		return
	set_meta("size_applied", true)
	for child in get_children():
		if child is Node2D:
			child.scale *= size


# --- OGEN VAN EEN TOREN (Daan, 6 dec) ---------------------------------------------------------
# Een toren ziet net als een scout (SSoT behavior_scan_radius op unit_tower of de eigen rij; 0/leeg =
# blind). Ziet hij de speler, dan slaat hij alarm voor zijn factie in deze kamer en geeft hij de plek
# door. Ziet hij een unit of gebouw van een andere factie, dan geeft hij die door. Zo vallen spores
# (die zelf blind zijn) ook aan wat een toren ziet.
#
# Ontwikkelaarsnotities:
# - Niet elk frame: elke WATCH_SECONDS. Zichtlijn met een raycast; vijanden, loot en de speler zelf
#   blokkeren het zicht niet (zoals test_body._has_line_of_sight).
# - Berichten gaan via hear_message van de units (zelfde weg als bij de scout), met de
#   communicatievertraging uit world/alarm_communication_delay, tenzij de unit de toren meteen hoort
#   (alarm_instant_from).
# - Het alarm onthoudt de kamer in RunState ("alarm_<factie>"), net als bij een scout.
const WATCH_SECONDS := 0.5
const DEFAULT_TWIN_CHANCE := 0.015
var _watch_left: float = 0.0
var _tower_alarmed: bool = false
var _turret: TowerTurret = null


## Ronde 38: torens krijgen een draaiende loop (TowerTurret). Aangeroepen vanuit _ready.
func _add_turret() -> void:
	if building_type != "tower" or passive or _turret != null:
		return
	_turret = TowerTurret.new()
	_turret.name = "Turret"
	_turret.tower = self
	var r: float = 40.0
	if is_instance_valid(sprite) and sprite.texture != null:
		r = sprite.texture.get_size().x * absf(sprite.global_scale.x) * 0.5
	_turret.radius = maxf(10.0, r)
	add_child(_turret)


func _watch(delta: float) -> void:
	_watch_left -= delta
	if _watch_left > 0.0 or ElementStatus.shock_active(self):
		return  # stroom (7 dec (16)): even blind, geen alarm
	_watch_left = WATCH_SECONDS
	var radius: float = maxf(0.0, EnemyStats.value(faction, building_type, "behavior_scan_radius", 0.0))
	if radius <= 0.0 or faction == "":
		return
	var player: Node2D = Game.active_player
	var aim: Node2D = null
	if is_instance_valid(player) and not Game.debug_is_invincible \
			and not (player.has_method("is_hidden_from") and player.is_hidden_from(global_position)) \
			and global_position.distance_to(player.global_position) <= radius and _sees(player.global_position):
		aim = player
		if not _tower_alarmed:
			_tower_alarmed = true
			Sfx.play("scout_alarm", global_position)
			RunState.set_room_change(LevelManager.current_layer, LevelManager.current_room_index, "alarm_" + faction, true)
			_tell_faction(null, true)
		_tell_faction(player.global_position, false)
	var rival: Node2D = TargetPicker.pick(self, faction, "", radius)
	if rival != null and _sees(rival.global_position):
		_tell_faction(rival, false)
		if aim == null:
			aim = rival
	# Ronde 38: de loop van de toren draait naar dit doel en schiet (of markeert).
	if _turret != null:
		_turret.aim_at(aim)


## Het gebouw wordt door de speler geraakt: één keer alarm voor de factie in deze kamer (zelfde
## manier als een toren die de speler ziet) en de plek van de speler doorgeven.
var _player_alarm_done: bool = false

func _alarm_from_player_hit() -> void:
	if _player_alarm_done or passive or faction == "" or not is_inside_tree() or ElementStatus.shock_active(self):
		return
	_player_alarm_done = true
	_tower_alarmed = true
	Sfx.play("scout_alarm", global_position)
	RunState.set_room_change(LevelManager.current_layer, LevelManager.current_room_index, "alarm_" + faction, true)
	_tell_faction(null, true)
	var player: Node2D = Game.active_player
	if is_instance_valid(player):
		_tell_faction(player.global_position, false)


## Bericht (plek van de speler of een vijandige node) naar de eigen factie. alarm = on_alarm aanroepen.
func _tell_faction(message: Variant, alarm: bool) -> void:
	signal_activity(faction)
	var delay: float = maxf(0.0, Ssot.get_number("world", "alarm_communication_delay", 2.0))
	for other in get_tree().get_nodes_in_group("enemies"):
		if not "faction" in other or other.faction != faction:
			continue
		var instant: bool = other.has_method("hears_alarm_instantly_from") and other.hears_alarm_instantly_from(building_type)
		if alarm:
			if instant or delay <= 0.0:
				if other.has_method("on_alarm"):
					other.on_alarm()
			elif other.has_method("on_alarm_delayed"):
				other.on_alarm_delayed(delay)
		elif message != null and other.has_method("hear_message"):
			other.hear_message(message, 0.0 if instant else delay)


## Vrije zichtlijn naar 'point'? Vijanden, loot en de speler tellen niet als muur.
func _sees(point: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	for _attempt in 8:
		var query := PhysicsRayQueryParameters2D.create(global_position, point)
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return true
		var collider: Object = hit.get("collider")
		if collider is Node and ((collider as Node).is_in_group("enemies") or (collider as Node).is_in_group("player") \
				or (collider as Node).is_in_group("loot") or collider == Game.active_player):
			exclude.append(hit.get("rid"))
			continue
		return false
	return true
