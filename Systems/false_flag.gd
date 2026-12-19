extends Node
class_name FalseFlag
## FalseFlag – de skill Valse vlag (idee goedgekeurd door Daan 15 dec; ronde 46 omgebouwd van wapen naar effect,
## Daan 19 dec): "geen apart wapen, maar een effect dat je aanzet voor een bepaalde tijd. Dan krijgt je schip
## even een andere sprite (die waar je op mikt), en daarna een cooldown."
##
## Zo werkt het:
##   - Mik op een unit van een factie en druk op de Valse-vlag-toets (standaard B / touchpad, te wijzigen in
##     Instellingen > Besturing). Je schip krijgt het uiterlijk van die unit: je vaart onder hun vlag.
##   - Zolang het duurt (false_flag_seconds): elke unit die je raakt, geeft de factie van je vermomming de schuld
##     en valt die aan (test_body.false_flag). Is die factie er niet, dan zoekt hij kort op een verkeerde plek.
##     Daarna is die unit een tijdje bestand tegen de truc en feller op jou (zie test_body, VALSE VLAG).
##   - Raak je een unit van je eigen vermomming, dan ben je ontmaskerd: het effect stopt.
##   - Daarna een cooldown (false_flag_cooldown).
##   - Mijlpaal 75, Gestolen kleuren (Daan 19 dec): de factie van je vermomming laat je met rust tot je hen raakt;
##     hun vijanden die je zien, vallen je feller aan.
##   - Mijlpaal 100 (Daan 19 dec): ook commando's trappen erin.
##
## Waarden: skill-rij skill_false_flag. Mijlpalen (skill_milestones) → Mods: false_flag_seconds (0 = niet
## gekocht), false_flag_cooldown, stolen_colors, flag_commandos. special_settings (RowSettings, keuze Claude):
##   blame_seconds:5/search_seconds:4/immune_seconds:12/fury_seconds:8/fury_factor:1.3/aim_radius:160
##
## Ontwikkelaarsnotities:
## - Alles wat over een kamerwissel heen moet blijven (actief tot, cooldown tot, factie, uiterlijk) is static;
##   het nieuwe schip zet de vermomming in _ready terug. Niet in de save: het duurt maar seconden.
## - Uiterlijk: een Sprite2D "Disguise" op de speler met het plaatje en de factiekleur van de gemikte unit; het
##   gewone schip (child "Ship") gaat zolang onzichtbaar. Toegankelijkheid: ook tekst (FloatNote) bij aan/uit/klaar.
## - De unit zoeken: alleen bij de toetsdruk, via SpatialGrid rond het mikpunt (geen groepsscan).

const ROW := "skill_false_flag"
const ACTION := "false_flag"
const DISGUISE_NODE := "Disguise"
## Hoe groot de vermomming ongeveer is (px, langste zijde), zodat hij net zo groot oogt als het schip (layout).
const DISGUISE_SIZE := 64.0

static var _active_until_ms: int = 0
static var _ready_at_ms: int = 0
static var _faction: String = ""
static var _texture: Texture2D = null
static var _tint: Color = Color.WHITE
var _player: Node2D = null
var _was_active: bool = false


static func attach(player: Node2D) -> void:
	ensure_action()
	if player == null or player.has_node("FalseFlag"):
		return
	var node := FalseFlag.new()
	node.name = "FalseFlag"
	node._player = player
	player.add_child(node)


## De actie false_flag: B op het toetsenbord, touchpad op de controller (keuze Claude; beide te wijzigen).
static func ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_B
	InputMap.action_add_event(ACTION, key)
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = JOY_BUTTON_TOUCHPAD
	InputMap.action_add_event(ACTION, button)


static func setting(key: String, fallback: float, lo: float, hi: float) -> float:
	return RowSettings.number(ROW, key, fallback, lo, hi)


## Staat de vermomming nu aan?
static func active() -> bool:
	return _faction != "" and Time.get_ticks_msec() < _active_until_ms


static func disguise_faction() -> String:
	return _faction if active() else ""


## Mijlpaal 75: laat deze factie je met rust? (alleen de factie van je vermomming)
static func ignored_by(faction: String) -> bool:
	return active() and faction == _faction and Mods.flat_total("stolen_colors") > 0.0


## Mijlpaal 75: is deze factie een vijand van je vermomming (en dus feller op jou)?
static func hated_by(faction: String) -> bool:
	return active() and faction != "" and faction != _faction and Mods.flat_total("stolen_colors") > 0.0


## Een spelerkogel of de straal raakt 'body' (WeaponOutput, AltFire).
static func on_player_hit(body: Node) -> void:
	if not active() or not is_instance_valid(body) or not body.has_method("false_flag"):
		return
	if str(body.get("faction")) == _faction:
		_unmask(tr_static("Ontmaskerd!"))
		return
	body.false_flag({"blame_faction": _faction,
			"blame": setting("blame_seconds", 5.0, 0.0, 60.0), "search": setting("search_seconds", 4.0, 0.0, 60.0),
			"immune": setting("immune_seconds", 12.0, 0.0, 300.0), "fury": setting("fury_seconds", 8.0, 0.0, 120.0),
			"fury_factor": setting("fury_factor", 1.3, 1.0, 3.0), "commandos": Mods.flat_total("flag_commandos") > 0.0})


