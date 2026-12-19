extends Node2D
# SSoT UNIVERSELE ARENA-REGISSEUR: Achtergrond-, Waarschuwings- & Toggle-Spawns Hersteld

@onready var background_node = $Background if has_node("Background") else null

# GLOBALE SCRIPT-VARIABELEN (Schoon opgelijnd zonder shadowing!)
## Kamergrootte: komt uit RoomBounds.size() (SSOT world_room_width/height), gezet in _ready.
var screen_width: float = 1920.0
var screen_height: float = 1080.0
var edge_margin: float = 35.0
## Zo dicht bij de rand ga je naar de volgende kamer (pixels).
const TRANSITION_EDGE := 25.0
## Dikte van de zichtbare balken langs de rand.
const BARRIER_THICKNESS := 10.0
var active_player: CharacterBody2D = null

# Startposities voor de barrières
var top_b_start_pos: Vector2 = Vector2.ZERO
var bot_b_start_pos: Vector2 = Vector2.ZERO
var left_b_start_pos: Vector2 = Vector2.ZERO
var right_b_start_pos: Vector2 = Vector2.ZERO

# Referenties voor de nodes zelf
var top_b: Node = null
var bot_b: Node = null
var left_b: Node = null
var right_b: Node = null
var initialization_complete: bool = false

# Welke ring en kamer dit is. Wordt bij het laden vastgelegd, zodat het blijft kloppen
# als de LevelManager bij een kamerwissel al naar de volgende kamer wijst.
var my_layer: int = 0
var my_room: int = 0
var room_ready: bool = false
## Hoeveel units en nog producerende fabrieken de uitgang dicht houden (Daan, 4 dec 2026):
## gebouwen hoeven niet kapot; een fabriek telt alleen zolang hij nog units gaat maken.
## -1 = nog niet geteld (eerste aanroep van _check_barriers vanuit _ready).
var _exit_blockers: int = -1


## Zwart beeld bij het binnenkomen van een kamer (zie _ready en _fade_in).
var _cover: CanvasLayer = null
const ROOM_FADE_SECONDS := 0.15
## Geluid "kamer leeg" (Claude, 6 dec): -1 = nog niet bekeken, 1 = er waren vijanden, 0 = leeg.
var _had_enemies: int = -1
var _spread_left: float = 0.0

