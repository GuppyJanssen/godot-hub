extends Control
## Skill tree – een vertakkende boom die vanuit het midden alle kanten op groeit.
##
## Hoe het werkt:
## - De stamboom (wie is de parent) is in elke save gelijk; de plek van de takken verschilt per save.
##   Zie SkillTreeLayout. De seed daarvoor (tree_seed) wordt bij de eerste keer openen in de save gezet.
## - Een skill die je nog nooit hebt gekocht is een zwart vakje met "?". Je kunt hem vrijspelen en er
##   punten in zetten als je hem KUNT ZIEN (binnen je zichtbereik) en de skill ervoor (de parent)
##   vrijgespeeld is. Punten in de skill ervoor zijn niet meer nodig (Daan, 7 dec (19); was: een
##   voorouder moest NU punten hebben). Dan zie je wat het is (discovered_skills).
## - Slotje op een skill = zichtbaar, maar nu niet te kopen of vrij te spelen (zie set_locked).
## - Achtergrond: MenuBackground (zelfde ruimte als het titelscherm) met een donkere laag erover.
## - De rand van een cirkel heeft de kleur van de soort skill (kolom skill_kind in de SSOT).
## - Linkermuisknop: kopen. Rechtermuisknop slepen: kaart verschuiven. Muiswiel: zoomen. Esc: terug.
## - Infovak (Daan, 3 dec): zonder selectie volgt het de muis (hover). Klik je op een skill, dan is die
##   geselecteerd en blijft het vak op die plek staan met die skill, ook als je over andere skills gaat.
##   Klik op de achtergrond of Esc = selectie weg, het vak volgt weer de muis. Een tweede Esc = terug.
##   Compact (standaard) of uitgebreid: knop "Meer info", Tab of Select; onthouden per save.
## - Kopen in stappen (Daan, 3 dec): ×1 / ×10 / ×25 / ×50, wisselen met Q/E of L1/R1 (BUY_STEPS).
##   Een klik koopt zoveel als de stap, maar nooit meer dan je kunt betalen of dan het maximum
##   (100, of hoger met overcharge). De stap wordt onthouden in de save (MetaProgress.buy_step).
## - Prijzen (Daan, 3 dec): tekst met elke grondstof, ook factie-loot, bijvoorbeeld
##   "olrite 20; metal 30; circuitry 10". Kolommen cost_unlock (vrijspelen) en fill_costs_per_point
##   (per punt). Lezen en betalen gaat via CostText (Systems/cost_text.gd). Fout in de prijs = niet te koop.
##
## Ontwikkelaarsnotities:
## - skills_data in de save houdt de vorm {"level", "currency", "loss_per_minute"} (currency = grondstof-id),
##   zodat verval en het pauzemenu gewoon blijven werken.
## - Zolang skill_kind nog niet in de sheet staat, gebruikt de code FALLBACK_KIND hieronder.

const TREE_CENTER := Vector2(960, 540)
const KIND_COLUMN := "skill_kind"
const MAX_LEVEL_COLUMN := "fill_levels_amount"
const DEFAULT_MAX_LEVEL := 100

## Kleur per soort skill (de rand van de cirkel).
const KIND_COLORS := {
	"wapen": Color(0.91, 0.33, 0.23),
	"schip": Color(0.23, 0.61, 0.91),
	"beweging": Color(0.31, 0.82, 0.42),
	"loot": Color(0.91, 0.76, 0.23),
	"tree": Color(0.66, 0.42, 0.91),
	"overig": Color(0.6, 0.6, 0.6),
}
## Tijdelijk: soort per skill zolang de kolom skill_kind in de sheet nog leeg is.
const FALLBACK_KIND := {
	"skill_fire_rate": "wapen", "skill_damage": "wapen", "skill_shot_speed": "wapen",
	"skill_range": "wapen", "skill_idk": "wapen", "skill_burst": "wapen", "skill_pierce": "wapen",
	"skill_bounce": "wapen", "skill_precision": "wapen", "skill_knockback": "wapen",
	"skill_explosion": "wapen",
	"skill_shield": "schip", "skill_shield_regen": "schip", "skill_max_health": "schip",
	"skill_health_regen": "schip", "skill_energy": "schip",
	"skill_speed": "beweging", "skill_handling": "beweging",
	"skill_loot_magnet": "loot", "skill_pickup": "loot",
	"skill_jump": "tree", "skill_vision": "tree", "skill_back_vision": "tree",
}

var current_meta: MetaProgress = null
## Keuzes voor hoeveel levels er per klik worden gekocht (Q/E of L1/R1 om te wisselen).
const BUY_STEPS: Array[int] = [1, 10, 25, 50]
## Hoeveel levels er per klik worden gekocht (een van BUY_STEPS).
var buy_amount: int = 1
## Laatste melding over het keepium-slot (in de popup, tot je een andere skill aanwijst).
var _keepium_message: String = ""
## Geselecteerde skill: het infovak blijft hierop staan. Is hij nog niet vrijgespeeld, dan speelt
## een tweede klik hem vrij.
var _selected_id: String = ""
## Waar de muis was bij het selecteren: daar blijft het infovak staan (schermcoördinaten).
var _pin_anchor: Vector2 = Vector2.ZERO

var _parents: Dictionary = {}
var _nodes: Dictionary = {}        # skill_id -> SkillTreeNode
var _lines: Dictionary = {}        # skill_id -> Line2D (van parent naar deze skill)
var _canvas: Node2D = null
var _hovered_id: String = ""

@onready var tree_camera: Camera2D = $TreeCamera
@onready var back_button: Button = find_child("back_to_main_menu", true, false) as Button
## Het infovak naast de muis (SkillInfoPanel, in code gemaakt). Het oude SkillPopup uit de scene
## wordt in _ready vervangen; zijn plek in de HUD (CanvasLayer) wordt hergebruikt.
@onready var skill_popup: Control = find_child("SkillPopup", true, false) as Control

# --- CAMERA ---
var min_zoom: float = 0.35
var max_zoom: float = 2.0
var zoom_speed: float = 0.1
var is_dragging: bool = false


func _ready() -> void:
	get_viewport().gui_release_focus()
	current_meta = _load_meta()
	buy_amount = current_meta.buy_step if BUY_STEPS.has(current_meta.buy_step) else BUY_STEPS[0]
	_ensure_tree_seed()
	_mark_bought_as_discovered()
	_expire_tokens()

	if is_instance_valid(tree_camera):
		tree_camera.global_position = TREE_CENTER
	if is_instance_valid(back_button) and not back_button.pressed.is_connected(_on_back_to_main_menu_pressed):
		back_button.pressed.connect(_on_back_to_main_menu_pressed)

	# Achtergrond (Daan, 29 nov): dezelfde ruimte als het titelscherm, iets donkerder zodat de boom opvalt.
	MenuBackground.create(self)
	_add_background_dim()
	_replace_popup()
	_build_loadout_panel()
	_build_achievements_button()
	_build_tree()
	update_skill_tree_visuals()
	SkillTreeTutorial.show_once(self)


## Donkere laag tussen de achtergrond en de boom (SSOT world/skilltree_background_dim, 0 t/m 1).
func _add_background_dim() -> void:
	var dim_layer := CanvasLayer.new()
	dim_layer.name = "BackgroundDim"
	dim_layer.layer = -6  # boven MenuBackground (-10), onder de boom (0) en de HUD
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(0, 0, 0, clampf(Ssot.get_number("world", "skilltree_background_dim", 0.35), 0.0, 1.0))
	dim_layer.add_child(rect)
	add_child(dim_layer)


# =========================================================================
# --- OPBOUWEN ---
# =========================================================================
func _build_tree() -> void:
	_canvas = Node2D.new()
	_canvas.name = "TreeCanvas"
	add_child(_canvas)
	_canvas.global_position = TREE_CENTER

	var ids: Array = SkillTreeLayout.skill_ids()
	if ids.is_empty():
		push_warning("SKILL TREE: geen skills (data_type upgrade_skill) in de SSOT gevonden.")
		return
	# Ringen per tier (Daan, 29 nov): tier 1, deuren 1, tier 2, deuren 2, tier 3.
	var layout: Dictionary = SkillTreeLayout.build_tree(ids, current_meta.tree_seed)
	_parents = layout["parents"]
	var positions: Dictionary = layout["positions"]

	# Eerst de lijnen, zodat ze achter de cirkels liggen.
	var lines_layer := Node2D.new()
	lines_layer.name = "Lines"
	_canvas.add_child(lines_layer)
	for skill_id in _parents:
		var parent_id: String = _parents[skill_id]
		if parent_id == "" or not positions.has(skill_id) or not positions.has(parent_id):
			continue
		var line := Line2D.new()
		line.width = 3.0
		line.antialiased = true
		line.points = _line_points(positions[parent_id], positions[skill_id])
		lines_layer.add_child(line)
		_lines[skill_id] = line

	for skill_id in ids:
		if not positions.has(skill_id):
			continue
		var node := SkillTreeNode.new()
		node.name = skill_id
		node.position = positions[skill_id]
		node.setup(skill_id, Ssot.get_text(skill_id, "ingame_name", skill_id), _kind_color(skill_id), _shape_of(skill_id))
		_canvas.add_child(node)
		_nodes[skill_id] = node


