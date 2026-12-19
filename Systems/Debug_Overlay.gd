extends CanvasLayer
# BEDIENING: Het Ultieme Gecentraliseerde Global Master Dashboard Panel

var panel: PanelContainer
var vbox: VBoxContainer
var seed_label: Label = null
var _scroll: ScrollContainer = null
const PANEL_WIDTH := 460.0
const PANEL_HEIGHT := 650.0
var _seed_label_timer: float = 0.0
## "Voortgang resetten" vraagt eerst om bevestiging: de tweede klik moet binnen zoveel seconden.
const RESET_CONFIRM_SECONDS := 4.0
## Tot wanneer (Time.get_ticks_msec) de tweede klik telt. 0 = niet gewapend.
var _reset_armed_until: int = 0

## Het F1-menu (God Mode, geld, schaal) staat alleen aan in de editor en in debug-builds.
## In een gewone export (release) is het uit, zodat spelers niet kunnen valsspelen.
## Zet dit op true als je het toch in een release-build wil testen.
const ALLOW_IN_RELEASE := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if not (OS.is_debug_build() or ALLOW_IN_RELEASE):
		set_process(false)
		set_process_unhandled_input(false)
		return
	layer = 100
	_build_debug_ui()

# Het seed-label wordt een paar keer per seconde ververst, zodat het klopt na een kamerwissel.
func _process(delta: float) -> void:
	if not visible:
		return
	_seed_label_timer -= delta
	if _seed_label_timer <= 0.0:
		_seed_label_timer = 0.25
		_refresh_seed_label()


# Seed, kamer, wie de kamer bezet (de fabrieken die er staan) en wie hem nu in de oorlog bezit.
func _refresh_seed_label() -> void:
	if not is_instance_valid(seed_label):
		return
	var ring: int = LevelManager.current_layer
	var room: int = LevelManager.current_room_index
	var war_owner: String = FactionWar.get_room_owner(ring, room)
	var pop_owner: String = str(RunState.get_room_change(ring, room, "pop_owner", ""))
	if RunState.is_cleared(ring, room):
		pop_owner = ""
	seed_label.text = "Seed: %d  |  Ring %d, kamer %d\nBezet door: %s  |  Oorlog nu: %s" % [
		RunState.run_seed, ring, room,
		_faction_label(pop_owner), _faction_label(war_owner)]
	# Prestaties: beelden per seconde en hoeveel stukjes loot er liggen (zie loot_room_budget).
	seed_label.text += "\nFPS: %d  |  Loot-stukjes: %d" % [Engine.get_frames_per_second(), LootDrop.live_count]
	seed_label.text += "\nCSV-controlecode: %s (vergelijk met tabblad Controle in de sheet)" % Ssot.csv_code


# "a" -> "a (Organic)", "" -> "leeg".
func _faction_label(faction: String) -> String:
	if faction == "":
		return "leeg"
	var label: String = Ssot.get_text(EnemyStats.faction_row(faction), "ingame_name", "")
	return faction + (" (" + label + ")" if label != "" else "")


func _unhandled_input(event: InputEvent) -> void:
	# GECORRIGEERD: Luistert STRIKT en alleen naar de fysieke F1-toets. Sluit Esc-overlaps volledig uit!
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		visible = not visible
		get_viewport().set_input_as_handled()
		if visible:
			_update_dashboard()

func _build_debug_ui() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(50, 50)
	add_child(panel)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	
	# Scrollbaar: op een lager scherm vielen de onderste knoppen buiten beeld.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_scroll)
	vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(vbox)
	_fit_to_screen()
	get_viewport().size_changed.connect(_fit_to_screen)
	
	_update_dashboard()

## Het paneel past altijd op het scherm: hooguit PANEL_HEIGHT hoog, anders tot vlak boven de onderrand.
func _fit_to_screen() -> void:
	if not is_instance_valid(_scroll):
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var height: float = clampf(screen.y - panel.position.y * 2.0 - 40.0, 200.0, PANEL_HEIGHT)
	_scroll.custom_minimum_size = Vector2(PANEL_WIDTH, height)


## Het F1-paneel opnieuw opbouwen. Altijd uitgesteld (call_deferred) en hooguit één keer per frame:
## werd dit midden in een scènewissel of een knop-signaal aangeroepen, dan gaf Godot de fout "Parent node
## is busy setting up children" (Daan, 7 dec: 33 fouten in Debugger > Errors).
var _rebuild_pending: bool = false

