extends Area2D
class_name WeaponPickup
## WeaponPickup – een wapen dat in de kamer ligt en opgepakt kan worden.
##
## - Vlieg erover: is er een leeg wapenvak, dan pak je het meteen op.
## - Zijn alle vier de vakken vol: druk op F (gebruik-knop) om het wapen dat je nu vasthoudt te ruilen.
##   Dat wapen valt dan op deze plek op de grond en blijft daar liggen.
## - Een opgepakt wapen wordt meteen gekozen.
## - Een wapen dat je al hebt, pak je niet nog een keer op.
## De kamer onthoudt waar een wapen ligt (groep "saveable"), net als loot.
##
## SCHEEPSMODULES (ShipModules) gebruiken hetzelfde script en dezelfde scene: is_module = true.
## Dan gaat alles via de modulevakken (RunState.module_slots) in plaats van de wapenvakken,
## heeft het blokje de kleur van de module, en staat er "Module:" voor de naam.
## weapon_id is dan het module-id (bijvoorbeeld "damage_heat"). Dezelfde module mag je vaker hebben,
## dus "Heb je al" geldt alleen voor wapens.
##
## endless (testkamer): na oppakken ligt er meteen weer een nieuwe op dezelfde plek, zodat je bijvoorbeeld
## 4× dezelfde module kunt pakken. Wat je bij een ruil laat vallen, komt dan op drop_offset ernaast
## te liggen (anders ligt het precies op de voorraad).

const SCENE_PATH := "res://Entities/Loot/weapon_pickup.tscn"
## De gebruik-knop (voorlopig F).
## Ruilen: actie InputDevice.SWAP_ITEM (F of vierkantje, Daan 7 dec).
const SWAP_KEY := KEY_F
## Even wachten voordat je een net gevallen wapen kunt oppakken of ruilen.
const PICKUP_DELAY := 0.6

var weapon_id: String = ""
## true = dit is een scheepsmodule, geen wapen. Zet dit vóór add_child (spawn_module doet dat).
var is_module: bool = false
## Testkamer: oneindige voorraad (zie boven). Zet dit vóór add_child.
var endless: bool = false
var drop_offset: Vector2 = Vector2.ZERO
## WINKEL (Daan, 5 dec, zie ShopRoom): met een prijs pak je hem niet zomaar op; je koopt hem met F /
## driehoekje, betaald uit de buit van deze run (RunState.loot). Leeg = gratis (gewoon oppakken).
var price: Dictionary = {}
## Munitie (Daan, 7 dec (17)): hoeveel schoten dit wapen nog heeft als je het opraapt.
## AMMO_UNSET = vol (base_ammo uit de SSoT), -1 = oneindig (gekocht in de winkel en weer neergelegd).
## Wapens uit de winkel en wapens die je in de skill tree hebt vrijgespeeld zijn altijd oneindig.
const AMMO_UNSET := -2
var ammo: int = AMMO_UNSET
## Een eenmalig item in plaats van een wapen of module (ItemSlots.SINGLE_USE); gaat naar het itemvak.
var is_item: bool = false
## Kleur van een module-blokje (alleen uiterlijk, geen balanswaarde).
const MODULE_COLOR := Color(0.3, 0.85, 1.0, 1.0)
var _player_inside: Node2D = null
var _delay: float = PICKUP_DELAY
var _swap_key_was_down: bool = true

@onready var name_label: Label = get_node_or_null("NameLabel")
@onready var hint_label: Label = get_node_or_null("HintLabel")


## Pick-ups liggen nooit over elkaar (plan items, gebouwd 7 dec): wie te dicht bij een ander ligt, schuift
## een stukje weg. game_room roept dit een paar keer per seconde aan (niet elk frame). Winkelwaar en de
## testkamervoorraad blijven staan (de rest schuift dan weg van hen). Tijdens Floor Manager niet: die legt
## ze zelf netjes in een ring.
const MIN_SPACING := 64.0
const SPREAD_STEP := 12.0

