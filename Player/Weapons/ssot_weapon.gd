class_name SsotWeapon
extends RefCounted
## SsotWeapon – alle waarden van één wapen, uitgerekend uit de SSOT.
##
## Een nieuw wapen is alleen een nieuwe rij in de sheet: hier hoeft geen code bij.
##
## Voorbeeld:
##   var pistol: SsotWeapon = SsotWeapon.from_ssot("weapon_pistol")
##   print(pistol.damage, " schade, elke ", pistol.fire_interval, " s")
##
## Kolommen die hij leest (leeg = de standaard die hieronder staat):
##   base_damage, base_fire_rate (tijd tussen schoten in seconden), base_fire_range,
##   base_bullet_speed, base_burst_count (kogels per schot), base_muzzle_count,
##   base_bullet_spread (graden), weapon_type ("auto" = full-auto, "push" = duwgolf), base_size,
##   base_pierce_count, base_bounce_count, base_knockback_force, base_recoil_force,
##   energy_cost_per_dps, base_damage_type, damage_type_2, base_explosion_damage, base_explosion_radius
## Bij elke base_-kolom mag ook een _modifier-kolom staan.

## De tijd tussen schoten komt nooit onder deze waarde, hoeveel skills er ook in zitten.
const MIN_FIRE_INTERVAL := 0.05

var id: String = ""
var ingame_name: String = ""
var damage: float = 1.0
var fire_interval: float = 0.5      # seconden tussen twee schoten
var weapon_range: float = 300.0
var projectile_speed: float = 600.0
var bullets_per_shot: int = 1
var muzzle_count: int = 1
var spread_degrees: float = 0.0
var full_auto: bool = false
## weapon_type "push" (golfkanon, Daan 4 dec): geen kogels maar één waaier van duwkracht (PushWave).
## base_bullet_spread = halve breedte van de waaier (graden), base_knockback_force = duwkracht,
## base_fire_range = hoe ver, base_bullet_speed = hoe snel de golf gaat. Burst en lopen tellen niet.
var is_push: bool = false
## weapon_type "spray" (zuursproeier, Daan 6 dec): full-auto en elke kogel een willekeurig druppeltje
## binnen de spreiding, met wat verschil in snelheid, bereik en grootte. Zo is het een brede nevel van
## kleine druppels in plaats van een rij kogels. Accuracy telt niet (een nevel mikt niet).
var is_spray: bool = false
## weapon_type "beam" (Maser, ronde 43): geen kogels, de gewone vuurknop houdt een straal vast (AltFire).
var is_beam: bool = false
## Duwgolf tegen kogels (alleen via skills/milestones, geen eigen kolom op de wapenrij):
## bullet_push 0..1 = hoe sterk vijandkogels worden afgeremd/weggeduwd (1 = helemaal terug),
## bullet_push_cooldown = seconden voordat een golf weer kogels kan wegduwen.
var bullet_push: float = 0.0
var bullet_push_cooldown: float = 0.0
var pierce_count: int = 0
var bounce_count: int = 0
## Schade × dit getal bij elke stuit (kolom bounce_damage_multiplier, 1 = gelijk; stuiterbal 1.75,
## Daan 6 dec: elke stuit flink meer schade). Een vermenigvuldiger, geen _modifier-procent.
var bounce_damage_multiplier: float = 1.0
## Schade per seconde na een treffer (kolom base_damage_over_time; 0/leeg = geen). Zie DamageOverTime.
var damage_over_time: float = 0.0
## Duur van die schade in seconden (kolom damage_over_time_duration; leeg = DamageOverTime.DEFAULT_SECONDS).
var damage_over_time_seconds: float = 2.0
var knockback_force: float = 0.0
var recoil_force: float = 0.0
var explosion_damage: float = 0.0
var explosion_radius: float = 0.0
var energy_cost_per_dps: float = 0.0
var damage_type: String = "physical"
var damage_type_2: String = ""
var size: float = 1.0
## Orb bomb (Daan, 5 dec): een klein beetje homing. Radialen per seconde dat de kogel bijdraait naar
## het dichtstbijzijnde doel voor hem (base_homing_turn op de wapenrij; leeg/0 = rechtdoor).
var homing_turn: float = 0.0
## Zoveel vijandkogels vangt de kogel op voordat hij ontploft (mijlpaal van de orb bomb, alleen via
## skills: stat bullet_shield op skill_weapon_orb_bomb). 0 = de eerste vijandkogel laat hem ontploffen.
var bullet_shield: int = 0
## Levens van het projectiel zelf (Daan, 5 dec: raketten krijgen een health bar). 0 = kogels van de
## andere kant doen er niets mee; > 0 = elke vijandkogel haalt zijn schade eraf, op 0 ontploft hij.
## Kolom base_projectile_health op de wapenrij. Orb bomb 1 (de eerste kogel), raket meer.
var projectile_health: float = 0.0
## Vermenigvuldiger tegen schilden voor dit wapen (base_shield_break; leeg = 1). Sticky orb bomb = anti-schild.
var shield_break: float = 1.0
## Plakbom: kolom weapon_alt_fire = "detonate" (bestaande kolom, geen nieuwe). Plakt aan wat hij raakt,
## blijft aan het eind van zijn bereik hangen en ontploft alleen via alt fire of als je eigen kogels hem raken.
var sticky: bool = false
## Magazijn (Daan, 12 dec): schoten per magazijn (base_clip_size, met clip_size_modifier en skills).
## 0 = geen magazijn (nooit herladen). Herlaadtijd in seconden (base_reload_speed, met
## reload_speed_modifier: positief = trager, negatief = sneller).
var clip_size: int = 0
## Speciale wapens (Daan, 12 dec): weapon_type "emp" of "mine" (SpecialWeapons), anders "".
var special: String = ""
## Clustermortier: na de ontploffing zoveel kleine kogels rondom, elk met cluster_damage schade.
var cluster_count: int = 0
var cluster_damage: float = 0.0
var reload_time: float = 0.0
## Grenzen aan de schade per treffer: kolom damage_limits "min/max" (0 of leeg = geen grens).
## Golfkanon: "1/5" (Daan, 12 dec).
var damage_min: float = 0.0
var damage_max: float = 0.0


