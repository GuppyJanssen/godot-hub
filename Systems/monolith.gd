extends Node2D
class_name Monolith
## Monolith – zeldzame ontmoeting: een zwarte monoliet die je één van drie run-boosts laat kiezen
## (archief: "sphinx-gevoel"). Daan 14 dec: de gaven zijn gratis, maar je kunt er maar één van de drie
## kiezen. Ronde 34-35.
##
## - Kans per kamer (één worp per kamer per run): neutral_monolith neutral_room_chance (0,5%), vanaf
##   neutral_min_ring (ring 2). Niet in veilige kamers.
## - Vlieg dichtbij (special_settings radius): het spel pauzeert en je kiest 1 van 'choices' boosts, of
##   niets ("Nee, dank je"; dan blijft hij staan en kun je later terugkomen).
## - Een boost geldt de rest van de run: stats als procent (0,3 = +30%) in Mods, zoals een item.
##
## SSoT:
##   rij neutral_monolith (data_type neutral): neutral_room_chance, neutral_min_ring,
##       special_settings "choices:3/radius:150"
##   rijen monolith_* (data_type monolith): ingame_name, description (wat de speler leest),
##       special_settings "gain:damage=0.3"  (stat=procent, meerdere met komma's). Een "cost:"-deel
##       (min-kant) wordt nog steeds gelezen als het er staat, maar staat sinds Daan 14 dec niet meer in de sheet.
##   Stats zijn dezelfde namen als in Mods/StatCalc: damage, max_health, max_shield, speed, fire_rate
##   (tijd tussen schoten: min = sneller), health_regen, shield_regen_amount, max_energy, ...
##
## Ontwikkelaarsnotities:
## - Gekozen boosts staan in RunState.extra["monolith"] (lijst met rij-id's): gaat mee in de save en is
##   weg bij een nieuwe run. restore() zet ze opnieuw in Mods (SkillEffects roept het aan, zoals
##   ReverseItem). Alleen bestaande monolith-rijen worden gebruikt (veiligheid).
## - Één worp per kamer: RunState room change "monolith_done"; gebruikt = "monolith_used".

const ROW := "neutral_monolith"
const BOOST_TYPE := "monolith"
const EXTRA_KEY := "monolith"
const SOURCE_PREFIX := "monolith:"
const SEED_MONOLITH := 7031
const DONE_KEY := "monolith_done"
const USED_KEY := "monolith_used"
const HERE_KEY := "monolith_here"
const CHECK_SECONDS := 0.15
const MAX_BOOSTS := 20

var ring: int = 0
var room: int = 0
var _check_left: float = 0.0
var _armed: bool = true
var _sprite: Sprite2D = null


## Vanuit NeutralPopulator.populate. forced = F1-test (altijd, ook in een kamer die al geworpen heeft).
static func place(parent: Node, at_ring: int, at_room: int, forced: bool = false) -> void:
	if parent == null or not Ssot.has_row(ROW) or parent.get_node_or_null("Monolith") != null:
		return
	if not forced:
		if bool(RunState.get_room_change(at_ring, at_room, USED_KEY, false)):
			return
		if not bool(RunState.get_room_change(at_ring, at_room, DONE_KEY, false)):
			RunState.set_room_change(at_ring, at_room, DONE_KEY, true)  # één worp per kamer per run
			if not NeutralPopulator.allowed(ROW, at_ring) or NeutralPopulator.is_safe_room(at_ring, at_room):
				return
			var rng := RandomNumberGenerator.new()
			rng.seed = RunState.room_seed(at_ring, at_room, SEED_MONOLITH)
			if rng.randf() >= clampf(Ssot.get_number(ROW, "neutral_room_chance", 0.005), 0.0, 1.0):
				return
			RunState.set_room_change(at_ring, at_room, HERE_KEY, true)
		if not bool(RunState.get_room_change(at_ring, at_room, HERE_KEY, false)):
			return
	var stone := Monolith.new()
	stone.name = "Monolith"
	stone.ring = at_ring
	stone.room = at_room
	stone.position = RoomBounds.center() + Vector2(0, -160)
	parent.add_child(stone)
	Discovery.note("neutral", ROW)


