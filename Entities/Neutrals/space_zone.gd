extends Node2D
class_name SpaceZone
## SpaceZone – gebieden in een kamer (Daan, Brainstorm 12 dec). Gezet door NeutralPopulator._place_zones
## (rij neutral_zones), elke keer dat je de kamer binnenkomt (zelfde seed = zelfde plek).
##   wind       zonnewind: een baan dwars door de kamer (golvende streepjes in één richting). Duwt alles wat
##              erin zit mee: speler, units, loot en neutrals. Ertegenin vliegen kost moeite.
##   dust       stofwolk: units erin zie je niet (alleen met de radar-skill, dan als schim); zit jij erin,
##              dan zien vijanden je pas van dichtbij.
##   nebula     nevel: remt alles af behalve kogels, kometen en Wild Aliens (ronde 43).
##   radiation / heat / cold   gevarenzone: schade over tijd van dat element. Een actieve scheepsmodule
##              van hetzelfde element beschermt je; units van dat element hebben er weinig last van
##              (hun eigen weerstand, DamageCalc).
## Instellingen: neutral_zones/zone_settings (keuze Claude, nog bekijken), bijv.
##   "wind_force:380/wind_width:520/dust_radius:600/nebula_radius:650/nebula_drag:900/
##    hazard_radius:520/hazard_dps:6/dust_reveal:220"
##
## Vorm en grootte (Daan 12 dec, Feedback): geen cirkel maar een grillige vlek (BlobShape), en de grootte
## wisselt tussen een derde van de ionenwolk en de ionenwolk zelf: zone_settings size_min / size_max
## (factor op de grootste ionenwolk, IonCloud.max_radius()). NeutralPopulator geeft size_factor en shape_seed.
##
## Ontwikkelaarsnotities:
## - Niets wordt bewaard; het effect werkt elke frame op wat binnen het gebied is (prestaties: alleen de
##   groepen enemies, loot en neutrals, en alleen elke TICK seconden voor schade).
## - Speler in stof: static player_dust_left, gelezen door Player.is_hidden_from.

const ROW := "neutral_zones"
const KINDS := ["wind", "dust", "nebula", "radiation", "heat", "cold"]
const DEFAULTS := {"wind_force": 380.0, "wind_max": 300.0, "wind_width": 520.0, "dust_radius": 600.0, "nebula_radius": 650.0,
	"nebula_drag": 900.0, "hazard_radius": 520.0, "hazard_dps": 6.0, "dust_reveal": 220.0,
	"size_min": 0.333, "size_max": 1.0, "shot_reveal": 1.0, "path_cell": 60.0, "path_tries": 8, "block_chance": 0.05, "short_cross": 140.0, "dust_tick": 0.1, "hazard_drag": 300.0}
const COLORS := {"dust": Color(0.6, 0.5, 0.4, 0.55), "nebula": Color(0.5, 0.32, 0.72, 0.78),
	"radiation": Color(0.6, 1.0, 0.3, 0.25), "heat": Color(1.0, 0.45, 0.2, 0.25), "cold": Color(0.4, 0.75, 1.0, 0.25),
	"wind": Color(1.0, 0.95, 0.7, 0.7)}
const TICK := 0.5
## Plaatje per soort (Daan 13 dec: mooie wolken in de stijl van de ionenwolk). Ontbreekt het, dan de
## effen kleur. Alpha = hoe doorzichtig het plaatje wordt getekend (keuze Claude, nog bekijken).
const TEXTURE_ALPHA := {"dust": 0.8, "nebula": 0.85, "radiation": 0.6, "heat": 0.6, "cold": 0.6}
var _texture: Texture2D = null

static var player_dust_left: float = 0.0

var kind: String = "dust"
var direction: Vector2 = Vector2.RIGHT  # wind
var radius: float = 600.0
## 0..1 tussen size_min en size_max (NeutralPopulator); < 0 = oude vaste straal uit zone_settings.
var size_factor: float = -1.0
var shape_seed: int = 0
var _waves: Array = []
var _time: float = 0.0
var _tick_left: float = 0.0
var _hidden: Dictionary = {}