func _update_dashboard() -> void:
	if _rebuild_pending:
		return
	_rebuild_pending = true
	_rebuild_dashboard.call_deferred()


func _rebuild_dashboard() -> void:
	_rebuild_pending = false
	if not is_instance_valid(vbox):
		return
	for child in vbox.get_children():
		vbox.remove_child(child)
		child.queue_free()
		
	var title = Label.new()
	title.text = "=== SSoT LIVE PHYSICS DASHBOARD ==="
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	# Seed van de run en wie deze kamer in de factie-oorlog bezit (handig om een seed te testen).
	seed_label = Label.new()
	seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(seed_label)
	_refresh_seed_label()
	
	var weapon_mode_names: Array = ["SSOT", "AUTO", "SEMI"]

	# Ronde 37 (Daan): de knoppen in groepen: speler, beweging, gevecht en wapens, wereld, voortgang.
	# Ronde 42 (testwerkwijze, Daan 19 dec): FPS in beeld en het speellog.
	_add_header("--- TESTEN ---")
	_add_dashboard_row("FPS in beeld", "Teller linksboven", "Toggle: " + ("AAN" if bool(GameSettings.get_value("show_fps")) else "UIT"), _toggle_fps)
	_add_dashboard_row("Speellog", "Schrijft mee (Logs/speellog)", "Toggle: " + ("AAN" if PlayLog.on() else "UIT"), _toggle_play_log)
	_add_dashboard_row("Speellog-map", "Openen in de Verkenner", "Openen", _open_play_log_folder)
	_add_header("--- SPELER ---")
	_add_dashboard_row("God Mode", "Geen schade/energie", "Toggle: " + ("AAN" if Game.debug_is_invincible else "UIT"), _toggle_invincible)
	_add_dashboard_row("Refill", "HP, schild, energie", "Alles vol", _refill_player)
	_add_dashboard_row("Zicht", "Zichtcirkel (stappen)", "Stand: [" + ("UIT" if Game.debug_view_scale <= 0.0 else str(Game.debug_view_scale) + "x") + "]", _cycle_view)
	_add_dashboard_row("Zoomtest", "Kamer en camera", "Camera: [" + ("HELE KAMER" if Game.debug_zoom_overview else "NORMAAL") + "]", _toggle_classic_room)
	_add_dashboard_row("Omkeer-item", "Stats omdraaien", "Gebruiken", _use_reverse_item)
	_add_dashboard_row("Eenmalig item", "In het itemvak (Q / R1)", "Geef: " + ItemSlots.display_name(_next_item_id()), _give_next_item)
	_add_header("--- BEWEGING ---")
	_add_dashboard_row("Max Speed", "Multiplier", "Mult: [" + str(Game.debug_max_speed_multiplier) + "x]", _cycle_max_speed)
	_add_dashboard_row("Acceleration", "Multiplier", "Mult: [" + str(Game.debug_acceleration_multiplier) + "x]", _cycle_accel)
	_add_dashboard_row("Friction", "Multiplier", "Mult: [" + str(Game.debug_friction_multiplier) + "x]", _cycle_friction)
	_add_dashboard_row("Mirror Spawn", "Transitielogica", "Modus: [" + ("MIRROR" if Game.debug_use_mirror_spawn else "CENTER") + "]", _toggle_mirror_spawn)
	_add_dashboard_row("Zuiden", "Terug naar het zuiden", "Toggle: " + ("OPEN" if RunState.extra.get("south_unlocked", false) else "DICHT"), _toggle_south)
	_add_dashboard_row("Omlaag-sprong", "Klaar: %d" % RunState.backtrack_points(), "+1 sprong", _add_backtrack)
	_add_header("--- GEVECHT ---")
	_add_dashboard_row("One Punch", "Status: Live", "Toggle: " + ("AAN" if Game.debug_damage_multiplier > 1.0 else "UIT"), _toggle_damage)
	_add_dashboard_row("Weapon Mode", "Stand", "Modus: [" + weapon_mode_names[clampi(Game.debug_weapon_mode, 0, 2)] + "]", _toggle_weapon_mode)
	_add_dashboard_row("Bullet Speed", "Multiplier", "Mult: [" + str(Game.debug_bullet_speed_multiplier) + "x]", _cycle_bullet_speed)
	_add_dashboard_row("Bullet Size", "Multiplier", "Mult: [" + str(Game.debug_bullet_size_multiplier) + "x]", _cycle_bullet_size)
	_add_dashboard_row("Weapon Range", "Multiplier", "Mult: [" + str(Game.debug_range_multiplier) + "x]", _cycle_range)
	_add_dashboard_row("Fire Rate", "Schoten per sec", "Mult: [" + str(Game.debug_fire_rate_multiplier) + "x]", _cycle_fire_rate)
	_add_dashboard_row("Muzzles Spawn", "Live Aantal", "Aantal: [" + ("SSOT" if Game.debug_muzzle_count <= 0 else str(Game.debug_muzzle_count)) + "]", _cycle_muzzles)
	_add_dashboard_row("AI-labels", "Wat vijanden doen", "Labels: " + ("AAN" if Game.debug_ai_labels else "UIT"), _toggle_ai_labels)
	_add_header("--- WERELD ---")
	_add_dashboard_row("Oorlogskaart", "Factie-oorlog", "Kaart: " + ("AAN" if _war_map_visible() else "UIT"), _toggle_war_map)
	_add_dashboard_row("Oorlog tempo", "Tijd versnellen", "Snelheid: [" + str(FactionWar.debug_time_scale) + "x]", _cycle_war_speed)
	_add_dashboard_row("Wild Aliens", "Aaseters + koningin", "Zet neer (%d + 1)" % DEBUG_ALIEN_COUNT, _spawn_aliens)
	_add_dashboard_row("Konvooi", "Factie van deze kamer", "Zet neer", _spawn_convoy)
	_add_dashboard_row("Monoliet", "Gave kiezen", "Zet neer", _r34.bind("monolith"))
	_add_dashboard_row("Event", "Willekeurige mayday", "Mayday", _r34.bind("mayday"))
	_add_dashboard_row("Event", "Willekeurige zoek-en-vernietig", "Zoek en vernietig", _r34.bind("search_destroy"))
	_add_dashboard_row("Easter egg", "Portaal / dolfijnen / Voyager", "Volgende", _r34.bind("egg"))
	_add_dashboard_row("HQ hacken", "Zone bij je schip", "Zet neer", _r34.bind("hack"))
	_add_dashboard_row("Terminal", "Ruilbeurs + items", "Zet neer", _r34.bind("terminal"))
	# Speciale kamers (Daan, 6 dec): met één klik erheen om ze te testen.
	_add_special_rooms()
	# Wapens: elk wapen uit de SSOT als knop. Het wapen komt naast de speler op de grond te liggen,
	# zodat je het oppakken en ruilen (alle vier de vakken vol = E) kunt testen.
	var weapons_label = Label.new()
	weapons_label.text = "--- WAPENS (op de grond naast je) ---"
	weapons_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(weapons_label)
	var weapons_grid = GridContainer.new()
	weapons_grid.columns = 3
	vbox.add_child(weapons_grid)
	for weapon_id in Ssot.get_ids("weapon_base"):
		var btn_weapon = Button.new()
		btn_weapon.text = Ssot.get_text(weapon_id, "ingame_name", weapon_id)
		btn_weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_weapon.pressed.connect(_spawn_weapon.bind(str(weapon_id)))
		weapons_grid.add_child(btn_weapon)

	_add_header("--- VOORTGANG EN SAVE ---")
	_add_boss_wins_row()
	var armed: bool = Time.get_ticks_msec() < _reset_armed_until
	_add_dashboard_row("Voortgang", "Dit slot helemaal leeg", "ZEKER? Klik nog eens" if armed else "Alles resetten", _reset_progress)
	_add_dashboard_row("Chaos-item", "Skill tree herschikken", "Herschikken", _use_chaos_item)
	_add_dashboard_row("Credits", "Verlaat de run!", "Kort", _r34.bind("credits_short"))
	_add_dashboard_row("Credits", "Verlaat de run!", "Lang", _r34.bind("credits_full"))

	var money_label = Label.new()
	money_label.text = "--- ECONOMIE CHEATS ---"
	money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(money_label)
	
	var econ_hbox = HBoxContainer.new()
	vbox.add_child(econ_hbox)
	
	var btn_rich = Button.new()
	btn_rich.text = "💰 WE'RE RICH! (9999)"
	btn_rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rich.pressed.connect(_make_rich)
	econ_hbox.add_child(btn_rich)
	
	var btn_del_money = Button.new()
	btn_del_money.text = "🗑️ RESET TO 0"
	btn_del_money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_del_money.pressed.connect(_reset_money)
	econ_hbox.add_child(btn_del_money)

