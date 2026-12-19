class_name NeutralBody
extends CharacterBody2D
## NeutralBody – asteroïden, kometen en wrakstukken. Neutraal: geen factie, doet niet mee in de oorlog
## en telt niet mee voor "kamer leeg". Eén script voor alle drie; 'kind' is "asteroid", "comet" of
## "wreck" (wrakstuk: een echt stuk van een kapotte unit of een kapot gebouw, zie Wreckage).
##
## Alles uit de SSOT-rij neutral_asteroid of neutral_comet (spawnen: NeutralPopulator):
##   max_health                health bij formaat 1 (groeit mee met het formaat)
##   base_damage               schade als hij met base_speed tegen iets aan komt, bij formaat 1
##   base_speed                de "normale" botssnelheid voor base_damage (sneller = meer schade)
##   base_damage_type          damage type (physical)
##   neutral_damage_min_speed  langzamer dan dit (in de richting van wat hij raakt): geen schade
##   neutral_ram_factor        zelf tegen een steen aan vliegen telt maar voor dit deel mee als
##                             botssnelheid (0.1 = 10%). Kolom staat nog niet in de sheet: tot dan
##                             DEFAULT_RAM_FACTOR. Zie _impact_speed.
##   neutral_knockback_resist  hoe moeilijk hij weg te duwen/schieten is, keer formaat³ (massa)
##   neutral_cohesion          asteroïden: hoe sterk ze naar hun buren trekken (pixels/s²)
##   neutral_split_min_size    asteroïden: vanaf dit formaat valt hij bij kapotgaan uiteen
##   neutral_count_max         asteroïden: ook de grens voor uiteenvallen (x3 per kamer)
##   neutral_loot_chance       kans op loot als hij kapotgaat (komeet: 1 = altijd)
##   base_loot_drop / loot_drop_max   aantal blokjes bij formaat 1 (groter = meer)
##   loot_drop_type            gewone grondstof (metal)
##   faction_loot_chance       per blokje de kans dat het factie-loot is (driehoek 1: a, b of c)
##   loot_splatter_spread      komeet: hoe breed de loot uitsmeert langs de baan (graden)
##
## Gedrag (Daan, 27 nov):
## - Schade alleen met vaart: de voorkant (de kant waar hij heen gaat) doet schade, afhankelijk van
##   formaat en snelheid. Stilhangen of heel langzaam = geen schade.
## - Botssnelheid is RELATIEF (Daan, 4 dec): hoe hard komt de steen op het schip af, plus maar een
##   klein deel (neutral_ram_factor) van hoe hard het schip op de steen af komt. Vliegt het schip weg,
##   dan telt dat helemaal mee (minder schade). Tegen de achterkant van een wegvliegende steen
##   of tegen een stilhangende steen aan vliegen doet dus pas iets als je héél hard gaat.
## - Duwen kan (speler en vijanden). Groter = zwaarder en meer knockback-resistentie.
## - Asteroïden trekken lichtjes naar elkaar toe (minder vaak gecheckt dan loot) en vormen obstakels.
## - Asteroïden blijven in de kamer: tegen de rand stuiteren ze terug.
## - Komeet: vaste ellipsbaan (mag buiten de kamer lopen en komt dan terug), bijna niet weg te
##   schieten, gaat eerder kapot; de loot volgt eerst de baan en smeert een beetje uit.
##
## Ontwikkelaarsnotities:
## - Sprite: SPRITE_PATH (Maiks ruimte_steen_1), geschaald op het zichtbare deel van het plaatje en
##   met een vaste draaiing per steen; de komeet krijgt een ijsblauwe tint en een staart. Ontbreekt
##   het plaatje, dan wordt een eenvoudige rots getekend.
## - Onthouden via de groep "saveable" (get_run_id / get_run_state / apply_run_state).
## - Alle waarden uit een save worden begrensd (_clean_*), zodat een aangepaste save niets kan breken.

const SCENE_PATH := "res://Entities/Neutrals/neutral_body.tscn"
const ROWS := {"asteroid": "neutral_asteroid", "comet": "neutral_comet", "wreck": "neutral_wreck"}
## Wrakstuk: zo ver kan het stuk maximaal uit het plaatje komen (texture-pixels, tegen kapotte saves).
const MAX_WRECK_REGION := 4096.0
## Wrakstuk: kans op een wapen of eenmalig item zolang neutral_item_chance niet in de sheet staat.
const DEFAULT_WRECK_ITEM_CHANCE := 0.15
## Wrakstuk: remt langzaam af (pixels/s²), zodat de stukken na een ontploffing tot rust komen.
const WRECK_DRAG := 30.0
## Wrakstuk: zo lang na het ontstaan botst het niet met andere neutrals. De stukken beginnen op
## elkaar; zonder deze pauze duwt de botsing ze met een klap uit elkaar (Daan: vlogen te hard weg).
const WRECK_SPAWN_GRACE := 0.8
## Straal in pixels bij formaat 1.
const BASE_RADIUS := 22.0
## Technische grenzen (geen gameplay-waarden): veiligheid en prestaties.
const MAX_SPEED := 1400.0
const MIN_SIZE := 0.1
const MAX_SIZE := 20.0
const HIT_COOLDOWN := 0.4        # seconden voordat hij hetzelfde doel opnieuw kan raken
const COHESION_INTERVAL := 0.3   # hoe vaak een asteroïde naar zijn buren kijkt
const COHESION_RANGE := 220.0    # + 60 per eenheid formaat
const TRAIL_POINTS := 40
const RESTITUTION := 0.5         # hoe veerkrachtig asteroïden tegen elkaar botsen
const SPRITE_PATH := "res://Sprites Models/Neutral/ruimte_steen_1.png"
const COMET_TINT := Color(0.75, 0.92, 1.25)
## Alleen zolang neutral_ram_factor nog niet in de sheet staat. 0.1: met normale topsnelheid (450)
## tegen een stilhangende steen = 45, onder neutral_damage_min_speed (60) = geen schade.
const DEFAULT_RAM_FACTOR := 0.1