## Vorm per tier: vierkant (1), cirkel (2), ster (3); deuren een zeshoek (Daan, 29 nov).
func _shape_of(skill_id: String) -> SkillTreeNode.Shape:
	if SkillDecay.is_door(skill_id):
		return SkillTreeNode.Shape.HEXAGON
	match SkillTreeLayout.tier_of(skill_id):
		1:
			return SkillTreeNode.Shape.SQUARE
		3:
			return SkillTreeNode.Shape.STAR
	return SkillTreeNode.Shape.CIRCLE


## Rechte lijn van parent naar kind. Recht, zodat de controle op kruisen in SkillTreeLayout klopt.
func _line_points(from: Vector2, to: Vector2) -> PackedVector2Array:
	return PackedVector2Array([from, to])


func _kind_color(skill_id: String) -> Color:
	var kind: String = Ssot.get_text(skill_id, KIND_COLUMN, "").strip_edges().to_lower()
	if kind == "":
		kind = FALLBACK_KIND.get(skill_id, "overig")
	return KIND_COLORS.get(kind, KIND_COLORS["overig"])


# =========================================================================
# --- ZICHTBAARHEID EN STAAT ---
# =========================================================================
func update_skill_tree_visuals() -> void:
	if not current_meta:
		return
	_refresh_loadout()
	var vision_range: int = _vision_range()
	var on_path: Dictionary = _ancestors_of_owned()
	# Eerst: welke skills liggen in je zicht? (nodig om ook de stap erna te kunnen tonen)
	var in_view_of: Dictionary = {}
	for skill_id in _nodes:
		var pid: String = _parents.get(skill_id, "")
		if pid == "" or _level_of(skill_id) > 0 or _has_token(skill_id) or _viewpoint_within(skill_id, vision_range):
			in_view_of[skill_id] = true

	var fog_clear: Dictionary = _fog_clear(in_view_of)
	# Ronde 43: eerst voor alle skills _in_view vullen, want _reached (koopregel) kijkt ook naar voorouders.
	_reached_cache.clear()
	for skill_id in _nodes:
		_in_view[skill_id] = _view_state(skill_id, in_view_of)[0]

	for skill_id in _nodes:
		var node: SkillTreeNode = _nodes[skill_id]
		var parent_id: String = _parents.get(skill_id, "")
		var is_root: bool = parent_id == ""
		# Zicht (Daan, 6 dec): je ziet alleen wat NU binnen je zichtbereik ligt, gerekend vanaf skills
		# met punten (en het midden). Een skill die je ooit kocht maar die door verval buiten je zicht
		# valt, wordt weer een donker vakje met "?" tot je hem weer kunt zien.
		var view_state: Array = _view_state(skill_id, in_view_of)
		var in_view: bool = bool(view_state[1])
		var forgotten: bool = bool(view_state[2])
		var discovered: bool = (is_root or _is_discovered(skill_id)) and in_view
		# Eén stap voorbij je zicht (Daan, 6 dec (11)): kinderen van een skill die je ziet staan er als
		# donker vakje met "?", zodat je ziet dat een tak verder gaat. Wat erachter zit blijft geheim.
		var hint_ahead: bool = not in_view and in_view_of.has(parent_id)
		# Fog of war (Daan, 12 dec): rond ontdekte skills (en wat je nu ziet) is de mist weg; daar zie je
		# ook onbekende skills als donker vakje. Gaat de boom op de schop (Chaos), dan schuift de mist mee,
		# want hij hangt aan de skills zelf, niet aan een plek.
		var visible_now: bool = in_view or forgotten or hint_ahead or on_path.has(skill_id) or fog_clear.has(skill_id)
		# Daan (7 dec (19)): kopen en vrijspelen kan als je de skill ziet en de skill ervoor vrijgespeeld
		# is; punten in de skill ervoor zijn niet meer nodig. Deuren en tegenpolen blijven gelden.
		var reachable: bool = (in_view or forgotten) and _parent_unlocked(skill_id) and _door_open(skill_id) \
				and _exclusive_rival(skill_id) == ""
		var buyable: bool = reachable and _is_unlocked(skill_id)
		node.visible = visible_now
		node.set_state(_level_of(skill_id), _max_level(skill_id), discovered, buyable)
		# Slotje: zichtbaar, maar je kunt er nu niets mee (ook niet vrijspelen).
		# Ronde 38 (Daan): een vergeten skill (Hard) krijgt geen slotje; dat is alleen voor echt dichte skills.
		node.set_locked(visible_now and not reachable and not forgotten)
		node.set_keepium(_has_keepium(skill_id))

		if _lines.has(skill_id):
			var line: Line2D = _lines[skill_id]
			var parent_visible: bool = _nodes.has(parent_id) and _nodes[parent_id].visible
			# Alle takken zijn altijd te zien (Daan, 12 dec), in de mist heel zwak: zo zie je de vorm van de boom.
			line.visible = true
			if visible_now and parent_visible:
				line.default_color = node.kind_color.darkened(0.2) if discovered else Color(0.35, 0.35, 0.38, 0.8)
			else:
				line.default_color = FOG_LINE_COLOR


## [in zicht of vergeten, in zicht, vergeten] voor één skill.
## Ronde 38 (Daan en Maik): een skill die je al eens vrijspeelde, springt niet meer op slot als de
## skill ervoor terugloopt naar 0. Easy/Normal: je onthoudt hem (zichtbaar en vrij). Hard: hij blijft
## vrij, maar je vergeet wat het was (vakje met "?", wel te kopen).
func _view_state(skill_id: String, in_view_of: Dictionary) -> Array:
	var in_view: bool = in_view_of.has(skill_id)
	var is_root: bool = _parents.get(skill_id, "") == ""
	var remembered: bool = not is_root and (current_meta.unlocked_skills.has(skill_id) or _is_discovered(skill_id))
	var forgotten: bool = false
	if remembered and not in_view:
		if current_meta.difficulty >= 2:
			forgotten = true
		else:
			in_view = true
	return [in_view or forgotten, in_view, forgotten]


## Fog of war: welke skills liggen binnen world/skilltree_fog_radius pixels (keuze Claude: 260) van een
## ontdekte skill, een skill in je zicht of het midden? Die staan buiten de mist. Rekent met de plek van
## de skills in de boom van NU, dus na een Chaos-herschikking schuift de mist mee.
const FOG_LINE_COLOR := Color(0.3, 0.32, 0.4, 0.25)


func _fog_clear(in_view_of: Dictionary) -> Dictionary:
	var radius: float = clampf(Ssot.get_number("world", "skilltree_fog_radius", 260.0), 0.0, 5000.0)
	var out: Dictionary = {}
	if radius <= 0.0:
		return out
	var lights: Array[Vector2] = []
	for skill_id in _nodes:
		if _parents.get(skill_id, "") == "" or in_view_of.has(skill_id) or _is_discovered(skill_id):
			lights.append((_nodes[skill_id] as Node2D).position)
	var r2: float = radius * radius
	for skill_id in _nodes:
		var at: Vector2 = (_nodes[skill_id] as Node2D).position
		for light in lights:
			if at.distance_squared_to(light) <= r2:
				out[skill_id] = true
				break
	return out


## Alle voorouders van skills die NU punten hebben: de weg ernaartoe blijft in beeld (als donkere
## vakjes als je ze niet kunt zien), zodat er nooit een losse tak zonder verbinding staat.
func _ancestors_of_owned() -> Dictionary:
	var out: Dictionary = {}
	for skill_id in _nodes:
		if _level_of(skill_id) <= 0:
			continue
		var current: String = _parents.get(skill_id, "")
		var guard: int = 0
		while current != "" and not out.has(current) and guard < 64:
			out[current] = true
			current = _parents.get(current, "")
			guard += 1
	return out


## Ligt er binnen 'steps' stappen omhoog een plek waar je vanaf kijkt: het midden of een skill met
## NU punten? Dan zie je deze skill (Daan, 6 dec: "ooit gekocht" telt niet meer).
func _viewpoint_within(skill_id: String, steps: int) -> bool:
	var current: String = _parents.get(skill_id, "")
	var step: int = 1
	while current != "" and step <= steps:
		if _parents.get(current, "") == "" or _level_of(current) > 0:
			return true
		current = _parents.get(current, "")
		step += 1
	return false