## Ronde 37: kopje boven een groep knoppen.
func _add_header(text: String) -> void:
	var header := Label.new()
	header.text = text
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	vbox.add_child(header)


func _add_dashboard_row(label_name: String, status_text: String, button_text: String, click_callable: Callable) -> void:
	var hbox = HBoxContainer.new()
	vbox.add_child(hbox)
	
	var lbl_title = Label.new()
	lbl_title.text = label_name + ":"
	lbl_title.custom_minimum_size = Vector2(110, 0)
	hbox.add_child(lbl_title)
	
	var lbl_status = Label.new()
	lbl_status.text = status_text
	lbl_status.custom_minimum_size = Vector2(120, 0)
	hbox.add_child(lbl_status)
	
	var btn = Button.new()
	btn.text = button_text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(click_callable)
	hbox.add_child(btn)

# Legt een wapen naast de speler op de grond (F1-knop).
func _spawn_weapon(weapon_id: String) -> void:
	var player = Game.active_player
	if not is_instance_valid(player):
		return
	WeaponPickup.spawn(get_tree().current_scene, weapon_id, player.global_position + Vector2(90, 0))


# Zet HP, schild en energie van de speler op maximaal.
func _refill_player() -> void:
	var player = Game.active_player
	if not is_instance_valid(player) or not player.stats:
		return
	player.stats.current_health = player.stats.max_health
	player.stats.current_shield = player.stats.max_shield
	player.stats.current_energy = player.stats.max_energy
	Game.set_meta("transit_health", player.stats.current_health)
	Game.set_meta("transit_shield", player.stats.current_shield)
	Game.set_meta("transit_energy", player.stats.current_energy)
	print("F1: HP, schild en energie bijgevuld.")