static var _sprite: Texture2D = null
static var _sprite_used: Rect2 = Rect2()   # het zichtbare deel van het plaatje (zonder lege rand)
static var _sprite_checked: bool = false

var kind: String = "asteroid"
var size: float = 1.0
var shape_seed: int = 0
var hp: float = 1.0
## Komeet: middelpunt (cx, cy), halve assen (a, b), draaiing (rot), plek op de baan (t), hoeksnelheid (w).
var orbit: Dictionary = {}
## Wild Aliens die in deze asteroïde zitten (unit_type per alien, Daan 13 dec). Schiet je hem kapot, dan
## komen ze eruit (_release_nest). Max 20 (veiligheid bij een aangepaste save).
var nest: Array = []
const NEST_LIMIT := 20

var _max_hp: float = 1.0
var _hit_times: Dictionary = {}
var _cohesion_left: float = 0.0
var _trail: PackedVector2Array = PackedVector2Array()
var _outline: PackedVector2Array = PackedVector2Array()
var _dead: bool = false
var _flash: float = 0.0
var _angle: float = 0.0
var _spin: float = 0.0


## Zet soort, formaat en vorm vóór add_child.
## Hoe hard een steen terugkaatst bij een botsing met een schip (0 = plakt, 1 = volledig elastisch).
const PUSH_BOUNCE := 0.3
## Zoveel seconden na een aanraking geldt een nieuwe aanraking nog als "blijven duwen".
const PUSH_CONTACT_WINDOW := 0.6
## Laatste moment (seconden) waarop een schip deze steen raakte: instance_id -> tijd.
var _push_contacts: Dictionary = {}

## Wrakstuk: welk plaatje, welk deel ervan (texture-pixels), hoe groot in de wereld (pixels per
## texture-pixel, afgeleid van het formaat: zie wreck_size_class), welke kleur (factie) en van welke
## factie (voor de factie-loot).
## Rand om een wrakstuk (alleen uiterlijk).
const WRECK_OUTLINE_COLOR := Color(1.0, 0.22, 0.18, 0.9)
const WRECK_OUTLINE_WIDTH := 2.0
## Kleur voor de rand-kopieën: boven 1 zodat ook een donker plaatje fel rood wordt.
const WRECK_OUTLINE_GLOW := Color(3.0, 0.35, 0.3, 0.95)
var wreck_texture_path: String = ""
var wreck_region: Rect2 = Rect2()
var wreck_scale: float = 1.0
var wreck_tint: Color = Color.WHITE
var wreck_faction: String = ""
## Wat er in dit wrak zit (ronde 30, zodat de Infiltrator het kan laten zien): "" = nog niet bepaald,
## "-" = niets, anders [id, is_item] als tekst "w:<id>" (wapen) of "i:<id>" (eenmalig item).
## Eén keer bepaald (wreck_content()), bewaard in de run (get_run_state "content").
var wreck_contents: String = ""
var _wreck_texture: Texture2D = null
var _wreck_shape: PackedVector2Array = PackedVector2Array()
var _wreck_uvs: PackedVector2Array = PackedVector2Array()
var _wreck_grace_left: float = 0.0


## Wrakstuk klaarzetten vóór add_child (Wreckage doet dit).
func setup_wreck(path: String, region: Rect2, world_scale: float, tint: Color, faction: String, new_shape_seed: int, angle: float) -> void:
	wreck_texture_path = path
	wreck_region = _clean_region(region)
	wreck_scale = clampf(world_scale, 0.01, 20.0)
	wreck_tint = tint
	wreck_faction = faction
	var diameter: float = maxf(wreck_region.size.x, wreck_region.size.y) * wreck_scale
	var wanted: float = wreck_size_class(diameter * 0.5 / BASE_RADIUS)
	# Het stuk plaatje wordt zo groot getekend als dat formaat (net als een asteroïde van die maat).
	wreck_scale = clampf(wanted * BASE_RADIUS * 2.0 / maxf(1.0, maxf(wreck_region.size.x, wreck_region.size.y)), 0.01, 20.0)
	setup("wreck", wanted, new_shape_seed)
	_angle = angle
	_wreck_grace_left = WRECK_SPAWN_GRACE


## Wrakstukken hebben dezelfde maten als asteroïden (Daan, 5 dec): nooit kleiner dan een kleine
## asteroïde, en afgerond op de maten van de grijper, zodat je meteen ziet wat je kunt pakken.
## Klein = grabber_size_classes deel 1 (1), middel = deel 2 (2), groot = neutral_size_max van
## neutral_asteroid (3). Een stuk gaat naar de maat die het dichtst bij zijn echte grootte ligt.
static func wreck_size_class(real_size: float) -> float:
	var parts: PackedStringArray = Ssot.get_text("skill_grabber", "grabber_size_classes", "1/2").split("/", false)
	var small: float = parts[0].to_float() if parts.size() > 0 and parts[0].is_valid_float() else 1.0
	var medium: float = parts[1].to_float() if parts.size() > 1 and parts[1].is_valid_float() else small * 2.0
	var large: float = maxf(medium, Ssot.get_number("neutral_asteroid", "neutral_size_max", 3.0))
	var best: float = small
	for option in [small, medium, large]:
		if absf(real_size - option) < absf(real_size - best):
			best = option
	return clampf(best, MIN_SIZE, MAX_SIZE)

func setup(new_kind: String, new_size: float, new_shape_seed: int) -> void:
	kind = new_kind if ROWS.has(new_kind) else "asteroid"
	size = clampf(new_size, MIN_SIZE, MAX_SIZE)
	shape_seed = new_shape_seed
	_max_hp = maxf(1.0, _num("max_health", 30.0) * size)
	hp = _max_hp


func _ready() -> void:
	add_to_group("neutrals")
	add_to_group("saveable")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Laag 2 = neutrals; botst met vijanden/gebouwen (1), andere neutrals (2) en de speler (3).
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	_max_hp = maxf(1.0, _num("max_health", 30.0) * size)
	hp = clampf(hp, 0.0, _max_hp) if hp > 0.0 else _max_hp
	var circle := CircleShape2D.new()
	circle.radius = radius()
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	_build_art()
	_build_outline()
	_cohesion_left = randf() * COHESION_INTERVAL
	z_index = -5
	_load_sprite()


