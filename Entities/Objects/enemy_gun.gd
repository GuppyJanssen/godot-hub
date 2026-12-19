class_name EnemyGun
## EnemyGun – wapens voor vijanden (commando's): welk wapen, schieten en laten vallen.
##
## SSOT:
##   weapon_pool                  op de FACTIE-rij: wapens waaruit een vijand van deze factie kiest,
##                                entry_id's met / ertussen (weapon_pistol/weapon_shotgun). Leeg = geen wapen.
##   uses_weapon                  op de TYPE-rij (of eigen vijand-rij): 1 = dit type krijgt een wapen
##                                uit de pool (commando), 0 of leeg = niet.
##   weapon_drop_chance           op de TYPE-rij: kans dat het wapen valt als hij sterft, 0 t/m 1.
##   weapon_fire_interval_factor  op de TYPE-rij: zoveel keer trager dan de speler met hetzelfde wapen
##                                schiet. 2 = half zo vaak. Leeg = 2.
##   weapon_fire_interval         op de unit-rij (Units, groep Wapen; Daan 12 dec): seconden tussen twee
##                                schoten van deze unit, voor elk wapen uit zijn pool. Leeg of 0 = de
##                                vuursnelheid van het wapen (base_fire_rate) × weapon_fire_interval_factor.
##
## Ontwikkelaarsnotities:
## - Het gekozen wapen wordt bewaard met de vijand (test_body.gd, get_run_state), zodat een commando
##   na het terugkomen in een kamer hetzelfde wapen heeft.
## - Kogels zijn de gewone weapon_output-kogels met from_enemy = true en shooter_faction: ze raken
##   de speler en andere facties, niet de eigen factie.

const BULLET_SCENE := "res://Entities/Weapon Output/weapon_output.tscn"
const DEFAULT_FIRE_FACTOR := 2.0


## Krijgt dit type een wapen?
static func uses_weapon(faction: String, unit_type: String) -> bool:
	return faction != "" and EnemyStats.value(faction, unit_type, "uses_weapon", 0.0) > 0.0


## Kiest een willekeurig wapen uit de pool. Eerst de eigen vijand-rij (enemy_<factie>_<type>, bijv. de
## Apex-grunt met orb bombs; Daan 6 dec), dan de factie, dan het type. "" als de pool leeg is.
static func pick_weapon(faction: String, unit_type: String = "") -> String:
	var pool: Array = []
	for part in EnemyStats.text(faction, unit_type, "weapon_pool", "").split("/"):
		var id: String = part.strip_edges()
		if id == "":
			continue
		if Ssot.has_row(id):
			pool.append(id)
		else:
			push_warning("EnemyGun: wapen '%s' uit weapon_pool van factie %s staat niet in de SSOT." % [id, faction])
	return "" if pool.is_empty() else pool[randi() % pool.size()]


## Factor op de FACTIE-rij (tabblad Units; balans per factie, ronde 24): vermenigvuldigt de waarde van de
## unit. Leeg = 1. Bijv. Pyre weapon_reload_factor 0.75 = alle Pyre-units herladen 25% sneller.
## Geldt niet voor weapon_fire_interval (seconden per unit): die is precies wat er staat.
static func faction_factor(faction: String, column: String) -> float:
	var row: String = EnemyStats.faction_row(faction)
	if faction == "" or not Ssot.has_value(row, column):
		return 1.0
	return clampf(Ssot.get_number(row, column, 1.0), 0.05, 20.0)


## Factiefactoren op schade, bereik en knockback (ronde 28, kolommen op tabblad Units, groep Wapen):
##   weapon_damage_factor, weapon_range_factor, weapon_knockback_factor (leeg = 1, begrensd 0.05..20).
## Zet ze op een nieuw geladen wapen van een vijand (test_body._load_weapon); het wapen is een eigen kopie.
const FACTION_WEAPON_FACTORS := ["weapon_damage_factor", "weapon_range_factor", "weapon_knockback_factor"]


