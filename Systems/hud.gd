extends CanvasLayer
# BEDIENING: HUD (Live In-Game Interface Regisseur)

@onready var currency_container: VBoxContainer = find_child("CurrencyContainer", true, false) as VBoxContainer
@onready var location_label: Label = find_child("LocationLabel", true, false) as Label

# GECORRIGEERD: Omgezet naar reguliere ProgressBar conform de echte scéneboom van de editor!
@onready var health_bar: ProgressBar = find_child("HealthBar", true, false) as ProgressBar
@onready var shield_bar: ProgressBar = find_child("ShieldBar", true, false) as ProgressBar
@onready var energy_bar: ProgressBar = find_child("EnergyBar", true, false) as ProgressBar
@onready var status_container: Control = find_child("StatusContainer", true, false) as Control
## Munitiebalk (Daan, 7 dec (17)): een kopie van de energierij, alleen zichtbaar als het gekozen wapen
## munitie heeft (opgeraapt). Tekst in de balk: "over / max". Kleur: alleen uiterlijk, geen balans.
const AMMO_COLOR := Color(1.0, 0.55, 0.15, 1.0)
var _ammo_row: Control = null
var _ammo_bar: ProgressBar = null
var _ammo_label: Label = null


var active_player_node: CharacterBody2D = null
var player_stats: PlayerStats = null
## Eén regel per grondstof uit de SSOT (LootResources): id -> {"row": HBoxContainer, "label": Label}.
var _resource_rows: Dictionary = {}
## De kluis, opnieuw ingelezen elke VAULT_REFRESH_SECONDS (niet elk frame van schijf lezen).
var _vault: MetaProgress = null
var _vault_timer: float = 0.0
const VAULT_REFRESH_SECONDS := 0.5
## Afstand van de grondstoflijst tot de rechterbovenhoek van het scherm (pixels).
const CURRENCY_MARGIN := Vector2(40.0, 40.0)

# Eén SaveSystem dat hergebruikt wordt (voor de saldo-weergave in de skill tree).
var _save_sys: SaveSystem = null


## Ronde 44 (Daan 19 dec): HUD-tekst wit met een zwarte rand, zodat hij ook op een zwarte (of felle)
## achtergrond leesbaar is. Eén gedeeld Theme voor alle Labels en balkteksten van de HUD; een eigen
## kleur (bijv. de kleur van een grondstof) blijft gewoon, de rand komt er dan wel omheen.
const TEXT_OUTLINE := 4
static var _text_theme: Theme = null


static func text_theme() -> Theme:
	if _text_theme == null:
		_text_theme = Theme.new()
		for type in ["Label", "ProgressBar", "Button"]:
			_text_theme.set_color("font_color", type, Color.WHITE)
			_text_theme.set_color("font_outline_color", type, Color.BLACK)
			_text_theme.set_constant("outline_size", type, TEXT_OUTLINE)
	return _text_theme


func _ready() -> void:
	layer = 100
	visible = true
	var layout: Control = get_node_or_null("HUD_layout") as Control
	if layout != null:
		layout.theme = text_theme()
	# Rode bliksem om de schildbalk als het schild niet kan opladen (ionenwolk; Daan, 6 dec).
	if is_instance_valid(shield_bar):
		shield_bar.add_child(ShieldBlockFx.new())
	
	if currency_container:
		currency_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Rechtsboven vastzetten en naar LINKS laten groeien, zodat lange regels niet buiten beeld vallen
		# (stond eerst op een vaste x van 1700 en groeide naar rechts).
		currency_container.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		currency_container.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		currency_container.offset_right = -CURRENCY_MARGIN.x
		currency_container.offset_left = -CURRENCY_MARGIN.x
		currency_container.offset_top = CURRENCY_MARGIN.y
	
	_find_active_player()

	# Itemvak rechtsboven onder de loot-lijst (eenmalige items; Daan 7 dec (18)). Verbergt zichzelf buiten een run.
	var item_slots := ItemSlotHud.new()
	item_slots.name = "ItemSlotHud"
	item_slots.follow = currency_container
	item_slots.theme = text_theme()
	add_child(item_slots)

	# Alarmbalkje bovenin (Daan, 6 dec): zichtbaar zolang vijanden in deze kamer alarm hebben.
	var alarm_bar := AlarmBar.new()
	alarm_bar.name = "AlarmBar"
	alarm_bar.follow = location_label
	alarm_bar.theme = text_theme()
	add_child(alarm_bar)

	# Ronde 37 (Daan): icoontje bij de locatie bovenin: is deze kamer al vrij van vijanden?
	var clear_mark := RoomClearMark.new()
	clear_mark.name = "RoomClearMark"
	clear_mark.follow = location_label
	add_child(clear_mark)

	_build_ammo_row()
	_build_resource_rows()
	_vault_timer = 0.0

	# --- ANTI-FLITS BEVEILIGING VOOR MENU'S EN SKILL TREE ---
	# Als we opstarten en er is GEEN actieve speler, verbergen we de boel direct in ready()
	# Dit voorkomt dat de container 1 frame op het scherm flitst tijdens scénewissels!
	if not is_instance_valid(active_player_node):
		if is_instance_valid(status_container): status_container.visible = false
		if is_instance_valid(location_label): location_label.visible = false

	# --- SKILL TREE INTERFACE BEVEILIGING ---
	# Als we in de Skill Tree staan (er is geen player), dwingen we de HUD-containers
	# om muisklikken te negeren, zodat zoomen, slepen en knoppen weer werken!
	if not is_instance_valid(active_player_node):
		# We dwingen de achterliggende CurrencyContainer om kliks onvoorwaardelijk door te laten
		var curr_container = find_child("CurrencyContainer", true, false)
		if is_instance_valid(curr_container) and curr_container is Control:
			curr_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
			
		# SSoT VEILIGHEID: Mocht er een overkoepelend achtergrondpaneel in jullie HUD-scène zitten,
		# dan dwingen we die hier via een brede scan ook direct op ignore
		for child in get_children():
			if child is Control:
				child.mouse_filter = Control.MOUSE_FILTER_IGNORE



