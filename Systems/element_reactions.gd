class_name ElementReactions
## ElementReactions – elementen en elementreacties (besloten 29 nov; uitgebreid 7 dec (16) door Daan:
## "dan moeten we ook reacties voor alle andere combinaties verzinnen").
##
## 1. Elke treffer met een element zet het effect van dat element op het doel (ElementStatus: ijs = trager,
##    hitte = schade over tijd, stroom = onreactief + geen schild/alarm). 5 seconden.
## 2. Wordt een doel binnen `window` seconden met twee VERSCHILLENDE elementen geraakt, dan volgt een reactie.
##    Er zijn 10 elementen (acid, laser, light, cold, heat, electric, gravity, phasing, radiation, magnetic),
##    dus 45 paren. Elk paar heeft een naam en één van deze effecten:
##      blind_area    alle vijanden in de straal zien even niets (wolk/flits)
##      explosion     ontploffing met schade in een gebied
##      shield_break  het schild van het doel in één klap weg
##      acid_cloud    een zuurwolk op die plek (schade over tijd voor iedereen erin)
##      vulnerable    het doel krijgt even meer schade (× vulnerable_factor)
##      chain         schade springt over naar de dichtstbijzijnde vijanden
##      blind         alleen het doel ziet even niets
##      pull          vijanden in de straal worden naar het doel getrokken
##      push          vijanden in de straal worden weggeslingerd
##      slow_field    vijanden in de straal krijgen het ijs-effect (trager)
##    De tabel (naam + effect per paar) is keuze Claude, nog bekijken: zie DEFAULT_TABLE en het tabblad Open
##    punten. Elk paar is te veranderen in de SSoT zonder code: world/element_reaction_table, bijvoorbeeld
##    "acid+heat=acid_cloud;cold+heat=blind_area" (alleen de paren die je wil veranderen).
##
## SSoT, rij world, kolom element_reactions (getallen, leeg = standaard):
##   window:2/cooldown:1/steam_blind:3/steam_radius:160/plasma_damage:30/plasma_radius:130/vulnerable_factor:1.5/
##   vulnerable_time:5/chain_damage:15/chain_count:3/chain_radius:260/pull_force:700/push_force:700/
##   field_radius:220/cloud_seconds:5/cloud_dps:6
##
## Ontwikkelaarsnotities:
## - DamageCalc.scaled roept on_hit() aan bij elke treffer met een type. Geen element = één check.
## - Per doel metas: "elem_hits" {element: tijd in ms} en een cooldown. Na een reactie leeg.
## - suppress = true tijdens tikken van schade over tijd en tijdens de schade van een reactie zelf, zodat die
##   geen nieuwe effecten of reacties starten (anders een kettingreactie die nooit stopt).
## - Reacties raken alleen de groep "enemies" (geen gebouwen in de straal, niet de speler), behalve
##   shield_break, vulnerable en blind: die raken het doel zelf (ook de speler of een gebouw).
## - Prestaties: gebiedseffecten lopen één keer over "enemies".

const ELEMENTS := ["acid", "laser", "light", "cold", "heat", "electric", "gravity", "phasing", "radiation", "magnetic"]
const EFFECTS := ["blind_area", "explosion", "shield_break", "acid_cloud", "vulnerable", "chain", "blind", "pull", "push", "slow_field"]
const META := "elem_hits"
const COOLDOWN_META := "elem_cooldown_until"
const VULNERABLE_META := "elem_vulnerable_until"
const DEFAULTS := {"window": 2.0, "cooldown": 1.0, "steam_blind": 3.0, "steam_radius": 160.0, "plasma_damage": 30.0,
	"plasma_radius": 130.0, "vulnerable_factor": 1.5, "vulnerable_time": 5.0, "chain_damage": 15.0, "chain_count": 3.0,
	"chain_radius": 260.0, "pull_force": 700.0, "push_force": 700.0, "field_radius": 220.0, "cloud_seconds": 5.0,
	"cloud_dps": 6.0}
