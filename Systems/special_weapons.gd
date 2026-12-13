class_name SpecialWeapons
## SpecialWeapons – wapens die geen gewone kogel schieten (Daan, Brainstorm 12 dec).
##
## weapon_type in de SSoT (wapenrij):
##   "emp"   EMP-puls rond de schutter: schilden, zicht (radar) en alarm van geraakte units gaan
##           emp_seconds uit (Daan: 1 minuut). Bereik = base_fire_range. Geen schade, geen friendly fire.
##   "mine"  mijnenlegger: legt een mijn achter de schutter neer. Gaat alleen af door vijanden van de
##           schutter (of als je hem raakt), schade/straal = base_explosion_damage / base_explosion_radius.
##           Hooguit max_mines tegelijk; de oudste verdwijnt.
## Clustermortier: kolommen cluster_count en cluster_damage op een gewone wapenrij (WeaponOutput._explode).
##
## Kolommen in alt_fire_settings-stijl, één cel op de wapenrij: special_settings
##   "emp_seconds:60/max_mines:6/arm_time:0.8"   (keuze Claude, nog bekijken)
##
## Ontwikkelaarsnotities:
## - Spelermijnen zijn SpaceMine met owner_side = PLAYER_SIDE: ze worden niet onthouden (geen mark_dead)
##   en raken de speler en zijn bondgenoten (lokdoel, verliefde units) niet.
## - Vijanden kunnen deze wapens ook krijgen (weapon_pool); dan werkt alles andersom.

const DEFAULTS := {"emp_seconds": 60.0, "max_mines": 6.0, "arm_time": 0.8, "bee_homing": 0.0, "bee_range": 700.0,
	"drone_count": 2.0, "drone_interval": 0.8, "drone_range": 500.0, "drone_damage": 3.0, "drone_orbit": 70.0}


static func setting(weapon_id: String, key: String) -> float:
	var out: float = float(DEFAULTS.get(key, 0.0))
	for part in Ssot.get_text(weapon_id, "special_settings", "").split("/", false):
		var kv: PackedStringArray = part.split(":", false)
		if kv.size() == 2 and kv[0].strip_edges() == key and kv[1].strip_edges().is_valid_float():
			out = kv[1].strip_edges().to_float()
	return clampf(out, 0.0, 600.0)


## EMP-puls vanaf 'shooter'. side = DamageCalc-kant van de schutter ("player" of een factieletter).
static func emp_pulse(shooter: Node2D, weapon_id: String, radius: float, side: String) -> void:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree():
		return
	var seconds: float = setting(weapon_id, "emp_seconds")
	var center: Vector2 = shooter.global_position
	Sfx.play("emp_pulse", center)
	_ring_flash(shooter, center, radius, Color(0.45, 0.7, 1.0))
	var tree: SceneTree = shooter.get_tree()
	for node in tree.get_nodes_in_group("enemies"):
		if not node is Node2D or node == shooter or not node.has_method("emp"):
			continue
		if (node as Node2D).global_position.distance_to(center) > radius:
			continue
		if side == DamageCalc.PLAYER_SIDE:
			if node.is_in_group("player_allies") or bool(node.get("_charmed")):
				continue  # geen friendly fire: eigen lokdoel en verliefde units niet
		elif str(node.get("faction")) == side:
			continue
		node.emp(seconds)
	# Een vijandelijke EMP raakt ook de speler: zijn schild valt weg.
	var player: Node2D = Game.active_player
	if side != DamageCalc.PLAYER_SIDE and is_instance_valid(player) and player.global_position.distance_to(center) <= radius \
			and player.has_method("emp"):
		player.emp(seconds)


## Mijnenlegger: een mijn net achter de schutter.
static func drop_mine(shooter: Node2D, weapon: SsotWeapon, side: String) -> void:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree():
		return
	var parent: Node = shooter.get_tree().current_scene
	if parent == null:
		return
	var max_mines: int = maxi(1, roundi(setting(weapon.id, "max_mines")))
	var own: Array = []
	for node in shooter.get_tree().get_nodes_in_group("laid_mines"):
		if node.get("layer") == shooter:
			own.append(node)
	while own.size() >= max_mines:
		var oldest: Node = own.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var mine := SpaceMine.new()
	mine.name = "laid_mine_%d" % randi()
	mine.owner_side = side
	mine.layer = shooter
	mine.own_damage = maxf(0.0, weapon.explosion_damage if weapon.explosion_damage > 0.0 else weapon.damage)
	mine.own_radius = maxf(10.0, weapon.explosion_radius if weapon.explosion_radius > 0.0 else 120.0)
	mine.own_arm = setting(weapon.id, "arm_time")
	mine.own_type = weapon.damage_type
	mine.position = shooter.global_position - Vector2.from_angle(shooter.global_rotation) * 40.0
	parent.add_child(mine)
	mine.add_to_group("laid_mines")
	Sfx.play("mine_drop", mine.global_position)


## Kleine ring die even opflitst (EMP, duwmijn). Geen plaatje nodig.
static func _ring_flash(from: Node, center: Vector2, radius: float, color: Color) -> void:
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	var scene: Node = from.get_tree().current_scene
	if flash_script == null or scene == null:
		return
	var flash := Node2D.new()
	flash.set_script(flash_script)
	flash.set("radius", radius)
	flash.modulate = color
	scene.add_child(flash)
	flash.global_position = center