static func apply_faction_factors(weapon: SsotWeapon, faction: String, unit_type: String) -> void:
	if weapon == null:
		return
	var f: Dictionary = {}
	for column in FACTION_WEAPON_FACTORS:
		f[column] = clampf(EnemyStats.value(faction, unit_type, column, 1.0), 0.05, 20.0) * faction_factor(faction, column)
	var dmg: float = f["weapon_damage_factor"]
	weapon.damage *= dmg
	weapon.damage_min *= dmg
	weapon.damage_max *= dmg
	weapon.explosion_damage *= dmg
	weapon.cluster_damage *= dmg
	weapon.weapon_range *= f["weapon_range_factor"]
	weapon.knockback_force *= f["weapon_knockback_factor"]


## Seconden tussen twee schoten van deze vijand met dit wapen.
static func fire_interval(weapon: SsotWeapon, faction: String, unit_type: String) -> float:
	var own: float = EnemyStats.value(faction, unit_type, "weapon_fire_interval", 0.0)
	if own > 0.0:
		return clampf(own, 0.05, 60.0)
	var factor: float = EnemyStats.value(faction, unit_type, "weapon_fire_interval_factor", DEFAULT_FIRE_FACTOR) * faction_factor(faction, "weapon_fire_interval_factor")
	return maxf(0.05, weapon.fire_interval * maxf(factor, 0.1))


## Gedrag van vijanden in één cel (Daan, 12 dec; keuze Claude, nog bekijken): world/enemy_behavior_settings,
## bijv. "fire_cone:20/fire_reach:1.3/mark_forget:3/herd_radius:600".
##   fire_cone    halve schiethoek in graden: vijanden schieten alleen naar voren, niet opzij
##   fire_reach   keer het wapenbereik: zo ver weg beginnen ze al te schieten (1 = pas binnen bereik)
##   mark_forget  seconden: zo lang blijft de speler gemarkeerd voor de spores (test_body.gd)
##   herd_radius  pixels: zo ver kijkt een Wild Alien naar een grotere om te volgen (test_body.gd)
##   scavenge_radius / scavenge_dps  Wild Aliens zoeken wrakken binnen deze afstand en knagen ze kapot (Daan 13 dec)
##   hide_distance / nest_max / frenzy_radius / nest_chance  aliens kruipen in asteroïden, vallen samen aan, en
##                een asteroïde heeft soms al aliens in zich (test_body, NeutralBody, NeutralPopulator)
##   scare_calm    ronde 36: zoveel seconden rust nodig voor een geschrokken alien terugkomt (12)
##   scare_flee    zo ver vlucht hij weg van de plek van het gevaar (1600)
##   fight_watch   zo dicht bij een wrak telt een gevecht als "daar is het niet rustig" (900)
## Ontbreekt een sleutel, dan de waarde uit BEHAVIOR_DEFAULTS.
const BEHAVIOR_DEFAULTS := {"sight_factor": 0.75, "shoot_sight": 1.0, "hit_react": 3.0, "hit_seek": 600.0, "dodge_radius": 220.0, "dodge_strength": 1.5, "explore_chance": 0.4, "explore_speed": 1.4, "rock_avoid": 1.5, "rock_margin": 140.0, "approach_share": 0.9, "fire_cone": 20.0, "fire_reach": 1.3, "mark_forget": 3.0, "herd_radius": 600.0,
	"scavenge_radius": 3000.0, "scavenge_dps": 4.0, "hide_distance": 700.0, "nest_max": 4.0, "frenzy_radius": 900.0,
	"nest_chance": 0.06, "scare_calm": 12.0, "scare_flee": 1600.0, "fight_watch": 900.0,
	# Ronde 43 (Daan 19 dec): beschoten scouts roepen scouts in de buurt (scout_call_radius), sturen spores
	# die kant op (spore_call_radius) en zoeken dekking achter een steen binnen cover_radius (keuze Claude).
	"scout_call_radius": 1200.0, "spore_call_radius": 1600.0, "cover_radius": 400.0,
	# Ronde 46: gepantserde doelen (Apex) van achteren aanvallen (test_body._flank_point; keuze Claude).
	"flank_armor": 1.0, "flank_gap": 160.0}
