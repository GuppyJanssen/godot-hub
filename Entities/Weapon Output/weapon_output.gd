extends Area2D
# BEDIENING: Kogel/Projectiel (Volledig F1 Dashboard-Bewust!)
## Alle waarden komen van het wapen (SsotWeapon) en worden vóór add_child gezet door de schutter
## (Player.gd of EnemyGun). Effecten uit de SSOT:
##   base_pierce_count      zoveel vijanden extra doorboren voordat de kogel stopt
##   base_bounce_count      zoveel keer stuiteren: tegen de rand van de kamer of van een vijand af
##   base_knockback_force   duw op wat geraakt wordt (pixels per seconde erbij)
##   base_explosion_damage / base_explosion_radius   ontploffen bij een treffer of aan het eind van
##                          het bereik; raakt alles binnen de straal (spelerkogels: vijanden en
##                          gebouwen, vijandkogels: de speler en ALLE facties, ook de eigen:
##                          friendly fire)
## Ontwikkelaarsnotitie: een kogel raakt hetzelfde doel nooit twee keer (_hit_ids), ook niet bij pierce.

@export var speed: float = 700.0
## Schade per treffer. Een kommagetal, zodat skills (+1% per level) niet wegvallen door afronden.
## Pas bij de treffer wordt hij afgerond (minimaal 1).
@export var damage: float = 10.0
## Grootte uit de SSOT (base_size van het wapen, met skills). Zet dit vóór add_child.
var size_scale: float = 1.0
## Het damage type van het wapen (base_damage_type in de SSOT), voor de testdummy en later de counters.
var damage_type: String = ""
## Kogel van een vijand (commando): raakt de speler en units/gebouwen van ANDERE facties (niet de
## eigen factie), en de F1-instellingen van de speler (schade, grootte, snelheid, bereik) gelden er
## niet voor. Zet dit vóór add_child.
var from_enemy: bool = false
## De factie van de schutter (alleen bij from_enemy). Zet EnemyGun vóór add_child.
var shooter_faction: String = ""
## Wie schoot (voor het death screen, DeathCause): bijv. "Apex Frame heavy (raketwerper)".
var shooter_name: String = ""
## Speellog (ronde 42): sleutel van de schutter (PlayLog.key_of), gezet door EnemyGun en bazen. Leeg = de speler.
var shooter_key: String = ""
## Bereik van het wapen. De schutter zet dit; -1 = uit de wapenwaarden van de speler lezen (oud).
var range_override: float = -1.0
## Snelheid van de schutter op het moment van schieten. Een deel ervan gaat mee met de kogel
## (world: shot_inherit_velocity), in alle richtingen: vooruit vliegend schiet je verder, achteruit
## minder ver, zijwaarts gaat de kogel schuin mee (zoals in Isaac). Zet dit vóór add_child.
var shooter_velocity: Vector2 = Vector2.ZERO
## De kogel gaat nooit langzamer dan dit deel van zijn eigen snelheid (ook niet bij hard achteruit).
const MIN_INHERIT_FACTOR := 0.3
## Homing (lock-on op het maximale level): hierheen bijsturen, met turn_speed radialen per seconde.
## Zet de schutter vóór add_child (Player); null = rechtdoor.
var homing_target: Node2D = null
var homing_turn_speed: float = 0.0
var pierce_left: int = 0
var bounce_left: int = 0
## Schade × dit getal bij elke stuit (rand of doel). Zie SsotWeapon.bounce_damage_multiplier.
var bounce_damage_multiplier: float = 1.0
## Schade per seconde na een treffer, een paar seconden lang (DamageOverTime). 0 = geen.
var damage_over_time: float = 0.0
## Hoe lang de schade over tijd duurt (seconden, kolom damage_over_time_duration).
var damage_over_time_seconds: float = DamageOverTime.DEFAULT_SECONDS
var knockback_force: float = 0.0
var explosion_damage: float = 0.0
var explosion_radius: float = 0.0
## Van welk wapen deze kogel komt (SSOT-rij), voor alt fire "detonate". Zet de schutter vóór add_child.
var weapon_id: String = ""
## Orb bomb (Daan, 5 dec): zoekt zelf het dichtstbijzijnde doel voor zich en draait er een beetje
## naartoe (radialen per seconde; 0 = uit). Werkt naast de lock-on-homing (die gaat voor).
var homing_turn: float = 0.0
## Zoveel vijandkogels vangt deze kogel op voordat hij ontploft (mijlpaal orb bomb).
var bullet_shield: int = 0
## Aegis (ronde 31): deze kogel van de speler heeft een schildje. Raakt hij een vijandkogel, dan verdwijnt
## die en vliegt deze kogel zonder schildje door (AegisOrbs, Player._aegis_count).
var aegis_shield: bool = false
const AEGIS_RING_COLOR := Color(0.45, 0.85, 1.0, 0.85)
## Levens van dit projectiel (raket, orb bomb): kogels van de andere kant halen er hun schade af,
## op 0 ontploft hij (of verdwijnt hij, zonder explosie). 0 = niet af te schieten. Zie ook bullet_shield.
var projectile_health: float = 0.0
var _projectile_max_health: float = 0.0
## Raket/orb bomb achteruit afgevuurd (Daan, 6 dec): begint traag en versnelt naar deze topsnelheid
## (de gewone snelheid van het wapen). 0 = niet versnellen.
var _accel_to: float = 0.0
## Spelerkogel die precies op het vizier moet uitkomen (Daan, 6 dec): global_rotation is dan de
## richting van de UITEINDELIJKE vlucht. De vaart van het schip dwars op die richting wordt
## weggewerkt; alleen de vaart in de vliegrichting telt mee (sneller of trager, nooit scheef).
var aim_compensate: bool = false
## Hoe snel hij op topsnelheid komt: deel van de topsnelheid per seconde (1,5 = vanaf 30% in ~0,5 s).
## Gedrag, geen balans.
const ROCKET_ACCEL := 1.5
## Healthbalkje boven een projectiel met levens (altijd zichtbaar sinds 6 dec; uiterlijk, geen balans).
const HEALTH_BAR_WIDTH := 22.0
## Een eigen kogelplaatje (raket) is iets hoger dan een gewone kogel, anders is hij te klein.
const OWN_SPRITE_HEIGHT_FACTOR := 1.0  # zelfde canvas als de gewone kogels (126 × 121); 6 dec (11): was 1.6, te groot
const HEALTH_BAR_HEIGHT := 3.0
## Vermenigvuldiger tegen schilden (sticky orb bomb = anti-schild). 1 = normaal.
var shield_break: float = 1.0
## Plakbom (wapens met alt fire "detonate"): plakt aan wat hij raakt, blijft aan het eind van zijn
## bereik hangen en ontploft alleen via alt fire of als een eigen kogel hem raakt.
var sticky: bool = false
var _hit_ids: Dictionary = {}
var _exploded: bool = false
## Plakbom: waar hij aan vastzit (null = los) en waar op dat doel.
var _stuck_to: Node2D = null
var _stuck_offset: Vector2 = Vector2.ZERO
var _resting: bool = false
var _homing_search_left: float = 0.0
## Kogels zijn klein: zo breed rekenen bij kogel-tegen-kogel (orb bomb en plakbom).
const BULLET_TOUCH_RADIUS := 14.0
## Zo vaak zoekt een orb bomb een nieuw doel (seconden; alleen rekenwerk, geen balans).
const HOMING_SEARCH_INTERVAL := 0.25
## Kijkhoek voor de orb-bomb-homing: alleen doelen binnen deze halve hoek voor de kogel.
const HOMING_CONE := 0.7853982  # 45 graden