## Paar (alfabetisch, "a+b") -> [naam, effect]. Keuze Claude, nog bekijken (behalve de eerste drie: plan 29 nov).
const DEFAULT_TABLE := {
	"cold+heat": ["Stoom", "blind_area"],
	"electric+heat": ["Plasma", "explosion"],
	"cold+electric": ["Supergeleiding", "shield_break"],
	"acid+heat": ["Giftige damp", "acid_cloud"],
	"acid+cold": ["Brosheid", "vulnerable"],
	"acid+electric": ["Elektrolyse", "chain"],
	"acid+laser": ["Etsen", "vulnerable"],
	"acid+light": ["Fotolyse", "blind"],
	"acid+gravity": ["Zure put", "pull"],
	"acid+phasing": ["Doorsijpelen", "vulnerable"],
	"acid+radiation": ["Giftige neerslag", "acid_cloud"],
	"acid+magnetic": ["Roest", "shield_break"],
	"laser+light": ["Overbelichting", "blind_area"],
	"cold+laser": ["Breking", "chain"],
	"heat+laser": ["Smelten", "explosion"],
	"electric+laser": ["Ionisatie", "chain"],
	"gravity+laser": ["Lensing", "pull"],
	"laser+phasing": ["Fasefocus", "vulnerable"],
	"laser+radiation": ["Ioniserende straal", "shield_break"],
	"laser+magnetic": ["Uitlijning", "push"],
	"cold+light": ["Glinstering", "blind"],
	"heat+light": ["Zonnevlam", "explosion"],
	"electric+light": ["Bliksemflits", "blind_area"],
	"gravity+light": ["Zwaartekrachtlens", "pull"],
	"light+phasing": ["Schijnbeeld", "blind"],
	"light+radiation": ["Cherenkovgloed", "vulnerable"],
	"light+magnetic": ["Aurora", "slow_field"],
	"cold+gravity": ["IJsval", "slow_field"],
	"cold+phasing": ["Bevroren fase", "vulnerable"],
	"cold+radiation": ["Brosse kern", "vulnerable"],
	"cold+magnetic": ["Supergeleidende magneet", "push"],
	"gravity+heat": ["Ineenstorting", "pull"],
	"heat+phasing": ["Fasevuur", "explosion"],
	"heat+radiation": ["Kernsmelting", "explosion"],
	"heat+magnetic": ["Curiepunt", "shield_break"],
	"electric+gravity": ["Gravitatiegolf", "push"],
	"electric+phasing": ["Kortsluiting", "chain"],
	"electric+radiation": ["Ionenstorm", "shield_break"],
	"electric+magnetic": ["Inductie", "chain"],
	"gravity+phasing": ["Rift", "pull"],
	"gravity+radiation": ["Singulariteit", "pull"],
	"gravity+magnetic": ["Veldbotsing", "push"],
	"phasing+radiation": ["Kwantumtunnel", "vulnerable"],
	"magnetic+phasing": ["Veldverschuiving", "slow_field"],
	"magnetic+radiation": ["Deeltjesversneller", "chain"],
}
const FLASH_SCRIPT := "res://Entities/Effects/explosion_flash.gd"
const EFFECT_COLORS := {"blind_area": Color(0.9, 0.95, 1.0), "explosion": Color(1.0, 0.5, 1.0), "shield_break": Color(0.6, 0.9, 1.0),
	"acid_cloud": Color(0.6, 1.0, 0.3), "vulnerable": Color(1.0, 0.3, 0.3), "chain": Color(0.7, 0.8, 1.0), "blind": Color(1, 1, 1),
	"pull": Color(0.6, 0.3, 1.0), "push": Color(1.0, 1.0, 0.6), "slow_field": Color(0.5, 0.8, 1.0)}

## Waar: geen nieuwe effecten of reacties starten (schade over tijd, de schade van een reactie).
static var suppress: bool = false

static var _settings_text: String = "-"
static var _settings: Dictionary = {}
static var _table_text: String = "-"
static var _table: Dictionary = {}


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


## Paar -> [naam, effect]; DEFAULT_TABLE met de veranderingen uit world/element_reaction_table erover.
static func table() -> Dictionary:
	var text: String = Ssot.get_text("world", "element_reaction_table", "")
	if text != _table_text:
		_table_text = text
		_table = DEFAULT_TABLE.duplicate(true)
		for part in text.split(";", false):
			var kv: PackedStringArray = part.split("=", false)
			if kv.size() != 2:
				continue
			var key: String = pair_key(kv[0].get_slice("+", 0).strip_edges().to_lower(), kv[0].get_slice("+", 1).strip_edges().to_lower())
			var effect: String = kv[1].strip_edges().to_lower()
			if key != "" and EFFECTS.has(effect):
				var label: String = (_table[key][0] if _table.has(key) else key)
				_table[key] = [label, effect]
	return _table


## "a+b" alfabetisch, of "" als het geen twee verschillende bekende elementen zijn.
static func pair_key(a: String, b: String) -> String:
	if a == b or not ELEMENTS.has(a) or not ELEMENTS.has(b):
		return ""
	return (a + "+" + b) if a < b else (b + "+" + a)


## Meer schade door "vulnerable"? (DamageCalc.factor vermenigvuldigt hiermee.)
static func damage_factor(target: Node) -> float:
	if not is_instance_valid(target) or not target.has_meta(VULNERABLE_META):
		return 1.0
	if Time.get_ticks_msec() >= int(target.get_meta(VULNERABLE_META)):
		target.remove_meta(VULNERABLE_META)
		return 1.0
	return clampf(_setting("vulnerable_factor"), 1.0, 10.0)