# De kaart van de factie-oorlog (FactionWarMap, ook met F2). Bestaat alleen in de editor en debug-exports.
func _war_map() -> Node:
	return get_node_or_null("/root/FactionWarMap")


func _war_map_visible() -> bool:
	var war_map: Node = _war_map()
	return war_map != null and war_map.visible


func _toggle_war_map() -> void:
	var war_map: Node = _war_map()
	if war_map != null:
		war_map.toggle()
	_update_dashboard()


# Oorlog sneller laten lopen: 1x, 10x, 60x (net als F3 op de kaart).
func _cycle_war_speed() -> void:
	var war_map: Node = _war_map()
	if war_map != null:
		war_map.cycle_speed()
	else:
		FactionWar.debug_time_scale = 1.0 if FactionWar.debug_time_scale >= 60.0 else (60.0 if FactionWar.debug_time_scale >= 10.0 else 10.0)
	_update_dashboard()


## Ronde 42: FPS-teller in beeld aan/uit (dezelfde instelling als Instellingen > "FPS tonen").
func _toggle_fps() -> void:
	GameSettings.set_value("show_fps", not bool(GameSettings.get_value("show_fps")))
	_update_dashboard()


func _toggle_play_log() -> void:
	PlayLog.toggle()
	_update_dashboard()


func _open_play_log_folder() -> void:
	var dir: String = PlayLog.folder()
	if dir != "" and DirAccess.dir_exists_absolute(dir):
		OS.shell_open(dir)


func _toggle_invincible() -> void:
	Game.debug_is_invincible = not Game.debug_is_invincible
	_update_dashboard()

## Wisselt tussen de gewone camera en uitgezoomd tot de hele kamer in beeld is. De kamer blijft
## gelijk; hij wordt opnieuw geladen zodat de naambordjes de nieuwe zoom krijgen (leesbaar blijven).
func _toggle_classic_room() -> void:
	Game.debug_zoom_overview = not Game.debug_zoom_overview
	_update_dashboard()
	var player: Node = Game.active_player
	if is_instance_valid(player) and "camera" in player and is_instance_valid(player.camera):
		player.camera.apply_settings()
	var current: Node = get_tree().current_scene
	if is_instance_valid(Game.active_player) and current != null \
			and current.scene_file_path == "res://World/Levels/game_room.tscn":
		# Daan 13 dec: bij het herladen versprongen de speler en de asteroïden. Eerst de kamer bewaren
		# (zoals bij een kamerwissel) en de speler op dezelfde plek terugzetten (coming_from "stay").
		if current.has_method("_save_before_transition"):
			current.call("_save_before_transition")
		LevelManager.set_meta("coming_from", "stay")
		LevelManager.set_meta("wormhole_pos", (Game.active_player as Node2D).global_position)
		get_tree().call_deferred("change_scene_to_file", "res://World/Levels/game_room.tscn")