# Bereik: komt uit de CSV via de wapenwaarden van de speler. Is het bereik op, dan verdwijnt de kogel.
const FALLBACK_RANGE := 600.0
var weapon_range: float = FALLBACK_RANGE
var traveled_distance: float = 0.0

# Zorgt dat de waarschuwing over een ontbrekend bereik maar één keer verschijnt.
static var _range_warning_shown: bool = false


func _ready() -> void:
	collision_mask |= 2  # ook asteroïden en kometen (laag 2) raken
	# Raket: eigen lanceergeluid (naast het schot). weapon_id staat er al (Player/EnemyGun vóór add_child).
	if weapon_id == "weapon_missile":
		Sfx.play("rocket_launch", global_position)
	add_to_group("projectiles")
	# Deze kogel wil onthouden worden (zie game_room.gd), maar alleen bij
	# "terug naar hoofdmenu". Bij een kamerwissel vervalt hij.
	add_to_group("saveable")
	add_to_group("save_only_on_quit")
	# Kleur van de kogel volgt het damage type (SSOT: bullet_sprite op de rij damage_<type>).
	_apply_type_sprite()
	# Hitbox passend bij de sprite; de schaal van de kogel (base_size) geldt daarna voor beide.
	SpriteFit.fit(self)

	if from_enemy:
		weapon_range = range_override if range_override > 0.0 else FALLBACK_RANGE
		var enemy_size: float = maxf(0.05, size_scale)
		scale = Vector2(enemy_size, enemy_size)
		_apply_shooter_velocity()
		_setup_falloff()
		# De speler heeft alleen een Area2D (groep "player"), geen botsvorm op zijn lichaam.
		area_entered.connect(_on_area_entered)
		return

	var size_mult: float = Game.debug_bullet_size_multiplier if Game.debug_bullet_size_multiplier > 0.0 else 1.0
	var speed_mult: float = Game.debug_bullet_speed_multiplier if Game.debug_bullet_speed_multiplier > 0.0 else 1.0

	var final_size: float = maxf(0.05, size_scale) * size_mult
	scale = Vector2(final_size, final_size)
	speed *= speed_mult

	# F1-schade: een kommagetal (0,3x moet ook werken; vroeger werd dat afgerond naar 0).
	if Game.debug_damage_multiplier > 0.0:
		damage *= Game.debug_damage_multiplier
		explosion_damage *= Game.debug_damage_multiplier
	
	weapon_range = range_override if range_override > 0.0 else _read_weapon_range()
	if Game.debug_range_multiplier:
		weapon_range *= Game.debug_range_multiplier
	_apply_shooter_velocity()
	_setup_falloff()


# ---------------------------------------------------------------- schade-afval (Daan, Brainstorm 12 dec)
## De range-stat bepaalt hoe ver een kogel VOLLE schade doet. Daarna vliegt hij door, maar de schade
## zakt: over damage_fall_of_range × bereik loopt hij af van 100% naar 0%. De kogel krimpt mee (op 20%
## van zijn grootte is hij nog net te zien). Onder min_damage verdwijnt hij.
## Kolom damage_fall_of_range op de wapenrij: leeg of 0 = geen afval (oud gedrag: weg aan het eind van
## het bereik). Orb bomb, stuiterbal, plakbom, raket, mortier en golfkanon hebben geen afval (Daan).
## world/bullet_settings, bijv. "min_damage:0.5/max_size:190":
##   min_damage  onder deze schade verdwijnt een afvallende kogel
##   max_size    grootste kogel in pixels (komeet ~126 px; Daan: ~150% daarvan). Groter wordt de kogel
##               niet, de schade kan wel hoger.
## Geldt voor de speler en voor vijanden (zelfde kolom van het wapen).
const BULLET_DEFAULTS := {"min_damage": 0.5, "max_size": 190.0}
static var _bullet_text: String = "-"
static var _bullet_settings: Dictionary = {}
var _fall: float = 0.0


static func bullet_setting(key: String) -> float:
	var text: String = Ssot.get_text("world", "bullet_settings", "")
	if text != _bullet_text:
		_bullet_text = text
		_bullet_settings = BULLET_DEFAULTS.duplicate()
		for part in text.split("/", false):
			var kv: PackedStringArray = part.split(":", false)
			if kv.size() == 2 and BULLET_DEFAULTS.has(kv[0].strip_edges()) and kv[1].strip_edges().is_valid_float():
				_bullet_settings[kv[0].strip_edges()] = maxf(0.0, kv[1].strip_edges().to_float())
	return float(_bullet_settings.get(key, BULLET_DEFAULTS.get(key, 0.0)))


func _setup_falloff() -> void:
	if weapon_id != "" and Ssot.has_row(weapon_id):
		_fall = clampf(Ssot.get_number(weapon_id, "damage_fall_of_range", 0.0), 0.0, 20.0)
	# Grootste kogel: de sprite op het scherm niet groter dan max_size pixels.
	var sprite: Sprite2D = get_node_or_null("Sprite") as Sprite2D
	if sprite != null and sprite.texture != null:
		var shown: float = sprite.texture.get_height() * absf(sprite.scale.y) * absf(scale.y)
		var cap: float = bullet_setting("max_size")
		if cap > 0.0 and shown > cap:
			scale *= cap / shown
	_start_scale = absf(scale.x)


## 1 binnen het bereik; daarna loopt het af naar 0 (alleen met damage_fall_of_range).
func fall_factor() -> float:
	if _fall <= 0.0 or traveled_distance <= weapon_range:
		return 1.0
	return clampf(1.0 - (traveled_distance - weapon_range) / maxf(1.0, weapon_range * _fall), 0.0, 1.0)