func _ready() -> void:
	
	# De balken zijn onzichtbaar tot we weten of er vijanden zijn. Anders flitsen ze even
	# op in een kamer die al leeg is (de controle hieronder komt pas na twee frames).
	var barrier_visuals: Node = get_node_or_null("BarrierVisuals")
	if barrier_visuals is CanvasItem:
		barrier_visuals.visible = false
	
	# Kort zwart beeld tot de speler en de camera op hun plek staan (anders verspringt de achtergrond
	# zichtbaar bij het binnenkomen). Wordt in _fade_in() weer weggehaald.
	_cover = CanvasLayer.new()
	_cover.layer = 100
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(black)
	add_child(_cover)
	
	# 1. TIMING: Wacht twee frames tot de LevelManager stabiel staat
	await get_tree().process_frame
	await get_tree().process_frame
	
	_apply_room_size()
	var active_layer = LevelManager.current_layer
	my_layer = active_layer
	Achievements.on_room_entered(my_layer)  # ronde 37
	my_room = LevelManager.current_room_index
	PlayLog.room_entered(self)  # speellog (ronde 42): vanaf nu telt deze kamer
	var max_layer_index = LevelManager.LAYER_WIDTHS.size() - 1
	
	DropShadow.clear_surface()  # eerst leeg; hieronder gezet als de kamer een planeet/nevel-plaatje heeft
	# 2. RUN-VASTE ACHTERGROND SELECTIE (Onthoudt de keuze voor de héle run!)
	if is_instance_valid(background_node) and background_node is TextureRect:
		var target_tex_path: String = ""
		
		if active_layer == 0:
			# Check of de LevelManager tijdens deze run AL EERDER een achtergrond heeft gekozen
			if is_instance_valid(LevelManager) and LevelManager.has_meta("active_run_background"):
				target_tex_path = LevelManager.get_meta("active_run_background")
			else:
				# Eerste keer in deze run: kies nu éénmalig een willekeurige achtergrond uit jullie map!
				var south_pole_backgrounds: Array[String] = [
					"res://Sprites Models/Backgrounds/desert.jpg",
					"res://Sprites Models/Backgrounds/ice.jpg",
					"res://Sprites Models/Backgrounds/jungle.jpg",
					"res://Sprites Models/Backgrounds/rocky.jpg"
				]
				target_tex_path = south_pole_backgrounds.pick_random()
				
				# Sla deze keuze direct permanent op in de LevelManager voor de rest van de run
				if is_instance_valid(LevelManager):
					LevelManager.set_meta("active_run_background", target_tex_path)
					
		elif active_layer == max_layer_index:
			target_tex_path = "res://Sprites Models/Backgrounds/hell.jpg"
		elif ShopRoom.is_shop(active_layer, LevelManager.current_room_index):
			# Winkelplaneet (Claude, 5 dec; placeholder in pixel-art).
			target_tex_path = "res://Sprites Models/Backgrounds/shop.png"
		elif SanctuaryRoom.is_sanctuary(active_layer, LevelManager.current_room_index):
			# Engelenplaneet (Daan, 6 dec): veilige kamer met de fontein die vloeken opheft.
			target_tex_path = SanctuaryRoom.BACKGROUND
			
		if target_tex_path != "":
			if not ResourceLoader.exists(target_tex_path):
				var fallback_path = target_tex_path.replace(".png", ".jpg")
				if ResourceLoader.exists(fallback_path):
					target_tex_path = fallback_path
					
			if ResourceLoader.exists(target_tex_path):
				background_node.texture = load(target_tex_path)

		# Gewone kamers (geen pool-plaatje): de pixel-achtergrond met parallax.
		if background_node.texture == null:
			background_node.visible = false
			SpaceBackground.create(self, active_layer, my_room, RoomBounds.size())
			DropShadow.clear_surface()  # gewone ruimte: geen schaduwen
		else:
			# Achtergrondplaatje helemaal achteraan (Daan, 6 dec: geen schaduw boven de Zuidpool en de
			# winkelplaneet). Het plaatje stond op z 0 en de schaduwen op z -1, dus ze vielen erachter.
			background_node.z_index = BACKGROUND_Z
			# Planeet/nevel in het plaatje: schaduwen alleen daarboven (DropShadow, Daan 5 dec).
			# Uitgesteld: de TextureRect heeft pas na de layout zijn echte maat.
			call_deferred("_apply_shadow_surface")

	# 3. ÉÉNMALIGE NODE INDEXATIE FOR BARRIERS
	for child in find_children("*", "", true, false):
		if is_instance_valid(child):
			if child.name.to_lower().ends_with("topbarrier"): top_b = child
			elif child.name.to_lower().ends_with("bottombarrier"): bot_b = child
			elif child.name.to_lower().ends_with("leftbarrier"): left_b = child
			elif child.name.to_lower().ends_with("rightbarrier"): right_b = child
			
	if top_b and bot_b and left_b and right_b:
		top_b_start_pos = top_b.position
		bot_b_start_pos = bot_b.position
		left_b_start_pos = left_b.position
		right_b_start_pos = right_b.position
		initialization_complete = true

	# 4. DATA-HERSTEL VIA SCHIJF
	var root_node = get_tree().root
	active_player = root_node.find_child("Player", true, false) as CharacterBody2D
	
	if is_instance_valid(active_player):
		var save_system_script = load("res://Systems/SaveSystem.gd")
		if save_system_script:
			var save_instance = save_system_script.new()
			if save_instance and save_instance.has_method("load_current_run"):
				save_instance.load_current_run(active_player)
			# SaveSystem is een RefCounted: hij ruimt zichzelf op (geen free()).
				
	if LevelManager.in_test_room:
		# Testkamer: schietschijf en testvijanden. Niets terugzetten en niets bewaren
		# (room_ready blijft false, dus snapshot_room doet niets).
		Sfx.play_music("ambient_space")
		if LevelManager.in_arena:
			ImperialArena.build(self)
		else:
			TestRoom.build(self)
	else:
		# Zichtcirkel: buiten een cirkel om het schip is het zwart (niet in de testkamer).
		VisionFog.create(self)
		# Fabrieken neerzetten: wie er zit komt uit de factie-oorlog, waar ze staan uit de seed.
		# Eerst dit, dan pas terugzetten: bestaande fabrieken halen hun gegevens zelf op.
		var factory_parent: Node = get_node_or_null("Body's/spawner")
		# Winkelkamer (Daan, 5 dec): geen facties, wel een aanbod (ShopRoom).
		if ShopRoom.is_shop(my_layer, my_room):
			ShopRoom.build(self, my_layer, my_room)
			Sfx.play_music("shop")  # nog geen eigen track: valt terug op ambient_space
		elif SanctuaryRoom.is_sanctuary(my_layer, my_room):
			SanctuaryRoom.build(self, my_layer, my_room)
			Sfx.play_music("safe_room")  # nog geen eigen track: valt terug op ambient_space
		elif CandyRoom.is_candy(my_layer, my_room):
			CandyRoom.build(self, my_layer, my_room)
			Sfx.play_music("boss")
		elif QueenRoom.is_queen_room(my_layer, my_room):
			QueenRoom.build(self, my_layer, my_room)  # mini-baas (Daan 13 dec)
			Sfx.play_music("boss")
		elif SafeRoomThemes.theme_at(my_layer, my_room) != "":
			SafeRoomThemes.build(self, my_layer, my_room)  # veilige kamer met thema (ronde 34)
			Sfx.play_music("safe_room")
		elif SecretRoom.is_secret(my_layer, my_room):
			SecretRoom.build(self, my_layer, my_room)  # geheime kamer achter het portal-schip (ronde 34)
			Sfx.play_music("safe_room")
		else:
			RoomPopulator.populate(factory_parent if factory_parent != null else self, my_layer, my_room)
			# Eigen sfeer voor de boss room en voor een front (Daan, 7 dec); anders de gewone ruimte.
			if my_layer == LevelManager.LAYER_WIDTHS.size() - 1:
				BossRoom.build(self, my_layer, my_room)
				Sfx.play_music("boss")
			elif str(RunState.get_room_change(my_layer, my_room, "pop_second", "")) != "":
				Sfx.play_music("front")
			else:
				Sfx.play_music("ambient_space")
		# Neutrals (asteroïden, kometen, zwarte gaten): ook vóór het terugzetten, zie NeutralPopulator.
		NeutralPopulator.populate(self, my_layer, my_room)

		# Leg de loot en de vijanden terug zoals ze waren toen je deze kamer verliet.
		_restore_room()
		_note_neutrals.call_deferred()
	
	_check_barriers()
	# Nu staan de balken goed (open of dicht): laat ze zien.
	if barrier_visuals is CanvasItem:
		barrier_visuals.visible = true

	call_deferred("_fade_in")
	
	# 5a. Begin van de run in de Zuidpool: onderin het midden, met veel zicht (Daan, 29 nov; was het
	# midden). Bij een nieuwe run komt er een tekstvak boven het schip (StartMessage, tutorial en lore).
	if is_instance_valid(active_player) and my_layer == 0 and not LevelManager.in_test_room \
			and not LevelManager.has_meta("coming_from") and not Game.should_load_run:
		active_player.global_position = VisionFog.start_position()
		if "camera" in active_player and is_instance_valid(active_player.camera):
			active_player.camera.snap()
		StartMessage.show_once(self, active_player.global_position)
	# Vloek "Onrust" (CurseTeleport): klok voor deze kamer (alleen als de vloek actief is).
	if not LevelManager.in_test_room:
		CurseTeleport.attach(self)
		# Zeldzame knipoog op de achtergrond (Roadster, Laika, Spoetnik).
		EasterEggFlyby.maybe_spawn(self, my_layer, my_room)
	# Winkelplaneet en boss room: eigen tekst, alleen de eerste keer in deze save (Daan, 6 dec).
	if is_instance_valid(active_player) and not LevelManager.in_test_room:
		var planet_kind: String = ""
		if my_layer == LevelManager.LAYER_WIDTHS.size() - 1:
			planet_kind = "boss"
		elif ShopRoom.is_shop(my_layer, my_room):
			planet_kind = "shop"
		if planet_kind != "":
			# Uitgesteld: de speler staat pas na stap 5 (randspawn) op zijn plek.
			call_deferred("_show_planet_text", planet_kind)

	# 5. TOGGLE-AFHANKELIJKE RANDSPAWN
	if is_instance_valid(active_player) and LevelManager.has_meta("coming_from"):
		var direction = LevelManager.get_meta("coming_from")
		var middle: Vector2 = Vector2(screen_width, screen_height) / 2.0
		var exit_x = LevelManager.get_meta("player_exit_x") if LevelManager.has_meta("player_exit_x") else middle.x
		var exit_y = LevelManager.get_meta("player_exit_y") if LevelManager.has_meta("player_exit_y") else middle.y
		# De vorige kamer kan een andere grootte hebben gehad (F1 zoomtest): binnen deze kamer houden.
		exit_x = clampf(float(exit_x), edge_margin, screen_width - edge_margin)
		exit_y = clampf(float(exit_y), edge_margin, screen_height - edge_margin)
		
		if not Game.debug_use_mirror_spawn:
			exit_x = middle.x
			exit_y = middle.y
		
		match direction:
			"down": active_player.global_position = Vector2(exit_x, screen_height - edge_margin)
			"up": active_player.global_position = Vector2(exit_x, edge_margin)
			"right": active_player.global_position = Vector2(screen_width - edge_margin, exit_y)
			"left": active_player.global_position = Vector2(edge_margin, exit_y)
			"wormhole", "stay":  # uit de wormhole, of F1-zoomtest (zelfde plek): op wormhole_pos
				var spot: Variant = LevelManager.get_meta("wormhole_pos") if LevelManager.has_meta("wormhole_pos") else RoomBounds.center()
				active_player.global_position = (spot as Vector2).clamp(Vector2(edge_margin, edge_margin), Vector2(screen_width - edge_margin, screen_height - edge_margin)) if spot is Vector2 else RoomBounds.center()
				if LevelManager.has_meta("wormhole_pos"):
					LevelManager.remove_meta("wormhole_pos")
		# Thuisplaneet (Daan, 5 dec): wie van boven terugkomt in de Zuidpool wordt helemaal gerepareerd
		# en gehealed (HP, schild en energie vol).
		if direction == "up" and LevelManager.current_layer == 0 and not LevelManager.in_test_room \
				and active_player.has_method("full_repair"):
			active_player.full_repair()
		LevelManager.remove_meta("coming_from")
		# Camera meteen naar de nieuwe plek, anders glijdt hij vanaf het midden en verschiet de achtergrond.
		if "camera" in active_player and is_instance_valid(active_player.camera):
			active_player.camera.snap()