func _toggle_ai_labels() -> void:
	Game.debug_ai_labels = not Game.debug_ai_labels
	_update_dashboard()


## Zichtcirkel in stappen groter, daarna uit, dan weer klein (VisionFog).
const VIEW_STEPS: Array = [0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 0.0]

func _cycle_view() -> void:
	var index: int = VIEW_STEPS.find(Game.debug_view_scale)
	Game.debug_view_scale = float(VIEW_STEPS[(index + 1) % VIEW_STEPS.size()])
	_update_dashboard()


## Eenmalige items testen (Daan, 6 dec): één knop. Elke klik geeft het item dat op de knop staat en
## schuift door naar het volgende, alfabetisch op naam (na het laatste weer het eerste).
var _item_cycle: int = 0

func _sorted_item_ids() -> Array:
	var ids: Array = []
	for item_id in ItemSlots.SINGLE_USE:
		if Ssot.has_row(str(item_id)):
			ids.append(str(item_id))
	ids.sort_custom(func(a: String, b: String) -> bool:
		return ItemSlots.display_name(a).naturalnocasecmp_to(ItemSlots.display_name(b)) < 0)
	return ids


func _next_item_id() -> String:
	var ids: Array = _sorted_item_ids()
	if ids.is_empty():
		return ""
	return str(ids[posmod(_item_cycle, ids.size())])


func _give_next_item() -> void:
	var item_id: String = _next_item_id()
	if item_id == "":
		return
	_give_slot_item(item_id)
	_item_cycle += 1
	_update_dashboard()


## Item in het itemvak (vol = het oudste eruit, niet gedropt).
func _give_slot_item(item_id: String) -> void:
	if not ItemSlots.add(item_id):
		ItemSlots.swap_in(item_id)


## Chaos-item (Daan, 5 dec): plek van de skills opnieuw indelen, punten blijven.
## Konvooi testen (ronde 28): altijd een konvooi in deze kamer (factie van deze kamer of ernaast;
## is er geen, dan Vanguard "a").
func _spawn_convoy() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or not is_instance_valid(Game.active_player):
		push_warning("F1: geen kamer of speler; konvooi niet neergezet.")
		return
	var ring: int = LevelManager.current_layer
	var room: int = LevelManager.current_room_index
	var faction: String = Convoy.faction_for(ring, room)
	Convoy.place(scene, ring, room, true, faction if faction != "" else "a")


## Ronde 34: F1-knoppen voor de nieuwe onderdelen (alleen in een run met een speler).
const DEBUG_EGGS := ["portal_ship", "dolphins", "voyager"]
var _debug_egg: int = 0


func _r34(what: String) -> void:
	var scene: Node = get_tree().current_scene
	var player: Node2D = Game.active_player
	if scene == null or not is_instance_valid(player):
		push_warning("F1: geen kamer of speler.")
		return
	var ring: int = LevelManager.current_layer
	var room: int = LevelManager.current_room_index
	match what:
		"monolith":
			Monolith.place(scene, ring, room, true)
		"mayday", "search_destroy":
			RoomEvents.maybe_start(scene, ring, room, what)
		"egg":
			EasterEggFlyby.spawn_egg(scene, str(DEBUG_EGGS[_debug_egg % DEBUG_EGGS.size()]))
			_debug_egg += 1
		"hack":
			HqHack.spawn(scene, ring, room, "a", player.global_position + Vector2(0, -300))
		"terminal":
			ShopTerminal.place(scene)
		"credits_short", "credits_full":
			Game.set_meta("credits_full", what == "credits_full")
			visible = false
			get_tree().paused = false
			get_tree().change_scene_to_file("res://Systems/credits_screen.tscn")


## Wild Aliens testen (7 dec (17)): DEBUG_ALIEN_COUNT aaseters (enemy_x_light) en één koningin
## (enemy_x_queen) op DEBUG_ALIEN_DISTANCE van de speler. Alleen in een run (er moet een speler zijn).
## Ze worden niet in de run bewaard als ze dood zijn (losse namen), wel zoals elke unit in de kamer.
const DEBUG_ALIEN_COUNT := 6
const DEBUG_ALIEN_DISTANCE := 600.0
const UNIT_SCENE_PATH := "res://Entities/Objects/test_body.tscn"