func _build_ammo_row() -> void:
	var energy_row: Node = energy_bar.get_parent() if is_instance_valid(energy_bar) else null
	if energy_row == null or not is_instance_valid(status_container):
		return
	_ammo_row = energy_row.duplicate() as Control
	_ammo_row.name = "AmmoRow"
	status_container.add_child(_ammo_row)
	status_container.move_child(_ammo_row, energy_row.get_index() + 1)
	for child in _ammo_row.get_children():
		if child is ProgressBar:
			_ammo_bar = child
			_ammo_bar.name = "AmmoBar"
			_ammo_bar.show_percentage = false
			var fill := StyleBoxFlat.new()
			fill.bg_color = AMMO_COLOR
			_ammo_bar.add_theme_stylebox_override("fill", fill)
			_ammo_label = Label.new()
			_ammo_label.set_anchors_preset(Control.PRESET_FULL_RECT)
			_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_ammo_label.add_theme_color_override("font_color", Color.BLACK)
			_ammo_label.add_theme_font_size_override("font_size", GameSettings.font_px(18))
			_ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ammo_bar.add_child(_ammo_label)
		elif child is Label:
			(child as Label).text = "🔫"
	_ammo_row.visible = false


## Magazijn (Daan, 12 dec): "kogels / magazijn  ×N" (N = zo vaak kun je nog herladen) of "∞" voor
## wapens met oneindige reserve. Tijdens het herladen staat hier "Herladen…"; het herlaadbalkje met het
## gele stukje (sweet spot) staat sinds ronde 30 onder het schip (ReloadBar). Geen magazijn = rij weg.
var _reload_mark: ColorRect = null
const SWEET_COLOR := Color(1.0, 0.85, 0.2, 0.85)


func _update_ammo_row() -> void:
	if _ammo_row == null or _ammo_bar == null:
		return
	var weapon: String = RunState.selected_weapon()
	var player: Node = active_player_node
	# Magazijngrootte van de speler zelf (al uitgerekend); niet elke frame opnieuw uit de SSoT (prestaties).
	var clip: int = 0
	if is_instance_valid(player) and "current_weapon_stats" in player:
		clip = int(player.current_weapon_stats.get("clip_size", 0))
	_ammo_row.visible = clip > 0
	if clip <= 0:
		return
	var progress: float = -1.0
	if is_instance_valid(player) and player.has_method("reload_progress"):
		progress = player.reload_progress()
	var fill := _ammo_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if _reload_mark == null:
		_reload_mark = ColorRect.new()
		_reload_mark.color = SWEET_COLOR
		_reload_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ammo_bar.add_child(_reload_mark)
		_ammo_bar.move_child(_reload_mark, 0)
	if progress >= 0.0:
		# Het balkje zelf staat onder het schip (ReloadBar); hier alleen de tekst.
		_reload_mark.visible = false
		_ammo_bar.max_value = 1.0
		_ammo_bar.value = 0.0
		if is_instance_valid(_ammo_label):
			_ammo_label.text = tr("Herladen") + "…"
		return
	_reload_mark.visible = false
	if fill:
		fill.bg_color = AMMO_COLOR
	var in_mag: int = RunState.mag_left(weapon, clip)
	var reloads: int = RunState.reloads_left(weapon, clip)
	_ammo_bar.max_value = clip
	_ammo_bar.value = in_mag
	if is_instance_valid(_ammo_label):
		# "×∞" = oneindig vaak herladen; het magazijn zelf raakt wel leeg (Daan 12 dec).
		_ammo_label.text = "%d / %d   ×%s" % [in_mag, clip, "∞" if reloads < 0 else str(reloads)]


func _find_active_player() -> void:
	if get_tree() and get_tree().current_scene:
		var player = get_tree().current_scene.find_child("Player", true, false) as CharacterBody2D
		if is_instance_valid(player):
			active_player_node = player
			if "stats" in player and player.stats:
				player_stats = player.stats
			return
			
	player_stats = null


