extends CanvasLayer
## WeaponWheel – laat de vier wapenvakken zien als je wisselt (scrollen of 1 t/m 4).
## Met show_wheel(true) toont hetzelfde wiel de vier modulevakken (Alt + scrollen).
##
## De speler maakt dit zelf aan (Player.gd). Na een wissel is het wiel even zichtbaar
## en verdwijnt het weer. Vakken: 1 = boven, 2 = rechts, 3 = onder, 4 = links.

const SHOW_SECONDS := 1.5
const RADIUS := 90.0
const SLOT_SIZE := Vector2(170.0, 52.0)  # hoger voor de magazijnregel (12 dec)
## Richting van elk vak vanuit het midden: boven, rechts, onder, links.
const DIRECTIONS: Array = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const COLOR_SELECTED := Color(1.0, 0.8, 0.2, 0.95)
const COLOR_FILLED := Color(0.15, 0.15, 0.15, 0.85)
const COLOR_EMPTY := Color(0.15, 0.15, 0.15, 0.4)
## Module die uit staat (zit er wel in, doet niets).
const COLOR_OFF := Color(0.45, 0.1, 0.1, 0.85)

var _root: Control
var _panels: Array = []
var _labels: Array = []
var _timer: float = 0.0
## true = het wiel toont de scheepsmodules in plaats van de wapens.
var _show_modules: bool = false


func _ready() -> void:
	layer = 50
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	for slot in DIRECTIONS.size():
		var panel: Panel = Panel.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.size = SLOT_SIZE
		_root.add_child(panel)
		var label: Label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size = SLOT_SIZE
		panel.add_child(label)
		_panels.append(panel)
		_labels.append(label)
	_root.visible = false


## Toon het wiel even (na een wissel of een druk op 1 t/m 4). modules = true: de modulevakken.
func show_wheel(modules: bool = false) -> void:
	_show_modules = modules
	refresh()
	_root.visible = true
	_timer = GameSettings.text_seconds(SHOW_SECONDS)


## Plek van het wiel (Daan, 6 dec): nooit meer over het schip heen. Wapens linksonder, modules
## rechtsonder (boven het itemvak, dat ook rechtsonder staat).
const CORNER_MARGIN := Vector2(30.0, 30.0)

func _wheel_center() -> Vector2:
	var screen: Vector2 = _root.get_viewport_rect().size
	var half: Vector2 = Vector2(RADIUS + SLOT_SIZE.x * 0.5, RADIUS + SLOT_SIZE.y * 0.5)
	if _show_modules:
		# Daan 7 dec: precies gespiegeld aan het wapenwiel (het itemvak staat nu midden onderin).
		return Vector2(screen.x - CORNER_MARGIN.x - half.x, screen.y - CORNER_MARGIN.y - half.y)
	return Vector2(CORNER_MARGIN.x + half.x, screen.y - CORNER_MARGIN.y - half.y)


func refresh() -> void:
	var center: Vector2 = _wheel_center()
	for slot in _panels.size():
		var panel: Panel = _panels[slot]
		var slots: Array = RunState.module_slots if _show_modules else RunState.weapon_slots
		var selected: int = RunState.module_selected if _show_modules else RunState.weapon_selected
		var weapon: String = str(slots[slot])
		panel.position = center + DIRECTIONS[slot] * RADIUS - SLOT_SIZE / 2.0
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.set_corner_radius_all(6)
		var off: bool = _show_modules and weapon != "" and not RunState.module_active(slot)
		if slot == selected and weapon != "":
			style.bg_color = COLOR_SELECTED
		elif off:
			style.bg_color = COLOR_OFF
		elif weapon != "":
			style.bg_color = COLOR_FILLED
		else:
			style.bg_color = COLOR_EMPTY
		panel.add_theme_stylebox_override("panel", style)
		var weapon_name: String = "leeg"
		if weapon != "":
			weapon_name = ShipModules.display_name(weapon) if _show_modules else Ssot.get_text(weapon, "ingame_name", weapon)
		if off:
			weapon_name += " (uit)"
		# Magazijn per vak (Daan, plan ronde 22): "12/12 ×∞" of "×N" voor gevonden wapens. Alleen bij
		# refresh (wisselen), niet elke frame: SsotWeapon rekenen kost wat.
		if not _show_modules and weapon != "":
			var clip: int = RunState.clip_of(weapon)
			if clip > 0:
				var reloads: int = RunState.reloads_left(weapon, clip)
				weapon_name += "\n%d/%d ×%s" % [RunState.mag_left(weapon, clip), clip, "∞" if reloads < 0 else str(reloads)]
		# Modules hebben geen cijfertoets, dus daar geen nummer ervoor.
		_labels[slot].text = weapon_name if _show_modules else "%d  %s" % [slot + 1, weapon_name]
		_labels[slot].add_theme_color_override("font_color", Color.BLACK if slot == selected and weapon != "" else Color.WHITE)


func _process(delta: float) -> void:
	if not _root.visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_root.visible = false