func _spawn_aliens() -> void:
	var player: Node2D = Game.active_player
	var scene: Node = get_tree().current_scene
	var packed: PackedScene = load(UNIT_SCENE_PATH) as PackedScene
	if not is_instance_valid(player) or scene == null or packed == null:
		push_warning("F1: geen speler of unit-scene; Wild Aliens niet neergezet.")
		return
	var center: Vector2 = player.global_position + Vector2.from_angle(randf() * TAU) * DEBUG_ALIEN_DISTANCE
	for i in DEBUG_ALIEN_COUNT + 1:
		var unit: Node2D = packed.instantiate() as Node2D
		if unit == null:
			continue
		var is_queen: bool = i == DEBUG_ALIEN_COUNT
		unit.set("faction", "x")
		unit.set("unit_type", "queen" if is_queen else "light")
		unit.name = "Enemy_x_%s_debug_%d" % ["queen" if is_queen else "light", randi()]
		unit.global_position = center + (Vector2.ZERO if is_queen else Vector2.from_angle(TAU * i / DEBUG_ALIEN_COUNT) * 160.0)
		scene.add_child(unit)
	print("F1: Wild Aliens neergezet bij ", center)


func _use_chaos_item() -> void:
	ChaosItem.use()
	_update_dashboard()


## --- SPECIALE KAMERS (Daan, 6 dec) ---
## Knoppen om meteen naar een speciale kamer te gaan. Nieuwe speciale kamers (safe rooms, pulsar,
## supermassive black hole ...) komen hier ook bij zodra ze gebouwd zijn.
## Ontwikkelaarsnotities:
## - Alles via _jump_to: eerst de huidige kamer bewaren, dan LevelManager zetten en de kamer opnieuw laden.
## - Testkamer en arena zetten God Mode aan: die kamers zijn normaal alleen met God Mode bereikbaar.
func _add_special_rooms() -> void:
	var header := Label.new()
	header.text = "--- SPECIALE KAMERS ---"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)
	var grid := GridContainer.new()
	grid.columns = 3
	vbox.add_child(grid)
	var boss_ring: int = LevelManager.LAYER_WIDTHS.size() - 1
	var buttons: Array = [
		["Thuisplaneet", _jump_to.bind(0, 0, false, false)],
		["Winkel (%d)" % ShopRoom.list().size(), _go_to_shop],
		["Engelenplaneet (%d)" % SanctuaryRoom.list().size(), _go_to_sanctuary],
		["Boss room", _jump_to.bind(boss_ring, 0, false, false)],
		["Snoepjeskamer (%d)" % CandyRoom.list().size(), _go_to_candy],
		["Pulsar (%d)" % SpecialRooms.rooms_of("pulsar").size(), _go_to_special.bind("pulsar")],
		["Magnetar (%d)" % SpecialRooms.rooms_of("magnetar").size(), _go_to_special.bind("magnetar")],
		["Zonnevlam (%d)" % SpecialRooms.rooms_of("solar_flare").size(), _go_to_special.bind("solar_flare")],
		["Ringplaneet (%d)" % SpecialRooms.rooms_of("ring_planet").size(), _go_to_special.bind("ring_planet")],
		["Lagrangepunten (%d)" % SpecialRooms.rooms_of("lagrange").size(), _go_to_special.bind("lagrange")],
		["Supernovarest (%d)" % SpecialRooms.rooms_of("supernova").size(), _go_to_special.bind("supernova")],
		["Donkere materie (%d)" % SpecialRooms.rooms_of("dark_matter").size(), _go_to_special.bind("dark_matter")],
		["Wormhole" if Wormhole.openings().size() == 2 and not Wormhole.used() else "Wormhole (weg)", _go_to_wormhole],
		["Testkamer (God Mode)", _jump_to.bind(0, 0, true, false)],
		["Imperial Arena (God Mode)", _jump_to.bind(0, 0, true, true)],
		["Planeetteksten opnieuw", _reset_planet_texts],
	]
	for entry in buttons:
		var button := Button.new()
		button.text = str(entry[0])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(entry[1])
		grid.add_child(button)