func _ready() -> void:
	z_index = 2
	_sprite = Sprite2D.new()
	var path: String = PlaceholderArt.placeholder_path("Neutral", "monolith")
	if path != "":
		_sprite.texture = load(path) as Texture2D
		var k: float = 220.0 / maxf(1.0, float(_sprite.texture.get_height()))
		_sprite.scale = Vector2(k, k)
	add_child(_sprite)
	Sfx.play("monolith_hum", global_position)


func _radius() -> float:
	return RowSettings.number(ROW, "radius", 150.0, 40.0, 600.0)


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	var distance: float = player.global_position.distance_to(global_position)
	if not _armed:
		_armed = distance > _radius() * 1.5  # pas opnieuw vragen als je eerst weg bent gegaan
		return
	if distance <= _radius():
		_armed = false
		_ask()


func _ask() -> void:
	var options: Array = []
	for boost in choices():
		options.append({
			"text": Ssot.get_text(boost, "ingame_name", boost).left(60),
			"info": Ssot.get_text(boost, "description", "").left(160),
			"on_pick": _choose.bind(str(boost)),
		})
	if options.is_empty():
		return
	ChoicePanel.open(self, tr("De monoliet"), tr("Kies één gave voor de rest van deze run. Gratis, maar je mag er maar één van de drie nemen."), options, tr("Nee, dank je"))


## De boosts die deze monoliet aanbiedt (vast per kamer en run).
func choices() -> Array:
	var all: Array = Ssot.get_ids(BOOST_TYPE)
	var rng := RandomNumberGenerator.new()
	rng.seed = RunState.room_seed(ring, room, SEED_MONOLITH + 1)
	var out: Array = []
	var count: int = clampi(roundi(RowSettings.number(ROW, "choices", 3.0, 1.0, 5.0)), 1, 5)
	while not all.is_empty() and out.size() < count:
		out.append(all.pop_at(rng.randi_range(0, all.size() - 1)))
	return out


func _choose(boost: String) -> void:
	if not Ssot.has_row(boost) or Ssot.get_text(boost, "data_type", "") != BOOST_TYPE:
		return
	var taken: Array = RunState.extra.get(EXTRA_KEY, []) if RunState.extra.get(EXTRA_KEY, []) is Array else []
	if taken.size() >= MAX_BOOSTS:
		return
	taken.append(boost)
	RunState.extra[EXTRA_KEY] = taken
	restore()
	RunState.set_room_change(ring, room, USED_KEY, true)
	Discovery.note("unlock", boost)
	Sfx.play("monolith_choose", global_position)
	set_process(false)
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.2)
	tween.tween_callback(queue_free)


## Alle gekozen boosts van deze run (opnieuw) in Mods. Dubbel aanroepen kan geen kwaad.
static func restore() -> void:
	Mods.remove_sources_starting_with(SOURCE_PREFIX)
	var taken: Variant = RunState.extra.get(EXTRA_KEY, [])
	if not taken is Array:
		return
	for n in mini((taken as Array).size(), MAX_BOOSTS):
		var boost: String = str(taken[n])
		if not Ssot.has_row(boost) or Ssot.get_text(boost, "data_type", "") != BOOST_TYPE:
			continue
		var stats: Dictionary = RowSettings.stat_list(RowSettings.raw(boost, "gain"))
		var costs: Dictionary = RowSettings.stat_list(RowSettings.raw(boost, "cost"))
		for stat in costs:
			stats[stat] = float(stats.get(stat, 0.0)) + float(costs[stat])
		for stat in stats:
			Mods.set_modifier(SOURCE_PREFIX + str(n), str(stat), 0.0, float(stats[stat]), "item")