# Vaart van de schutter erbij (als vector). De kogel draait mee naar de nieuwe richting en het bereik
# groeit en krimpt mee, zodat hij even lang vliegt: meer vaart = verder (zoals in The Binding of Isaac).
func _apply_shooter_velocity() -> void:
	var inherit: float = clampf(Ssot.get_number("world", "shot_inherit_velocity", 0.75), 0.0, 2.0)
	if inherit <= 0.0 or speed <= 0.0 or shooter_velocity == Vector2.ZERO:
		return
	var base_speed: float = speed
	var base_range: float = weapon_range
	# Alle vliegrichtingen tellen mee (als vector), maar met een kleine factor (Daan, 5 dec).
	# Nooit de verkeerde kant op: de snelheid IN de mikrichting blijft minstens MIN_INHERIT_FACTOR van de
	# gewone snelheid, ook voor de buitenste hagel van een shotgun als je achteruit vliegt.
	var aim: Vector2 = Vector2.from_angle(global_rotation)
	var flight: Vector2
	var min_forward: float = speed * MIN_INHERIT_FACTOR
	if aim_compensate:
		var carried: Vector2 = shooter_velocity * inherit
		var along: float = carried.dot(aim)
		var across: float = (carried - aim * along).length()
		var forward_speed: float = sqrt(maxf(0.0, speed * speed - across * across)) + along
		flight = aim * maxf(forward_speed, min_forward)
	else:
		flight = aim * speed + shooter_velocity * inherit
		var forward: float = flight.dot(aim)
		if forward < min_forward:
			flight += aim * (min_forward - forward)
	var new_speed: float = flight.length()
	global_rotation = flight.angle()
	if projectile_health > 0.0 and new_speed < base_speed:
		# Raket: traag weg, dan versnellen naar de gewone snelheid; het bereik blijft het gewone bereik.
		speed = new_speed
		_accel_to = base_speed
		weapon_range = base_range
		return
	weapon_range *= new_speed / speed
	speed = new_speed


# Haalt het bereik van het actieve wapen op uit de wapenwaarden van de speler
# (dezelfde bron die weapon.gd gebruikt, en die uit de CSV gevuld wordt).
func _read_weapon_range() -> float:
	var player = Game.active_player
	if is_instance_valid(player) and "current_weapon_stats" in player:
		var stats = player.current_weapon_stats
		if stats is Dictionary:
			for key in ["weapon_range", "range", "base_range"]:
				if stats.has(key):
					return float(stats[key])
	
	if not _range_warning_shown:
		_range_warning_shown = true
		push_warning("KOGEL: geen bereik gevonden in de wapenwaarden van de speler. Standaard %s gebruikt." % FALLBACK_RANGE)
	return FALLBACK_RANGE


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or get_tree() == null or get_tree().paused: return
	if from_enemy:
		delta *= TimeField.factor_at(global_position)  # Tijddilatatie: vijandkogels trager (7 dec)
		_check_graze()

	# Plakbom die vastzit of stilhangt: meebewegen met het doel en wachten op alt fire of een eigen kogel.
	if _stuck_to != null or _resting:
		if _stuck_to != null:
			if is_instance_valid(_stuck_to) and not _stuck_to.is_queued_for_deletion():
				global_position = _stuck_to.global_position + _stuck_offset.rotated(_stuck_to.global_rotation)
			else:
				_stuck_to = null
				_resting = true  # doel dood: blijft op die plek hangen
		_check_bullet_contacts()
		return

	# Orb bomb: zelf een doel zoeken (als de lock-on er geen gaf).
	if homing_turn > 0.0 and homing_target == null:
		_homing_search_left -= delta
		if _homing_search_left <= 0.0:
			_homing_search_left = HOMING_SEARCH_INTERVAL
			var found: Node2D = _find_homing_target()
			if found != null:
				homing_target = found
				homing_turn_speed = homing_turn
	if (sticky and not from_enemy) or projectile_health > 0.0:
		_check_bullet_contacts()
		if _exploded:
			return
	if aegis_shield and not from_enemy:
		_check_aegis()

	# GECORRIGEERD: Gebruikt de betrouwbare transform-richting van Godot 4.7
	# Dit voorkomt dat de kogel bij een verkeerde rotatie-matrix naar (0,0) schiet!
	# Homing: bijsturen naar het vastgezette doel, zo snel als de speler zelf kan draaien.
	if homing_target != null:
		if is_instance_valid(homing_target) and not homing_target.is_queued_for_deletion():
			var wanted: float = (homing_target.global_position - global_position).angle()
			global_rotation = rotate_toward(global_rotation, wanted, homing_turn_speed * delta)
		else:
			homing_target = null  # doel weg: verder rechtdoor
	if _accel_to > 0.0:
		speed = move_toward(speed, _accel_to, _accel_to * ROCKET_ACCEL * delta)
		if speed >= _accel_to:
			_accel_to = 0.0
	if projectile_health > 0.0:
		if _projectile_max_health <= 0.0:
			_projectile_max_health = projectile_health
		_update_health_bar()
	var move_amount: float = speed * delta
	# Richting zonder schaal: transform.x is zo lang als de schaal van de kogel (base_size). Een kleine
	# kogel (pistool 0,5) vloog daardoor half zo snel en kwam maar tot de helft van zijn bereik.
	global_position += transform.x.normalized() * move_amount
	
	# Stuiteren tegen de rand van de kamer.
	if bounce_left > 0:
		var pos: Vector2 = global_position
		var bounced: bool = false
		var room: Vector2 = RoomBounds.size()
		if pos.x < 0.0 or pos.x > room.x:
			global_rotation = PI - global_rotation
			pos.x = clampf(pos.x, 0.0, room.x)
			bounced = true
		if pos.y < 0.0 or pos.y > room.y:
			global_rotation = -global_rotation
			pos.y = clampf(pos.y, 0.0, room.y)
			bounced = true
		if bounced:
			global_position = pos
			bounce_left -= 1
			Sfx.play("bullet_bounce", global_position)
			damage *= bounce_damage_multiplier
			_grow_on_bounce()
			_hit_ids.clear()  # na een stuit tegen de rand mag hij vijanden opnieuw raken
			if seek_bounce:
				Synergies.aim_at_nearest(self, null)
	
	# Bereik-controle: ruim de kogel op als zijn bereik op is (een explosieve kogel ontploft dan).
	traveled_distance += move_amount
	if _fall > 0.0:
		# Afval: krimpen met de schade; weg als de schade te laag is.
		var left: float = fall_factor()
		if left < 1.0:
			var k: float = _start_scale * maxf(0.2, left)
			scale = Vector2(k, k)
		if damage * left < bullet_setting("min_damage") or left <= 0.0:
			queue_free()
		return
	if traveled_distance >= weapon_range:
		# Plakbom (Daan, 12 dec): plakt alleen nog als hij iets raakt; aan het eind van zijn bereik
		# gaat hij gewoon af, net als een orb bomb (vroeger bleef hij daar in de lucht hangen).
		_explode()
		queue_free()