## Maakt een wapen uit een SSOT-rij.
## 'for_player' = true telt skills en items mee (Mods). Voor wapens van vijanden: false.
## 'rank_bonuses' (alleen vijanden): stat → [vaste bonus, procent] van hun rang (EnemyRank). Leeg = geen.
static func from_ssot(weapon_id: String, for_player: bool = true, rank_bonuses: Dictionary = {}) -> SsotWeapon:
	var w: SsotWeapon = SsotWeapon.new()
	w.id = weapon_id
	if not Ssot.has_row(weapon_id):
		push_error("SsotWeapon: wapen '%s' staat niet in de SSOT." % weapon_id)
		return w
	_rank = rank_bonuses

	w.ingame_name = Ssot.get_text(weapon_id, "ingame_name", weapon_id)
	w.damage = _stat(weapon_id, "damage", 1.0, for_player)
	w.fire_interval = maxf(MIN_FIRE_INTERVAL, _stat(weapon_id, "fire_rate", 0.5, for_player))
	w.weapon_range = _stat(weapon_id, "fire_range", 300.0, for_player)
	w.projectile_speed = _stat(weapon_id, "bullet_speed", 700.0, for_player)
	w.pierce_count = roundi(_stat(weapon_id, "pierce_count", 0.0, for_player))
	w.bounce_count = roundi(_stat(weapon_id, "bounce_count", 0.0, for_player))
	w.bounce_damage_multiplier = clampf(Ssot.get_number(weapon_id, "bounce_damage_multiplier", 1.0), 0.1, 10.0)
	w.damage_over_time = clampf(Ssot.get_number(weapon_id, "base_damage_over_time", 0.0), 0.0, 10000.0)
	w.damage_over_time_seconds = clampf(Ssot.get_number(weapon_id, "damage_over_time_duration", DamageOverTime.DEFAULT_SECONDS), 0.0, DamageOverTime.MAX_SECONDS)
	w.knockback_force = _stat(weapon_id, "knockback_force", 0.0, for_player)
	w.recoil_force = _stat(weapon_id, "recoil_force", 0.0, for_player)
	w.explosion_damage = maxf(0.0, _stat(weapon_id, "explosion_damage", 0.0, for_player))
	w.explosion_radius = maxf(0.0, _stat(weapon_id, "explosion_radius", 0.0, for_player))
	w.energy_cost_per_dps = _stat(weapon_id, "energy_cost_per_dps", 0.0, for_player)

	w.size = _stat(weapon_id, "size", 1.0, for_player)
	w.bullets_per_shot = maxi(1, roundi(_stat(weapon_id, "burst_count", 1.0, for_player)))
	w.muzzle_count = maxi(1, roundi(_stat(weapon_id, "muzzle_count", 1.0, for_player)))
	# Spreiding telt skills mee: zo kan een accuracy-skill hem later kleiner maken.
	w.spread_degrees = maxf(0.0, _stat(weapon_id, "bullet_spread", 0.0, for_player))
	var weapon_type: String = Ssot.get_text(weapon_id, "weapon_type", "").strip_edges().to_lower()
	w.full_auto = weapon_type == "auto" or weapon_type == "spray"
	w.is_push = weapon_type == "push"
	w.is_spray = weapon_type == "spray"
	w.is_beam = weapon_type == "beam"  # ronde 43: Maser = doorlopende straal (AltFire._process_beam)
	w.special = weapon_type if weapon_type in ["emp", "mine", "drones"] else ""
	w.cluster_count = clampi(roundi(_stat(weapon_id, "cluster_count", 0.0, for_player)), 0, 32)
	w.cluster_damage = maxf(0.0, _stat(weapon_id, "cluster_damage", 0.0, for_player))
	if w.is_push:
		w.bullets_per_shot = 1
		w.muzzle_count = 1
		w.bullet_push = clampf(_stat(weapon_id, "bullet_push", 0.0, for_player), 0.0, 1.0)
		w.bullet_push_cooldown = maxf(0.0, _stat(weapon_id, "bullet_push_cooldown", 0.0, for_player))
	w.homing_turn = clampf(_stat(weapon_id, "homing_turn", 0.0, for_player), 0.0, 20.0)
	w.bullet_shield = clampi(roundi(_stat(weapon_id, "bullet_shield", 0.0, for_player)), 0, 99)
	w.projectile_health = clampf(_stat(weapon_id, "projectile_health", 0.0, for_player), 0.0, 100000.0)
	w.shield_break = clampf(_stat(weapon_id, "shield_break", 1.0, for_player), 0.0, 10.0)
	w.sticky = Ssot.get_text(weapon_id, "weapon_alt_fire", "").strip_edges().to_lower() == "detonate"
	w.clip_size = clampi(roundi(_stat(weapon_id, "clip_size", 0.0, for_player)), 0, 10000)
	w.reload_time = clampf(_stat(weapon_id, "reload_speed", 0.0, for_player), 0.0, 60.0)
	var limits: PackedStringArray = Ssot.get_text(weapon_id, "damage_limits", "").split("/", false)
	if limits.size() == 2 and limits[0].strip_edges().is_valid_float() and limits[1].strip_edges().is_valid_float():
		w.damage_min = clampf(limits[0].strip_edges().to_float(), 0.0, 100000.0)
		w.damage_max = clampf(limits[1].strip_edges().to_float(), 0.0, 100000.0)
	w.damage_type = normalize_damage_type(Ssot.get_text(weapon_id, "base_damage_type", "physical"))
	w.damage_type_2 = Ssot.get_text(weapon_id, "damage_type_2", "")

	# Een skill kan een wapen full-auto maken (Bereik + full-auto op 100%):
	# zet daarvoor in Mods een vaste bonus van 1 op de stat "full_auto".
	if for_player and Mods.flat_total("full_auto") >= 1.0:
		w.full_auto = true
	_rank = {}
	return w