static func spread_all(tree: SceneTree) -> void:
	if tree == null or FloorManager.vacuum_active():
		return
	var list: Array = tree.get_nodes_in_group("weapon_pickups")
	if list.size() < 2 or list.size() > 200:
		return  # niets te doen, of veel te veel (veiligheidsgrens voor de rekentijd)
	var room: Vector2 = RoomBounds.size()
	for i in list.size():
		var a: Node2D = list[i] as Node2D
		if a == null or not is_instance_valid(a) or a.is_queued_for_deletion() or _fixed(a):
			continue
		var shove: Vector2 = Vector2.ZERO
		for j in list.size():
			if i == j:
				continue
			var b: Node2D = list[j] as Node2D
			if b == null or not is_instance_valid(b):
				continue
			var offset: Vector2 = a.global_position - b.global_position
			var d: float = offset.length()
			if d >= MIN_SPACING:
				continue
			# Precies op elkaar: een vaste kant kiezen (op volgorde), anders zouden ze samen blijven.
			var away: Vector2 = offset / d if d > 0.5 else Vector2.from_angle(float(i) * 2.39996)
			shove += away * (MIN_SPACING - d)
		if shove != Vector2.ZERO:
			a.global_position = (a.global_position + shove.limit_length(SPREAD_STEP)).clamp(Vector2(40, 40), room - Vector2(40, 40))


static func _fixed(node: Node) -> bool:
	return ("price" in node and node.price is Dictionary and not (node.price as Dictionary).is_empty()) \
			or ("endless" in node and bool(node.endless))


## Maakt een wapen op de grond en zet het in 'parent'. Geeft het nieuwe wapen terug.
static func spawn(parent: Node, id: String, at: Vector2, item: bool = false, cost: Dictionary = {}) -> Node:
	var scene: PackedScene = load(SCENE_PATH)
	if scene == null or not is_instance_valid(parent) or id == "":
		return null
	var pickup: Node = scene.instantiate()
	pickup.weapon_id = id
	pickup.is_item = item
	pickup.price = cost
	pickup.position = at
	parent.add_child(pickup)
	return pickup


## Maakt een scheepsmodule op de grond (zelfde scene als een wapen). Geeft hem terug.
static func spawn_module(parent: Node, id: String, at: Vector2) -> Node:
	if not ShipModules.is_module(id):
		return null
	var scene: PackedScene = load(SCENE_PATH)
	if scene == null or not is_instance_valid(parent):
		return null
	var pickup: Node = scene.instantiate()
	pickup.weapon_id = id
	pickup.is_module = true
	pickup.position = at
	parent.add_child(pickup)
	return pickup


func _ready() -> void:
	add_to_group("saveable")
	add_to_group("weapon_pickups")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	# De speler heeft geen eigen botsvorm op zijn CharacterBody2D, alleen een Area2D (groep "player").
	# Daarom luisteren we ook naar areas; die geven we door als de speler zelf.
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	# Leesbaar bij elke camerazoom (schaal en plek: _layout_labels, vanuit _refresh_labels).
	_refresh_labels()


## Magneet op de grond (Daan 7 dec): het plaatje wisselt steeds tussen de vier magneten, want je weet
## pas welke je krijgt als je hem oppakt (MagnetItems.activate kiest willekeurig).
const MAGNET_CYCLE_SECONDS := 0.35
var _magnet_cycle_left: float = 0.0
var _magnet_cycle_index: int = 0

func _cycle_magnet_icon(delta: float) -> void:
	_magnet_cycle_left -= delta
	if _magnet_cycle_left > 0.0:
		return
	_magnet_cycle_left = MAGNET_CYCLE_SECONDS
	_magnet_cycle_index = (_magnet_cycle_index + 1) % MagnetItems.IDS.size()
	var icon: Sprite2D = get_node_or_null("Icon") as Sprite2D
	var path: String = PlaceholderArt.placeholder_path("Items", str(MagnetItems.IDS[_magnet_cycle_index]))
	if icon != null and path != "":
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			icon.texture = tex


func _process(delta: float) -> void:
	if is_item and MagnetItems.is_magnet(weapon_id):
		_cycle_magnet_icon(delta)
	_delay = maxf(0.0, _delay - delta)
	if not is_instance_valid(_player_inside):
		_player_inside = null
		return
	if _delay > 0.0:
		return
	# Ruilen alleen bij een nieuwe druk op F (niet door hem ingedrukt te houden).
	var swap_down: bool = _swap_down()
	if swap_down and not _swap_key_was_down:
		_try_pickup(true)
	_swap_key_was_down = swap_down