## Stuiterbal (Daan, 12 dec): wordt bij elke stuit groter. Kolom bounce_size_growth van het wapen
## (keuze Claude: 1.15 = 15% groter per stuit; leeg of 1 = niet), hooguit BOUNCE_SIZE_CAP keer zo
## groot als bij het afvuren.
const BOUNCE_SIZE_CAP := 3.0
## Clustermortier (Daan, Brainstorm 12 dec): bij de ontploffing (treffer of eind van het bereik)
## cluster_count kleine kogels rondom, elk cluster_damage schade (kolommen op de wapenrij).
var cluster_count: int = 0
var cluster_damage: float = 0.0
## Beehive (ronde 34): > 0 = de clusterstukjes zijn bijen die bijsturen naar een doel (radialen/s).
var cluster_homing: float = 0.0
## Synergie-mijlpalen (ronde 34, zie Synergies): 0/false = uit.
var fragments: int = 0          # Doorboorders 125: bij doorboren splinters naar opzij
var seek_bounce: bool = false   # Ricochet 125: na een stuit richting de dichtstbijzijnde vijand
var resonance: float = 0.0      # Burst 125: extra schade per eerdere treffer op hetzelfde doel (kort na elkaar)
var singularity: float = 0.0    # Heavy Rounds 100: bij een treffer trekt hij vijanden in deze straal naar zich toe
const CLUSTER_RANGE := 240.0
const CLUSTER_SPEED := 520.0
const CLUSTER_SIZE := 0.45


func _spawn_cluster(center: Vector2) -> void:
	if cluster_count <= 0 or cluster_damage <= 0.0 or scene_file_path == "":
		return
	var packed: PackedScene = load(scene_file_path) as PackedScene
	var parent: Node = get_tree().current_scene
	if packed == null or parent == null:
		return
	Sfx.play("cluster_split", center)
	var turn: float = randf() * TAU
	for i in cluster_count:
		var bit = packed.instantiate()
		bit.from_enemy = from_enemy
		bit.shooter_faction = shooter_faction
		bit.shooter_name = shooter_name
		bit.shooter_key = shooter_key
		bit.damage = cluster_damage
		bit.damage_type = damage_type
		bit.size_scale = CLUSTER_SIZE
		bit.speed = CLUSTER_SPEED
		bit.range_override = CLUSTER_RANGE
		bit.global_position = center
		bit.global_rotation = turn + TAU * float(i) / float(cluster_count)
		bit.modulate = modulate
		if cluster_homing > 0.0:
			bit.homing_turn = cluster_homing
			bit.range_override = SpecialWeapons.setting(weapon_id, "bee_range") if Ssot.has_row(weapon_id) else CLUSTER_RANGE
			bit.speed = CLUSTER_SPEED * 0.7
			bit.weapon_id = "bee"  # eigen plaatje: Placeholders/Bullets/bee.png (als het er is)
		parent.call_deferred("add_child", bit)


var _start_scale: float = 0.0  # grootte bij het afvuren (stuiterbal groeit, afval krimpt)


func _grow_on_bounce() -> void:
	var growth: float = clampf(Ssot.get_number(weapon_id, "bounce_size_growth", 1.0), 1.0, 2.0) if Ssot.has_row(weapon_id) else 1.0
	if growth <= 1.0:
		return
	if _start_scale <= 0.0:
		_start_scale = absf(scale.x)
	var next: float = minf(absf(scale.x) * growth, _start_scale * BOUNCE_SIZE_CAP)
	scale = Vector2(next, next)


# Vijandkogel raakt de speler.
func _on_area_entered(area: Area2D) -> void:
	if not from_enemy or not is_instance_valid(area) or not area.is_in_group("player"):
		return
	if shooter_faction == Decoy.ALLY_SIDE:
		return  # kogel van een lokdoel of verliefde vijand: raakt de speler niet
	var player: Node = area.get_parent()
	if not is_instance_valid(player) or _hit_ids.has(player.get_instance_id()):
		return
	_hit_ids[player.get_instance_id()] = true
	_hit_player = true  # ronde 45: geraakt = niet "scherend langs"
	# Albedo / zwarte straler (7 dec, CombatSkills): terugkaatsen of opslokken in plaats van schade.
	match CombatSkills.incoming_bullet():
		"reflect":
			_reflect_to_player_side()
			return
		"absorb":
			if player.has_method("add_energy_points"):
				player.add_energy_points(CombatSkills.stat("blackbody_energy"))
			Sfx.play("energy_harvest", global_position)
			queue_free()
			return
	if player.has_method("take_damage"):
		DeathCause.note(player, shooter_name if shooter_name != "" else tr("een vijandelijke kogel"))
		DamageCalc.mark_attacker(player, shooter_faction, _who())  # speellog: wie raakte de speler
		player.take_damage(DamageCalc.scaled(damage * fall_factor(), damage_type, player))
	if knockback_force > 0.0 and "velocity" in player:
		player.velocity += transform.x.normalized() * knockback_force
	_after_hit(player)


## Maser (ronde 36, idee Daan: "microwave mining laser: heel veel damage tegen asteroïden en kometen,
## en ook een beetje extra tegen gebouwen"). Werkt voor elk wapen met in special_settings:
##   vs_neutral:<factor>   asteroïden, kometen en andere neutrals (groep "neutrals")
##   vs_building:<factor>  fabrieken, torens, HQ's en outposts (EnemySpawner)
## Leeg = 1 (geen verschil). Per wapen één keer opgezocht (cache), dus geen werk per treffer.
static var _target_factors: Dictionary = {}

static func target_factor(id: String, body: Node) -> float:
	if id == "" or not is_instance_valid(body):
		return 1.0
	var f: Vector2
	if _target_factors.has(id):
		f = _target_factors[id]
	else:
		f = Vector2(RowSettings.number(id, "vs_neutral", 1.0, 0.0, 50.0), RowSettings.number(id, "vs_building", 1.0, 0.0, 50.0))
		_target_factors[id] = f
	if body.is_in_group("neutrals"):
		return f.x
	if body is EnemySpawner:
		return f.y
	return 1.0


