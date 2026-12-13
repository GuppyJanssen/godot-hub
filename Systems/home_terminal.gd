extends Node2D
class_name HomeTerminal
## HomeTerminal – terminal met een keuzevenster (ronde 34-35, voorstel Claude, nog bekijken). Twee standen:
##   MODE_HOME      op de thuisplaneet: items vrijspelen (ItemUnlocks) met loot uit de KLUIS.
##   MODE_EXCHANGE  op de ruilmaan naast de winkelplaneet (ExchangeMoon, Daan 14 dec: niet op de
##                  thuisplaneet): loot-ruilbeurs, 'rate' van je RUN-loot = 1 van iets anders.
## Vlieg ertegenaan: het spel pauzeert en een venster opent (ChoicePanel). Esc/rondje = sluiten.
##
## SSoT rij exchange (data_type settings), special_settings "rate:3/moon_chance:0.5/radius:120" (keuze Claude).
## Nog niet gebouwd (archief): upgrade tokens kopen, boss drops verkopen.
##
## Ontwikkelaarsnotities:
## - De kluis is MetaProgress.resources (meta.json); items vrijspelen schrijft meteen naar schijf (thuisplaneet,
##   geen gevechten). Ruilen verandert alleen RunState.loot (gaat mee in de run-save).
## - skill_token is geen ruilwaar (die komt van bazen).

const MODE_HOME := "home"
const MODE_EXCHANGE := "exchange"
const ROW := "exchange"
const CHECK_SECONDS := 0.15
const NOT_TRADED := ["skill_token"]

var _check_left: float = 0.0
var _armed: bool = true
var _give: String = ""
var mode: String = MODE_HOME


static func place(parent: Node, terminal_mode: String = MODE_HOME) -> void:
	if parent == null or parent.get_node_or_null("HomeTerminal") != null or LevelManager.in_test_room:
		return
	if (terminal_mode == MODE_HOME and not ItemUnlocks.active()) or (terminal_mode == MODE_EXCHANGE and not Ssot.has_row(ROW)):
		return
	var t := HomeTerminal.new()
	t.name = "HomeTerminal"
	t.mode = terminal_mode
	t.position = RoomBounds.center() + (Vector2(420, 120) if terminal_mode == MODE_HOME else Vector2(0, 120))
	parent.add_child(t)


func _ready() -> void:
	z_index = 2
	var path: String = PlaceholderArt.placeholder_path("Neutral", "home_terminal")
	if path != "":
		var s := Sprite2D.new()
		s.texture = load(path) as Texture2D
		add_child(s)
	var l := Label.new()
	l.text = tr("RUILBEURS") if mode == MODE_EXCHANGE else tr("ITEMS VRIJSPELEN")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(200, 0)
	l.position = Vector2(-100, -90)
	l.add_theme_font_size_override("font_size", GameSettings.font_px(18))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	add_child(l)


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_SECONDS
	var player: Node2D = Game.active_player
	if not is_instance_valid(player):
		return
	var radius: float = RowSettings.number(ROW, "radius", 120.0, 40.0, 500.0)
	var distance: float = player.global_position.distance_to(global_position)
	if not _armed:
		_armed = distance > radius * 1.6
		return
	if distance <= radius:
		_armed = false
		_open_main()


func _open_main() -> void:
	if mode == MODE_EXCHANGE:
		_open_give()
	else:
		_show_items()


func _rate() -> int:
	return clampi(roundi(RowSettings.number(ROW, "rate", 3.0, 1.0, 100.0)), 1, 100)


func _vault_text() -> String:
	var meta: MetaProgress = SaveSystem.new().get_loaded_meta_progress()
	var parts: PackedStringArray = []
	for id in LootResources.ids():
		if meta.get_amount(id) > 0:
			parts.append("%s %d" % [LootResources.display_name(id), meta.get_amount(id)])
	return tr("Kluis: ") + (", ".join(parts) if not parts.is_empty() else tr("leeg"))


# --- Ruilbeurs ---

func _run_text() -> String:
	var parts: PackedStringArray = []
	for id in LootResources.ids():
		if RunState.get_loot(id) > 0:
			parts.append("%s %d" % [LootResources.display_name(id), RunState.get_loot(id)])
	return tr("Run-loot: ") + (", ".join(parts) if not parts.is_empty() else tr("nog niets"))