## Naar ring 'layer', kamer 'room' (of de testkamer/arena). Werkt alleen tijdens een run.
func _jump_to(ring: int, room: int, test_room: bool, arena: bool) -> void:
	if not RunState.active:
		return
	var current: Node = get_tree().current_scene
	if current != null and current.has_method("_save_before_transition"):
		current.call("_save_before_transition")
	if test_room or arena:
		Game.debug_is_invincible = true
	LevelManager.in_test_room = test_room or arena
	LevelManager.in_arena = arena
	LevelManager.current_layer = clampi(ring, 0, LevelManager.LAYER_WIDTHS.size() - 1)
	LevelManager.current_room_index = clampi(room, 0, maxi(0, LevelManager.LAYER_WIDTHS[LevelManager.current_layer] - 1))
	print("F1: naar ring ", LevelManager.current_layer, " kamer ", LevelManager.current_room_index,
		" (testkamer)" if test_room else "", " (arena)" if arena else "")
	get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")


## Thuisplaneet-, winkel- en boss-tekst weer laten zien (thuis: bij de volgende run of nu terugvliegen).
func _reset_planet_texts() -> void:
	StartMessage.reset_seen()
	GameSettings.set_value("show_planet_texts", true)  # ook als de speler ze permanent had weggeklikt
	print("F1: planeetteksten worden weer getoond.")


## Naar de eerste Engelenplaneet (veilige kamer met de fontein tegen vloeken).
func _go_to_candy() -> void:
	var spots: Array = CandyRoom.list()
	if spots.is_empty():
		return
	spots.sort()
	var target: Vector2i = spots[0]
	_jump_to(target.x, target.y, false, false)


## Naar de eerste opening van de wormhole (ronde 25).
func _go_to_wormhole() -> void:
	var ends: Array = Wormhole.openings()
	if ends.size() != 2 or Wormhole.used():
		return
	var target: Vector2i = ends[0]
	_jump_to(target.x, target.y, false, false)


## Naar de eerste kamer met deze bijzondere soort (SpecialRooms, ronde 23-24).
func _go_to_special(kind: String) -> void:
	var spots: Array = SpecialRooms.rooms_of(kind)
	if spots.is_empty():
		return
	spots.sort()
	var target: Vector2i = spots[0]
	_jump_to(target.x, target.y, false, false)


func _go_to_sanctuary() -> void:
	var spots: Array = SanctuaryRoom.list()
	if spots.is_empty():
		return
	spots.sort()
	var target: Vector2i = spots[0]
	_jump_to(target.x, target.y, false, false)


## Testen: naar de eerstvolgende winkelkamer springen (de huidige kamer wordt eerst bewaard).
func _go_to_shop() -> void:
	var shops: Array = ShopRoom.list()
	if shops.is_empty() or not RunState.active:
		return
	shops.sort()
	var here := Vector2i(LevelManager.current_layer, LevelManager.current_room_index)
	var target: Vector2i = shops[0]
	for spot in shops:
		if spot > here:
			target = spot
			break
	var room: Node = get_tree().current_scene
	if room != null and room.has_method("_save_before_transition"):
		room.call("_save_before_transition")
	LevelManager.in_test_room = false
	LevelManager.in_arena = false
	LevelManager.current_layer = target.x
	LevelManager.current_room_index = target.y
	print("F1: naar winkel in ring ", target.x, " kamer ", target.y)
	get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")


func _add_backtrack() -> void:
	RunState.extra["backtrack_points"] = RunState.backtrack_points() + 1
	_update_dashboard()


## Test voor het zuiden (RoomBounds.south_open): later zet een item of skill dit aan.
func _toggle_south() -> void:
	RunState.extra["south_unlocked"] = not bool(RunState.extra.get("south_unlocked", false))
	_update_dashboard()


## Eerste klik: wapenen (knop wordt "ZEKER?"). Tweede klik binnen RESET_CONFIRM_SECONDS: het actieve
## slot wordt helemaal gewist (Game.wipe_slot_progress) en je gaat naar het hoofdmenu, met een lege save.
func _reset_progress() -> void:
	if Time.get_ticks_msec() >= _reset_armed_until:
		_reset_armed_until = Time.get_ticks_msec() + int(RESET_CONFIRM_SECONDS * 1000.0)
		_update_dashboard()
		# Na de wachttijd de knop weer normaal maken (als het menu nog open staat).
		get_tree().create_timer(RESET_CONFIRM_SECONDS, true).timeout.connect(func() -> void:
			if visible and Time.get_ticks_msec() >= _reset_armed_until:
				_update_dashboard())
		return
	_reset_armed_until = 0
	if not SaveSystem.is_valid_slot(Game.active_save_slot):
		push_warning("F1: geen geldig actief slot, niets gewist.")
		_update_dashboard()
		return
	Game.wipe_slot_progress(Game.active_save_slot)
	visible = false
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", "res://Systems/main_menu.tscn")