## Tekstvak van de winkelplaneet of de boss room boven het schip (StartMessage.show_for_planet).
func _show_planet_text(planet_kind: String) -> void:
	if is_instance_valid(active_player):
		StartMessage.show_for_planet(self, active_player.global_position, planet_kind)


## Haalt het zwarte beeld weg, één frame nadat de speler en de camera geplaatst zijn.
func _fade_in() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not LevelManager.in_test_room:
		Sfx.play_ui("room_enter")  # zacht 'aankomst'-geluid (stond nog stil)
		FloorManager.on_room_entered()
	if not is_instance_valid(_cover):
		return
	var tween: Tween = create_tween()
	tween.tween_property(_cover.get_child(0), "modulate:a", 0.0, ROOM_FADE_SECONDS)
	tween.tween_callback(_cover.queue_free)


## Zet de kamer op de grootte uit RoomBounds: achtergrond en de balken langs de randen.
## Moet vóór het onthouden van de beginplek van de balken (stap 3 in _ready).
func _apply_room_size() -> void:
	var room: Vector2 = RoomBounds.size()
	screen_width = room.x
	screen_height = room.y
	if background_node is Control:
		background_node.position = Vector2.ZERO
		background_node.size = room
	var t: float = BARRIER_THICKNESS
	_place_barrier("BarrierVisuals/TopBarrier", Vector2.ZERO, Vector2(room.x, t))
	_place_barrier("BarrierVisuals/BottomBarrier", Vector2(0.0, room.y - t), Vector2(room.x, t))
	_place_barrier("BarrierVisuals/LeftBarrier", Vector2.ZERO, Vector2(t, room.y))
	_place_barrier("BarrierVisuals/RightBarrier", Vector2(room.x - t, 0.0), Vector2(t, room.y))