func _on_body_entered(body: Node2D) -> void:
	if not is_instance_valid(body) or _stuck_to != null or _resting: return
	# Ronde 37: grotwanden (CaveLayout) houden elke kogel tegen. Bommen ontploffen ertegen.
	if body.is_in_group("cave_walls"):
		_explode()
		queue_free()
		return
	# Neutrals (asteroïden, kometen) worden door iedereen geraakt; ze vangen dus ook kogels op.
	var neutral: bool = body.is_in_group("neutrals")
	if not from_enemy and body.is_in_group("player_allies"):
		return  # jouw kogels gaan door je lokdoel en verliefde vijanden heen
	if from_enemy and not neutral and not TargetPicker.is_hostile_to(shooter_faction, body):
		return  # vijandkogels gaan door de eigen factie heen (en raken niets zonder factie)
	# "shootables" (ronde 43): dingen die alleen de speler kapot kan schieten, zoals de eieren van de koningin.
	if neutral or body.is_in_group("targets") or body.is_in_group("Enemies") or body.is_in_group("enemies") \
			or (not from_enemy and body.is_in_group("shootables")):
		if _hit_ids.has(body.get_instance_id()):
			return  # dit doel is al geraakt (pierce/bounce)
		_hit_ids[body.get_instance_id()] = true
		# De vliegrichting van de kogel gaat mee, zodat de loot de goede kant op spat.
		var impact_direction: Vector2 = transform.x.normalized()
		# Plakbom: vastplakken, geen schade (die komt van de ontploffing).
		if sticky and not from_enemy:
			_stick_to(body)
			return
		# Pantser (Apex Frame, Daan 5 dec): voorkant dikker, achterkant zwak, en kans dat de kogel
		# van de voorkant afketst (dan geen schade en vliegt hij verder).
		var armor: float = DamageCalc.armor_factor(body, impact_direction)
		if armor < 1.0 and DamageCalc.ricochets(body, impact_direction):
			Sfx.play("hit_armor", global_position)  # afgeketst op pantser (Apex Frame)
			_ricochet_off(body)
			return
		if shield_break != 1.0:
			DamageCalc.mark_shield_bonus(body, shield_break)
		if body.has_method("take_damage"):
			# Wie het wil weten (de testdummy), hoort eerst welk damage type deze treffer heeft.
			if body.has_method("on_hit_info"):
				body.on_hit_info(damage, damage_type)
			# Resistances en zwaktes van het doel tellen mee (DamageCalc).
			DamageCalc.mark_attacker(body, shooter_faction if from_enemy and shooter_faction != "" else DamageCalc.PLAYER_SIDE, _who())
			# Rood-/blauwverschuiving (7 dec): kogels van de speler doen meer schade ver weg of dichtbij.
			var shift: float = 1.0 if from_enemy else CombatSkills.shift_factor(traveled_distance / maxf(weapon_range, 1.0))
			if resonance > 0.0:
				shift *= Synergies.resonance_factor(body, resonance)
			shift *= target_factor(weapon_id, body)
			body.take_damage(DamageCalc.scaled(damage * armor * shift * fall_factor(), damage_type, body), true, impact_direction)
			if damage_over_time > 0.0:
				DamageOverTime.apply(body, damage_over_time, damage_over_time_seconds, damage_type,
						shooter_faction if from_enemy and shooter_faction != "" else DamageCalc.PLAYER_SIDE)
			# Ronde 45: Valse vlag (idee goedgekeurd door Daan 15 dec): het doel geeft een andere factie de schuld.
			if not from_enemy and is_instance_valid(body) and body.has_method("false_flag"):
				var flag: Dictionary = false_flag_settings(weapon_id)
				if not flag.is_empty():
					body.false_flag(flag)
		if knockback_force > 0.0:
			if body.has_method("apply_knockback"):
				body.apply_knockback(impact_direction * knockback_force)
			elif "velocity" in body:
				body.velocity += impact_direction * knockback_force
		_after_hit(body)


# Na een treffer: ontploffen, doorboren, stuiteren of verdwijnen (in die volgorde).
## Albedo: de vijandkogel kaatst terug en is vanaf nu van de speler (raakt vijanden, niet jou).
func _reflect_to_player_side() -> void:
	from_enemy = false
	shooter_faction = ""
	global_rotation += PI
	traveled_distance = 0.0
	_hit_ids.clear()
	Sfx.play("hit_armor", global_position)


func _after_hit(target: Node2D) -> void:
	if singularity > 0.0 and not from_enemy:
		Synergies.pull(self, global_position, singularity)
	if explosion_radius > 0.0 and explosion_damage > 0.0:
		_explode()
		queue_free()
	elif pierce_left > 0:
		pierce_left -= 1
		if fragments > 0:
			Synergies.fragments(self, fragments)
	elif bounce_left > 0:
		bounce_left -= 1
		Sfx.play("bullet_bounce", global_position)
		damage *= bounce_damage_multiplier
		_grow_on_bounce()
		# Na een stuit mag de kogel eerdere doelen opnieuw raken (heen en weer tussen twee vijanden);
		# alleen het doel waar hij net vanaf stuit niet, anders raakt hij het meteen nog eens.
		_hit_ids = {target.get_instance_id(): true}
		var normal: Vector2 = (global_position - target.global_position).normalized()
		if normal == Vector2.ZERO:
			normal = -transform.x.normalized()
		global_rotation = transform.x.normalized().bounce(normal).angle()
		if seek_bounce:
			Synergies.aim_at_nearest(self, target)
	else:
		queue_free()