static func tr_static(text: String) -> String:
	return TranslationServer.translate(text)


static func _unmask(message: String) -> void:
	_active_until_ms = 0
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_node("FalseFlag"):
		var node: FalseFlag = player.get_node("FalseFlag")
		node._end(message)


func _ready() -> void:
	if active():
		_apply_disguise()
		_was_active = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		get_viewport().set_input_as_handled()
		_try_start()


func _process(_delta: float) -> void:
	if _was_active and not active():
		_end(tr("Valse vlag voorbij"))
	if not _was_active and _ready_at_ms > 0 and Time.get_ticks_msec() >= _ready_at_ms:
		_ready_at_ms = 0
		_say(tr("Valse vlag klaar"))


func _try_start() -> void:
	if not is_instance_valid(_player) or get_tree().paused:
		return
	var seconds: float = Mods.flat_total("false_flag_seconds")
	if seconds <= 0.0:
		return  # skill niet gekocht: de toets doet niets
	if active():
		return
	var now: int = Time.get_ticks_msec()
	if now < _ready_at_ms:
		_say(tr("Valse vlag laadt op: %d s") % ceili((_ready_at_ms - now) / 1000.0))
		return
	var unit: Node2D = _aimed_unit()
	if unit == null:
		_say(tr("Valse vlag: mik op een unit"))
		Sfx.play_ui("ui_error")
		return
	_faction = str(unit.get("faction"))
	_texture = _unit_texture(unit)
	_tint = unit.modulate
	_active_until_ms = now + roundi(clampf(seconds, 0.5, 120.0) * 1000.0)
	_apply_disguise()
	_was_active = true
	Sfx.play("false_flag_on", _player.global_position)  # placeholder (Karel)
	_say(tr("Valse vlag: je vaart onder de vlag van %s") % Ssot.get_text(EnemyStats.faction_row(_faction), "ingame_name", _faction))
	PlayLog.note_event("valse vlag aan: " + _faction)


## De dichtstbijzijnde factie-unit bij het mikpunt (niet Wild Aliens, geen lokdoel of verliefde unit).
func _aimed_unit() -> Node2D:
	var crosshair: Variant = _player.get("crosshair")
	var at: Vector2 = crosshair.aim_point() if is_instance_valid(crosshair) and crosshair.has_method("aim_point") \
			else _player.global_position + _player.global_transform.x * 400.0
	var reach: float = setting("aim_radius", 160.0, 20.0, 1000.0)
	var best: Node2D = null
	var best_d: float = reach * reach
	for node in SpatialGrid.near_groups(get_tree(), ["enemies"], at, reach):
		if not node is Node2D or not node.has_method("false_flag"):
			continue
		var faction: String = str(node.get("faction"))
		if faction == "" or faction == TargetPicker.WILD_FACTION or faction == Decoy.ALLY_SIDE:
			continue
		var d: float = (node as Node2D).global_position.distance_squared_to(at)
		if d <= best_d:
			best_d = d
			best = node
	return best


static func _unit_texture(unit: Node) -> Texture2D:
	for child in unit.get_children():
		if child is Sprite2D and (child as Sprite2D).texture != null:
			return (child as Sprite2D).texture
	return null


func _apply_disguise() -> void:
	if not is_instance_valid(_player) or _texture == null:
		return
	var ship: CanvasItem = _player.get_node_or_null("Ship") as CanvasItem
	if ship != null:
		ship.visible = false
	var sprite: Sprite2D = _player.get_node_or_null(DISGUISE_NODE) as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = DISGUISE_NODE
		_player.add_child(sprite)
	sprite.texture = _texture
	sprite.modulate = _tint
	var side: float = maxf(1.0, maxf(_texture.get_width(), _texture.get_height()))
	sprite.scale = Vector2.ONE * (DISGUISE_SIZE / side)


func _end(message: String) -> void:
	_was_active = false
	_faction = ""
	_texture = null
	_ready_at_ms = Time.get_ticks_msec() + roundi(clampf(Mods.flat_total("false_flag_cooldown"), 1.0, 600.0) * 1000.0)
	if is_instance_valid(_player):
		var ship: CanvasItem = _player.get_node_or_null("Ship") as CanvasItem
		if ship != null:
			ship.visible = true
		var sprite: Node = _player.get_node_or_null(DISGUISE_NODE)
		if sprite != null:
			sprite.queue_free()
	Sfx.play_ui("false_flag_off")  # placeholder (Karel)
	_say(message)


func _say(text: String) -> void:
	if is_instance_valid(_player) and _player.get_parent() != null:
		FloatNote.spawn(_player.get_parent(), _player.global_position, text)