static func _swap_down() -> bool:
	if InputMap.has_action(InputDevice.SWAP_ITEM):
		# Vierkantje met L1 (modulemodus) = module droppen, niet ruilen.
		if InputMap.has_action(InputDevice.MODULE_MODIFIER) and Input.is_action_pressed(InputDevice.MODULE_MODIFIER):
			return false
		return Input.is_action_pressed(InputDevice.SWAP_ITEM)
	return Input.is_key_pressed(SWAP_KEY)


func _on_body_entered(body: Node2D) -> void:
	if not _is_player(body):
		return
	_player_inside = body
	_swap_key_was_down = _swap_down()
	if _delay <= 0.0:
		_try_pickup(false)
	_refresh_labels()


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("player"):
		_on_body_entered(area.get_parent())


func _on_area_exited(area: Area2D) -> void:
	if area.is_in_group("player"):
		_on_body_exited(area.get_parent())


func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		_player_inside = null
		_refresh_labels()


## De speler zelf (Game.active_player) of iets in de groep "player". De groep zit op de Area2D van de
## speler, niet op zijn lichaam; _on_area_entered geeft het lichaam door, daarom ook de eerste check.
func _is_player(body: Node) -> bool:
	return is_instance_valid(body) and (body == Game.active_player or body.is_in_group("player"))


## Winkel: prijs zetten (na spawn_module, of later).
func set_price(cost: Dictionary) -> void:
	price = cost
	_refresh_labels()


## Kan de speler dit betalen met de buit van deze run?
func _can_pay() -> bool:
	if price.is_empty():
		return true
	if CostText.is_invalid(price):
		return false  # kapotte prijs in de sheet: nooit gratis
	for id in price:
		if RunState.get_loot(str(id)) < int(price[id]):
			return false
	return true


func _pay() -> void:
	for id in price:
		RunState.add_loot(str(id), -int(price[id]))
	price = {}


func _try_pickup(swap: bool) -> void:
	# Een wapen dat je al hebt (gratis, niet in de winkel): omzetten in energie en metal (Daan, 5 dec).
	if weapon_id != "" and not endless and not is_module and not is_item and price.is_empty() and RunState.has_weapon(weapon_id):
		if RunState.ammo_left(weapon_id) >= 0 and _ammo_on_pickup(false) > 0:
			_add_duplicate_ammo()
			return
		# Ronde 37 (Daan): een gekocht wapen (oneindig munitie) gaat een level omhoog. Op het maximum:
		# zoals vroeger omzetten in energie en metal.
		if RunState.ammo_left(weapon_id) < 0 and RunState.level_up_weapon(weapon_id):
			_level_up_done()
			return
		_convert_duplicate()
		return
	if weapon_id == "" or _already_have():
		_refresh_labels()
		return
	# Gekocht = oneindig munitie (Daan, 7 dec (17)); _pay() maakt de prijs leeg, dus eerst onthouden.
	var bought: bool = not price.is_empty()
	# Winkel: alleen kopen met de knop, en alleen als je genoeg hebt.
	if not price.is_empty():
		if not swap:
			_refresh_labels()
			return
		if not _can_pay():
			_refresh_labels(tr("Te duur"))
			Sfx.play_ui("shop_deny")
			return
		Sfx.play_ui("shop_buy")
		if is_item:
			_pay()
			_take_item(true)
			return
		var free_slot: bool = RunState.module_slots.has("") if is_module else RunState.weapon_slots.has("")
		_pay()
		if free_slot:
			swap = false  # er is plek: gewoon oppakken hieronder
	if is_item:
		_take_item(swap)
		return
	# Een leeg vak? Dan meteen oppakken.
	var slot: int = RunState.add_module(weapon_id) if is_module else RunState.add_weapon(weapon_id)
	if slot >= 0 and not is_module:
		RunState.give_weapon_ammo(weapon_id, _ammo_on_pickup(bought))
	if slot >= 0:
		_tell_player()
		_restock()
		queue_free()
		return
	if not swap:
		_refresh_labels()
		return
	# Alles vol: ruil met het wapen (of de module) dat de speler nu gekozen heeft.
	var dropped_ammo: int = -1 if is_module else RunState.total_ammo(RunState.selected_weapon())
	var new_ammo: int = -1 if is_module else _ammo_on_pickup(bought)
	var dropped: String = RunState.replace_selected_module(weapon_id) if is_module else RunState.replace_selected_weapon(weapon_id)
	if dropped == "":
		_refresh_labels()
		return
	if not is_module:
		RunState.give_weapon_ammo(weapon_id, new_ammo)
	var drop_at: Vector2 = position + (drop_offset if endless else Vector2.ZERO)
	var new_pickup: Node = spawn_module(get_parent(), dropped, drop_at) if is_module else spawn(get_parent(), dropped, drop_at)
	if new_pickup != null:
		new_pickup._delay = PICKUP_DELAY
		if not is_module:
			new_pickup.ammo = dropped_ammo  # wat er nog in zat (-1 = oneindig, bijv. gekocht)
			new_pickup._refresh_labels()
	_tell_player()
	_restock()
	queue_free()