func radius() -> float:
	return BASE_RADIUS * size


## Massa groeit met het volume (formaat³): een steen van formaat 3 is 27× zo zwaar als formaat 1
## (Daan, 29 nov: grote stenen moeten heel moeilijk weg te duwen zijn met je kleine schip).
func mass() -> float:
	return size * size * size


## Hoe moeilijk weg te duwen: minstens 1 (een duw komt dan helemaal aan).
## Groeit met de massa (formaat³, zie mass()): kleintjes zijn makkelijk weg te duwen, grote
## nauwelijks, en eenmaal in beweging remt een duw ze ook nauwelijks af (Daan, 28 nov).
func resistance() -> float:
	return maxf(1.0, _num("neutral_knockback_resist", 1.0) * mass())


func _num(column: String, fallback: float) -> float:
	return Ssot.get_number(ROWS[kind], column, fallback)


# --- BEWEGEN ---

func _physics_process(delta: float) -> void:
	if _dead or not is_inside_tree():
		return
	# Ringplaneet (Daan 13 dec): ring-asteroïden hebben ook een baan en blijven in hun ring.
	if kind == "comet" or (kind == "asteroid" and not orbit.is_empty()):
		_follow_orbit(delta)
	elif kind == "asteroid":
		_cohesion(delta)
	elif kind == "wreck":
		velocity = velocity.move_toward(Vector2.ZERO, WRECK_DRAG * delta)
		if _wreck_grace_left > 0.0:
			_wreck_grace_left -= delta
			collision_mask = (1 | 4) if _wreck_grace_left > 0.0 else (1 | 2 | 4)
	velocity = velocity.limit_length(MAX_SPEED)
	var before: Vector2 = velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var hit: KinematicCollision2D = get_slide_collision(i)
		_on_bump(hit.get_collider(), hit.get_normal(), before)
	if _flash > 0.0:
		_flash -= delta
		modulate = Color(2.5, 2.5, 2.5) if _flash > 0.0 else Color.WHITE
	if _spin != 0.0:
		_angle = wrapf(_angle + _spin * delta, -PI, PI)
		if _art != null:
			# Ronde 40 (prestaties): de plaatjes draaien als node; niet opnieuw tekenen.
			_art.rotation = _angle
			_shadow_art.rotation = _angle
		else:
			queue_redraw()
	if _art != null:
		_update_shadow(delta)
	if kind == "comet":
		_trail.append(global_position)
		if _trail.size() > TRAIL_POINTS:
			_trail.remove_at(0)
		# Ronde 41 (Daan): een komeet hoeft niet elke frame opnieuw getekend te worden; COMET_REDRAW keer per seconde.
		_comet_redraw_left -= delta
		if _comet_redraw_left <= 0.0:
			_comet_redraw_left = 1.0 / COMET_REDRAW
			queue_redraw()
	else:
		_check_room_exit()


## Komeet: naar het volgende punt op zijn ellips. Geblokkeerd (bijv. door de speler)? Dan loopt hij
## achter en haalt hij het weer in.
func _follow_orbit(delta: float) -> void:
	if orbit.is_empty() or delta <= 0.0:
		return
	orbit["t"] = wrapf(float(orbit["t"]) + float(orbit["w"]) * delta, 0.0, TAU)
	var target: Vector2 = orbit_point(orbit, float(orbit["t"]))
	velocity = (target - global_position) / delta


static func orbit_point(o: Dictionary, t: float) -> Vector2:
	var local := Vector2(float(o["a"]) * cos(t), float(o["b"]) * sin(t)).rotated(float(o["rot"]))
	return Vector2(float(o["cx"]), float(o["cy"])) + local


## Asteroïden trekken lichtjes naar het midden van hun buren (niet elk frame: prestaties).
func _cohesion(delta: float) -> void:
	_cohesion_left -= delta
	if _cohesion_left > 0.0:
		return
	_cohesion_left = COHESION_INTERVAL
	var strength: float = _num("neutral_cohesion", 6.0)
	if strength <= 0.0:
		return
	var reach: float = COHESION_RANGE + 60.0 * size
	var sum := Vector2.ZERO
	var count: int = 0
	for other in SpatialGrid.near(get_tree(), &"neutrals", global_position, reach):
		if other == self or not is_instance_valid(other) or not other is NeutralBody or other.kind != "asteroid":
			continue
		var d: float = global_position.distance_to(other.global_position)
		if d < reach and d > radius() + other.radius():
			sum += other.global_position
			count += 1
	if count > 0:
		velocity += (sum / count - global_position).normalized() * strength * COHESION_INTERVAL


## Na een botsing: tegen een andere asteroïde stuiteren, of schade doen en duwen.
func _on_bump(other: Object, normal: Vector2, before: Vector2) -> void:
	if not is_instance_valid(other):
		return
	if other is NeutralBody:
		var n: Vector2 = normal
		var rel: Vector2 = before - other.velocity
		var vn: float = rel.dot(n)
		if vn < 0.0:
			var j: float = -(1.0 + RESTITUTION) * vn / (1.0 / mass() + 1.0 / other.mass())
			velocity = before + n * j / mass()
			if other.kind != "comet":
				other.velocity -= n * j / other.mass()
		return
	# De voorkant raakt: hoe hard komt hij op het doel af?
	var approach: float = maxf(0.0, -before.dot(normal))
	if approach <= 0.0:
		return
	if kind != "comet":
		velocity = before + normal * approach * (1.0 + RESTITUTION) / (1.0 + mass())
	# Schade rekent relatief: 'normal' wijst van het doel naar de steen, dus het doel komt op de steen
	# af als zijn snelheid in die richting positief is.
	var other_toward: float = 0.0
	if "velocity" in other and other.velocity is Vector2:
		other_toward = (other.velocity as Vector2).dot(normal)
	_hit_target(other, _impact_speed(approach, other_toward), normal, true)