func _use_reverse_item() -> void:
	ReverseItem.use()


func _toggle_mirror_spawn() -> void:
	Game.debug_use_mirror_spawn = not Game.debug_use_mirror_spawn
	print("F1 SANDBOX: Mirror Spawn gewijzigd naar: ", Game.debug_use_mirror_spawn)
	_update_dashboard()

func _toggle_damage() -> void:
	Game.debug_damage_multiplier = 9999.0 if Game.debug_damage_multiplier == 1.0 else 1.0
	_update_dashboard()

# Wisselt SSOT -> AUTO -> SEMI. Staat in Game, dus blijft na een kamerwissel.
func _toggle_weapon_mode() -> void:
	Game.debug_weapon_mode = (Game.debug_weapon_mode + 1) % 3
	if is_instance_valid(Game.active_player) and Game.active_player.has_method("reload_weapon_stats"):
		Game.active_player.reload_weapon_stats()
	_update_dashboard()

func _cycle_max_speed() -> void: _cycle_multiplier("debug_max_speed_multiplier")
func _cycle_accel() -> void: _cycle_multiplier("debug_acceleration_multiplier")
func _cycle_friction() -> void: _cycle_multiplier("debug_friction_multiplier")
func _cycle_bullet_speed() -> void: _cycle_multiplier("debug_bullet_speed_multiplier")
func _cycle_bullet_size() -> void: _cycle_multiplier("debug_bullet_size_multiplier")
func _cycle_range() -> void: _cycle_multiplier("debug_range_multiplier")
func _cycle_fire_rate() -> void: _cycle_multiplier("debug_fire_rate_multiplier")

func _cycle_multiplier(prop_name: String) -> void:
	var cur = float(Game.get(prop_name))
	if cur == 0.3: Game.set(prop_name, 1.0)
	elif cur == 1.0: Game.set(prop_name, 2.0)
	elif cur == 2.0: Game.set(prop_name, 5.0)
	elif cur == 5.0: Game.set(prop_name, 10.0)
	else: Game.set(prop_name, 0.3)
	_update_dashboard()

func _cycle_muzzles() -> void:
	# 0 = SSOT (het wapen bepaalt het), daarna 1, 2, 4 en weer terug naar SSOT.
	var cur = int(Game.debug_muzzle_count)
	if cur == 0: Game.debug_muzzle_count = 1
	elif cur == 1: Game.debug_muzzle_count = 2
	elif cur == 2: Game.debug_muzzle_count = 4
	else: Game.debug_muzzle_count = 0
	_update_dashboard()

## Rij met - / + om het aantal bossoverwinningen van deze save in te stellen.
func _add_boss_wins_row() -> void:
	var hbox := HBoxContainer.new()
	vbox.add_child(hbox)
	var title := Label.new()
	title.text = "Boss verslagen:"
	title.custom_minimum_size = Vector2(110, 0)
	hbox.add_child(title)
	var minus := Button.new()
	minus.text = " - "
	minus.pressed.connect(_change_boss_wins.bind(-1))
	hbox.add_child(minus)
	var value := Label.new()
	value.text = "  %d keer  " % _load_meta().boss_wins
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(value)
	var plus := Button.new()
	plus.text = " + "
	plus.pressed.connect(_change_boss_wins.bind(1))
	hbox.add_child(plus)


func _load_meta() -> MetaProgress:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	return meta if meta != null else MetaProgress.new()


func _change_boss_wins(step: int) -> void:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	if meta == null:
		return
	meta.boss_wins = clampi(meta.boss_wins + step, 0, SaveSystem.MAX_BOSS_WINS)
	save_system.save_meta_progress(meta)
	_update_dashboard()


func _make_rich() -> void: _set_money_values(9999)
func _reset_money() -> void: _set_money_values(0)

## Zet elke grondstof uit de SSOT in de kluis op 'target_amount' (de run-buit blijft staan).
func _set_money_values(target_amount: int) -> void:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	if meta:
		for id in LootResources.ids():
			meta.resources[str(id)] = target_amount
		save_system.save_meta_progress(meta)
	_force_hud_refresh()
	_update_dashboard()


func _force_hud_refresh() -> void:
	var active_hud = get_tree().current_scene.find_child("*hud*", true, false)
	if not active_hud: active_hud = get_tree().root.find_child("*hud*", true, false)
	if active_hud and active_hud.has_method("_ready"):
		active_hud._ready()
