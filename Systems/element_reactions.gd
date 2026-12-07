class_name ElementReactions
## ElementReactions – elementreacties (besloten 29 nov, gebouwd 7 dec). Raak je een doel binnen het
## tijdvenster met twee verschillende elementen, dan gebeurt er iets extra's:
##   cold + heat      = stoom: wolk die het zicht blokkeert; vijanden in de wolk zien even niets (blind)
##   heat + electric  = plasma: ontploffing met schade in een gebied (raakt vijanden, niet jou)
##   cold + electric  = supergeleiding: het schild van het doel gaat in één klap kapot
## Nog niet: fission/radiation-halfwaardetijd (schade die elke X s halveert en opnieuw stapelt); die past
## beter bij de DoT van de stralingsmortier en komt als die factie er is (keuze Claude, nog bekijken).
##
## SSoT, rij world, kolom element_reactions (één tekstcel, leeg = standaard), bijvoorbeeld:
##   window:2/steam_blind:3/steam_radius:160/plasma_damage:30/plasma_radius:130/cooldown:1
##   window         seconden waarin de twee treffers moeten vallen
##   steam_blind    seconden blind in de stoomwolk, steam_radius = straal
##   plasma_damage  schade van de plasma-ontploffing (heat, met resistances), plasma_radius = straal
##   cooldown       hoe lang een doel na een reactie geen nieuwe reactie krijgt
##
## Ontwikkelaarsnotities:
## - DamageCalc.scaled roept on_hit() aan bij elke treffer met een type. Alleen cold/heat/electric doen iets;
##   alle andere types kosten één woordenboek-check.
## - Per doel een meta "elem_hits" {type: tijd in ms}. Na een reactie wordt die leeggemaakt.
## - Plasma raakt alleen de groep "enemies" (geen gebouwen, geen speler), zonder kettingreactie.

const ELEMENTS := ["cold", "heat", "electric"]
const META := "elem_hits"
const COOLDOWN_META := "elem_cooldown_until"
const DEFAULTS := {"window": 2.0, "steam_blind": 3.0, "steam_radius": 160.0, "plasma_damage": 30.0,
	"plasma_radius": 130.0, "cooldown": 1.0}
const FLASH_SCRIPT := "res://Entities/Effects/explosion_flash.gd"

static var _settings_text: String = "-"
static var _settings: Dictionary = {}


static func _setting(key: String) -> float:
	var text: String = Ssot.get_text("world", "element_reactions", "")
	if text != _settings_text:
		_settings_text = text
		_settings = DEFAULTS.duplicate()
		for part in text.split("/", false):
			var kv: PackedStringArray = part.split(":", false)
			if kv.size() == 2 and DEFAULTS.has(kv[0].strip_edges()) and kv[1].strip_edges().is_valid_float():
				_settings[kv[0].strip_edges()] = clampf(kv[1].strip_edges().to_float(), 0.0, 10000.0)
	return float(_settings.get(key, DEFAULTS.get(key, 0.0)))


static func on_hit(target: Node, damage_type: String) -> void:
	if not is_instance_valid(target) or not target is Node2D:
		return
	var parts: PackedStringArray = DamageCalc.types_of(damage_type)
	var now: int = Time.get_ticks_msec()
	if target.has_meta(COOLDOWN_META) and now < int(target.get_meta(COOLDOWN_META)):
		return
	for part in parts:
		if not ELEMENTS.has(part):
			continue
		var hits: Dictionary = target.get_meta(META, {}) as Dictionary
		var window_ms: int = int(_setting("window") * 1000.0)
		for other in hits:
			if other != part and now - int(hits[other]) <= window_ms:
				_react(target as Node2D, part, str(other))
				target.set_meta(META, {})
				target.set_meta(COOLDOWN_META, now + int(_setting("cooldown") * 1000.0))
				return
		hits[part] = now
		target.set_meta(META, hits)


static func _react(target: Node2D, a: String, b: String) -> void:
	var pair: Array = [a, b]
	if pair.has("cold") and pair.has("heat"):
		_steam(target.global_position)
	elif pair.has("heat") and pair.has("electric"):
		_plasma(target)
	elif pair.has("cold") and pair.has("electric"):
		_superconduct(target)


static func _flash(at: Vector2, radius: float, color: Color) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var script: Script = load(FLASH_SCRIPT)
	if tree == null or tree.current_scene == null or script == null:
		return
	var flash := Node2D.new()
	flash.set_script(script)
	flash.set("radius", radius)
	flash.modulate = color
	tree.current_scene.add_child(flash)
	flash.global_position = at


static func _steam(at: Vector2) -> void:
	var radius: float = _setting("steam_radius")
	_flash(at, radius, Color(0.9, 0.95, 1.0))
	Sfx.play("reaction_steam", at)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for enemy in tree.get_nodes_in_group("enemies"):
		if enemy is Node2D and is_instance_valid(enemy) and enemy.has_method("blind") \
				and (enemy as Node2D).global_position.distance_to(at) <= radius:
			enemy.blind(_setting("steam_blind"))


static func _plasma(target: Node2D) -> void:
	var at: Vector2 = target.global_position
	var radius: float = _setting("plasma_radius")
	var damage: float = _setting("plasma_damage")
	_flash(at, radius, Color(1.0, 0.5, 1.0))
	Sfx.play("reaction_plasma", at)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for enemy in tree.get_nodes_in_group("enemies"):
		if enemy is Node2D and is_instance_valid(enemy) and enemy.has_method("take_damage") \
				and (enemy as Node2D).global_position.distance_to(at) <= radius:
			DamageCalc.mark_attacker(enemy, DamageCalc.PLAYER_SIDE)
			# Direct de resistances (geen scaled(): dat zou weer een reactie kunnen starten).
			var amount: int = maxi(1, roundi(damage * DamageCalc.factor("heat", enemy)))
			enemy.take_damage(amount, true, ((enemy as Node2D).global_position - at).normalized())


static func _superconduct(target: Node2D) -> void:
	_flash(target.global_position, 60.0, Color(0.6, 0.9, 1.0))
	Sfx.play("reaction_superconduct", target.global_position)
	var shield: Variant = target.get("shield")
	if shield is Object and is_instance_valid(shield) and "current" in shield:
		shield.set("current", 0.0)
	elif target == Game.active_player and "stats" in target and target.stats != null:
		target.stats.current_shield = 0