## Schade bij een botsing met botssnelheid 'approach' (zie _impact_speed). Onder
## neutral_damage_min_speed (of negatief: de achterkant) gebeurt er niets.
func _hit_target(other: Object, approach: float, normal: Vector2, push_other: bool) -> void:
	if approach < _num("neutral_damage_min_speed", 60.0) or not other is Node:
		return
	var id: int = other.get_instance_id()
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_hit_times.get(id, -10.0)) < HIT_COOLDOWN:
		return
	_hit_times[id] = now
	if _hit_times.size() > 32:
		_hit_times.clear()
	var reference: float = maxf(1.0, _num("base_speed", 200.0))
	var amount: float = _num("base_damage", 10.0) * size * approach / reference
	var type: String = SsotWeapon.normalize_damage_type(Ssot.get_text(ROWS[kind], "base_damage_type", "physical"))
	if other.has_method("take_damage"):
		DeathCause.note(other, Ssot.get_text(ROWS[kind], "ingame_name", kind))
		other.take_damage(DamageCalc.scaled(amount, type, other), true, -normal)
	if not push_other:
		return
	var push: Vector2 = -normal * approach * minf(mass(), 4.0) * 0.5
	if other.has_method("apply_knockback"):
		other.apply_knockback(push)
	elif "velocity" in other:
		other.velocity += push


## De speler of een vijand vliegt ertegenaan: misschien schade aan de ramme (zie _impact_speed).
## 'normal' wijst van de ramme naar de asteroïde (net als bij _hit_target: van het doel naar hem).
## Roep dit aan VÓÓR push_from (die geeft de steen al vaart van het schip af).
func rammed_by(other: Node, approach: float, normal: Vector2) -> void:
	if _dead or not is_instance_valid(other):
		return
	# Hoe hard komt de steen zelf op het schip af? 'normal' wijst van het schip naar de steen, dus
	# richting het schip = -normal. Negatief = hij vliegt ervan weg (achterkant).
	var own_toward: float = -velocity.dot(normal)
	_hit_target(other, _impact_speed(own_toward, approach), normal, false)


## De botssnelheid die telt voor schade (Daan, 4 dec 2026).
## own_toward  = hoe hard de steen op het schip af komt (negatief: hij vliegt ervan weg).
## ship_toward = hoe hard het schip op de steen af komt (negatief: het vliegt ervan weg).
## Zelf erop af vliegen telt maar voor neutral_ram_factor mee; wegvliegen telt helemaal (relatief).
## Onder neutral_damage_min_speed doet _hit_target niets.
func _impact_speed(own_toward: float, ship_toward: float) -> float:
	var ram: float = clampf(_num("neutral_ram_factor", DEFAULT_RAM_FACTOR), 0.0, 1.0)
	var ship_part: float = ship_toward * ram if ship_toward > 0.0 else ship_toward
	return own_toward + ship_part


## Duw van de speler of een vijand die ertegenaan vliegt (pixels per seconde).
func push_by(push: Vector2) -> void:
	if kind == "comet" or not push.is_finite():
		return
	velocity += push / resistance()


## Een schip (speler of vijand) dat tegen deze steen aan vliegt of hem duwt (Daan, 28 nov: was
## veel te makkelijk). Massa's: het schip telt als 1, de steen als resistance() (formaat²).
## - Eerste aanraking (botsing): de steen krijgt een deel van het snelheidsverschil, kleiner naarmate
##   hij zwaarder is: (1 + PUSH_BOUNCE) × 1 / (1 + massa).
## - Blijven duwen: het schip duwt met zijn eigen motor, verdeeld over schip + steen:
##   versnelling = acceleration / (1 + massa). Omdat het schip niet door de steen heen kan, gaat
##   het zelf ook maar zo hard als de steen; een grote steen duw je dus langzaam weg.
## 'dir' = de richting van het schip naar de steen (genormaliseerd).
func push_from(pusher: Node, dir: Vector2, approach: float, push_accel: float, delta: float) -> void:
	if kind == "comet" or not dir.is_finite() or not is_finite(approach):
		return
	var closing: float = approach - maxf(0.0, velocity.dot(dir))
	if closing <= 0.0:
		return
	var weight: float = resistance()
	var key: int = pusher.get_instance_id()
	var now: float = Time.get_ticks_msec() / 1000.0
	# Binnen PUSH_CONTACT_WINDOW na de vorige aanraking telt het als duwen, niet als een nieuwe botsing.
	# (Eerst was dat 2 frames: na een duwtje kwam er een gaatje, en elke "nieuwe botsing" gaf een flinke
	# stoot, waardoor ook grote stenen snel meegingen.)
	var touching: bool = now - float(_push_contacts.get(key, -100.0)) <= PUSH_CONTACT_WINDOW
	_push_contacts[key] = now
	var dv: float
	if touching:
		dv = minf(closing, maxf(push_accel, 0.0) / (1.0 + weight) * delta)
	else:
		dv = closing * (1.0 + PUSH_BOUNCE) / (1.0 + weight)
	velocity += dir * dv
	if _push_contacts.size() > 16:
		_push_contacts.clear()  # veiligheidsgrens: oude schepen niet eindeloos onthouden


## Kogels en explosies.
func apply_knockback(push: Vector2) -> void:
	push_by(push)


## In het midden van een zwart gat: meteen weg, zonder loot en zonder uiteenvallen.
func swallow() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("saveable")
	remove_from_group("neutrals")
	queue_free()


# --- SCHADE EN KAPOTGAAN ---

func take_damage(amount: float, flash: bool = true, hit_dir: Vector2 = Vector2.ZERO) -> void:
	if _dead or amount <= 0.0:
		return
	hp -= amount
	var by_player: bool = DamageCalc.take_hit_by(self) == DamageCalc.PLAYER_SIDE
	if flash:
		_flash = 0.06
		# Geraakt: tik (de gap in Sfx.CATALOG voorkomt een ratel bij snelvuur).
		Sfx.play("wreck_hit" if kind == "wreck" else "asteroid_hit", global_position)
	if hp <= 0.0:
		_dead = true
		remove_from_group("saveable")
		remove_from_group("neutrals")
		if by_player and kind != "wreck":
			EnergyHarvest.on_destroyed("neutral", global_position)  # skill Energy-oogst, mijlpaal 50
		call_deferred("_break_apart", hit_dir)