func _place_barrier(path: String, at: Vector2, area: Vector2) -> void:
	var bar: Control = get_node_or_null(path) as Control
	if bar == null:
		return
	bar.position = at
	bar.size = area


func _process(_delta: float) -> void:
	if not initialization_complete or not is_inside_tree(): return
	# Eén telling per frame, gedeeld door de deuren en de overgangen (scheelt dubbel werk).
	_exit_blockers = EnemySpawner.exit_blockers(get_tree())
	# Pick-ups uit elkaar houden, 4x per seconde (WeaponPickup.spread_all).
	_spread_left -= _delta
	if _spread_left <= 0.0:
		_spread_left = 0.25
		WeaponPickup.spread_all(get_tree())
	_check_barriers()
	_check_software_transitions()


var _clear_noted: bool = false

func _check_barriers() -> void:
	var current_layer = LevelManager.current_layer
	var max_layer_index = LevelManager.LAYER_WIDTHS.size() - 1
	
	# Units tellen altijd; gebouwen alleen als het een fabriek is die nog produceert.
	var enemies: int = _exit_blockers if _exit_blockers >= 0 else EnemySpawner.exit_blockers(get_tree())
	var enemies_alive: bool = enemies > 0
	# Net leeggeschoten: geluid (alleen de overgang van vijanden naar leeg, niet bij binnenkomen).
	if _had_enemies == 1 and not enemies_alive and not LevelManager.in_test_room:
		Sfx.play_ui("room_cleared")
		PlayLog.room_cleared()  # speellog: tijd tot de kamer leeg was
		FloorManager.on_room_cleared()
	_had_enemies = 1 if enemies_alive else 0
	# Ronde 37 (Daan): de HUD toont bij de locatie of de kamer vrij is (RoomClearMark).
	RoomClearMark.room_clear = not enemies_alive
	if _had_enemies == 0 and _clear_noted == false and not LevelManager.in_test_room:
		_clear_noted = true
		Achievements.on_room_cleared()
	
	if LevelManager.in_test_room:
		# Testkamer: boven open (terug naar de zuidpool), de rest dicht. Onder de testkamer ligt de
		# Imperial Arena: in de testkamer is de onderkant daarom open (God Mode is daar altijd aan).
		_move_barrier_state(top_b, top_b_start_pos, false, false)
		var arena_below: bool = not LevelManager.in_arena and Game.debug_is_invincible
		_move_barrier_state(bot_b, bot_b_start_pos, not arena_below, not arena_below)
		_move_barrier_state(left_b, left_b_start_pos, true, true)
		_move_barrier_state(right_b, right_b_start_pos, true, true)
	elif current_layer == 0:
		_move_barrier_state(bot_b, bot_b_start_pos, true, false)
		_move_barrier_state(left_b, left_b_start_pos, false, false)
		_move_barrier_state(right_b, right_b_start_pos, false, false)
		_move_barrier_state(top_b, top_b_start_pos, enemies_alive, enemies_alive)
	elif current_layer == max_layer_index:
		_move_barrier_state(top_b, top_b_start_pos, true, false)
		# Zuiden standaard dicht (RoomBounds.south_open): de blauwe balk blijft staan.
		var south_closed_pole: bool = enemies_alive or not RoomBounds.south_open()
		_move_barrier_state(bot_b, bot_b_start_pos, south_closed_pole, south_closed_pole)
		_move_barrier_state(left_b, left_b_start_pos, enemies_alive, enemies_alive)
		_move_barrier_state(right_b, right_b_start_pos, enemies_alive, enemies_alive)
	else:
		_move_barrier_state(top_b, top_b_start_pos, enemies_alive, enemies_alive)
		var south_closed: bool = enemies_alive or not RoomBounds.south_open()
		_move_barrier_state(bot_b, bot_b_start_pos, south_closed, south_closed)
		_move_barrier_state(left_b, left_b_start_pos, enemies_alive, enemies_alive)
		_move_barrier_state(right_b, right_b_start_pos, enemies_alive, enemies_alive)