## Testkamer: een nieuwe op dezelfde plek. Pas oppakbaar als je er opnieuw overheen vliegt.
## Uitgesteld toevoegen (call_deferred): dit kan midden in een botsingssignaal gebeuren, en dan mag
## Godot geen nieuwe Area2D in de wereld zetten.
func _restock() -> void:
	var parent: Node = get_parent()
	if not endless or not is_instance_valid(parent):
		return
	var scene: PackedScene = load(SCENE_PATH)
	if scene == null:
		return
	var copy: Node = scene.instantiate()
	copy.weapon_id = weapon_id
	copy.is_module = is_module
	copy.endless = true
	copy.drop_offset = drop_offset
	copy.position = position
	parent.add_child.call_deferred(copy)


## Munitie bij het oprapen: -1 = oneindig (gekocht, of vrijgespeeld in de skill tree), anders wat er
## nog in zit (ammo) of vol uit de SSoT.
func _ammo_on_pickup(bought: bool) -> int:
	if bought or ammo == -1 or WeaponUnlocks.is_unlocked(weapon_id, SaveSystem.new().get_loaded_meta_progress()):
		return -1
	if ammo >= 0:
		return ammo
	return RunState.full_ammo(weapon_id)


## Dubbel wapen met munitie oprapen: de munitie komt erbij (keuze Claude, nog bekijken).
func _add_duplicate_ammo() -> void:
	var extra: int = _ammo_on_pickup(false)
	RunState.add_ammo(weapon_id, extra)
	Sfx.play("ammo_pickup", global_position)
	_restock()
	queue_free()


## Dubbel wapen oprapen: +duplicate_weapon_energy van je max energy (0,5) en
## duplicate_weapon_metal × de vrijspeelprijs als metal (0,5; alle grondstoffen van cost_unlock
## opgeteld). Beide uit de SSoT, rij world.
func _level_up_done() -> void:
	var player: Node = Game.active_player
	if is_instance_valid(player) and player.has_method("reload_weapon_stats") and Game.active_weapon_key == weapon_id:
		player.reload_weapon_stats()
	Sfx.play_ui("weapon_level_up")
	var name_text: String = Ssot.get_text(weapon_id, "ingame_name", weapon_id)
	FloatNote.spawn(get_parent(), global_position, tr("%s level %d!") % [name_text, RunState.weapon_level(weapon_id)])
	_restock()
	queue_free()


func _convert_duplicate() -> void:
	var player: Node = Game.active_player
	var energy_part: float = clampf(Ssot.get_number("world", "duplicate_weapon_energy", 0.5), 0.0, 1.0)
	var metal_part: float = clampf(Ssot.get_number("world", "duplicate_weapon_metal", 0.5), 0.0, 10.0)
	if is_instance_valid(player) and player.has_method("add_energy_fraction"):
		player.add_energy_fraction(energy_part)
	var total: int = 0
	var cost: Dictionary = CostText.unlock(weapon_id)
	if not CostText.is_invalid(cost):
		for key in cost:
			total += maxi(0, int(cost[key]))
	var metal: int = roundi(total * metal_part)
	if metal > 0 and LootResources.exists("metal"):
		RunState.add_loot("metal", metal)
	_restock()
	queue_free()


## Eenmalig item in het itemvak (ItemSlots, Daan 5 dec). Een leeg vak = meteen oppakken door
## eroverheen te vliegen. Alles vol = alleen met de ruilknop (of na kopen): het oudste item valt dan
## op de grond.
func _take_item(swap: bool) -> void:
	if ItemSlots.add(weapon_id):
		Sfx.play("item_pickup", global_position)
		_restock()
		queue_free()
		return
	if not swap:
		_refresh_labels()
		return
	var dropped: String = ItemSlots.swap_in(weapon_id)
	if dropped != "":
		Sfx.play("item_pickup", global_position)
		var new_pickup: Node = spawn(get_parent(), dropped, position + (drop_offset if endless else Vector2.ZERO), true)
		if new_pickup != null:
			new_pickup._delay = PICKUP_DELAY
	_restock()
	queue_free()