func _is_discovered(skill_id: String) -> bool:
	return current_meta.discovered_skills.has(skill_id)


func _level_of(skill_id: String) -> int:
	if skill_id == "" or not current_meta.skills_data.has(skill_id):
		return 0
	var data = current_meta.skills_data[skill_id]
	return int(data["level"]) if data is Dictionary else int(data)


func _max_level(skill_id: String) -> int:
	# Negatieve deur: vol bij 50 (Easy/Normal) of 100 (Hard), zie SkillDecay.
	if SkillDecay.is_door(skill_id):
		return SkillDecay.door_full_points(_difficulty())
	var base: int = Ssot.get_int(skill_id, MAX_LEVEL_COLUMN, DEFAULT_MAX_LEVEL)
	if base >= NORMAL_MAX and skill_id != OVERCHARGE_ID and _can_overcharge(skill_id):
		return maxi(base, roundi(Ssot.get_number(SETTINGS_ROW, "overcharge_max_level", 150.0)))
	return base


# --- OVERCHARGE EN NEGATIEVE DEUREN (Daan, 29 nov) ---
# Overcharge: met de skill skill_overcharge mag je normale skills boven 100 vullen (tot
# overcharge_max_level, 150). Hoeveel skills tegelijk: de mijlpalen van skill_overcharge
# ("overcharge_slots:1=1/25=2/..."). Een skill telt als geovercharged zolang hij boven 100 zit; loopt
# hij terug onder 100, dan is het plekje weer vrij. Punten boven 100 kosten overcharge_cost_multiplier
# (2,5) keer zoveel. Deuren en de Overcharge-skill zelf kun je niet overchargen.
# Negatieve deur: zie _door_open. Al gekochte punten achter een deur blijven werken.

const OVERCHARGE_ID := "skill_overcharge"
const NORMAL_MAX := 100
const SETTINGS_ROW := "player_base"


## De moeilijkheid van de laatste (of lopende) run; daar hangt de deur-drempel van af.
func _difficulty() -> int:
	return clampi(int(RunState.difficulty), 0, 2)


func _overcharge_slots() -> int:
	var level: int = _level_of(OVERCHARGE_ID)
	if level <= 0:
		return 0
	var milestone: Array = SkillEffects._milestone(Ssot.get_text(OVERCHARGE_ID, "skill_milestones", ""), float(level))
	return maxi(0, roundi(float(milestone[1]))) if not milestone.is_empty() else 1


func _overcharge_used() -> int:
	var used: int = 0
	for skill_id in current_meta.skills_data:
		if _level_of(skill_id) > NORMAL_MAX:
			used += 1
	return used


func _can_overcharge(skill_id: String) -> bool:
	return _level_of(skill_id) > NORMAL_MAX or _overcharge_used() < _overcharge_slots()


func _door_full(door_id: String) -> bool:
	return _level_of(door_id) >= SkillDecay.door_full_points(_difficulty())


## Hoeveel stappen je vooruit kunt kijken in de boom (1 + skill_vision tree_view_distance).
func _vision_range() -> int:
	var vision_range: int = 1
	if _level_of("skill_vision") > 0:
		vision_range += maxi(Ssot.get_int("skill_vision", "tree_view_distance", 1), 0)
	return vision_range


## Mag je hier punten in zetten / vrijspelen? (Daan, 29 nov laat)
## Deuren werken als gewone skills. Het enige verschil: op de normale weg moet de deur vol zijn voordat je
## de skill erachter kunt kopen. Zie je de skill op een andere manier, dan hoeft de deur niet vol:
## - Zichtbereik: een skill vóór de deur (of het midden) met NU punten, binnen je zichtbereik.
## - Shortcut / Skill Tree Jump tussen armen: nog niet gebouwd (skill_jump heeft nog geen effect). Zodra
##   die er is, moet een skill die je via de jump ziet hier ook true geven.
## "Ooit gehad" telt niet: alleen skills met nu punten (level > 0) tellen als plek waar je vanaf kijkt.
## We lopen vanaf de skill omhoog naar het midden:
## - Eerst een skill met punten (geen deur ertussen): normale weg, open.
## - Eerst een volle deur: open. Eerst een niet-volle deur: alleen open als je verderop binnen je
##   zichtbereik een skill met punten (of het midden) hebt; daarbuiten is het dicht.
## Welke skills je NU kunt zien (gevuld in update_skill_tree_visuals; zie daar).
var _in_view: Dictionary = {}

## Mag je deze skill kopen of vrijspelen wat de weg ernaartoe betreft? Je moet hem zien (zichtbereik)
## en de skill ervoor moet vrijgespeeld zijn (Daan, 7 dec (19)). Het midden mag altijd.
func _can_reach(skill_id: String) -> bool:
	return bool(_in_view.get(skill_id, false)) and _parent_unlocked(skill_id)


func _parent_unlocked(skill_id: String) -> bool:
	var parent_id: String = _parents.get(skill_id, "")
	return parent_id == "" or _has_token(skill_id) or _reached(parent_id)


## Ronde 43 (Daan 19 dec, Further was te koop achter een "?" met slotje): de skill ervoor telt alleen als
## vrijgespeeld als je hem echt bereikt hebt. Vroeger telde een skill zonder vrijspeelprijs (cost_unlock
## leeg) altijd als vrijgespeeld, ook als je er nog nooit bij kon; zo bleef een skill die je ooit kocht
## (bijvoorbeeld in een oudere indeling van de boom) te koop terwijl de weg ernaartoe dicht is.
## Bereikt = het midden, punten nu, ooit gekocht of vrijgespeeld (ronde 38: onthouden), of: gratis, nu in
## zicht, deur open en de skill ervoor ook bereikt. Uitkomst per update onthouden in _reached_cache.
var _reached_cache: Dictionary = {}


func _reached(skill_id: String, depth: int = 0) -> bool:
	if skill_id == "" or _parents.get(skill_id, "") == "":
		return true
	if _reached_cache.has(skill_id):
		return bool(_reached_cache[skill_id])
	var out: bool = false
	if _level_of(skill_id) > 0 or current_meta.unlocked_skills.has(skill_id) or _is_discovered(skill_id) \
			or _has_token(skill_id):
		out = true
	elif depth < 64 and _unlock_cost(skill_id).is_empty() and bool(_in_view.get(skill_id, false)) \
			and _door_open(skill_id):
		out = _reached(_parents.get(skill_id, ""), depth + 1)
	_reached_cache[skill_id] = out
	return out


## Uitleg voor de popup: waarom de weg nog dicht is (niet in zicht, of de skill ervoor nog op slot).
func _needs_parent_text(skill_id: String) -> String:
	if not bool(_in_view.get(skill_id, false)):
		return tr("Op slot: buiten je zicht. Zet punten in een skill ervoor (of vergroot je zicht).")
	var parent_id: String = _parents.get(skill_id, "")
	return tr("Op slot: speel eerst %s vrij.") % Ssot.get_text(parent_id, "ingame_name", parent_id) \
			if _nodes.has(parent_id) and _nodes[parent_id].discovered else tr("Op slot: speel eerst de skill ervoor vrij.")


func _door_open(skill_id: String) -> bool:
	return _has_token(skill_id) or _blocking_door(skill_id) == ""


# =========================================================================
# --- SKILL TOKEN (Daan, 12 dec) ---
# Een skill token (grondstof skill_token, valt bij minibosses) schiet een tijdelijke tak vanuit een skill
# die je hebt. Werkwijze (Daan, 12 dec):
#   1. Selecteer een skill met punten (of het midden) en druk T / driehoekje: je krijgt een vizier.
#   2. Richt met de muis (of de rechter stick) en klik / kruisje: de token schiet in die richting.
#   3. De eerste skill die je raakt wordt bereikbaar: daar kun je nu in investeren (vrijspelen is gratis,
#      keuze Claude). Ook skills in de mist kun je raken.
#   4. Heb je te weinig loot om er meteen een level in te kopen, dan vraagt het spel eerst "Weet je het
#      zeker?": de tak geldt alleen nu (verlaat je de boom zonder te kopen, dan is hij weg).
#   5. Mis je alles, dan houd je je token. Esc / rondje = stoppen met richten.
# Loopt de skill later terug naar 0, dan ben je de tak kwijt (de mist blijft daar wel weg).
# Opslag: MetaProgress.token_skills; skills_data[id]["token_bought"] = er zijn punten in gezet.
# Tegenpolen blijven gelden (een rivaal van een skill die je hebt kun je niet raken).
# =========================================================================
## Skill token gebruiken: T op het toetsenbord, driehoekje op de controller (Daan 14 dec: kruisje is nu herladen
## en in menu's kiezen, daarom niet meer de herlaadknop).
const TOKEN_PAD_BUTTON := JOY_BUTTON_Y
## Hoe ver de token vliegt (pixels in de boom) en hoe dicht hij langs een skill moet om te raken.
const TOKEN_RANGE := 1600.0
const TOKEN_HIT_SLACK := 10.0
const TOKEN_COLOR := Color(1.0, 0.83, 0.28)
var _aiming: bool = false
var _aim_from: String = ""
var _aim_dir: Vector2 = Vector2.RIGHT
var _aim_line: Line2D = null
var _aim_ring: Line2D = null
var _token_dialog: ConfirmationDialog = null
var _token_pending: String = ""