static func on_hit(target: Node, damage_type: String) -> void:
	if suppress or not is_instance_valid(target) or not target is Node2D:
		return
	var parts: PackedStringArray = DamageCalc.types_of(damage_type)
	var side: String = str(target.get_meta(DamageCalc.HIT_BY_META)) if target.has_meta(DamageCalc.HIT_BY_META) else ""
	var now: int = Time.get_ticks_msec()
	for part in parts:
		if not ELEMENTS.has(part):
			continue
		ElementStatus.apply(target, part, side)
		if target.has_meta(COOLDOWN_META) and now < int(target.get_meta(COOLDOWN_META)):
			continue
		var hits: Dictionary = target.get_meta(META, {}) as Dictionary
		var window_ms: int = int(_setting("window") * 1000.0)
		for other in hits:
			var key: String = pair_key(part, str(other))
			if key != "" and now - int(hits[other]) <= window_ms and table().has(key):
				target.set_meta(META, {})
				target.set_meta(COOLDOWN_META, now + int(_setting("cooldown") * 1000.0))
				_react(target as Node2D, key)
				return
		hits[part] = now
		target.set_meta(META, hits)


static func _react(target: Node2D, key: String) -> void:
	var entry: Array = table()[key]
	var effect: String = str(entry[1])
	var at: Vector2 = target.global_position
	suppress = true
	match effect:
		"blind_area":
			_flash(at, _setting("steam_radius"), effect)
			for e in _enemies_near(at, _setting("steam_radius")):
				if e.has_method("blind"):
					e.blind(_setting("steam_blind"))
		"explosion":
			_flash(at, _setting("plasma_radius"), effect)
			for e in _enemies_near(at, _setting("plasma_radius")):
				_hurt(e, _setting("plasma_damage"), "heat", (e.global_position - at).normalized())
		"shield_break":
			_flash(at, 60.0, effect)
			_break_shield(target)
		"acid_cloud":
			_flash(at, 80.0, effect)
			var tree: SceneTree = target.get_tree()
			if tree != null and tree.current_scene != null:
				CorrosiveCloud.spawn(tree.current_scene, at, _setting("cloud_seconds"), _setting("field_radius") * 0.6, _setting("cloud_dps"))
		"vulnerable":
			_flash(at, 60.0, effect)
			target.set_meta(VULNERABLE_META, Time.get_ticks_msec() + int(_setting("vulnerable_time") * 1000.0))
		"chain":
			_flash(at, 50.0, effect)
			var left: int = clampi(roundi(_setting("chain_count")), 0, 10)
			for e in _enemies_near(at, _setting("chain_radius")):
				if left <= 0:
					break
				if e == target:
					continue
				_hurt(e, _setting("chain_damage"), "electric", (e.global_position - at).normalized())
				left -= 1
		"blind":
			_flash(at, 50.0, effect)
			if target.has_method("blind"):
				target.blind(_setting("steam_blind"))
		"pull", "push":
			_flash(at, _setting("field_radius"), effect)
			var force: float = _setting("pull_force") if effect == "pull" else _setting("push_force")
			for e in _enemies_near(at, _setting("field_radius")):
				if e == target or not e.has_method("apply_knockback"):
					continue
				var dir: Vector2 = (at - e.global_position).normalized()
				e.apply_knockback(dir * force if effect == "pull" else -dir * force)
		"slow_field":
			_flash(at, _setting("field_radius"), effect)
			for e in _enemies_near(at, _setting("field_radius")):
				ElementStatus.apply(e, "cold", "")
	suppress = false
	Sfx.play("reaction_" + effect, at)
	print("ELEMENTREACTIE: ", entry[0], " (", key, " -> ", effect, ")")


static func _enemies_near(at: Vector2, radius: float) -> Array:
	var out: Array = []
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return out
	for e in tree.get_nodes_in_group("enemies"):
		if e is Node2D and is_instance_valid(e) and not e.is_queued_for_deletion() \
				and (e as Node2D).global_position.distance_to(at) <= radius:
			out.append(e)
	out.sort_custom(func(x, y): return (x as Node2D).global_position.distance_squared_to(at) < (y as Node2D).global_position.distance_squared_to(at))
	return out


static func _hurt(enemy: Node2D, damage: float, type: String, dir: Vector2) -> void:
	if not enemy.has_method("take_damage"):
		return
	DamageCalc.mark_attacker(enemy, DamageCalc.PLAYER_SIDE)
	var amount: int = maxi(1, roundi(damage * DamageCalc.factor(type, enemy)))
	enemy.take_damage(amount, true, dir)


static func _break_shield(target: Node2D) -> void:
	var shield: Variant = target.get("shield")
	if shield is Object and is_instance_valid(shield) and "current" in shield:
		shield.set("current", 0.0)
	elif target == Game.active_player and "stats" in target and target.stats != null:
		target.stats.current_shield = 0


static func _flash(at: Vector2, radius: float, effect: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var script: Script = load(FLASH_SCRIPT)
	if tree == null or tree.current_scene == null or script == null:
		return
	var flash := Node2D.new()
	flash.set_script(script)
	flash.set("radius", radius)
	flash.modulate = EFFECT_COLORS.get(effect, Color.WHITE)
	tree.current_scene.add_child(flash)
	flash.global_position = at