func _open_give() -> void:
	var options: Array = []
	for id in LootResources.ids():
		if id in NOT_TRADED:
			continue
		var have: int = RunState.get_loot(id)
		if have > 0:
			options.append({"text": "%s (%d)" % [LootResources.display_name(id), have], "enabled": have >= _rate(),
					"on_pick": _open_get.bind(str(id))})
	if options.is_empty():
		options.append({"text": tr("Je hebt nog geen loot in deze run."), "enabled": false})
	ChoicePanel.open(self, tr("Ruilmaan: wat geef je?"), tr("%d stuks van je run-loot = 1 van iets anders.") % _rate() + "\n" + _run_text(), options, tr("Sluiten"))


func _open_get(give: String) -> void:
	_give = give
	call_deferred("_show_get")


func _show_get() -> void:
	ChoicePanel.open(self, tr("Wat krijg je?"), _run_text(), _get_options(), tr("Klaar"))


func _get_options() -> Array:
	var options: Array = []
	for id in LootResources.ids():
		if id == _give or id in NOT_TRADED or not Discovery.knows("loot", id):
			continue  # alleen loot die je al eens zag (een grondstof die je niet kent, heeft geen aantal)
		options.append({"text": tr("%d %s → 1 %s") % [_rate(), LootResources.display_name(_give), LootResources.display_name(id)],
				"enabled": RunState.get_loot(_give) >= _rate(), "keep_open": true, "on_pick": _trade.bind(str(id))})
	return options


func _trade(get_id: String) -> void:
	if not LootResources.exists(get_id) or not LootResources.exists(_give) or get_id in NOT_TRADED or _give in NOT_TRADED:
		return
	if RunState.get_loot(_give) < _rate():
		Sfx.play_ui("ui_error")
		return
	RunState.add_loot(_give, -_rate())
	RunState.add_loot(get_id, 1)
	Sfx.play_ui("ui_buy")
	var panel: Node = get_tree().current_scene.get_node_or_null("ChoicePanel") if get_tree().current_scene != null else null
	if panel is ChoicePanel:
		(panel as ChoicePanel).refresh(_get_options(), _run_text())


# --- Items vrijspelen ---

func _show_items() -> void:
	ChoicePanel.open(self, tr("Items vrijspelen"), _vault_text(), _item_options(), tr("Klaar"))


func _item_options() -> Array:
	var options: Array = []
	var meta: MetaProgress = SaveSystem.new().get_loaded_meta_progress()
	var modes: Array = ItemUnlocks.modes_for(RunState.difficulty)
	for item_id in ItemSlots.SINGLE_USE:
		var id: String = str(item_id)
		if ItemUnlocks.is_forever(id):
			continue
		for buy_mode in modes:
			if buy_mode == "next_run" and ItemUnlocks.is_next_run(id):
				continue
			var cost: Dictionary = ItemUnlocks.price(id, buy_mode)
			var affordable: bool = true
			var cost_parts: PackedStringArray = []
			for res in cost:
				cost_parts.append("%s %d" % [LootResources.display_name(res), int(cost[res])])
				if meta.get_amount(res) < int(cost[res]):
					affordable = false
			options.append({
				"text": "%s – %s" % [ItemSlots.display_name(id), tr("voorgoed") if buy_mode == "forever" else tr("volgende run")],
				"info": ", ".join(cost_parts),
				"enabled": affordable,
				"keep_open": true,
				"on_pick": _buy_item.bind(id, str(buy_mode)),
			})
	if options.is_empty():
		options.append({"text": tr("Alles is al vrij!"), "enabled": false})
	return options


func _buy_item(id: String, buy_mode: String) -> void:
	if ItemUnlocks.buy(id, buy_mode):
		Sfx.play_ui("ui_buy")
	else:
		Sfx.play_ui("ui_error")
	var panel: Node = get_tree().current_scene.get_node_or_null("ChoicePanel") if get_tree().current_scene != null else null
	if panel is ChoicePanel:
		(panel as ChoicePanel).refresh(_item_options(), _vault_text())