static var _behavior_text: String = "-"
static var _behavior: Dictionary = {}


static func behavior(key: String) -> float:
	var text: String = Ssot.get_text("world", "enemy_behavior_settings", "")
	if text != _behavior_text:
		_behavior_text = text
		_behavior = BEHAVIOR_DEFAULTS.duplicate()
		for part in text.split("/", false):
			var kv: PackedStringArray = part.split(":", false)
			if kv.size() == 2 and BEHAVIOR_DEFAULTS.has(kv[0].strip_edges()) and kv[1].strip_edges().is_valid_float():
				_behavior[kv[0].strip_edges()] = kv[1].strip_edges().to_float()
	return float(_behavior.get(key, BEHAVIOR_DEFAULTS.get(key, 0.0)))


## Ronde 37 (Maik): units met een wapen komen tot dit deel van hun wapenbereik (0.9 = 90%), zodat je
## hun schoten niet net aan de rand ontwijkt.
## Ronde 38: een toren (TowerTurret) markeert de speler voor zijn factie, net als een scout die je ziet.
static var _tower_marks: Dictionary = {}

static func mark(faction: String) -> void:
	_tower_marks[faction] = Time.get_ticks_msec()


static func tower_marked(faction: String) -> bool:
	if not _tower_marks.has(faction):
		return false
	return Time.get_ticks_msec() - int(_tower_marks[faction]) <= clampf(behavior("mark_forget"), 0.5, 60.0) * 1000.0


static func approach_share() -> float:
	return clampf(behavior("approach_share"), 0.3, 1.0)


static func fire_reach() -> float:
	return clampf(behavior("fire_reach"), 0.5, 3.0)


## Wijst de neus (rotation) binnen de schiethoek naar het doel? Opzij schieten kan later per unit,
## maar dan duidelijk aangegeven op tabblad Units (Daan, 12 dec).
static func in_fire_cone(rotation: float, to_target: Vector2) -> bool:
	var cone: float = deg_to_rad(clampf(behavior("fire_cone"), 1.0, 180.0))
	return absf(angle_difference(rotation, to_target.angle())) <= cone


## Magazijn van een vijand: het magazijn van het wapen keer weapon_clip_factor van de unit (tabblad Units;
## Daan 12 dec: bijv. Luminance heavy 0.8 = 80% van het gewone magazijn). Leeg = 1. 0 = geen magazijn.
static func clip_size(weapon: SsotWeapon, faction: String, unit_type: String) -> int:
	if weapon.clip_size <= 0:
		return 0
	var factor: float = clampf(EnemyStats.value(faction, unit_type, "weapon_clip_factor", 1.0) * faction_factor(faction, "weapon_clip_factor"), 0.05, 20.0)
	return maxi(1, roundi(weapon.clip_size * factor))


## Herlaadtijd van een vijand: die van het wapen × weapon_reload_factor van het type (Units).
static func reload_time(weapon: SsotWeapon, faction: String, unit_type: String) -> float:
	var factor: float = EnemyStats.value(faction, unit_type, "weapon_reload_factor", 1.0) * faction_factor(faction, "weapon_reload_factor")
	return clampf(weapon.reload_time * clampf(factor, 0.05, 20.0), 0.0, 60.0)