func _already_have() -> bool:
	# Modules mag je vaker hebben (4× dezelfde = 100%).
	return false if (is_module or is_item) else RunState.has_weapon(weapon_id)


func _display_name(id: String) -> String:
	if is_item and MagnetItems.is_magnet(id):
		return tr("Magneet (?)")
	if is_item:
		return Ssot.get_text(id, "ingame_name", id)
	if is_module:
		return ShipModules.display_name(id)
	return Ssot.get_text(id, "ingame_name", id)


func _tell_player() -> void:
	# Wordt aangeroepen zodra een wapen of module echt is opgepakt of geruild: dan ook het geluid.
	Sfx.play("module_pickup" if is_module else "weapon_pickup", global_position)
	var player: Node = Game.active_player
	var method: String = "on_modules_changed" if is_module else "on_weapons_changed"
	if is_instance_valid(player) and player.has_method(method):
		player.call(method)


## Icoon op de grond (Claude, 5 dec): placeholder per wapen, module of item; de naam eronder blijft.
## Geen icoon: het gekleurde blokje uit de scene.
const ICON_SIZE := 40.0
var _icon_id: String = ""

func _refresh_icon() -> void:
	if _icon_id == weapon_id:
		return
	_icon_id = weapon_id
	var kind: String = "Items" if is_item else ("Modules" if is_module else "Weapons")
	var path: String = PlaceholderArt.placeholder_path(kind, weapon_id)
	var icon: Sprite2D = get_node_or_null("Icon") as Sprite2D
	var block: ColorRect = get_node_or_null("ColorRect") as ColorRect
	if path == "":
		if icon != null:
			icon.visible = false
		if block != null:
			block.visible = true
		return
	if icon == null:
		icon = Sprite2D.new()
		icon.name = "Icon"
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(icon)
	icon.texture = load(path) as Texture2D
	icon.visible = icon.texture != null
	if icon.texture != null:
		var side: float = maxf(icon.texture.get_width(), icon.texture.get_height())
		icon.scale = Vector2.ONE * (ICON_SIZE / side if side > 0.0 else 1.0)
	if block != null:
		block.visible = icon.texture == null


func _refresh_labels(message: String = "") -> void:
	_refresh_icon()
	var block: ColorRect = get_node_or_null("ColorRect") as ColorRect
	if block != null and is_module:
		block.color = MODULE_COLOR
	if is_instance_valid(name_label):
		name_label.text = (tr("Module: ") if is_module else "") + _display_name(weapon_id)
		var shown_ammo: int = _ammo_on_pickup(not price.is_empty()) if not is_module and not is_item and weapon_id != "" else -1
		if shown_ammo >= 0:
			name_label.text += " (" + str(shown_ammo) + " " + tr("schoten") + ")"
		if not price.is_empty():
			name_label.text += "\n" + CostText.describe(price)
	if not is_instance_valid(hint_label):
		return
	var text: String = message
	if text == "" and _player_inside != null:
		if _already_have():
			text = tr("Heb je al")  # (gratis wapens worden meteen omgezet, zie _convert_duplicate)
		elif not price.is_empty():
			text = (KeyBindings.hint(InputDevice.SWAP_ITEM) + ": " + tr("kopen")) if _can_pay() else tr("Te duur")
		elif is_item:
			var oldest: String = str(ItemSlots.slots()[0])
			text = KeyBindings.hint(InputDevice.SWAP_ITEM) + ": " + tr("ruil met ") + ItemSlots.display_name(oldest)
		else:
			var current: String = RunState.selected_module() if is_module else RunState.selected_weapon()
			text = KeyBindings.hint(InputDevice.SWAP_ITEM) + ": " + tr("ruil met ") + _display_name(current)
	hint_label.text = text
	hint_label.visible = text != ""
	_layout_labels()