# Ontploffing: schade aan alles binnen explosion_radius (één keer per kogel).
func _explode() -> void:
	if _exploded or explosion_radius <= 0.0 or explosion_damage <= 0.0 or not is_inside_tree():
		return
	_exploded = true
	var center: Vector2 = global_position
	PlayLog.note_event("ontploffing " + (weapon_id if weapon_id != "" else "?"))  # speellog: framedrops verklaren
	_spawn_cluster(center)
	# Raket (projectiel met levens) eigen ontploffing, de rest (orb bomb, sticky) de kleine.
	Sfx.play("rocket_explode" if projectile_health > 0.0 else "explosion_small", center)
	var flash_script: Script = load("res://Entities/Effects/explosion_flash.gd")
	if flash_script != null:
		var flash: Node2D = Node2D.new()
		flash.set_script(flash_script)
		flash.set("radius", explosion_radius)
		get_tree().current_scene.add_child(flash)
		flash.global_position = center
	# Bom van een lokdoel of verliefde vijand (Decoy.ALLY_SIDE): geen friendly fire op de speler (Daan, 7 dec (18)).
	if from_enemy and shooter_faction != Decoy.ALLY_SIDE:
		var player: Node2D = Game.active_player
		if is_instance_valid(player) and player.global_position.distance_to(center) <= explosion_radius:
			DeathCause.note(player, (shooter_name + " (ontploffing)") if shooter_name != "" else tr("een ontploffing"))
			DamageCalc.mark_attacker(player, shooter_faction, _who())  # speellog
			if not AegisOrbs.absorbs(player, center):  # Aegis-schildje vangt de ontploffing op (ronde 31)
				player.take_damage(DamageCalc.scaled(explosion_damage, damage_type, player))
		if shooter_faction == "":
			return
	var victims: Dictionary = {}
	# Ronde 45 (prestaties): alleen wat in de buurt is (SpatialGrid), niet drie hele groepen per ontploffing.
	for node in SpatialGrid.near_groups(get_tree(), ["targets", "enemies", "neutrals"], center, explosion_radius):
		if victims.has(node) or not node is Node2D or not node.has_method("take_damage"):
			continue
		# Vijandbom: friendly fire, dus ook de eigen factie (de schutter heeft vooraf gekeken of het
		# de moeite is, zie TargetPicker.aoe_ok). Zonder factie (testdummy) niet.
		if from_enemy and not ("faction" in node and str(node.faction) != ""):
			continue
		if shooter_faction == Decoy.ALLY_SIDE and node.is_in_group("player_allies"):
			continue  # bom van jouw kant raakt je lokdoelen en verliefde vijanden niet
		if node.global_position.distance_to(center) <= explosion_radius:
			victims[node] = true
	for victim in victims:
		var push: Vector2 = (victim.global_position - center).normalized()
		if victim.has_method("on_hit_info"):
			victim.on_hit_info(explosion_damage, damage_type)
		DamageCalc.mark_attacker(victim, shooter_faction if from_enemy and shooter_faction != "" else DamageCalc.PLAYER_SIDE, _who())
		if shield_break != 1.0:
			DamageCalc.mark_shield_bonus(victim, shield_break)
		victim.take_damage(DamageCalc.scaled(explosion_damage, damage_type, victim), true, push)
		# Duw van de ontploffing (sticky orb bomb: veel knockback, Daan 5 dec).
		if knockback_force > 0.0 and is_instance_valid(victim):
			if victim.has_method("apply_knockback"):
				victim.apply_knockback(push * knockback_force)
			elif "velocity" in victim:
				victim.velocity += push * knockback_force


## Sprite per damage type (Daan, 28 nov): groen = acid/corrosive, rood = heat, blauw = cold, geel =
## electric, wit = physical (neutraal). SSOT: kolom bullet_sprite op de rijen damage_<type>
## (damage_physical, damage_acid, ...). Twee types (hybride): het eerste telt. Leeg of onbekend =
## de sprite uit de scene. De kogel blijft even hoog als met de oude sprite (alleen de kleur/vorm wisselt).
const SPRITE_ROW_PREFIX := "damage_"
static var _type_textures: Dictionary = {}

func _apply_type_sprite() -> void:
	var sprite: Sprite2D = get_node_or_null("Sprite") as Sprite2D
	if sprite == null:
		return
	if not has_meta("base_texture_height") and sprite.texture != null:
		set_meta("base_texture_height", float(sprite.texture.get_height()) * sprite.scale.y)
	# Eigen kogelvorm per wapen (Daan, 6 dec: de raket moet een raketje zijn, geen grote kogel):
	# Sprites Models/Placeholders/Bullets/<wapen zonder weapon_>.png. Die gaat voor de damage-type-kleur.
	var own: String = PlaceholderArt.placeholder_path("Bullets", weapon_id.trim_prefix("weapon_")) if weapon_id.is_valid_identifier() else ""
	var texture: Texture2D = PlaceholderArt.load_texture(own) if own != "" else _texture_for(DamageCalc.types_of(damage_type)[0])
	if texture == null or texture == sprite.texture:
		return
	sprite.texture = texture
	var target: float = float(get_meta("base_texture_height", texture.get_height()))
	if own != "":
		target *= OWN_SPRITE_HEIGHT_FACTOR
	var k: float = target / maxf(1.0, float(texture.get_height()))
	sprite.scale = Vector2(k, k)


static func _texture_for(type: String) -> Texture2D:
	if _type_textures.has(type):
		return _type_textures[type]
	# Geen rij of leeg pad: de kogel uit de scene. Wel een pad maar niet gevonden: het Godot-icoon.
	var texture: Texture2D = null
	var path: String = Ssot.get_text(SPRITE_ROW_PREFIX + type, "bullet_sprite", "").strip_edges()
	if path != "":
		texture = PlaceholderArt.load_texture(path)
	_type_textures[type] = texture
	return texture


## De schade als heel getal voor take_damage: afgerond, en minimaal 1 als er schade is.
func hit_damage() -> int:
	if damage <= 0.0:
		return 0
	return maxi(1, roundi(damage * fall_factor()))


# --- ONTHOUDEN: de drie functies voor de groep "saveable" ---

# Een kogel heeft geen vaste naam, dus elke kogel krijgt een eigen nummer.
## Duwgolf van de speler (PushWave, golfkanon): remt deze vijandkogel af of duwt hem weg.
## 'direction' = van het schip af, 'strength' 0..1: de vliegrichting schuift zoveel naar "weg van het
## schip". Een kogel die recht op je af komt staat bij 0,5 ongeveer stil en vliegt bij 1 even hard terug.
## Een kogel gaat nooit langzamer dan MIN_PUSHED_SPEED_FACTOR van zijn snelheid (anders bleef hij
## eeuwig hangen, want zijn bereik telt alleen afgelegde afstand).
const MIN_PUSHED_SPEED_FACTOR := 0.15

func push_by_wave(direction: Vector2, strength: float) -> void:
	if not from_enemy or speed <= 0.0 or not direction.is_finite() or direction == Vector2.ZERO:
		return
	var s: float = clampf(strength, 0.0, 1.0)
	if s <= 0.0:
		return
	var away: Vector2 = direction.normalized()
	var flight: Vector2 = Vector2.from_angle(global_rotation) * speed
	var pushed: Vector2 = flight.lerp(away * speed, s)
	var min_speed: float = speed * MIN_PUSHED_SPEED_FACTOR
	if pushed.length() < min_speed:
		pushed = away * min_speed
	speed = pushed.length()
	global_rotation = pushed.angle()


## Plakbom: vastplakken aan dit doel (of, als het een neutral is, ook gewoon daaraan).
func _stick_to(body: Node2D) -> void:
	_stuck_to = body
	_stuck_offset = (global_position - body.global_position).rotated(-body.global_rotation)
	homing_target = null


## Kogel ketst af op een pantser: spiegelen tegen de voorkant, doel onthouden zodat hij het niet
## meteen nog eens raakt.
func _ricochet_off(body: Node2D) -> void:
	_hit_ids = {body.get_instance_id(): true}
	var normal: Vector2 = (global_position - body.global_position).normalized()
	if normal == Vector2.ZERO:
		normal = -transform.x.normalized()
	global_rotation = transform.x.normalized().bounce(normal).angle()
	homing_target = null