func _move_barrier_state(barrier_node: Node, start_pos: Vector2, keep_closed: bool, show_visual: bool) -> void:
	if not is_instance_valid(barrier_node): return
	barrier_node.visible = true
	if "color" in barrier_node:
		barrier_node.color.a = 1.0 if show_visual else 0.0
	barrier_node.modulate.a = 1.0 if show_visual else (0.0 if not keep_closed else 1.0)
	
	if "position" in barrier_node:
		var target_pos = start_pos if keep_closed else Vector2(-5000, -5000)
		if barrier_node.position != target_pos:
			barrier_node.position = target_pos


func _check_software_transitions() -> void:
	if not is_instance_valid(active_player): return
	
	# Testkamer: alleen terug omhoog naar de zuidpool. Niets bewaren.
	# Imperial Arena: alleen terug omhoog naar de testkamer.
	if LevelManager.in_test_room:
		if active_player.global_position.y < TRANSITION_EDGE:
			if LevelManager.in_arena:
				LevelManager.in_arena = false
			else:
				LevelManager.in_test_room = false
			LevelManager.set_meta("coming_from", "down")
			LevelManager.set_meta("player_exit_x", active_player.global_position.x)
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
		elif not LevelManager.in_arena and Game.debug_is_invincible \
				and active_player.global_position.y > screen_height - TRANSITION_EDGE:
			LevelManager.in_arena = true
			LevelManager.set_meta("coming_from", "up")
			LevelManager.set_meta("player_exit_x", active_player.global_position.x)
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
		return
	
	var enemies: int = _exit_blockers if _exit_blockers >= 0 else EnemySpawner.exit_blockers(get_tree())
	if enemies == 0:
		# Geen vijanden meer: deze kamer is gehaald. RunState onthoudt dat.
		RunState.mark_cleared(LevelManager.current_layer, LevelManager.current_room_index)
		# De factie-oorlog hoort dat de speler deze kamer heeft leeggemaakt.
		var war: Node = get_node_or_null("/root/FactionWar")
		if war != null:
			war.on_room_cleared(LevelManager.current_layer, LevelManager.current_room_index)
	elif not Game.debug_is_invincible:
		return  # nog vijanden: je kunt de kamer niet uit (God Mode wel)
	
	var current_layer = LevelManager.current_layer
	var max_layer_index = LevelManager.LAYER_WIDTHS.size() - 1
	
	
	# NOORD-TRANSITIE (Up)
	if active_player.global_position.y < TRANSITION_EDGE:
		if current_layer < max_layer_index:
			LevelManager.set_meta("coming_from", "down")
			LevelManager.set_meta("player_exit_x", active_player.global_position.x)
			LevelManager.current_layer += 1
			LevelManager.current_room_index = _room_index_after_ring_change(current_layer, LevelManager.current_layer)
			_save_before_transition()
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
			return
			
	# ZUID-TRANSITIE (Down)
	elif active_player.global_position.y > screen_height - TRANSITION_EDGE:
		if current_layer == 0 and Game.debug_is_invincible:
			# Onder de startkamer ligt de testkamer (alleen met God Mode).
			_save_before_transition()
			LevelManager.in_test_room = true
			LevelManager.set_meta("coming_from", "up")
			LevelManager.set_meta("player_exit_x", active_player.global_position.x)
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
			return
		if current_layer > 0 and RoomBounds.south_open():
			# Omlaag-sprong (Daan, 5 dec): was het zuiden alleen open door een sprongpunt, dan is dat nu op.
			RoomBounds.use_backtrack_if_needed()
			LevelManager.set_meta("coming_from", "up")
			LevelManager.set_meta("player_exit_x", active_player.global_position.x)
			LevelManager.current_layer -= 1
			LevelManager.current_room_index = _room_index_after_ring_change(current_layer, LevelManager.current_layer)
			_save_before_transition()
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
			return

	# GECORRIGEERD: Horizontale transities slaan NU ook de run-winst en stats op via het SaveSystem!
	# Dit voorkomt dat je winst-tellers leeglopen zodra je zijwaarts door een poort vliegt.
	if current_layer > 0 and current_layer < max_layer_index:
		# LINKS-TRANSITIE
		if active_player.global_position.x < TRANSITION_EDGE:
			LevelManager.set_meta("coming_from", "right")
			LevelManager.set_meta("player_exit_y", active_player.global_position.y)
			LevelManager.current_room_index -= 1
			if LevelManager.current_room_index < 0:
				LevelManager.current_room_index = LevelManager.LAYER_WIDTHS[current_layer] - 1
				
			# SSoT GUARD: Schrijf de live status en winst NU naar de schijf voordat de scene wisselt!
			_save_before_transition()
				
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
			return
			
		# RECHTS-TRANSITIE
		elif active_player.global_position.x > screen_width - TRANSITION_EDGE:
			LevelManager.set_meta("coming_from", "left")
			LevelManager.set_meta("player_exit_y", active_player.global_position.y)
			LevelManager.current_room_index += 1
			if LevelManager.current_room_index >= LevelManager.LAYER_WIDTHS[current_layer]:
				LevelManager.current_room_index = 0
				
			# SSoT GUARD: Schrijf de live status en winst NU naar de schijf voordat de scene wisselt!
			_save_before_transition()
				
			get_tree().change_scene_to_file("res://World/Levels/game_room.tscn")
			return