func _break_apart(hit_dir: Vector2) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		queue_free()
		return
	var parent: Node = get_parent()
	Sfx.play("asteroid_break", global_position)
	if kind == "asteroid":
		_split(parent)
		_release_nest(parent)
	_drop_loot(parent, hit_dir)
	if kind == "wreck":
		_drop_wreck_item(parent)
	queue_free()


## Aliens uit een kapotgeschoten asteroïde: ze komen eruit en vallen aan (ronde 41, Daan: wie hun
## steen kapotschiet, krijgt ze op zich af; niet schuw zoals de gewone aaseters).
func _release_nest(parent: Node) -> void:
	if nest.is_empty() or parent == null:
		return
	var packed: PackedScene = load(NeutralPopulator.UNIT_SCENE) as PackedScene
	if packed == null:
		return
	Sfx.play("alien_nest_burst", global_position)
	for i in mini(nest.size(), NEST_LIMIT):
		var unit_type: String = str(nest[i])
		if not EnemyStats.exists(NeutralPopulator.WILD_FACTION, unit_type):
			continue
		var unit: Node2D = packed.instantiate() as Node2D
		unit.set("faction", NeutralPopulator.WILD_FACTION)
		unit.set("unit_type", unit_type)
		unit.name = "nest_alien_%d_%d" % [get_instance_id(), i]
		unit.position = global_position + Vector2.from_angle(TAU * i / maxf(1.0, float(nest.size()))) * NeutralBody.BASE_RADIUS * size
		parent.call_deferred("add_child", unit)
		_enrage.call_deferred(unit)  # na add_child (dan heeft _ready het gedrag uit de sheet al gezet)
	nest.clear()


static func _enrage(unit: Node) -> void:
	if not is_instance_valid(unit) or not unit.is_inside_tree():
		return
	unit.set("behavior_agro", "chase")
	if unit.has_method("on_alarm"):
		unit.on_alarm()


## Groot genoeg? Dan uiteenvallen in kleinere stukken, met de rest van de snelheid.
func _split(parent: Node) -> void:
	var min_size: float = _num("neutral_split_min_size", 1.0)
	var pieces: int = 3 if size >= 2.0 else 2
	var child_size: float = size * 0.62
	if size < min_size or child_size < MIN_SIZE:
		return
	var cap: int = roundi(_num("neutral_count_max", 14.0) * 1.5)
	if get_tree().get_nodes_in_group("neutrals").size() + pieces > cap:
		return
	for i in pieces:
		var piece := (load(SCENE_PATH) as PackedScene).instantiate() as NeutralBody
		if piece == null:
			return
		piece.setup("asteroid", child_size, shape_seed + i + 1)
		piece.name = "%s_%d" % [name, i]
		var out: Vector2 = Vector2.RIGHT.rotated(TAU * i / pieces + randf() * 0.5)
		piece.position = global_position + out * radius() * 0.6
		piece.velocity = velocity + out * randf_range(30.0, 90.0)
		parent.add_child(piece)


func _drop_loot(parent: Node, hit_dir: Vector2) -> void:
	if randf() >= clampf(_num("neutral_loot_chance", 0.25 if kind == "asteroid" else 1.0), 0.0, 1.0):
		return
	var low: float = _num("base_loot_drop", 1.0)
	var high: float = maxf(low, _num("loot_drop_max", 3.0))
	var total: int = maxi(1, roundi(randf_range(low, high) * size))
	var share: float = clampf(_num("faction_loot_chance", 0.3), 0.0, 1.0)
	var faction_count: int = 0
	for i in total:
		if randf() < share:
			faction_count += 1
	var settings: Dictionary = LootSplatter.default_settings()
	var dir: Vector2 = hit_dir
	if kind == "comet":
		# De loot volgt eerst de baan van de komeet en smeert een beetje uit.
		dir = velocity.normalized() if velocity.length() > 1.0 else hit_dir
		var speed: float = clampf(velocity.length(), 80.0, MAX_SPEED)
		settings["max_speed"] = speed
		settings["min_speed"] = speed * 0.5
		settings["spread_degrees"] = _num("loot_splatter_spread", 25.0)
		settings["drag"] = float(settings["drag"]) * 0.4
	var metal: String = Ssot.get_text(ROWS[kind], "loot_drop_type", "metal")
	PlayLog.loot_source("neutral:" + kind)  # speellog: loot per bron (ronde 42)
	LootDrops.spawn(parent, global_position, dir, total - faction_count, metal, settings)
	if faction_count > 0:
		var loot_faction: String = wreck_faction if (kind == "wreck" and wreck_faction != "") else str(["a", "b", "c"].pick_random())
		var faction_loot: String = Ssot.get_text(EnemyStats.faction_row(loot_faction), "faction_loot_type", "")
		faction_loot = faction_loot.get_slice("/", 0).strip_edges()
		if faction_loot == "" or not Ssot.has_row(faction_loot):
			faction_loot = metal
		LootDrops.spawn(parent, global_position, dir, faction_count, faction_loot, settings)


## Wrakstuk: soms ligt er een wapen of eenmalig item tussen (neutral_item_chance). Wapens uit de
## pool van tier 1 (zoals de winkel), items uit ItemSlots.SINGLE_USE.
func _drop_wreck_item(parent: Node) -> void:
	var content: String = wreck_content()
	if content.length() < 3:
		return
	WeaponPickup.spawn(parent, content.substr(2), global_position, content.begins_with("i:"))


## Inhoud van het wrak: bij de eerste vraag één keer bepaald, daarna altijd hetzelfde (ook na laden).
func wreck_content() -> String:
	if kind != "wreck":
		return "-"
	if wreck_contents == "":
		wreck_contents = _roll_wreck_content()
	return wreck_contents