func _has_token(skill_id: String) -> bool:
	return current_meta != null and current_meta.token_skills.has(skill_id)


func _tokens() -> int:
	return int(current_meta.resources.get(SkillToken.RESOURCE, 0))


## Stap 1: richten vanaf de geselecteerde skill.
func _use_token(skill_id: String) -> void:
	var node: SkillTreeNode = _nodes.get(skill_id)
	if node == null or not node.visible:
		return
	if _tokens() <= 0:
		_keepium_message = tr("Je hebt geen skill token. Ze vallen bij minibosses.")
	elif _parents.get(skill_id, "") != "" and _level_of(skill_id) <= 0:
		_keepium_message = tr("Schiet een token vanuit een skill waar je punten in hebt (of vanuit het midden).")
	else:
		_aiming = true
		_aim_from = skill_id
		_keepium_message = tr("Richt met de muis of stick en klik / ✕ om te schieten. Esc / ◯ = stoppen.")
		_show_aim(true)
	_update_popup()


func _show_aim(on: bool) -> void:
	if _aim_line == null:
		_aim_line = Line2D.new()
		_aim_line.width = 4.0
		_aim_line.default_color = TOKEN_COLOR
		_aim_line.z_index = 20
		_canvas.add_child(_aim_line)
		_aim_ring = Line2D.new()
		_aim_ring.width = 3.0
		_aim_ring.default_color = TOKEN_COLOR
		_aim_ring.z_index = 20
		_canvas.add_child(_aim_ring)
	_aim_line.visible = on
	_aim_ring.visible = on
	if not on:
		_aiming = false


func _update_aim() -> void:
	var from: Vector2 = (_nodes[_aim_from] as Node2D).position
	var stick: Vector2 = InputDevice.aim_vector() if InputDevice.using_sticks() else Vector2.ZERO
	if stick.length() > 0.3:
		_aim_dir = stick.normalized()
	else:
		var to_mouse: Vector2 = _canvas.get_local_mouse_position() - from
		if to_mouse.length() > 5.0:
			_aim_dir = to_mouse.normalized()
	var target: String = _token_target()
	var end: Vector2 = (_nodes[target] as Node2D).position if target != "" else from + _aim_dir * TOKEN_RANGE
	_aim_line.points = PackedVector2Array([from, end])
	var ring := PackedVector2Array()
	var r: float = SkillTreeNode.RADIUS + 12.0 if target != "" else 18.0
	for i in 33:
		ring.append(end + Vector2.from_angle(TAU * i / 32.0) * r)
	_aim_ring.points = ring


## De eerste skill langs de schietlijn (niet de bron, niet al vrijgespeeld en bereikbaar, geen tegenpool).
func _token_target() -> String:
	var from: Vector2 = (_nodes[_aim_from] as Node2D).position
	var best: String = ""
	var best_t: float = TOKEN_RANGE
	for skill_id in _nodes:
		if skill_id == _aim_from or _has_token(skill_id) or _exclusive_rival(skill_id) != "":
			continue
		if _is_unlocked(skill_id) and _can_reach(skill_id) and _door_open(skill_id):
			continue  # daar kun je al gewoon komen
		var rel: Vector2 = (_nodes[skill_id] as Node2D).position - from
		var along: float = rel.dot(_aim_dir)
		if along <= 0.0 or along >= best_t:
			continue
		if absf(rel.cross(_aim_dir)) <= SkillTreeNode.RADIUS + TOKEN_HIT_SLACK:
			best_t = along
			best = skill_id
	return best


## Stap 2: schieten. Raak = (na eventueel "Weet je het zeker?") de skill wordt bereikbaar.
func _fire_token() -> void:
	var target: String = _token_target()
	_show_aim(false)
	if target == "":
		_keepium_message = tr("Mis! Je token is niet gebruikt.")
		_update_popup()
		return
	_select(target)
	# Weinig loot: je kunt er nu geen level in kopen, dus de tak (en je token) is meteen weg.
	var saved_step: int = buy_amount
	buy_amount = 1
	var affordable: bool = int(_buy_plan(target).get("qty", 0)) > 0
	buy_amount = saved_step
	if affordable:
		_apply_token(target)
		return
	_token_pending = target
	if _token_dialog == null:
		_token_dialog = ConfirmationDialog.new()
		_token_dialog.title = tr("Weet je het zeker?")
		_token_dialog.ok_button_text = tr("Toch gebruiken")
		_token_dialog.cancel_button_text = tr("Niet doen")
		_token_dialog.confirmed.connect(func() -> void: _apply_token(_token_pending))
		add_child(_token_dialog)
	_token_dialog.dialog_text = tr("Je hebt te weinig loot om nu een level in %s te kopen.\nDe tak geldt alleen nu: verlaat je de boom zonder te kopen, dan is je token verspild.") \
			% Ssot.get_text(target, "ingame_name", target)
	_token_dialog.popup_centered()


func _apply_token(skill_id: String) -> void:
	if skill_id == "" or _tokens() <= 0 or _has_token(skill_id):
		return
	current_meta.resources[SkillToken.RESOURCE] = _tokens() - 1
	current_meta.token_skills.append(skill_id)
	# Daan (12 dec): na gebruik blijft er geen lijn staan. Koop je niets of loopt de skill weer leeg,
	# dan is de token toch op (zie _expire_tokens).
	if not current_meta.discovered_skills.has(skill_id):
		current_meta.discovered_skills.append(skill_id)
	_keepium_message = tr("Raak! Je kunt nu in deze skill investeren (alleen nu).")
	Sfx.play_ui("skill_token")
	_save_meta()
	update_skill_tree_visuals()
	_select(skill_id)
	_update_popup()


## Token-skills die door verval weer op 0 staan (en ooit punten hadden): tak kwijt.
func _expire_tokens() -> void:
	for skill_id in current_meta.token_skills.duplicate():
		var entry: Variant = current_meta.skills_data.get(skill_id)
		var level: int = _level_of(skill_id)
		if level > 0 and entry is Dictionary:
			entry["token_bought"] = true
		elif level <= 0:
			# Verval tot 0, of nooit gekocht (de tak gold alleen op het moment van inzetten): weg.
			current_meta.token_skills.erase(skill_id)
			if entry is Dictionary:
				entry.erase("token_bought")


## De niet-volle deur die deze skill blokkeert, of "" als hij open is (zie _door_open).
func _blocking_door(skill_id: String) -> String:
	var vision: int = _vision_range()
	var closed_door: String = ""
	var steps: int = 0
	var current: String = _parents.get(skill_id, "")
	while current != "":
		steps += 1
		var is_root: bool = _parents.get(current, "") == ""
		if closed_door != "":
			if steps > vision:
				return closed_door
			if is_root or _level_of(current) > 0:
				return ""
		elif SkillDecay.is_door(current):
			if _door_full(current):
				return ""
			closed_door = current
		elif is_root or _level_of(current) > 0:
			return ""
		current = _parents.get(current, "")
	return closed_door


# --- TEGENPOLEN (Daan, 29 nov) ---
# Twee skills die elkaars tegenpool zijn (kolom skill_exclusive_with: de id van de andere): je kunt
# maar één van de twee hebben. Zodra de ene punten heeft, is de andere op slot. Loopt de ene helemaal
# terug naar 0, dan gaat de andere weer open. De kolom hoeft maar bij één van de twee ingevuld te
# zijn; we kijken beide kanten op.
const EXCLUSIVE_COLUMN := "skill_exclusive_with"


## De tegenpool van deze skill die nu punten heeft (dan zit deze op slot), of "".
func _exclusive_rival(skill_id: String) -> String:
	for other in _nodes:
		if other == skill_id or _level_of(other) <= 0:
			continue
		var mine: String = Ssot.get_text(skill_id, EXCLUSIVE_COLUMN, "").strip_edges()
		var theirs: String = Ssot.get_text(other, EXCLUSIVE_COLUMN, "").strip_edges()
		if mine == other or theirs == skill_id:
			return other
	return ""