# Rekent uit in welke kamer je uitkomt als je naar een andere ring gaat.
# - Bredere ring (twee keer zoveel kamers): boven elke kamer liggen er twee. Vlieg je in de
#   linkerhelft van het scherm naar buiten, dan kom je in de linker uit, anders in de rechter.
# - Smallere ring: twee kamers komen samen in één.
# Rekenregel voor de kamer na een ringwissel (bredere ring: x2, smallere ring: /2).
func _room_index_after_ring_change(from_layer: int, to_layer: int) -> int:
	var from_width: int = LevelManager.LAYER_WIDTHS[from_layer]
	var to_width: int = LevelManager.LAYER_WIDTHS[to_layer]
	var index: int = LevelManager.current_room_index
	
	if to_width > from_width:
		var in_right_half: bool = active_player.global_position.x >= screen_width / 2.0
		index = index * 2 + (1 if in_right_half else 0)
	elif to_width < from_width:
		index = floori(index / 2.0)
	
	return clampi(index, 0, to_width - 1)


# Slaat alles op vlak voor een kamerwissel. Wordt aangeroepen NADAT de LevelManager
# al op de nieuwe ring en kamer staat.
func _save_before_transition() -> void:
	# Eerst vastleggen wat er in DEZE kamer achterblijft (loot, levende vijanden).
	snapshot_room(true)
	
	# Bestaande save (positie, HP, schade aan vijanden die nog leven).
	var save_instance = load("res://Systems/SaveSystem.gd").new()
	save_instance.save_current_run(active_player)
	
	# Meegenomen toestand van de speler (herladen, alt-fire, Aegis ...): zie RunState.store_carried.
	RunState.store_carried()
	# RunState: dode vijanden, gehaalde kamers en speeltijd.
	RunState.ring = LevelManager.current_layer
	RunState.room = LevelManager.current_room_index
	RunState.save()