func _process(_delta: float) -> void:
	if not is_instance_valid(active_player_node):
		# GECORRIGEERD: Vraagt de actieve player node op
		_find_active_player()
		
	# --- UNIVERSELE SSoT HUD UPDATER (Werkt in de run EN in de Skill Tree!) ---
	if is_instance_valid(Game):
		
		# REGEL A: Als de speler actief is in een run, tonen we de 'Saldo (+Winst)' HUD
		if is_instance_valid(active_player_node):
			_update_resource_rows(_delta, true)

			# Activeer de complete status-as en locatie tijdens de run
			if is_instance_valid(status_container): status_container.visible = true
			if is_instance_valid(location_label): location_label.visible = true

			# 1. LIVE HUD STATUS BALKEN UPDATEREN
			if active_player_node.stats:
				var p_stats = active_player_node.stats
				if is_instance_valid(health_bar):
					health_bar.max_value = p_stats.max_health
					health_bar.value = p_stats.current_health
				if is_instance_valid(shield_bar):
					shield_bar.max_value = p_stats.max_shield
					shield_bar.value = p_stats.current_shield
				if is_instance_valid(energy_bar):
					energy_bar.max_value = p_stats.max_energy
					energy_bar.value = p_stats.current_energy
			_update_ammo_row()
					
			# 2. LOCATIE LABEL BIJWERKEN
			if is_instance_valid(LevelManager) and is_instance_valid(location_label):
				if LevelManager.in_arena:
					location_label.text = "LOCATIE: Imperial Arena (terug: omhoog vliegen)"
				elif LevelManager.in_test_room:
					location_label.text = "LOCATIE: Testkamer (terug: omhoog vliegen)"
				elif LevelManager.current_layer == 0:
					location_label.text = tr("LOCATIE: Thuisplaneet")
				elif LevelManager.current_layer == LevelManager.LAYER_WIDTHS.size() - 1:
					location_label.text = tr("LOCATIE: Boss room")
				elif ShopRoom.is_shop(LevelManager.current_layer, LevelManager.current_room_index):
					location_label.text = tr("LOCATIE: Winkelplaneet")
				elif SanctuaryRoom.is_sanctuary(LevelManager.current_layer, LevelManager.current_room_index):
					location_label.text = tr("LOCATIE: Engelenplaneet")
				else:
					location_label.text = tr("LOCATIE: Ring %d - Kamer %d") % [LevelManager.current_layer, LevelManager.current_room_index]
			
		# REGEL B: Als er GEEN speler is, betekent dit dat we in de SKILL TREE staan!
		else:
			# Verberg de complete StatusContainer (inclusief het hartje, schildje en de bliksem) in één klap!
			if is_instance_valid(status_container): status_container.visible = false
			if is_instance_valid(location_label): location_label.visible = false

			_update_resource_rows(_delta, false)


# Maakt een regel (kleurblokje + tekst) voor elke grondstof in de SSOT.
func _build_resource_rows() -> void:
	_resource_rows.clear()
	if not currency_container:
		return
	for child in currency_container.get_children():
		child.queue_free()
	for id in LootResources.ids():
		var hbox = HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.alignment = BoxContainer.ALIGNMENT_BEGIN  # links uitlijnen (blok zelf staat rechtsboven)
		hbox.visible = false
		currency_container.add_child(hbox)

		var icon = ColorRect.new()
		icon.custom_minimum_size = Vector2(16, 14)
		icon.color = LootResources.color(str(id))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon)

		var spacer = Control.new()
		spacer.custom_minimum_size = Vector2(8, 0)
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(spacer)

		var lbl = Label.new()
		lbl.add_theme_font_size_override("font_size", GameSettings.font_px(17))  # 12+ regels: iets kleiner dan eerst (20)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(lbl)
		_resource_rows[str(id)] = {"row": hbox, "label": lbl}


# Werkt de grondstofregels bij: "Naam: kluis (+buit deze run)". In de skill tree alleen de kluis.
func _update_resource_rows(delta: float, in_run: bool) -> void:
	_vault_timer -= delta
	if _vault == null or _vault_timer <= 0.0:
		_vault_timer = VAULT_REFRESH_SECONDS
		if _save_sys == null:
			_save_sys = load("res://Systems/SaveSystem.gd").new()
		_vault = _save_sys.get_loaded_meta_progress() as MetaProgress
	for id in _resource_rows:
		var owned: int = _vault.get_amount(id) if _vault != null else 0
		var gained: int = RunState.get_loot(id) if in_run else 0
		var entry: Dictionary = _resource_rows[id]
		# Alle currencies uit de SSOT, maar alleen als je er iets van hebt (of deze run iets bij kreeg).
		entry["row"].visible = owned > 0 or gained > 0
		var text: String = "%s: %d" % [LootResources.display_name(id), owned]
		if in_run:
			text += " (+%d)" % gained
		entry["label"].text = text


# Het SaveSystem is een RefCounted en ruimt zichzelf op.
func _exit_tree() -> void:
	_save_sys = null