## Orb bomb: dichtstbijzijnde vijand binnen het bereik dat nog over is, voor de kogel (HOMING_CONE).
func _find_homing_target() -> Node2D:
	var best: Node2D = null
	var best_distance: float = maxf(0.0, weapon_range - traveled_distance)
	var forward: Vector2 = transform.x.normalized()
	for node in get_tree().get_nodes_in_group("enemies"):
		if not node is Node2D or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var to: Vector2 = (node as Node2D).global_position - global_position
		var distance: float = to.length()
		if distance <= 1.0 or distance > best_distance or absf(forward.angle_to(to)) > HOMING_CONE:
			continue
		best = node
		best_distance = distance
	return best


## Kogel tegen kogel (Daan, 5 dec):
## - Projectiel met levens (projectile_health > 0: orb bomb, raket; van speler én vijand): een kogel
##   van de andere kant haalt er één leven af (7 dec: levens = aantal treffers; eerst een schildje,
##   mijlpaal bullet_shield). Op 0
##   ontploft het projectiel. De kogel die raakt is op.
## - Plakbom: raakt een eigen (niet-plakkende) kogel hem, dan ontploft hij.
## Alleen voor deze paar projectielen, met een simpele afstandscheck (er zijn er nooit veel tegelijk).
func _check_bullet_contacts() -> void:
	# Prestaties (ronde 32): alleen kogels in de vakjes eromheen, niet alle kogels in de kamer.
	for node in SpatialGrid.near(get_tree(), &"projectiles", global_position, BULLET_TOUCH_RADIUS * maxf(scale.x, 1.0)):
		if node == self or not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion():
			continue
		if global_position.distance_to((node as Node2D).global_position) > BULLET_TOUCH_RADIUS * maxf(scale.x, 1.0):
			continue
		var other_is_enemy: bool = node.get("from_enemy") == true
		if sticky and not from_enemy:
			if not other_is_enemy and node.get("sticky") != true:
				detonate()
				node.queue_free()
				return
			continue
		if other_is_enemy == from_enemy or projectile_health <= 0.0:
			continue  # eigen kant, of dit projectiel is niet af te schieten
		node.queue_free()
		if bullet_shield > 0:
			bullet_shield -= 1
			continue
		if _projectile_max_health <= 0.0:
			_projectile_max_health = projectile_health
		# Daan 7 dec: levens = aantal treffers. Elke kogel haalt er precies één af, hoe sterk hij ook is
		# (raket base_projectile_health 2: de eerste kogel overleeft hij, de tweede laat hem ontploffen).
		projectile_health -= 1.0
		queue_redraw()
		if projectile_health <= 0.0:
			_explode()
			queue_free()
			return


## Aegis-schildje: de eerste vijandkogel die deze kogel raakt verdwijnt; daarna is het schildje op.
## Alleen kogels met een schildje doen deze check (prestaties).
func _check_aegis() -> void:
	for node in SpatialGrid.near(get_tree(), &"projectiles", global_position, BULLET_TOUCH_RADIUS * maxf(scale.x, 1.0)):
		if node == self or not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion():
			continue
		if node.get("from_enemy") != true:
			continue
		if global_position.distance_to((node as Node2D).global_position) <= BULLET_TOUCH_RADIUS * maxf(scale.x, 1.0):
			node.queue_free()
			aegis_shield = false
			Sfx.play("aegis_block", global_position)
			queue_redraw()
			return


func _draw() -> void:
	if aegis_shield:
		draw_arc(Vector2.ZERO, BULLET_TOUCH_RADIUS / maxf(scale.x, 0.1), 0.0, TAU, 16, AEGIS_RING_COLOR, 2.0)


## Healthbalkje bij een projectiel met levens (raket, orb bomb). Tweede versie (Daan, 6 dec: nog steeds
## niet te zien): een los node (top_level) boven de kogel, zodat de sprite er niet overheen tekent en
## draaien/schaal van de kogel niet meetellen.
var _hp_bar: _HealthBar = null

func _update_health_bar() -> void:
	if _hp_bar == null:
		_hp_bar = _HealthBar.new()
		_hp_bar.top_level = true
		_hp_bar.z_index = 60
		add_child(_hp_bar)
	_hp_bar.global_position = global_position + Vector2(0.0, -16.0)
	_hp_bar.fraction = clampf(projectile_health / maxf(_projectile_max_health, 0.001), 0.0, 1.0)
	_hp_bar.queue_redraw()


class _HealthBar extends Node2D:
	var fraction: float = 1.0

	func _draw() -> void:
		var w: float = 22.0
		draw_rect(Rect2(-w / 2.0, 0.0, w, 3.0), Color(0.1, 0.1, 0.1, 0.8))
		draw_rect(Rect2(-w / 2.0, 0.0, w * fraction, 3.0), Color(1.0, 0.35, 0.3, 0.95))


## Alt fire "detonate": nu ontploffen. Alleen kogels met een explosie; geeft true als het lukte.
func detonate() -> bool:
	if _exploded or explosion_radius <= 0.0 or explosion_damage <= 0.0 or not is_inside_tree():
		return false
	_explode()
	queue_free()
	return true


func get_run_id() -> String:
	return "bullet_" + str(get_instance_id())


# Wat deze kogel wil bewaren: plek, richting, snelheid, schade en hoe ver hij al gevlogen heeft.
func get_run_state() -> Dictionary:
	# Een kogel die al ver buiten de kamer vliegt, hoeft niet bewaard te worden.
	var room: Rect2 = Rect2(Vector2(-200.0, -200.0), RoomBounds.size() + Vector2(400.0, 400.0))
	if not room.has_point(global_position):
		return {}
	return {
		"x": global_position.x,
		"y": global_position.y,
		"rot": global_rotation,
		"speed": speed,
		"damage": damage,
		"size": scale.x,
		"range": weapon_range,
		"traveled": traveled_distance,
		"enemy": from_enemy,
		"faction": shooter_faction,
		"type": damage_type,
		"pierce": pierce_left,
		"bounce": bounce_left,
		"bounce_mult": bounce_damage_multiplier,
		"dot": damage_over_time,
		"dot_s": damage_over_time_seconds,
		"knockback": knockback_force,
		"explosion_damage": explosion_damage,
		"explosion_radius": explosion_radius,
		"weapon": weapon_id,
		"homing_turn": homing_turn,
		"bullet_shield": bullet_shield,
		"aegis": aegis_shield,
		"shield_break": shield_break,
		"projectile_health": projectile_health,
		"max_health": _projectile_max_health,
		"accel_to": _accel_to,
		"sticky": sticky,
		"resting": _resting or _stuck_to != null,
	}