static func setting(key: String) -> float:
	var out: float = float(DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text(ROW, "zone_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	return clampf(out, 0.0, 100000.0)


func _ready() -> void:
	if not kind in KINDS:
		kind = "dust"
	z_index = -20
	match kind:
		"dust": radius = setting("dust_radius")
		"nebula": radius = setting("nebula_radius")
		"wind": radius = setting("wind_width") / 2.0
		_: radius = setting("hazard_radius")
	if kind != "wind" and size_factor >= 0.0:
		radius = radius_for(size_factor)
	_waves = BlobShape.make(shape_seed)
	if kind != "wind":
		var path: String = PlaceholderArt.placeholder_path("Neutral", "zone_" + kind)
		if path != "":
			_texture = PlaceholderArt.load_texture(path)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _exit_tree() -> void:
	for node in _hidden:
		if is_instance_valid(node):
			(node as CanvasItem).modulate.a = 1.0


## Straal van een vlek bij deze size_factor (ook gebruikt door NeutralPopulator voor de vrije route).
static func radius_for(factor: float) -> float:
	var lo: float = clampf(setting("size_min"), 0.05, 3.0)
	var hi: float = clampf(setting("size_max"), lo, 3.0)
	return IonCloud.max_radius() * lerpf(lo, hi, clampf(factor, 0.0, 1.0))


## Ligt 'p' in het gebied? Wind: een baan door het midden in de windrichting, over de hele kamer.
func contains(p: Vector2) -> bool:
	if kind == "wind":
		var rel: Vector2 = p - global_position
		return absf(rel.dot(direction.orthogonal())) <= radius
	return BlobShape.contains(_waves, p - global_position, radius)


func _physics_process(delta: float) -> void:
	_time += delta
	var player: Node2D = Game.active_player
	# Prestaties (ronde 33): alleen wat binnen de buitenrand van de vlek kan liggen (SpatialGrid).
	var reach: float = radius * (1.0 + BlobShape.MAX_TOTAL)
	if kind == "wind":
		reach = RoomBounds.size().length()  # de windbaan loopt door de hele kamer
	var targets: Array = SpatialGrid.near(get_tree(), &"enemies", global_position, reach)
	match kind:
		"wind":
			# Daan 14 dec: sterker. De speler en units krijgen de duw nu als "drift" (external_push), die
			# niet meteen door hun eigen besturing wordt weggeremd (vroeger velocity += push: werd opgegeten).
			var push: Vector2 = direction * setting("wind_force") * delta
			if is_instance_valid(player) and contains(player.global_position):
				if player.has_method("external_push"):
					# wind_max = hoe hard de wind je hooguit meeneemt (px/s), anders blijft het optellen.
					player.external_push(push, setting("wind_max"))
				elif "velocity" in player:
					player.velocity += push
			for node in targets + SpatialGrid.near(get_tree(), &"loot", global_position, reach) + SpatialGrid.near(get_tree(), &"neutrals", global_position, reach):
				if is_instance_valid(node) and node is Node2D and contains((node as Node2D).global_position):
					if node.has_method("external_push") and node is CharacterBody2D and node != player:
						node.velocity += push  # units: hun eigen besturing remt dit af, zoals voorheen
					elif node.has_method("external_push"):
						node.external_push(push * 4.0)
					elif "velocity" in node and node.get("velocity") is Vector2:
						node.velocity += push
		"nebula":
			# Ronde 43 (Daan 19 dec): de nevel remt ALLES af, behalve kogels, kometen en Wild Aliens:
			# de speler, units en gebouwen, loot, asteroïden, wrakstukken en mijnen met vaart.
			var drag: float = setting("nebula_drag") * delta
			if is_instance_valid(player) and contains(player.global_position) and "velocity" in player:
				player.velocity = player.velocity.move_toward(Vector2.ZERO, drag)
			var seen: Dictionary = {}
			for node in targets + SpatialGrid.near(get_tree(), &"targets", global_position, reach) \
					+ SpatialGrid.near(get_tree(), &"loot", global_position, reach) \
					+ SpatialGrid.near(get_tree(), &"neutrals", global_position, reach):
				if not is_instance_valid(node) or seen.has(node) or node == player or not node is Node2D:
					continue
				seen[node] = true
				if not _nebula_slows(node) or not contains((node as Node2D).global_position):
					continue
				node.velocity = (node.velocity as Vector2).move_toward(Vector2.ZERO, drag)
		"dust":
			_update_dust(player, targets, delta)
		_:
			# Ronde 37 (Daan): gevarenzones remmen ook af (hazard_drag), naast de schade.
			var hdrag: float = setting("hazard_drag") * delta
			if hdrag > 0.0:
				if is_instance_valid(player) and contains(player.global_position) and "velocity" in player and not _player_protected():
					player.velocity = player.velocity.move_toward(Vector2.ZERO, hdrag)
			_tick_left -= delta
			if _tick_left <= 0.0:
				_tick_left = TICK
				_hurt(player, targets)
	# Prestaties (ronde 37, haperingen Maik): alleen de wind beweegt in beeld; de vlekken liggen stil en
	# hoeven niet elke frame opnieuw getekend te worden (het plaatje is groot).
	if kind == "wind":
		queue_redraw()


## Remt de nevel dit af? Niet: kometen, Wild Aliens (factie x) en alles zonder snelheid. Kogels zitten
## in geen van de groepen die de nevel bekijkt.
static func _nebula_slows(node: Node) -> bool:
	if not "velocity" in node or not node.get("velocity") is Vector2:
		return false
	if node is NeutralBody and (node as NeutralBody).kind == "comet":
		return false
	if "faction" in node and str(node.get("faction")) == "x":
		return false
	return true


var _dust_left: float = 0.0

func _update_dust(player: Node2D, targets: Array, delta: float) -> void:
	player_dust_left = maxf(0.0, player_dust_left - delta)
	if is_instance_valid(player) and contains(player.global_position):
		player_dust_left = 0.2
	# Prestaties (ronde 37): wie zichtbaar is hoeft niet elke frame; elke dust_tick seconden is genoeg.
	_dust_left -= delta
	if _dust_left > 0.0:
		return
	_dust_left = clampf(setting("dust_tick"), 0.02, 0.5)
	var shown: float = 0.3 if RadarBlips.radar_range() > 0.0 else 0.0
	var now: int = Time.get_ticks_msec()
	var reveal_ms: float = setting("shot_reveal") * 1000.0
	for node in targets:
		if not node is CanvasItem or not is_instance_valid(node):
			continue
		# Ronde 37 (Daan): wie schiet, verraadt zich (shot_reveal seconden zichtbaar).
		var shot_ago: float = float(now - int(node.get_meta("last_shot_msec", -1000000)))
		if shot_ago <= reveal_ms:
			(node as CanvasItem).modulate.a = 1.0
			_hidden.erase(node)
			continue
		if contains((node as Node2D).global_position):
			(node as CanvasItem).modulate.a = shown
			_hidden[node] = true
		elif _hidden.has(node):
			(node as CanvasItem).modulate.a = 1.0
			_hidden.erase(node)


func _hurt(player: Node2D, targets: Array) -> void:
	var amount: float = setting("hazard_dps") * TICK
	if is_instance_valid(player) and contains(player.global_position) and not _player_protected():
		DeathCause.note(player, tr("een gevarenzone (%s)") % kind)
		player.take_damage(DamageCalc.scaled(amount, kind, player))
	for node in targets:
		if is_instance_valid(node) and node is Node2D and node.has_method("take_damage") and contains((node as Node2D).global_position) \
				and not node is BossBody:
			node.take_damage(DamageCalc.scaled(amount, kind, node), false)


## Een actieve scheepsmodule van hetzelfde element beschermt (Daan: "de modules van dat type moeten hier
## ook bescherming tegen bieden").
func _player_protected() -> bool:
	for slot in RunState.MODULE_SLOT_COUNT:
		if RunState.module_active(slot) and ShipModules.element_of(str(RunState.module_slots[slot])) == kind:
			return true
	return false


func _draw() -> void:
	var color: Color = COLORS.get(kind, Color(1, 1, 1, 0.2))
	if kind == "wind":
		# Golvende streepjes die in de windrichting meebewegen, over de hele kamer.
		var along: Vector2 = direction
		var side: Vector2 = direction.orthogonal()
		var length: float = RoomBounds.size().length()
		# Daan 13 dec: duidelijker. Een zachte gele baan, plus meer en langere streepjes.
		var band := PackedVector2Array([-along * length / 2.0 - side * radius, along * length / 2.0 - side * radius,
			along * length / 2.0 + side * radius, -along * length / 2.0 + side * radius])
		draw_colored_polygon(band, Color(color.r, color.g, color.b, 0.08))
		for i in 48:
			var lane: float = (float(i % 8) / 7.0 - 0.5) * radius * 1.8
			var at: float = fmod(float(i) * 397.0 + _time * 320.0, length) - length / 2.0
			var start: Vector2 = along * at + side * (lane + sin(_time * 2.0 + i) * 12.0)
			draw_line(start, start + along * 120.0, color, 4.0, true)
		return
	var edge: PackedVector2Array = BlobShape.outline(_waves, radius)
	if _texture != null:
		# UV: de vlek over het midden van het plaatje (de rand van het plaatje is al zacht).
		var reach: float = 1.0
		for p in edge:
			reach = maxf(reach, p.length())
		var uvs := PackedVector2Array()
		for p in edge:
			uvs.append(p / (reach * 2.15) + Vector2(0.5, 0.5))
		draw_colored_polygon(edge, Color(1, 1, 1, float(TEXTURE_ALPHA.get(kind, 0.7))), uvs, _texture)
	else:
		draw_colored_polygon(edge, color)
	edge.append(edge[0])
	draw_polyline(edge, Color(color.r, color.g, color.b, 0.35 if _texture != null else 0.6), 3.0)
	if kind in ["radiation", "heat", "cold"]:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(-120, -radius - 12), tr("Gevarenzone: ") + kind, HORIZONTAL_ALIGNMENT_CENTER, 240, 22, Color(color.r, color.g, color.b, 0.9))