func _roll_wreck_content() -> String:
	if randf() >= clampf(_num("neutral_item_chance", DEFAULT_WRECK_ITEM_CHANCE), 0.0, 1.0):
		return "-"
	# Gewogen keuze (Daan, 6 dec): wapens gewicht ItemDrops.WEAPON_WEIGHT, eenmalige items hun eigen
	# drop_weight, en alleen items die in deze driehoek mogen vallen (rarity_tier).
	var options: Array = []  # [[ [id, is_item], gewicht ], ...]
	for offer in ShopRoom._candidates(1, 1):
		if not bool(offer[1]):  # geen modules
			options.append([[str(offer[0]), false], ItemDrops.WEAPON_WEIGHT])
	for entry in ItemDrops.candidates(ItemDrops.triangle_of(LevelManager.current_layer), false):
		options.append([[str(entry[0]), true], float(entry[1])])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pick: Variant = ItemDrops.pick_weighted(options, rng)
	if pick == null:
		return "-"
	return ("i:" if bool(pick[1]) else "w:") + str(pick[0])


# --- BINNEN DE KAMER BLIJVEN ---

## Tegen de rand van de kamer: terugstuiteren (Daan, 28 nov: liever stuiteren dan het beeld uit).
func _check_room_exit() -> void:
	var room: Vector2 = RoomBounds.size()
	var r: float = radius()
	if global_position.x < r:
		global_position.x = r
		velocity.x = absf(velocity.x) * RESTITUTION
	elif global_position.x > room.x - r:
		global_position.x = room.x - r
		velocity.x = -absf(velocity.x) * RESTITUTION
	if global_position.y < r:
		global_position.y = r
		velocity.y = absf(velocity.y) * RESTITUTION
	elif global_position.y > room.y - r:
		global_position.y = room.y - r
		velocity.y = -absf(velocity.y) * RESTITUTION


# --- ONTHOUDEN ---

func get_run_id() -> String:
	return str(name)


func get_run_state() -> Dictionary:
	if _dead:
		return {}
	var data: Dictionary = {
		"kind": kind, "size": size, "shape": shape_seed, "hp": hp,
		"x": global_position.x, "y": global_position.y,
		"vx": velocity.x, "vy": velocity.y,
	}
	if not orbit.is_empty():
		data["orbit"] = orbit.duplicate()  # komeet, of asteroïde in een ring
	if not nest.is_empty():
		data["nest"] = nest.duplicate()
	if kind == "wreck":
		data["wreck"] = {"path": wreck_texture_path, "rx": wreck_region.position.x, "ry": wreck_region.position.y,
			"rw": wreck_region.size.x, "rh": wreck_region.size.y, "scale": wreck_scale, "angle": _angle,
			"tint": wreck_tint.to_html(), "faction": wreck_faction, "content": wreck_contents}
	return data


func apply_run_state(data: Dictionary) -> void:
	kind = str(data.get("kind", kind))
	if not ROWS.has(kind):
		kind = "asteroid"
	size = clampf(_clean(data.get("size"), size), MIN_SIZE, MAX_SIZE)
	shape_seed = int(_clean(data.get("shape"), shape_seed))
	_max_hp = maxf(1.0, _num("max_health", 30.0) * size)
	hp = clampf(_clean(data.get("hp"), _max_hp), 1.0, _max_hp)
	var room := Rect2(Vector2(-400.0, -400.0), RoomBounds.size() + Vector2(800.0, 800.0))
	var pos := Vector2(_clean(data.get("x"), 0.0), _clean(data.get("y"), 0.0))
	global_position = pos if room.has_point(pos) else RoomBounds.center()
	velocity = Vector2(_clean(data.get("vx"), 0.0), _clean(data.get("vy"), 0.0)).limit_length(MAX_SPEED)
	if kind == "comet":
		orbit = _clean_orbit(data.get("orbit"))
		if orbit.is_empty():
			kind = "asteroid"  # kapotte baan: dan maar een gewone rots
	elif kind == "asteroid" and data.has("orbit"):
		orbit = _clean_orbit(data.get("orbit"))  # ring-asteroïde; kapot = gewone rots
	nest = []
	var saved_nest: Variant = data.get("nest", [])
	if saved_nest is Array:
		for t in (saved_nest as Array).slice(0, NEST_LIMIT):
			if str(t).is_valid_identifier():
				nest.append(str(t))
	if kind == "wreck":
		var w: Dictionary = SaveSystem.dict_or_empty(data.get("wreck"))
		var path: String = str(w.get("path", ""))
		if not Wreckage._safe_path(path):
			path = Wreckage.WRECK_FALLBACK
		wreck_texture_path = path
		wreck_region = _clean_region(Rect2(_clean(w.get("rx"), 0.0), _clean(w.get("ry"), 0.0), _clean(w.get("rw"), 32.0), _clean(w.get("rh"), 32.0)))
		wreck_scale = clampf(_clean(w.get("scale"), 1.0), 0.01, 20.0)
		var tint_text: String = str(w.get("tint", "ffffffff"))
		wreck_tint = Color.from_string(tint_text, Color.WHITE) if Color.html_is_valid(tint_text) else Color.WHITE
		var faction_text: String = str(w.get("faction", ""))
		wreck_faction = faction_text if (faction_text == "" or Ssot.has_row(EnemyStats.faction_row(faction_text))) else ""
		# Inhoud: alleen "-" of een id die in de SSoT bestaat (een aangepaste save kan van alles bevatten).
		var content_text: String = str(w.get("content", ""))
		wreck_contents = content_text if (content_text == "" or content_text == "-" or \
				(content_text.length() > 2 and content_text.substr(1, 1) == ":" and Ssot.has_row(content_text.substr(2)))) else ""
		_angle = _clean(w.get("angle"), 0.0)
		_wreck_texture = null
	if is_inside_tree():
		for child in get_children():
			if child is CollisionShape2D and child.shape is CircleShape2D:
				child.shape.radius = radius()
		_build_outline()


static func _clean(value: Variant, fallback: float) -> float:
	if value == null:
		return fallback
	var n: float = SaveSystem._safe_float(value)
	return n if is_finite(n) else fallback


static func _clean_region(r: Rect2) -> Rect2:
	var pos := Vector2(clampf(r.position.x, 0.0, MAX_WRECK_REGION), clampf(r.position.y, 0.0, MAX_WRECK_REGION))
	var size_ := Vector2(clampf(r.size.x, 1.0, MAX_WRECK_REGION), clampf(r.size.y, 1.0, MAX_WRECK_REGION))
	return Rect2(pos, size_)