# ============================================================================
# KAMER ONTHOUDEN
#
# De kamer weet NIET wat voor objecten er zijn. Elk object dat onthouden wil worden:
#   1. meldt zich aan in de groep "saveable" (in zijn _ready)
#   2. heeft drie functies:
#        get_run_id()          -> een naam die uniek is binnen de kamer
#        get_run_state()       -> een Dictionary met wat het wil bewaren ({} = sla mij over)
#        apply_run_state(data) -> zet die gegevens weer terug
#
# Een nieuw soort object (asteroïde, wrak, NPC) onthouden = die drie functies in zijn
# eigen script. Aan deze kamer en aan RunState hoeft dan niets te veranderen.
#
# Extra groep "save_only_on_quit": objecten die alleen bewaard worden bij "terug naar
# hoofdmenu", niet bij een kamerwissel (bijvoorbeeld kogels).
# ============================================================================

# Maakt een momentopname van alles in de groep "saveable" en geeft die aan RunState.
# leaving_room = true bij een kamerwissel, false bij "terug naar hoofdmenu".
func snapshot_room(leaving_room: bool = false) -> void:
	if not room_ready:
		return
	
	var units: Dictionary = {}
	for node in get_tree().get_nodes_in_group("saveable"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if leaving_room and node.is_in_group("save_only_on_quit"):
			continue
		if not node.has_method("get_run_id") or not node.has_method("get_run_state"):
			continue
		# Bij een kamerwissel loopt de tijd in deze kamer "door": objecten die nog bewegen
		# (loot met vaart) springen naar de plek waar ze tot stilstand waren gekomen.
		if leaving_room and node.has_method("settle_for_room_exit"):
			node.settle_for_room_exit()
		
		var data: Dictionary = node.get_run_state()
		if data.is_empty():
			continue
		# De scene waar het object uit komt, zodat de kamer het opnieuw kan neerzetten.
		if not data.has("scene"):
			data["scene"] = node.scene_file_path
		# In code gemaakt (geen .tscn)? Dan het script onthouden (ronde 32: één vaste manier).
		if str(data["scene"]) == "" and not data.has("script") and node.get_script() != null:
			data["script"] = (node.get_script() as Script).resource_path
		data["name"] = str(node.name)
		units[str(node.get_run_id())] = data
	
	RunState.save_room_snapshot(my_layer, my_room, units)


# Zet terug wat er bij de laatste momentopname was en nu niet in de kamer staat
# (loot, vijanden uit een fabriek, later kogels). Objecten die vast in de kamer staan,
# halen hun gegevens zelf op in hun eigen _ready.
func _restore_room() -> void:
	# Wat staat er al in de kamer?
	var present: Dictionary = {}
	for node in get_tree().get_nodes_in_group("saveable"):
		if is_instance_valid(node) and node.has_method("get_run_id"):
			present[str(node.get_run_id())] = true
	
	var units: Dictionary = RunState.get_saved_units(my_layer, my_room)
	for unit_id in units:
		var data = units[unit_id]
		if not data is Dictionary:
			continue
		if present.has(str(unit_id)):
			continue  # staat er al en zet zichzelf terug
		if RunState.is_dead(my_layer, my_room, str(unit_id)):
			continue
		
		var scene_path: String = str(data.get("scene", ""))
		if scene_path == "" and data.has("script"):
			_restore_scripted(str(unit_id), data)
			continue
		# Veiligheid: alleen scenes uit het spel zelf (res://). Een aangepaste save kan anders een
		# scene uit user:// laten laden, met een script erin dat dan wordt uitgevoerd.
		if not _is_safe_scene_path(scene_path):
			push_warning("KAMER: onveilig of onbekend scene-pad in de save genegeerd: '%s'" % scene_path)
			continue
		if not ResourceLoader.exists(scene_path):
			push_warning("KAMER: kan %s niet terugzetten, scene onbekend: '%s'" % [unit_id, scene_path])
			continue
		
		var packed: PackedScene = load(scene_path) as PackedScene
		if packed == null:
			continue
		var inst = packed.instantiate()
		# Objecten die vóór _ready hun identiteit nodig hebben (een fabriek: factie, type, plek).
		if inst.has_method("prepare_from_run_state"):
			inst.prepare_from_run_state(data)
		# Sommige objecten (vijanden) worden aan hun naam herkend en moeten die terugkrijgen.
		if data.get("keep_name", false):
			inst.name = str(data.get("name", inst.name))
		add_child(inst)
		if inst.has_method("apply_run_state"):
			inst.apply_run_state(data)
	
	room_ready = true


## Bestiary (ronde 32): alles wat neutraal in deze kamer staat telt als gezien zodra je de kamer in komt.
## De SSoT-rij komt uit NeutralBody.ROWS (asteroïde, komeet, wrak) of uit de constante ROW van het script.
func _note_neutrals() -> void:
	for n in get_tree().get_nodes_in_group("neutrals"):
		if not is_instance_valid(n):
			continue
		var row: String = ""
		if n is NeutralBody:
			row = str(NeutralBody.ROWS.get(n.kind, ""))
		elif n.get_script() != null:
			row = str((n.get_script() as Script).get_script_constant_map().get("ROW", ""))
		if row.begins_with("neutral_"):
			Discovery.note("neutral", row)
	var special: String = SpecialRooms.kind_at(my_layer, my_room)
	if special != "":
		Discovery.note("neutral", SpecialRooms.row(special))


## Zet een in code gemaakt object terug (geen .tscn). Zelfde veiligheidsregels als bij scenes:
## alleen .gd uit res://, zonder "..", en het moet een Node zijn.
func _restore_scripted(unit_id: String, data: Dictionary) -> void:
	var script_path: String = str(data.get("script", ""))
	if not script_path.begins_with("res://") or ".." in script_path or not script_path.ends_with(".gd"):
		push_warning("KAMER: onveilig script-pad in de save genegeerd: '%s'" % script_path)
		return
	if not ResourceLoader.exists(script_path):
		push_warning("KAMER: kan %s niet terugzetten, script onbekend: '%s'" % [unit_id, script_path])
		return
	var script := load(script_path) as GDScript
	if script == null or not script.can_instantiate():
		return
	var inst = script.new()
	if not inst is Node:
		if inst is Object and not inst is RefCounted:
			(inst as Object).free()
		return
	if inst.has_method("prepare_from_run_state"):
		inst.prepare_from_run_state(data)
	if data.get("keep_name", false):
		inst.name = str(data.get("name", inst.name))
	add_child(inst)
	if inst.has_method("apply_run_state"):
		inst.apply_run_state(data)


## z van een achtergrondplaatje (gelijk aan SpaceBackground; zwarte/witte gaten staan op -90).
const BACKGROUND_Z := -100


## Mag dit scene-pad uit een save geladen worden? Alleen .tscn/.scn uit res://, zonder "..".
static func _is_safe_scene_path(scene_path: String) -> bool:
	if not scene_path.begins_with("res://") or ".." in scene_path:
		return false
	return scene_path.ends_with(".tscn") or scene_path.ends_with(".scn")


## Schaduwen alleen boven de planeet of nevel in het achtergrondplaatje (DropShadow.set_surface).
func _apply_shadow_surface() -> void:
	if is_instance_valid(background_node) and background_node is TextureRect and background_node.texture != null:
		DropShadow.set_surface(background_node.texture, background_node.get_global_rect())