## Schade per schot, alle kogels en lopen samen.
func damage_per_shot() -> float:
	return damage * bullets_per_shot * muzzle_count


## Schade per seconde bij continu vuren.
func dps() -> float:
	return damage_per_shot() / fire_interval


## Energie per schot. Omdat de prijs per DPS geldt, betaalt een snel wapen per schot minder
## en per seconde evenveel als een traag wapen met dezelfde DPS.
func energy_per_shot() -> float:
	return energy_cost_per_dps * damage_per_shot()


## Alles wat een kogel moet weten, als Dictionary. Dit gaat naar de kogel bij het schieten.
func bullet_data() -> Dictionary:
	return {
		"weapon_id": id,
		"damage": damage,
		"speed": projectile_speed,
		"range": weapon_range,
		"pierce_count": pierce_count,
		"bounce_count": bounce_count,
		"knockback_force": knockback_force,
		"explosion_damage": explosion_damage,
		"explosion_radius": explosion_radius,
		"damage_type": damage_type,
		"damage_type_2": damage_type_2,
	}


## Eén naam per damage type. "kinetic" is hetzelfde als physical en "fission" als radiation (oude waarden), leeg = physical
## (= geen element, Daan 26 nov).
static func normalize_damage_type(type: String) -> String:
	var clean: String = type.strip_edges().to_lower()
	if clean == "" or clean == "kinetic":
		return "physical"
	# Fission is opgegaan in radiation (Daan, 3 dec); oude waarden blijven zo werken.
	if clean == "fission":
		return "radiation"
	return clean


## Rangbonus van de vijand die nu een wapen bouwt (alleen tijdens from_ssot gezet; zie EnemyRank).
static var _rank: Dictionary = {}


static func _stat(weapon_id: String, stat: String, fallback: float, for_player: bool) -> float:
	if for_player:
		return StatCalc.player_value(weapon_id, stat, fallback)
	if _rank.has(stat):
		# Zelfde formule als StatCalc: (basis + vast) × (1 + modifier + procent).
		var base: float = fallback
		if Ssot.has_value(weapon_id, "base_" + stat):
			base = Ssot.get_number(weapon_id, "base_" + stat, fallback)
		elif Ssot.has_value(weapon_id, stat):
			base = Ssot.get_number(weapon_id, stat, fallback)
		var bonus: Array = _rank[stat]
		return (base + float(bonus[0])) * (1.0 + Ssot.get_number(weapon_id, stat + "_modifier", 0.0) + float(bonus[1]))
	return StatCalc.value(weapon_id, stat, fallback)