static func _clean_orbit(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var out: Dictionary = {}
	var limit: float = 20000.0
	for key in ["cx", "cy", "a", "b", "rot", "t", "w"]:
		var n: float = _clean(value.get(key), NAN)
		if not is_finite(n) or absf(n) > limit:
			return {}
		out[key] = n
	out["w"] = clampf(float(out["w"]), -5.0, 5.0)
	return out


# --- TEKENEN ---

## Komeet (7 dec): eigen plaatje Placeholders/Neutral/comet.png (kijkt naar rechts, staart links) als dat
## er is, gedraaid in de vliegrichting.
## De kop is ongeveer half zo hoog als het plaatje: die kop = de doorsnede van de botsing.
## Zonder plaatje: de getinte steen zoals eerst. Geeft true als het plaatje getekend is.
static var _comet_sprite: Texture2D = null
static var _comet_checked: bool = false

func _draw_comet_sprite() -> bool:
	if not _comet_checked:
		_comet_checked = true
		var path: String = PlaceholderArt.placeholder_path("Neutral", "comet")
		if path != "":
			_comet_sprite = load(path) as Texture2D
	if _comet_sprite == null:
		return false
	var tex_size: Vector2 = _comet_sprite.get_size()
	var k: float = radius() * 4.0 / maxf(1.0, tex_size.y)
	var angle: float = velocity.angle() if velocity.length() > 5.0 else _angle
	# Het hoofd van de komeet (rechterkant van het plaatje) op de botsing; de staart steekt erachter uit.
	var offset: Vector2 = Vector2(-tex_size.x + tex_size.y * 0.5, -tex_size.y * 0.5)
	draw_set_transform(Vector2.ZERO, angle, Vector2(k, k))
	draw_texture(_comet_sprite, offset)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


static func _load_sprite() -> void:
	if _sprite_checked:
		return
	_sprite_checked = true
	_sprite = PlaceholderArt.load_texture(SPRITE_PATH)  # ontbreekt: het Godot-icoon
	if _sprite == null:
		return
	var image: Image = _sprite.get_image()
	_sprite_used = Rect2(image.get_used_rect()) if image != null else Rect2(Vector2.ZERO, _sprite.get_size())
	if _sprite_used.size.x < 1.0:
		_sprite_used = Rect2(Vector2.ZERO, _sprite.get_size())


func _build_outline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	if kind != "wreck":
		_angle = rng.randf() * TAU  # een wrakstuk houdt de draaiing van de unit waar het uit komt
	_spin = rng.randf_range(-0.5, 0.5)
	if kind == "wreck":
		_build_wreck_shape(rng)
	var points: int = 9 + rng.randi_range(0, 4)
	_outline = PackedVector2Array()
	for i in points:
		var r: float = radius() * rng.randf_range(0.78, 1.08)
		_outline.append(Vector2.RIGHT.rotated(TAU * i / points) * r)
	_redraw_art()


## Wrakstuk: een onregelmatige scherf binnen het stuk van het plaatje (geen nette rechthoek).
## Punten in texture-pixels rond het midden van de regio; UV's genormaliseerd op het hele plaatje.
func _build_wreck_shape(rng: RandomNumberGenerator) -> void:
	_wreck_shape = PackedVector2Array()
	_wreck_uvs = PackedVector2Array()
	if _wreck_texture == null and Wreckage._safe_path(wreck_texture_path):
		_wreck_texture = load(wreck_texture_path) as Texture2D
	if _wreck_texture == null:
		return
	var tex_size: Vector2 = Vector2(_wreck_texture.get_size())
	var center: Vector2 = wreck_region.get_center()
	var half: Vector2 = wreck_region.size * 0.5
	var points: int = 6 + rng.randi_range(0, 3)
	for i in points:
		var dir: Vector2 = Vector2.from_angle(TAU * (i + rng.randf_range(-0.25, 0.25)) / points)
		# Een punt op de rand van de regio in die richting, dan iets naar binnen (gekarteld).
		var t: float = minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		var p: Vector2 = center + dir * t * rng.randf_range(0.7, 1.0)
		p = p.clamp(Vector2.ZERO, tex_size)
		_wreck_shape.append(p - center)
		_wreck_uvs.append(p / tex_size)


## Komeetstaart: een gloeiende, taps toelopende staart achter de komeet (tegen de vliegrichting in),
## met een smallere witte kern, plus het spoor van zijn laatste plekken.
func _draw_tail() -> void:
	for i in range(1, _trail.size()):
		var f: float = float(i) / _trail.size()
		draw_line(to_local(_trail[i - 1]), to_local(_trail[i]), Color(0.6, 0.85, 1.0, 0.3 * f), radius() * 1.6 * f)
	if velocity.length() < 5.0:
		return
	var back: Vector2 = -velocity.normalized()
	var side: Vector2 = back.orthogonal()
	for layer in [[7.0, 1.0, Color(0.5, 0.8, 1.0, 0.35)], [5.0, 0.55, Color(0.85, 0.95, 1.0, 0.55)]]:
		var length: float = radius() * float(layer[0])
		var width: float = radius() * float(layer[1])
		var color: Color = layer[2]
		var tip: Color = Color(color.r, color.g, color.b, 0.0)
		draw_polygon(PackedVector2Array([side * width, -side * width, back * length]),
				PackedColorArray([color, color, tip]))


func _draw() -> void:
	if kind != "comet":
		return  # ronde 40: stenen en wrakstukken tekenen in _art / _shadow_art (zie _build_art)
	if _outline.size() < 3:
		return
	_draw_tail()
	if _draw_comet_sprite():
		return
	if _sprite != null:
		var k: float = radius() * 2.0 / maxf(1.0, maxf(_sprite_used.size.x, _sprite_used.size.y))
		draw_set_transform(Vector2.ZERO, _angle, Vector2(k, k))
		draw_texture(_sprite, -(_sprite_used.position + _sprite_used.size * 0.5), COMET_TINT)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_colored_polygon(_outline, Color(0.78, 0.88, 0.95))
	draw_polyline(_outline + PackedVector2Array([_outline[0]]), Color(0.45, 0.6, 0.75), 2.0)


# --- TEKENEN ALS NODES (ronde 40, haperingen Maik) ---
# Elke draaiende steen en elk wrakstuk tekende zichzelf elke frame opnieuw (een wrakstuk zelfs 10 keer:
# 8 keer de rode rand, schaduw en het stuk zelf). Nu tekent elk ding zich één keer op twee kind-nodes:
# _art (het ding) en _shadow_art (de schaduw, zwart; hoe donker = modulate). Draaien = rotation van die
# nodes, de schaduwplek = position van _shadow_art (in wereldrichting, dus niet mee met de draaiing).
# Opnieuw tekenen alleen als de vorm verandert (_redraw_art). Kometen houden de oude manier (staart).
var _art: Node2D = null
var _shadow_art: Node2D = null
## Ronde 41: komeet (staart) zoveel keer per seconde opnieuw tekenen (uiterlijk, geen spelwaarde).
const COMET_REDRAW := 15.0
var _comet_redraw_left: float = 0.0
var _shadow_left: float = 0.0
const SHADOW_CHECK := 0.25

func _build_art() -> void:
	if kind == "comet" or _art != null:
		return
	_shadow_art = Node2D.new()
	_shadow_art.name = "ShadowArt"
	_shadow_art.visible = false
	_shadow_art.draw.connect(_draw_art.bind(true))
	add_child(_shadow_art)
	_art = Node2D.new()
	_art.name = "Art"
	_art.draw.connect(_draw_art.bind(false))
	add_child(_art)
	_art.rotation = _angle
	_shadow_art.rotation = _angle
	_shadow_left = 0.0


func _redraw_art() -> void:
	if _art == null:
		queue_redraw()
		return
	_art.rotation = _angle
	_shadow_art.rotation = _angle
	_art.queue_redraw()
	_shadow_art.queue_redraw()


## Schaduw: plek en donkerte maar 4x per seconde bijwerken (een steen beweegt langzaam).
func _update_shadow(delta: float) -> void:
	_shadow_left -= delta
	if _shadow_left > 0.0:
		return
	_shadow_left = SHADOW_CHECK
	var offset: Vector2 = _shadow_offset()
	_shadow_art.visible = offset != Vector2.ZERO
	if _shadow_art.visible:
		_shadow_art.position = offset
		_shadow_art.modulate = _shadow_color()


## Tekent het ding (of de schaduw, in zwart) zonder draaiing: die doet de node.
func _draw_art(shadow: bool) -> void:
	var ci: Node2D = _shadow_art if shadow else _art
	if ci == null:
		return
	if kind == "wreck":
		_draw_wreck_on(ci, shadow)
		return
	if _outline.size() < 3:
		return
	if _sprite != null:
		# Het zichtbare deel van het plaatje precies zo groot als de botsing (doorsnede = 2 x straal).
		var k: float = radius() * 2.0 / maxf(1.0, maxf(_sprite_used.size.x, _sprite_used.size.y))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		ci.draw_texture(_sprite, -(_sprite_used.position + _sprite_used.size * 0.5), Color(0, 0, 0.02, 1) if shadow else Color.WHITE)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if shadow:
		ci.draw_colored_polygon(_outline, Color(0, 0, 0.02, 1))
		return
	ci.draw_colored_polygon(_outline, Color(0.36, 0.34, 0.33))
	ci.draw_polyline(_outline + PackedVector2Array([_outline[0]]), Color(0.2, 0.19, 0.18), 2.0)


## Ronde 40: wrakstuk getekend op _art (of _shadow_art in zwart), één keer; draaien doet de node.
func _draw_wreck_on(ci: Node2D, shadow: bool) -> void:
	if _wreck_texture == null or _wreck_shape.size() < 3:
		if _outline.size() >= 3:
			ci.draw_colored_polygon(_outline, Color(0, 0, 0.02, 1) if shadow else Color(0.4, 0.42, 0.45))
		return
	var colors := PackedColorArray()
	colors.resize(_wreck_shape.size())
	if shadow:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(wreck_scale, wreck_scale))
		colors.fill(Color(0, 0, 0.02, 1))
		ci.draw_polygon(_wreck_shape, colors, _wreck_uvs, _wreck_texture)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# Rode rand (Daan, 6 dec): het stuk eerst 8 keer een beetje verschoven in fel rood, daarna het stuk
	# zelf eroverheen: wat rood uitsteekt is de rand. Alleen uiterlijk (WRECK_OUTLINE_*).
	var step: float = WRECK_OUTLINE_WIDTH / maxf(wreck_scale, 0.01)
	colors.fill(WRECK_OUTLINE_GLOW)
	for i in 8:
		var offset: Vector2 = Vector2.from_angle(TAU * i / 8.0) * step
		ci.draw_set_transform(offset * wreck_scale, 0.0, Vector2(wreck_scale, wreck_scale))
		ci.draw_polygon(_wreck_shape, colors, _wreck_uvs, _wreck_texture)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(wreck_scale, wreck_scale))
	colors.fill(wreck_tint)
	ci.draw_polygon(_wreck_shape, colors, _wreck_uvs, _wreck_texture)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Schaduw van stenen en wrakstukken: ze zweven laag (hoogte 0,6). Komeet: geen (hij gloeit).
func _shadow_offset() -> Vector2:
	if kind == "comet" or DropShadow.surface_at(global_position) <= 0.01:
		return Vector2.ZERO  # gewone ruimte: geen oppervlak om een schaduw op te werpen
	var distance: float = DropShadow.offset_distance() * 0.6
	if distance <= 0.0:
		return Vector2.ZERO
	return Vector2.from_angle(deg_to_rad(Ssot.get_number("world", "shadow_angle", DropShadow.DEFAULT_ANGLE))) * distance


func _shadow_color() -> Color:
	var alpha: float = clampf(Ssot.get_number("world", "shadow_alpha", DropShadow.DEFAULT_ALPHA), 0.0, 1.0)
	return Color(0.0, 0.0, 0.02, alpha * DropShadow.surface_at(global_position))