## Naam boven het ding, knophint eronder (Daan 7 dec: "F: kopen" viel achter de naam en prijs).
## Beide labels schalen mee met de camera (GameCamera.ui_scale). Het schalen gebeurt rond een vast punt:
## de onderkant van de naam en de bovenkant van de hint. Zo groeien ze van elkaar af en nooit over elkaar.
const LABEL_GAP := 24.0
## Winkel (Daan 13 dec): vakken en tekst groter, met een licht doorzichtig donkergrijs vlak achter de
## tekst. Alleen indeling/leesbaarheid, geen balans.
const SHOP_ICON_SCALE := 1.6
const SHOP_LABEL_SCALE := 1.4
const SHOP_PANEL_COLOR := Color(0.12, 0.12, 0.14, 0.62)

func _layout_labels() -> void:
	var in_shop: bool = not price.is_empty()
	var s: float = GameCamera.ui_scale() * (SHOP_LABEL_SCALE if in_shop else 1.0)
	var icon: Sprite2D = get_node_or_null("Icon") as Sprite2D
	if icon != null and icon.texture != null:
		var side: float = maxf(icon.texture.get_width(), icon.texture.get_height())
		icon.scale = Vector2.ONE * (ICON_SIZE / side if side > 0.0 else 1.0) * (SHOP_ICON_SCALE if in_shop else 1.0)
	if is_instance_valid(name_label):
		if in_shop and not name_label.has_theme_stylebox_override("normal"):
			var panel := StyleBoxFlat.new()
			panel.bg_color = SHOP_PANEL_COLOR
			panel.set_corner_radius_all(6)
			panel.content_margin_left = 10.0
			panel.content_margin_right = 10.0
			panel.content_margin_top = 4.0
			panel.content_margin_bottom = 4.0
			name_label.add_theme_stylebox_override("normal", panel)
		elif not in_shop and name_label.has_theme_stylebox_override("normal"):
			name_label.remove_theme_stylebox_override("normal")  # gekocht: gewone tekst zonder vlak
		name_label.reset_size()
		var n: Vector2 = name_label.size
		name_label.pivot_offset = Vector2(n.x * 0.5, n.y)
		name_label.position = Vector2(-n.x * 0.5, -LABEL_GAP - n.y)
		name_label.scale = Vector2.ONE * s
	if is_instance_valid(hint_label):
		if hint_label.get_theme_stylebox("normal") == null or not hint_label.has_theme_stylebox_override("normal"):
			var box := StyleBoxFlat.new()
			box.bg_color = Color(0.0, 0.0, 0.0, 0.7)
			box.set_corner_radius_all(4)
			box.content_margin_left = 6.0
			box.content_margin_right = 6.0
			hint_label.add_theme_stylebox_override("normal", box)
			hint_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
			hint_label.z_index = 10
		hint_label.reset_size()
		var h: Vector2 = hint_label.size
		hint_label.pivot_offset = Vector2(h.x * 0.5, 0.0)
		hint_label.position = Vector2(-h.x * 0.5, LABEL_GAP)
		hint_label.scale = Vector2.ONE * s


# --- ONTHOUDEN: de drie functies voor de groep "saveable" ---

func get_run_id() -> String:
	return ("module_" if is_module else "weapon_") + str(get_instance_id())


func get_run_state() -> Dictionary:
	return {"weapon_id": weapon_id, "module": is_module, "item": is_item, "price": price, "ammo": ammo,
		"x": global_position.x, "y": global_position.y}


func apply_run_state(data: Dictionary) -> void:
	# Alleen wapens en modules die echt in de SSOT staan (een aangepaste save kan van alles bevatten).
	var saved_id: String = str(data.get("weapon_id", weapon_id))
	var saved_module: bool = bool(data.get("module", false))
	if saved_module and not ShipModules.is_module(saved_id):
		queue_free()
		return
	if not saved_module and not Ssot.has_row(saved_id):
		queue_free()
		return
	is_item = bool(data.get("item", false)) and ItemSlots.is_single_use(saved_id)
	# Prijs: alleen bekende grondstoffen en nette aantallen (een aangepaste save kan van alles bevatten).
	price = {}
	var saved_price: Dictionary = SaveSystem.dict_or_empty(data.get("price"))
	for id in saved_price:
		if LootResources.exists(str(id)):
			price[str(id)] = clampi(SaveSystem._safe_int(saved_price[id]), 1, CostText.MAX_AMOUNT)
	is_module = saved_module
	weapon_id = saved_id
	ammo = clampi(SaveSystem._safe_int(data.get("ammo", AMMO_UNSET)), AMMO_UNSET, RunState.AMMO_LIMIT)
	global_position = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	_delay = 0.0
	_refresh_labels()