func _exclusive_text(skill_id: String) -> String:
	var rival: String = _exclusive_rival(skill_id)
	if rival == "":
		return ""
	return tr("Op slot: tegenpool van %s. Je kunt maar één van de twee hebben (pas open als die op 0 staat).") % \
			Ssot.get_text(rival, "ingame_name", rival)


## Tekst voor de popup: welke deur je eerst moet vullen.
func _door_needed_text(skill_id: String) -> String:
	var door: String = _blocking_door(skill_id)
	if door == "":
		return ""
	return tr("Achter de negatieve deur %s: vul die eerst tot %d, of kijk er met je zichtbereik overheen.") % [
			Ssot.get_text(door, "ingame_name", door), SkillDecay.door_full_points(_difficulty())]


# =========================================================================
# --- INVOER: KOPEN, HOVER, CAMERA ---
# =========================================================================
## Controller: R2 zoomt in, L2 zoomt uit, de rechter stick schuift de boom (zoals rechtermuis slepen).
const PAD_ZOOM_PER_SECOND := 1.5
const PAD_PAN_SPEED := 900.0


func _process(_delta: float) -> void:
	_pad_camera(_delta)
	if _aiming and _nodes.has(_aim_from):
		_update_aim()
	var under: String = _skill_under_mouse()
	if under != _hovered_id:
		if _nodes.has(_hovered_id):
			_nodes[_hovered_id].set_hovered(false)
		_hovered_id = under
		if _nodes.has(_hovered_id):
			_nodes[_hovered_id].set_hovered(true)
		# Met een geselecteerde skill blijft het vak (en zijn melding) gewoon staan.
		if _selected_id == "":
			_keepium_message = ""
			_update_popup()
	if is_instance_valid(skill_popup) and skill_popup.visible and skill_popup is SkillInfoPanel:
		# De popup zit in een CanvasLayer, dus schermcoördinaten (niet die van de camera).
		var anchor: Vector2 = _pin_anchor if _selected_id != "" else get_viewport().get_mouse_position()
		(skill_popup as SkillInfoPanel).place_near(anchor, get_viewport().get_visible_rect().size)


## De skill waar een knop (K, L) op werkt: onder de muis, anders de geselecteerde.
func _target_skill() -> String:
	var under: String = _skill_under_mouse()
	return under if under != "" else _selected_id


func _skill_under_mouse() -> String:
	var mouse: Vector2 = get_global_mouse_position()
	for skill_id in _nodes:
		var node: SkillTreeNode = _nodes[skill_id]
		if node.visible and node.contains_point(mouse):
			return skill_id
	return ""


func _unhandled_input(event: InputEvent) -> void:
	# Koopstap wisselen: Q/E, of L1/R1 op de controller.
	var step_dir: int = 0
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			step_dir = -1
		elif event.keycode == KEY_E:
			step_dir = 1
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step_dir = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step_dir = 1
	if step_dir != 0:
		_change_buy_step(step_dir)
		get_viewport().set_input_as_handled()
		return
	# Infovak compact/uitgebreid: Tab, of Select (Back) op de controller.
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK):
		_toggle_info_expanded()
		get_viewport().set_input_as_handled()
		return
	# Auto-vullen keepium-slot aan/uit: L, Ctrl+klik, of vierkantje (X) op de controller.
	var auto_toggle: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.ctrl_pressed)
	if auto_toggle:
		var auto_target: String = _target_skill()
		if auto_target != "":
			_toggle_keepium_auto(auto_target)
			get_viewport().set_input_as_handled()
		return
	# Keepium-slot aan/uit: K, Shift+klik, of driehoek (Y) op de controller.
	var keep_toggle: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_K) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed)
	if keep_toggle:
		var target: String = _target_skill()
		if target != "":
			_toggle_keepium(target)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var skill_id: String = _skill_under_mouse()
		if skill_id == "" and _selected_id != "":
			_select("")
		if skill_id != "":
			_activate_skill(skill_id)
			get_viewport().set_input_as_handled()


## Wat een klik op een skill doet (ook de "buy"-klik in het infovak): selecteren, uitleggen waarom
## hij op slot zit, vrijspelen (tweede klik) of een koopstap kopen.
func _activate_skill(skill_id: String) -> void:
	var tree_node: SkillTreeNode = _nodes.get(skill_id)
	# Daan (12 dec): eerst selecteren, dan kopen. Ook bij een vrijgespeelde skill koopt pas de tweede klik.
	var was_selected: bool = _selected_id == skill_id
	# Elke klik op een (zichtbare) skill zet het infovak erop vast. Een nog niet vrijgespeelde
	# skill regelt dat hieronder zelf (eerste klik selecteert, tweede speelt vrij).
	if tree_node != null and tree_node.visible and _selected_id != skill_id \
			and (_is_unlocked(skill_id) or not _can_reach(skill_id) or not _door_open(skill_id) \
			or _exclusive_rival(skill_id) != ""):
		_select(skill_id)
	if tree_node != null and tree_node.visible and not _can_reach(skill_id):
		_keepium_message = _needs_parent_text(skill_id)
		_update_popup()
	elif tree_node != null and tree_node.visible and not _door_open(skill_id):
		_keepium_message = _door_needed_text(skill_id)
		_update_popup()
	elif tree_node != null and tree_node.visible and _exclusive_rival(skill_id) != "":
		_keepium_message = _exclusive_text(skill_id)
		_update_popup()
	elif tree_node != null and tree_node.visible and not _is_unlocked(skill_id):
		# Eerste klik selecteert (prijs in de popup), tweede klik op dezelfde skill koopt.
		if _selected_id == skill_id:
			_try_unlock(skill_id)
		else:
			_select(skill_id)
	elif was_selected:
		_try_buy(skill_id)
	else:
		_select(skill_id)