## Schiet één salvo vanaf 'shooter' richting 'target_pos'.
static func fire(shooter: Node2D, weapon: SsotWeapon, target_pos: Vector2, muzzle_distance: float) -> void:
	var scene: PackedScene = load(BULLET_SCENE)
	var parent: Node = shooter.get_tree().current_scene
	if scene == null or parent == null:
		return
	shooter.set_meta("last_shot_msec", Time.get_ticks_msec())  # ronde 37: schieten verraadt je in een stofwolk
	var aim: float = (target_pos - shooter.global_position).angle()
	# Geluid (Claude, 6 dec): hetzelfde wapengeluid als de speler, maar lager (0.85x) en 4 dB zachter.
	Sfx.play("shoot_" + weapon.id.trim_prefix("weapon_"), shooter.global_position, -4.0, 0.85)
	# EMP en mijnenlegger (SpecialWeapons).
	var side: String = str(shooter.get("faction")) if "faction" in shooter else ""
	if weapon.special == "emp":
		SpecialWeapons.emp_pulse(shooter, weapon.id, weapon.weapon_range, side)
		return
	if weapon.special == "mine":
		SpecialWeapons.drop_mine(shooter, weapon, side)
		return
	# Golfkanon (weapon_type "push"): één duwgolf in plaats van kogels (PushWave).
	if weapon.is_push:
		var wave: PushWave = PushWave.new()
		wave.from_enemy = true
		wave.shooter = shooter
		if "faction" in shooter:
			wave.shooter_faction = str(shooter.faction)
		wave.shooter_name = "%s (%s)" % [DeathCause.name_of(shooter), Ssot.get_text(weapon.id, "ingame_name", weapon.id)]
		wave.damage = weapon.damage
		wave.damage_min = weapon.damage_min
		wave.damage_max = weapon.damage_max
		wave.damage_type = weapon.damage_type
		wave.push_force = maxf(0.0, weapon.knockback_force)
		wave.half_angle = deg_to_rad(maxf(0.0, weapon.spread_degrees))
		wave.max_range = maxf(1.0, weapon.weapon_range)
		wave.speed = maxf(1.0, weapon.projectile_speed)
		wave.size_scale = weapon.size
		wave.modulate = Color(1.0, 0.55, 0.45)  # vijandgolf iets roder, net als vijandkogels
		wave.global_position = shooter.global_position
		wave.global_rotation = aim
		parent.add_child(wave)
		return
	for i in maxi(1, weapon.bullets_per_shot):
		var bullet = scene.instantiate()
		bullet.from_enemy = true
		bullet.weapon_id = weapon.id  # eigen kogelvorm (raket) ook bij vijanden
		if "faction" in shooter:
			bullet.shooter_faction = str(shooter.faction)
		bullet.shooter_name = "%s (%s)" % [DeathCause.name_of(shooter), Ssot.get_text(weapon.id, "ingame_name", weapon.id)]
		bullet.shooter_key = PlayLog.key_of(shooter)  # speellog (ronde 42)
		bullet.damage = weapon.damage
		bullet.size_scale = weapon.size
		bullet.speed = weapon.projectile_speed * (randf_range(0.65, 1.15) if weapon.is_spray else 1.0)
		bullet.damage_type = weapon.damage_type
		bullet.range_override = weapon.weapon_range
		bullet.pierce_left = weapon.pierce_count
		bullet.bounce_left = weapon.bounce_count
		bullet.bounce_damage_multiplier = weapon.bounce_damage_multiplier
		bullet.damage_over_time = weapon.damage_over_time
		bullet.damage_over_time_seconds = weapon.damage_over_time_seconds
		bullet.knockback_force = weapon.knockback_force
		bullet.explosion_damage = weapon.explosion_damage
		bullet.explosion_radius = weapon.explosion_radius
		bullet.projectile_health = weapon.projectile_health  # raket: af te schieten (Daan, 5 dec)
		bullet.cluster_count = weapon.cluster_count
		bullet.cluster_damage = weapon.cluster_damage
		var spread: float = deg_to_rad(randf_range(-weapon.spread_degrees, weapon.spread_degrees))
		bullet.global_rotation = aim + spread
		bullet.global_position = shooter.global_position + Vector2.from_angle(aim) * muzzle_distance
		bullet.modulate = Color(1.0, 0.55, 0.45)  # vijandkogels iets roder, zodat je ze herkent
		if "velocity" in shooter and shooter.velocity is Vector2:
			bullet.shooter_velocity = shooter.velocity
		parent.add_child(bullet)