# Zet de bewaarde gegevens terug. Snelheid en schade zijn bewaard MET de F1-vermenigvuldigers
# erin, dus ze worden hier gewoon overgenomen en niet nog een keer vermenigvuldigd.
func apply_run_state(data: Dictionary) -> void:
	global_position = Vector2(float(data.get("x", global_position.x)), float(data.get("y", global_position.y)))
	global_rotation = float(data.get("rot", global_rotation))
	speed = float(data.get("speed", speed))
	damage = float(data.get("damage", damage))
	var saved_size: float = float(data.get("size", scale.x))
	if saved_size > 0.0:
		scale = Vector2(saved_size, saved_size)
	weapon_range = float(data.get("range", weapon_range))
	traveled_distance = float(data.get("traveled", traveled_distance))
	pierce_left = maxi(0, SaveSystem._safe_int(data.get("pierce", 0)))
	bounce_left = maxi(0, SaveSystem._safe_int(data.get("bounce", 0)))
	bounce_damage_multiplier = clampf(SaveSystem._safe_float(data.get("bounce_mult", 1.0)), 0.1, 10.0)
	damage_over_time = clampf(SaveSystem._safe_float(data.get("dot", 0.0)), 0.0, DamageOverTime.MAX_DPS)
	damage_over_time_seconds = clampf(SaveSystem._safe_float(data.get("dot_s", DamageOverTime.DEFAULT_SECONDS)), 0.0, DamageOverTime.MAX_SECONDS)
	knockback_force = maxf(0.0, SaveSystem._safe_float(data.get("knockback", 0.0)))
	explosion_damage = maxf(0.0, SaveSystem._safe_float(data.get("explosion_damage", 0.0)))
	explosion_radius = maxf(0.0, SaveSystem._safe_float(data.get("explosion_radius", 0.0)))
	homing_turn = clampf(SaveSystem._safe_float(data.get("homing_turn", 0.0)), 0.0, 20.0)
	bullet_shield = clampi(SaveSystem._safe_int(data.get("bullet_shield", 0)), 0, 99)
	aegis_shield = data.get("aegis", false) == true
	shield_break = clampf(SaveSystem._safe_float(data.get("shield_break", 1.0)), 0.0, 10.0)
	projectile_health = clampf(SaveSystem._safe_float(data.get("projectile_health", 0.0)), 0.0, 100000.0)
	_projectile_max_health = clampf(SaveSystem._safe_float(data.get("max_health", 0.0)), 0.0, 100000.0)
	_accel_to = clampf(SaveSystem._safe_float(data.get("accel_to", 0.0)), 0.0, 20000.0)
	sticky = bool(data.get("sticky", false))
	# Een plakbom die vastzat, blijft na laden op die plek hangen (het doel wordt niet onthouden).
	_resting = sticky and bool(data.get("resting", false))
	# Factie en damage type: alleen korte, nette namen (een aangepaste save kan van alles bevatten).
	var saved_faction: String = str(data.get("faction", ""))
	if saved_faction.length() <= 2 and (saved_faction == "" or saved_faction.is_valid_identifier()):
		shooter_faction = saved_faction
	# Wapen-id: alleen een korte, nette naam (zelfde reden).
	var saved_weapon: String = str(data.get("weapon", ""))
	if saved_weapon.length() <= 48 and (saved_weapon == "" or saved_weapon.is_valid_identifier()):
		weapon_id = saved_weapon
	var saved_type: String = str(data.get("type", damage_type))
	if saved_type.length() <= 24 and (saved_type == "" or saved_type.is_valid_identifier()):
		damage_type = saved_type
		_apply_type_sprite()
	if bool(data.get("enemy", false)) and not from_enemy:
		from_enemy = true
		if not area_entered.is_connected(_on_area_entered):
			area_entered.connect(_on_area_entered)


## Speellog (ronde 42): wie deze kogel afvuurde. Vijand = shooter_key, anders de speler met dit wapen.
func _who() -> String:
	if shooter_key != "":
		return shooter_key
	return "" if from_enemy else PlayLog.player_key(weapon_id)


# --- RONDE 45: VALSE VLAG EN SCHEREND LANGS (ideeën goedgekeurd door Daan, 15 dec) ---
## Valse vlag: special_settings van de wapenrij met blame_seconds > 0 = dit wapen is een valse vlag.
## Sleutels (RowSettings, leeg = standaard, keuze Claude): blame_seconds (5), search_seconds (4),
## immune_seconds (12), fury_seconds (8), fury_factor (1.3). Per wapen één keer opgezocht.
static var _flag_cache: Dictionary = {}


static func false_flag_settings(id: String) -> Dictionary:
	if id == "":
		return {}
	if _flag_cache.has(id):
		return _flag_cache[id]
	var out: Dictionary = {}
	var blame: float = RowSettings.number(id, "blame_seconds", 0.0, 0.0, 60.0)
	if blame > 0.0:
		out = {"blame": blame, "search": RowSettings.number(id, "search_seconds", 4.0, 0.0, 60.0),
				"immune": RowSettings.number(id, "immune_seconds", 12.0, 0.0, 300.0),
				"fury": RowSettings.number(id, "fury_seconds", 8.0, 0.0, 120.0),
				"fury_factor": RowSettings.number(id, "fury_factor", 1.3, 1.0, 3.0)}
	_flag_cache[id] = out
	return out


## Scherend langs (skill_graze): een vijandkogel die binnen graze_radius langs de speler vliegt en hem NIET
## raakt, vult bij het verdwijnen het magazijn (Player.on_graze; maximum per seconde daar).
## Prestaties: één afstand per vijandkogel per frame, en alleen als de skill er is (radius één keer per
## physics-frame opgehaald, gedeeld door alle kogels).
var _graze_near: bool = false
var _hit_player: bool = false
static var _graze_frame: int = -1
static var _graze_radius: float = 0.0


func _check_graze() -> void:
	if _graze_near:
		return
	var frame: int = Engine.get_physics_frames()
	if frame != _graze_frame:
		_graze_frame = frame
		_graze_radius = CombatSkills.stat("graze_radius")
	if _graze_radius <= 0.0:
		return
	var player: Node2D = Game.active_player
	if is_instance_valid(player) and player.global_position.distance_squared_to(global_position) <= _graze_radius * _graze_radius:
		_graze_near = true


func _exit_tree() -> void:
	if from_enemy and _graze_near and not _hit_player and shooter_faction != Decoy.ALLY_SIDE:
		var player: Node = Game.active_player
		if is_instance_valid(player) and player.is_inside_tree() and player.has_method("on_graze"):
			player.on_graze()
