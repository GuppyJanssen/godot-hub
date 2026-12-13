extends CanvasLayer
class_name RoomScout
## RoomScout – de skill Verkenner: "kamer-hiernaast zien" (idee Daan 3 dec, aparte skill op hoog level;
## gebouwd ronde 30). Aan de vier randen van het scherm staat wat er in de kamer aan die kant is.
##
## Stats uit skill_milestones van skill_scout (keuze Claude, nog bekijken):
##   scout_rooms     1: welke factie de kamer bezit (of "leeg")
##   scout_detail    50: ook winkel, veilige kamer, snoepjeskamer en bijzondere kamers (pulsar, ...)
##   scout_strength  75: hoe sterk de factie daar is (procent van max_strength)
## Thuisplaneet (ring 0) en boss room (laatste ring) staan er met hun naam bij.
##
## Ontwikkelaarsnotities:
## - Kind van de speler. De teksten worden maar elke REFRESH seconden opnieuw gemaakt (prestaties).
## - Buren via NeutralPopulator.neighbor_room (dezelfde regel als de deuren). Geen kamer = geen tekst.
## - Niet in de testkamer of arena (daar zijn geen buren).

const REFRESH := 0.5
const FONT_SIZE := 20
const MARGIN := 18.0
const SIDES := ["up", "right", "down", "left"]
const ARROWS := {"up": "↑", "right": "→", "down": "↓", "left": "←"}

var _player: Node2D = null
var _labels: Dictionary = {}
var _refresh_left: float = 0.0


static func attach(player: Node2D) -> void:
	if player == null or player.has_node("RoomScout"):
		return
	var scout := RoomScout.new()
	scout.name = "RoomScout"
	scout._player = player
	player.add_child(scout)


func _ready() -> void:
	layer = 5
	for side in SIDES:
		var label := Label.new()
		label.add_theme_font_size_override("font_size", GameSettings.font_px(FONT_SIZE))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		add_child(label)
		_labels[side] = label


func _process(delta: float) -> void:
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = REFRESH
	var on: bool = Mods.flat_total("scout_rooms") > 0.0 and is_instance_valid(_player) \
			and not LevelManager.in_test_room and not LevelManager.in_arena
	for side in SIDES:
		var label: Label = _labels[side]
		label.visible = false
		if not on:
			continue
		var next: Dictionary = NeutralPopulator.neighbor_room(LevelManager.current_layer, LevelManager.current_room_index, side, _player.global_position.x)
		if next.is_empty():
			continue
		label.text = str(ARROWS[side]) + " " + _describe(int(next["ring"]), int(next["room"]))
		label.visible = true
		_place(label, side)


func _place(label: Label, side: String) -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	label.reset_size()
	var s: Vector2 = label.get_combined_minimum_size()
	match side:
		"up":
			label.position = Vector2((view.x - s.x) * 0.5, MARGIN + 40.0)  # onder de alarmbalk
		"down":
			label.position = Vector2((view.x - s.x) * 0.5, view.y - s.y - MARGIN - 70.0)  # boven de wielen
		"left":
			label.position = Vector2(MARGIN, (view.y - s.y) * 0.5)
		_:
			label.position = Vector2(view.x - s.x - MARGIN, (view.y - s.y) * 0.5)


func _describe(ring: int, room: int) -> String:
	var last: int = LevelManager.LAYER_WIDTHS.size() - 1
	if ring == 0:
		return tr("Thuisplaneet")
	if ring == last:
		return tr("Boss room")
	var parts: Array = []
	var war: Node = get_node_or_null("/root/FactionWar")
	var info: Dictionary = war.call("get_room_info", ring, room) if war != null and war.has_method("get_room_info") else {}
	var holder: String = str(info.get("owner", ""))
	if holder == "":
		parts.append(tr("leeg"))
	else:
		var name_text: String = Ssot.get_text(EnemyStats.faction_row(holder), "ingame_name", holder)
		if Mods.flat_total("scout_strength") > 0.0 and war.has_method("get_setting"):
			var top: float = maxf(1.0, float(war.call("get_setting", "max_strength")))
			name_text += " %d%%" % roundi(clampf(float(info.get("strength", 0.0)) / top, 0.0, 1.0) * 100.0)
		parts.append(name_text)
	if Mods.flat_total("scout_detail") > 0.0:
		if ShopRoom.is_shop(ring, room):
			parts.append(tr("winkel"))
		elif SanctuaryRoom.is_sanctuary(ring, room):
			parts.append(tr("veilige kamer"))
		elif CandyRoom.is_candy(ring, room):
			parts.append(tr("snoepjeskamer"))
		elif QueenRoom.is_queen_room(ring, room):
			parts.append(tr("koninginnekamer"))
		var kind: String = SpecialRooms.kind_at(ring, room)
		if kind != "":
			parts.append(tr(kind.replace("_", " ")))
	return " · ".join(parts)