func _input(event: InputEvent) -> void:
	# Richten met een skill token: alles gaat naar het vizier.
	if _aiming:
		var fire: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
				or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A) \
				or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE])
		var stop: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE)
		if fire:
			_fire_token()
			get_viewport().set_input_as_handled()
		elif stop:
			_show_aim(false)
			_keepium_message = tr("Gestopt met richten; je token is niet gebruikt.")
			_update_popup()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
		return
	if _selected_id != "" and ((event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == TOKEN_PAD_BUTTON)):
		_use_token(_selected_id)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		# Eerst de selectie weg (vak volgt weer de muis); pas de volgende Esc gaat terug.
		if _selected_id != "":
			_select("")
			_update_popup()
			get_viewport().set_input_as_handled()
			return
		_on_back_to_main_menu_pressed()
		return
	if not is_instance_valid(tree_camera):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		is_dragging = event.pressed
	if event is InputEventMouseMotion and is_dragging:
		tree_camera.global_position -= event.relative / tree_camera.zoom.x
	if event is InputEventMouseButton and event.is_pressed():
		var current_zoom: float = tree_camera.zoom.x
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			current_zoom = clampf(current_zoom + zoom_speed, min_zoom, max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			current_zoom = clampf(current_zoom - zoom_speed, min_zoom, max_zoom)
		tree_camera.zoom = Vector2(current_zoom, current_zoom)


func _try_buy(skill_id: String) -> void:
	var node: SkillTreeNode = _nodes.get(skill_id)
	if node == null or not node.buyable:
		return
	var current_level: int = _level_of(skill_id)
	var max_level: int = _max_level(skill_id)
	var plan: Dictionary = _buy_plan(skill_id)
	var qty: int = int(plan["qty"])
	if qty <= 0:
		if mini(buy_amount, max_level - current_level) > 0:
			var missing: String = str(plan.get("missing", ""))
			_keepium_message = tr("Prijs klopt niet in de sheet.") if CostText.is_invalid(plan["cost"]) \
					else tr("Niet genoeg %s.") % LootResources.display_name(missing)
			_update_popup()
			Sfx.play_ui("ui_error")
		return
	if not CostText.spend(current_meta, plan["cost"]):
		return  # kan niet: _buy_plan heeft het al gecontroleerd; voor de zekerheid toch niets doen
	# Speellog (ronde 42): wat deze levels er per stat bij geven tegen wat ze kostten.
	PlayLog.skill_bought(skill_id, float(current_level), float(mini(current_level + qty, max_level)), plan["cost"])

	var per_point: Dictionary = CostText.per_point(skill_id)
	var currency: String = str(per_point.keys()[0]) if not per_point.is_empty() else "olrite"
	var data: Dictionary = {"level": 0, "currency": currency, "loss_per_minute": _loss_per_minute(skill_id)}
	var old = current_meta.skills_data.get(skill_id)
	if old is Dictionary:
		data = old.duplicate()
	# Het opgeslagen level kan een kommagetal zijn (verval); dat deel blijft behouden.
	var stored_level: float = float(data.get("level", current_level))
	data["level"] = minf(stored_level + qty, float(max_level))
	data["currency"] = currency  # eerste grondstof van de prijs; alleen ter info (verval gebruikt hem niet)
	data.erase("currency_type")  # oude sleutel (een nummer) uit eerdere saves
	data["loss_per_minute"] = _loss_per_minute(skill_id)
	current_meta.skills_data[skill_id] = data
	if not current_meta.discovered_skills.has(skill_id):
		current_meta.discovered_skills.append(skill_id)
	_keepium_message = "" if qty == buy_amount else tr("%d van %d gekocht (maximum of te weinig loot).") % [qty, buy_amount]

	_save_meta()
	update_skill_tree_visuals()
	_update_popup()
	Sfx.play_ui("skill_buy")


## Wat een klik nu zou kopen: {"qty": aantal levels, "cost": totaalprijs, "missing": grondstof die
## tekort is}. Zoveel als de stap, maar nooit boven het maximum of boven wat je kunt betalen.
func _buy_plan(skill_id: String) -> Dictionary:
	var current_level: int = _level_of(skill_id)
	var wanted: int = mini(buy_amount, _max_level(skill_id) - current_level)
	var per_point: Dictionary = CostText.per_point(skill_id)
	if wanted <= 0 or CostText.is_invalid(per_point):
		return {"qty": 0, "cost": per_point, "missing": ""}
	var missing: String = ""
	# Van groot naar klein: het grootste aantal dat je kunt betalen (hooguit BUY_STEPS max keer rekenen).
	for qty in range(wanted, 0, -1):
		var cost: Dictionary = _price_for(skill_id, current_level, qty)
		if CostText.can_afford(current_meta, cost):
			return {"qty": qty, "cost": cost, "missing": ""}
		if missing == "":
			missing = CostText.first_missing(current_meta, cost)
	return {"qty": 0, "cost": {}, "missing": missing}


## Ronde 38 (Daan): na elke mijlpaal (25, 50, 75, 100 ...) kost een level iets meer:
## × (1 + milestone_cost_step × aantal gehaalde mijlpalen), world/special_settings milestone_cost_step
## (keuze Claude: 0.1 = +10% per mijlpaal) en milestone_every (25). Levels boven 100 (overcharge) daarbovenop
## × overcharge_cost_multiplier, zoals vroeger.
## Tekst voor de popup: hoeveel duurder het na de volgende mijlpaal wordt.
func _milestone_note(skill_id: String) -> String:
	var every: int = maxi(1, roundi(RowSettings.number("world", "milestone_every", 25.0, 1.0, 1000.0)))
	var level: int = _level_of(skill_id)
	var next_ms: int = (floori(float(level) / every) + 1) * every
	if next_ms > _max_level(skill_id) or RowSettings.number("world", "milestone_cost_step", 0.1, 0.0, 5.0) <= 0.0:
		return ""
	return tr("Vanaf level %d: ×%s per level") % [next_ms, String.num(_milestone_factor(next_ms), 2)]


func _milestone_factor(level_index: int) -> float:
	var every: int = maxi(1, roundi(RowSettings.number("world", "milestone_every", 25.0, 1.0, 1000.0)))
	var step: float = RowSettings.number("world", "milestone_cost_step", 0.1, 0.0, 5.0)
	return 1.0 + step * float(floori(float(level_index) / every))


## Prijs per level voor het level NA 'level' (wat de popup als "Per level" laat zien).
func _price_per_level(skill_id: String, level: int) -> Dictionary:
	return _price_for(skill_id, level, 1)


## Totaalprijs van 'qty' levels vanaf 'from_level': per blok tussen twee mijlpalen één keer rekenen.
func _price_for(skill_id: String, from_level: int, qty: int) -> Dictionary:
	var per_point: Dictionary = CostText.per_point(skill_id)
	if CostText.is_invalid(per_point) or qty <= 0:
		return per_point if qty > 0 else {}
	var over_mult: float = maxf(1.0, Ssot.get_number(SETTINGS_ROW, "overcharge_cost_multiplier", 2.5))
	var every: int = maxi(1, roundi(RowSettings.number("world", "milestone_every", 25.0, 1.0, 1000.0)))
	var total: Dictionary = {}
	var level: int = from_level
	var left: int = qty
	while left > 0:
		var block_end: int = (floori(float(level) / every) + 1) * every
		if level < NORMAL_MAX:
			block_end = mini(block_end, NORMAL_MAX)
		var n: int = mini(left, block_end - level)
		var factor: float = _milestone_factor(level) * (over_mult if level >= NORMAL_MAX else 1.0)
		var part: Dictionary = CostText.scaled(per_point, 0, n, factor) if factor > 1.0 else CostText.scaled(per_point, n)
		for id in part:
			total[id] = int(total.get(id, 0)) + int(part[id])
		level += n
		left -= n
	return total


## Volgende of vorige koopstap (×1, ×10, ×25, ×50), en onthouden in de save.
func _change_buy_step(direction: int) -> void:
	var index: int = maxi(0, BUY_STEPS.find(buy_amount))
	index = clampi(index + direction, 0, BUY_STEPS.size() - 1)
	if BUY_STEPS[index] == buy_amount:
		return
	buy_amount = BUY_STEPS[index]
	current_meta.buy_step = buy_amount
	_save_meta()
	_update_popup()


# --- KEEPIUM-SLOT (Daan, 28 nov) ---
# Per skill een slot waar je keepium in stopt. Normal: de skill loopt na de volgende run niet terug.
# Hard: hij loopt tijdens de run langzamer terug (keepium_decay_factor). Easy: nog geen effect.
# Kosten: kolom keepium_slot (skill-rij, anders player_base). Zie SkillDecay.
# Leeghalen geeft het keepium terug, maar niet tijdens een lopende run (dan staat het vast).

func _has_keepium(skill_id: String) -> bool:
	var entry: Variant = current_meta.skills_data.get(skill_id)
	return entry is Dictionary and bool(entry.get("keepium", false))


func _toggle_keepium(skill_id: String) -> void:
	var entry: Variant = current_meta.skills_data.get(skill_id)
	if not entry is Dictionary or _level_of(skill_id) <= 0:
		_keepium_message = tr("Keepium-slot: zet eerst punten in deze skill.")
		_update_popup()
		return
	var cost: int = SkillDecay.keepium_cost(skill_id)
	if bool(entry.get("keepium", false)):
		if RunState.active:
			_keepium_message = tr("Keepium-slot staat vast tot het eind van de run.")
		else:
			entry.erase("keepium")
			current_meta.add_amount("keepium", cost)
			_keepium_message = tr("Keepium-slot leeg: %d keepium terug.") % cost
	elif current_meta.try_spend("keepium", cost):
		entry["keepium"] = true
		_keepium_message = tr("Keepium-slot gevuld (%d keepium).") % cost
	else:
		_keepium_message = tr("Niet genoeg keepium (nodig: %d).") % cost
	_save_meta()
	SkillEffects.refresh_from_save()
	update_skill_tree_visuals()
	_update_popup()


## Auto-vullen: na elke run (Normal/Hard) wordt het slot meteen opnieuw gevuld als er genoeg
## keepium is (SkillDecay.persist_after_run). Aanzetten vult het slot ook meteen, als het leeg is.
func _toggle_keepium_auto(skill_id: String) -> void:
	var entry: Variant = current_meta.skills_data.get(skill_id)
	if not entry is Dictionary or _level_of(skill_id) <= 0:
		_keepium_message = tr("Auto-vullen: zet eerst punten in deze skill.")
		_update_popup()
		return
	if bool(entry.get("keepium_auto", false)):
		entry.erase("keepium_auto")
		_keepium_message = tr("Auto-vullen uit.")
	else:
		entry["keepium_auto"] = true
		_keepium_message = tr("Auto-vullen aan.")
		if not bool(entry.get("keepium", false)):
			if current_meta.try_spend("keepium", SkillDecay.keepium_cost(skill_id)):
				entry["keepium"] = true
				_keepium_message += tr(" Slot meteen gevuld.")
			else:
				_keepium_message += tr(" Nu niet genoeg keepium; na de volgende run opnieuw geprobeerd.")
	_save_meta()
	SkillEffects.refresh_from_save()
	update_skill_tree_visuals()
	_update_popup()


# --- EENMALIG VRIJSPELEN (Daan, 28 nov; prijs als tekst sinds 3 dec) ---
# Kolom cost_unlock op de skill-rij, bijvoorbeeld "olrite 20; metal 30; circuitry 10" (CostText.unlock).
# Leeg = de oude losse kolommen per grondstof, en zijn die ook leeg: altijd vrijgespeeld.
# Klik op een zichtbare, nog niet vrijgespeelde skill = selecteren, tweede klik = betalen.
# Daarna is hij ontdekt en kun je er punten in zetten. Een fout in de prijs = niet vrij te spelen.

func _unlock_cost(skill_id: String) -> Dictionary:
	return CostText.unlock(skill_id)


func _is_unlocked(skill_id: String) -> bool:
	return current_meta.unlocked_skills.has(skill_id) or current_meta.discovered_skills.has(skill_id) \
			or _unlock_cost(skill_id).is_empty()


func _select(skill_id: String) -> void:
	if skill_id != "":
		_pin_anchor = get_viewport().get_mouse_position()
	if _nodes.has(_selected_id):
		_nodes[_selected_id].set_selected(false)
	_selected_id = skill_id
	if _nodes.has(_selected_id):
		_nodes[_selected_id].set_selected(true)
	_keepium_message = ""
	_update_popup()


func _try_unlock(skill_id: String) -> void:
	var cost: Dictionary = _unlock_cost(skill_id)
	if CostText.is_invalid(cost):
		_keepium_message = tr("De vrijspeelprijs klopt niet in de sheet.")
		_update_popup()
		return
	# CostText.spend controleert eerst alles en schrijft dan pas af: nooit half betalen.
	if not CostText.spend(current_meta, cost):
		_keepium_message = tr("Niet genoeg %s om vrij te spelen.") % LootResources.display_name(CostText.first_missing(current_meta, cost))
		_update_popup()
		return
	current_meta.unlocked_skills.append(skill_id)
	Discovery.note("unlock", skill_id)  # pop-up "Nieuw gevonden" (ronde 32)
	# Geselecteerd laten: het vak blijft staan, de volgende klik zet punten.
	if not current_meta.discovered_skills.has(skill_id):
		current_meta.discovered_skills.append(skill_id)
	_keepium_message = tr("Vrijgespeeld! Klik opnieuw om punten te zetten.")
	_save_meta()
	update_skill_tree_visuals()
	_update_popup()


func _cost_list_text(cost: Dictionary) -> String:
	return CostText.describe(cost)


func _loss_per_minute(skill_id: String) -> int:
	return int(Ssot.get_number(skill_id, "base_decay_per_minute",
			Ssot.get_number("player_base", "base_decay_per_minute", 1.0)))


## Vervangt het oude, kale SkillPopup (scene) door het SkillInfoPanel, op dezelfde plek in de HUD.
func _replace_popup() -> void:
	var panel := SkillInfoPanel.new()
	panel.name = "SkillInfoPanel"
	var holder: Node = skill_popup.get_parent() if is_instance_valid(skill_popup) else null
	if holder == null:
		holder = find_child("Hud", true, false)
	if holder == null:
		holder = self
	if is_instance_valid(skill_popup):
		skill_popup.queue_free()
	panel.expanded = current_meta.skill_info_expanded if current_meta != null else false
	panel.expanded_toggled.connect(_on_info_expanded_toggled)
	panel.action_requested.connect(_on_info_action)
	holder.add_child(panel)
	skill_popup = panel


## Compact/uitgebreid gewisseld (knop in het vak, Tab of Select): onthouden in de save.
func _on_info_expanded_toggled(is_expanded: bool) -> void:
	if current_meta == null or current_meta.skill_info_expanded == is_expanded:
		return
	current_meta.skill_info_expanded = is_expanded
	_save_meta()


## Klik op een handigheidje in het (vastgezette) infovak. Doet hetzelfde als de toetsen:
##   keepium = K / Shift+klik / driehoek, keepium_auto = L / Ctrl+klik / vierkantje,
##   buy = nog een keer op de geselecteerde skill klikken (vrijspelen of één koopstap),
##   step_next = volgende koopstap, na ×50 weer ×1 (Q/E en L1/R1 stoppen aan de randen).
func _on_info_action(action: String) -> void:
	if _selected_id == "" or not _nodes.has(_selected_id):
		return
	match action:
		"keepium":
			_toggle_keepium(_selected_id)
		"keepium_auto":
			_toggle_keepium_auto(_selected_id)
		"buy":
			_activate_skill(_selected_id)
		"step_next":
			var index: int = maxi(0, BUY_STEPS.find(buy_amount))
			_change_buy_step(1 if index < BUY_STEPS.size() - 1 else -(BUY_STEPS.size() - 1))
		_:
			push_warning("SkillTree: onbekende actie uit het infovak: " + action)


func _toggle_info_expanded() -> void:
	if not (skill_popup is SkillInfoPanel):
		return
	var panel := skill_popup as SkillInfoPanel
	panel.set_expanded(not panel.expanded)
	_on_info_expanded_toggled(panel.expanded)


## Soort en tier als tekst, bijvoorbeeld "Soort: wapen · Tier 2".
func _kind_text(skill_id: String) -> String:
	var kind: String = Ssot.get_text(skill_id, KIND_COLUMN, "").strip_edges().to_lower()
	if kind == "":
		kind = FALLBACK_KIND.get(skill_id, "overig")
	var text: String = tr("Soort: ") + kind
	var tier: int = roundi(Ssot.get_number(skill_id, "skill_tier", 0.0))
	if tier > 0:
		text += tr(" · Tier %d") % tier
	if SkillDecay.is_door(skill_id):
		text += tr(" · Negatieve deur")
	return text


## Alles wat het infovak laat zien, in vaste vakken (zie SkillInfoPanel).
func _update_popup() -> void:
	if not is_instance_valid(skill_popup) or not (skill_popup is SkillInfoPanel):
		return
	# Geselecteerd = dat vak blijft staan; anders de skill onder de muis.
	var id: String = _selected_id if _selected_id != "" else _hovered_id
	if not _nodes.has(id):
		skill_popup.visible = false
		return
	var node: SkillTreeNode = _nodes[id]
	var unlocked: bool = _is_unlocked(id)
	var room: int = _max_level(id) - _level_of(id)
	var data: Dictionary = {
		"discovered": node.discovered,
		"level": node.level,
		"max_level": node.max_level,
		"accent": _kind_color(id) if not SkillDecay.is_door(id) else SkillTreeNode.DOOR_RING_COLOR.lightened(0.3),
		"unlock_cost": _unlock_cost(id),
		"unlock_needed": not unlocked,
		"per_point": _price_per_level(id, _level_of(id)),
		"per_point_note": _milestone_note(id),
		"room": room,
		"step": buy_amount,
		"message": _keepium_message,
		"pinned": _selected_id != "",
	}
	if node.discovered:
		data["title"] = node.display_name
		data["kind_text"] = _kind_text(id)
		data["description"] = Ssot.get_text(id, "skill_pop_up_info", Ssot.get_text(id, "description", ""))
	else:
		data["title"] = tr("Onbekende skill")
		data["description"] = tr("Zet er een punt in om te ontdekken wat dit is.") if unlocked \
				else tr("Speel hem vrij om te ontdekken wat dit is.")
	if unlocked and room > 0:
		var plan: Dictionary = _buy_plan(id)
		data["step_qty"] = int(plan["qty"])
		data["step_cost"] = plan["cost"]
		data["step_missing"] = str(plan.get("missing", ""))

	# Status: eerst alle redenen waarom hij op slot zit (in woorden).
	var lock_lines: Array = []
	if not _can_reach(id):
		lock_lines.append(_needs_parent_text(id).trim_prefix(tr("Op slot: ")))
	elif not _door_open(id):
		lock_lines.append(_door_needed_text(id))
	if _exclusive_rival(id) != "":
		lock_lines.append(_exclusive_text(id).trim_prefix(tr("Op slot: ")))
	if not lock_lines.is_empty():
		data["status_tone"] = "bad"
		data["status_title"] = tr("OP SLOT")
		data["status_lines"] = lock_lines
		data["hint"] = tr("Nu niet te kopen of vrij te spelen.")
		if _tokens() > 0 and _exclusive_rival(id) == "":
			data["hint"] = tr("Skill token (je hebt er %d): selecteer een skill met punten, druk T / △ en schiet deze kant op.") % _tokens()
	elif not unlocked:
		data["status_tone"] = "warn"
		data["status_title"] = tr("NOG VRIJ TE SPELEN")
		data["status_lines"] = ["Eén keer betalen; daarna kun je er punten in zetten."]
		data["hint"] = tr("Klik nog een keer om vrij te spelen.") if _selected_id == id else tr("Klik om te selecteren (prijs hieronder).")
	elif room <= 0:
		data["status_tone"] = "info"
		data["status_title"] = tr("MAXIMUM BEREIKT")
		data["status_lines"] = ["Hoger kan alleen met Overcharge."] if _level_of(id) >= NORMAL_MAX \
				and id != OVERCHARGE_ID and not SkillDecay.is_door(id) and not _can_overcharge(id) else []
		data["hint"] = ""
	else:
		var qty: int = int(data.get("step_qty", 0))
		data["status_tone"] = "ok" if qty > 0 else "warn"
		data["status_title"] = tr("TE KOOP") if qty > 0 else tr("TE KOOP, MAAR TE WEINIG LOOT")
		data["status_lines"] = []
		if qty <= 0:
			data["hint"] = ""
		elif _selected_id == id:
			data["hint"] = tr("Klik nog een keer: +%d level%s kopen.") % [qty, "" if qty == 1 else "s"]
		else:
			data["hint"] = tr("Klik om te selecteren, daarna nog een keer om te kopen.")

	# Extra: negatieve deur en overcharge.
	var extra: Array = []
	if SkillDecay.is_door(id):
		extra.append(tr("Negatieve deur: vol bij %d. Loopt terug met %d punten per %d minuten.") % [
				SkillDecay.door_full_points(_difficulty()), roundi(SkillDecay.door_loss(SkillDecay.door_interval_seconds())),
				roundi(SkillDecay.door_interval_seconds() / 60.0)])
	elif _level_of(id) >= NORMAL_MAX and id != OVERCHARGE_ID:
		extra.append(tr("Overcharge: %d van %d skills boven 100. Levels boven 100 kosten %s× zoveel.") % [
				_overcharge_used(), _overcharge_slots(), str(Ssot.get_number(SETTINGS_ROW, "overcharge_cost_multiplier", 2.5))])
	if _tokens() > 0 and (_level_of(id) > 0 or _parents.get(id, "") == ""):
		extra.append(tr("Skill token (%d): druk T / △ om vanuit hier een tak te schieten.") % _tokens())
	data["extra_lines"] = extra

	# Keepium-slot (alleen als je weet wat de skill is).
	if node.discovered:
		var entry: Variant = current_meta.skills_data.get(id)
		data["keepium"] = {
			"filled": _has_keepium(id),
			"cost": SkillDecay.keepium_cost(id),
			"auto": entry is Dictionary and bool(entry.get("keepium_auto", false)),
		}
	(skill_popup as SkillInfoPanel).show_info(data, current_meta)


# =========================================================================
# --- OPSLAAN ---
# =========================================================================
func _load_meta() -> MetaProgress:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	var meta: MetaProgress = save_system.get_loaded_meta_progress() as MetaProgress
	return meta if meta else MetaProgress.new()


func _save_meta() -> void:
	var save_system = load("res://Systems/SaveSystem.gd").new()
	save_system.save_meta_progress(current_meta)


## Nieuwe save (of een oude save van voor deze boom): kies één keer een seed en sla die meteen op,
## zodat de boom bij elke keer openen hetzelfde blijft.
func _ensure_tree_seed() -> void:
	if current_meta.tree_seed != 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	current_meta.tree_seed = rng.randi_range(1, 2147483646)
	_save_meta()


## Skills met punten uit een oudere save tellen als ontdekt.
func _mark_bought_as_discovered() -> void:
	for skill_id in current_meta.skills_data:
		if _level_of(skill_id) > 0 and not current_meta.discovered_skills.has(skill_id):
			current_meta.discovered_skills.append(skill_id)


func _on_back_to_main_menu_pressed() -> void:
	_save_meta()
	get_tree().change_scene_to_file("res://Systems/main_menu.tscn")


func _pad_camera(delta: float) -> void:
	if not is_instance_valid(tree_camera):
		return
	# Ronde 37 (Daan): de boom verschuiven met WASD (en de pijltjes), net als slepen met rechts.
	# Niet zolang een tekstvak of keuzevenster de toetsen nodig heeft (dan heeft iets de focus).
	var focus: Control = get_viewport().gui_get_focus_owner()
	if not (focus is LineEdit or focus is TextEdit) and get_node_or_null("SkillTreeTutorial") == null:
		var keys := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		if keys != Vector2.ZERO:
			tree_camera.global_position += keys.normalized() * PAD_PAN_SPEED * delta / tree_camera.zoom.x
	if not InputDevice.using_pad():
		return
	var zoom_in: float = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	var zoom_out: float = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	var change: float = (zoom_in - zoom_out) * PAD_ZOOM_PER_SECOND * delta
	if absf(change) > 0.0001:
		var z: float = clampf(tree_camera.zoom.x * (1.0 + change), min_zoom, max_zoom)
		tree_camera.zoom = Vector2(z, z)
	var stick: Vector2 = InputDevice.aim_vector()
	if stick != Vector2.ZERO:
		tree_camera.global_position += stick * PAD_PAN_SPEED * delta / tree_camera.zoom.x


# =========================================================================
# --- LOADOUT: welke 4 wapens gaan mee (Daan, 4 dec) ---
# =========================================================================
# Alleen zichtbaar bij meer dan 4 vrijgespeelde wapens (anders gaan ze allemaal mee).
# Vakken: boven, rechts, onder, links (zoals het wapenwiel). Klik = volgend wapen, rechtsklik = vorig;
# met de controller: muisje met de linker stick, kruisje = volgend. Leeg mag, minstens één wapen.
# Regels en controle: WeaponUnlocks. Opslaan: MetaProgress.loadout.

const LOADOUT_ARROWS: Array[String] = ["▲", "▶", "▼", "◀"]
var _loadout_panel: PanelContainer = null
var _loadout_buttons: Array[Button] = []


## Ronde 37: knop met de lijst achievements (AchievementsPanel), in dezelfde HUD-laag als het loadout.
func _build_achievements_button() -> void:
	var holder: Node = skill_popup.get_parent() if is_instance_valid(skill_popup) else self
	var panel := AchievementsPanel.new()
	panel.name = "AchievementsPanel"
	holder.add_child(panel)


func _build_loadout_panel() -> void:
	var holder: Node = skill_popup.get_parent() if is_instance_valid(skill_popup) else find_child("Hud", true, false)
	if holder == null:
		holder = self
	_loadout_panel = PanelContainer.new()
	_loadout_panel.name = "LoadoutPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.10, 0.9)
	style.border_color = Color(0.55, 0.75, 1.0, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	_loadout_panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_loadout_panel.add_child(box)
	var title := Label.new()
	title.text = tr("Loadout volgende run")
	title.add_theme_font_size_override("font_size", GameSettings.font_px(16))
	box.add_child(title)
	var help := Label.new()
	help.text = tr("Klik = volgend wapen, rechtsklik = vorig. Leeg mag.")
	help.add_theme_font_size_override("font_size", GameSettings.font_px(12))
	help.modulate = Color(1, 1, 1, 0.6)
	box.add_child(help)
	for slot in WeaponUnlocks.SLOT_COUNT:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(240, 0)
		button.focus_mode = Control.FOCUS_NONE
		button.gui_input.connect(_on_loadout_input.bind(slot, button))
		box.add_child(button)
		_loadout_buttons.append(button)
	holder.add_child(_loadout_panel)
	# Linksonder, met wat ruimte tot de rand.
	_loadout_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_loadout_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _on_loadout_input(event: InputEvent, slot: int, button: Button) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index != MOUSE_BUTTON_LEFT and click.button_index != MOUSE_BUTTON_RIGHT:
		return
	button.accept_event()
	WeaponUnlocks.cycle_slot(current_meta, slot, 1 if click.button_index == MOUSE_BUTTON_LEFT else -1)
	_save_meta()
	_refresh_loadout()


func _refresh_loadout() -> void:
	if _loadout_panel == null:
		return
	# Ronde 37 (Daan: "ik kan het loadout-schermpje niet meer zien"): altijd tonen. Met vier of minder
	# wapens staan ze er vanzelf in; klikken doet dan niets nieuws, maar je ziet wat je meeneemt.
	_loadout_panel.visible = true
	var slots: Array = WeaponUnlocks.start_slots(current_meta)
	for slot in _loadout_buttons.size():
		var weapon_id: String = str(slots[slot])
		var weapon_name: String = Ssot.get_text(weapon_id, "ingame_name", weapon_id) if weapon_id != "" else tr("leeg")
		_loadout_buttons[slot].text = "%s  %s" % [LOADOUT_ARROWS[slot], weapon_name]
