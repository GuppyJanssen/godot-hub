class_name DamageCalc
## DamageCalc – één plek waar elke treffer zijn damage type meetelt (resistances en zwaktes).
##
## Waar het staat in de SSOT: kolom damage_type_modifier, als lijst "type:factor" gescheiden door /.
##   Voorbeeld: "acid:0.5/laser:1.5"  → acid doet de helft, laser anderhalf keer zoveel.
##   1 = normaal, 0 = immuun, leeg of niet genoemd = 1.
## Op welke rij:
##   - Vijanden en gebouwen: eerst de eigen vijand-rij, dan de factie-rij, dan de type-rij
##     (EnemyStats.text). Zo staat het meestal één keer op de factie (faction_a: organic ...).
##   - De speler: rij player_base.
##
## Gebruik bij elke treffer (kogels, ontploffingen, rammen, aanraken, later wolkjes en asteroïden):
##   target.take_damage(DamageCalc.scaled(schade, damage_type, target), ...)
##
## SCHILDEN: sommige damage types zijn sterk (of zwak) tegen schilden. Rij world, kolom
## shield_damage_modifier, zelfde vorm ("magnetic:2/laser:1.25"). Alleen het deel van de treffer dat
## op het schild komt telt dat mee; wat erdoor komt gaat gewoon van de levens af.
## scaled() onthoudt het damage type op het doel (meta), zodat take_damage het bij het schild kan
## gebruiken via shield_factor_for(). Wie take_damage zelf aanroept: eerst mark(doel, type).
##
## TWEE TYPES (hybrides): base_damage_type mag twee types hebben, bijvoorbeeld "acid/magnetic". De schade
## gaat dan half om half: de factor is het gemiddelde van beide types (ook tegen schilden).
##
## EIGEN ELEMENT (Daan, 5 dec): een basisfactie is altijd minstens zo resistent tegen haar eigen
## element(en) als world/own_element_resistance (0.5). Staat er in de tabel een lagere factor, dan geldt die.
## HYBRIDES (Daan, 5 dec, tweede ronde): neutraal (1) tegen ALLE elementen uit hun eigen driehoek, wat
## de tabel ook zegt. Hun zwakte komt uit de volgende driehoek (welk element: nog te kiezen; dat zet je
## gewoon in damage_type_modifier van de hybride, bijv. "cold:1.5").
##
## PANTSER (Daan, 5 dec, Apex Frame): kolommen op de factie- of unit-rij (tabblad Units):
##   armor_front_factor     schade op de voorkant (0.5 = de helft); leeg = geen pantser
##   armor_back_factor      schade op de achterkant (1.5 = anderhalf keer)
##   armor_front_angle      halve hoek van de voorkant in graden (60 = 120° breed); de achterkant is
##                          dezelfde hoek rond de staart, de zijkanten tellen normaal (1)
##   armor_ricochet_chance  kans (0..1) dat een kogel van de voorkant afketst: geen schade, kogel vliegt door
## Alleen kogels hebben een richting; ontploffingen, wolkjes en de straal negeren het pantser.
## Units zonder voorkant (faces_player uit, zoals spores) hebben geen pantser.
##
## DE HELE FORMULE (staat ook op het tabblad Units, voor Maik):
##   schade = basis × typefactor × pantser
##     typefactor = gemiddelde over de aanvalstypes van damage_type_modifier (1 = niet genoemd),
##                  eigen element: hooguit own_element_resistance
##     pantser    = armor_front_factor / armor_back_factor / 1 (zijkant), alleen bij kogels
##   op het schild: × shield_damage_modifier van het type (world) × shield_break van het wapen
##
## Ontwikkelaarsnotities:
## - "corrosive" is hetzelfde als "acid", "kinetic" als "physical" en "fission" als "radiation" (normalize). Physical = geen element.
## - Light (licht) is het element van Luminance (C) sinds 3 dec; radiation hoort bij Sievert (I).
## - Een samengesteld type blijft overal één tekst ("acid/magnetic"); alleen factor() en shield_factor()
##   splitsen hem. Hooguit MAX_TYPES delen, zodat een rare tekst geen lange lus wordt.
## - De lijst wordt één keer per tekst ontleed en bewaard (_cache); daarna is het een opzoeking.
## - Factoren worden begrensd (0..10) zodat een typfout als 50 niet alles kapotmaakt.

const COLUMN := "damage_type_modifier"
const PLAYER_ROW := "player_base"
const MAX_FACTOR := 10.0
const SHIELD_COLUMN := "shield_damage_modifier"
const LAST_TYPE_META := "last_damage_type"
const HIT_BY_META := "hit_by_faction"
## Speellog (ronde 42): welke aanvaller precies ("b_heavy#1234", PlayLog.key_of). Alleen gezet als het log aan staat.
const HIT_WHO_META := "hit_by_who"
## Markering voor een treffer van de speler (of zijn bondgenoten: lokdoel, verliefde vijanden).
## Sinds 6 dec (11) wordt de speler expliciet gemarkeerd. Eerst betekende "geen markering" = de
## speler; daardoor sloegen vijanden alarm over de speler bij een treffer van iets neutraals
## (mijn, asteroïde, zuurwolk van een andere factie) en kwamen spores op de speler af.
const PLAYER_SIDE := "player"
const MAX_TYPES := 4
const SHIELD_BONUS_META := "shield_bonus"
const DEFAULT_OWN_RESISTANCE := 0.5

static var _cache: Dictionary = {}


## Eén naam per damage type. Twee types ("acid/magnetic") blijven twee, elk genormaliseerd.
static func normalize(type: String) -> String:
	if "/" in type:
		return "/".join(types_of(type))
	var clean: String = SsotWeapon.normalize_damage_type(type)
	if clean == "corrosive":
		return "acid"
	return clean


## De losse types in een (samengesteld) damage type. Nooit leeg: leeg = ["physical"].
static func types_of(type: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for part in type.split("/", false):
		if out.size() >= MAX_TYPES:
			break
		var one: String = SsotWeapon.normalize_damage_type(part)
		if one == "corrosive":
			one = "acid"
		if not out.has(one):
			out.append(one)
	if out.is_empty():
		out.append("physical")
	return out


## Gemiddelde factor van alle types uit een tabel (1 = niet genoemd).
static func _mean_factor(table: Dictionary, damage_type: String) -> float:
	var parts: PackedStringArray = types_of(damage_type)
	var total: float = 0.0
	for part in parts:
		total += float(table.get(part, 1.0))
	return total / float(parts.size())


## De factor voor dit doel en dit damage type (1 = normaal).
static func factor(damage_type: String, target: Node) -> float:
	if not is_instance_valid(target):
		return 1.0
	var table: Dictionary = _parse(_text_for(target))
	var parts: PackedStringArray = types_of(damage_type)
	var own: PackedStringArray = PackedStringArray()
	var hybrid_neutral: PackedStringArray = PackedStringArray()
	if "faction" in target and stats_faction_of(target) != "":
		var letters: String = stats_faction_of(target).to_lower()
		if is_hybrid(letters):
			hybrid_neutral = triangle_elements(letters)
		else:
			own = types_of(attack_type(target))
	var own_resistance: float = clampf(Ssot.get_number("world", "own_element_resistance", DEFAULT_OWN_RESISTANCE), 0.0, MAX_FACTOR)
	var total: float = 0.0
	for part in parts:
		var f: float = float(table.get(part, 1.0))
		if hybrid_neutral.has(part):
			f = 1.0  # hybride: neutraal tegen alles uit de eigen driehoek
		elif own.has(part):
			f = minf(f, own_resistance)  # basisfactie: eigen element is altijd een weerstand
		total += f
	# Elementreactie "vulnerable" (7 dec): het doel krijgt even meer schade.
	return total / float(parts.size()) * ElementReactions.damage_factor(target)


## Hybride factie = twee letters uit dezelfde driehoek ("ab", "de", "ig").
static func is_hybrid(letters: String) -> bool:
	return letters.length() == 2 and _triangle_of_letter(letters[0]) >= 0 \
			and _triangle_of_letter(letters[0]) == _triangle_of_letter(letters[1])


## Alle elementen van de drie basisfacties in de driehoek van deze factie (uit base_damage_type).
static func triangle_elements(letters: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var triangle: int = _triangle_of_letter(letters.substr(0, 1))
	if triangle < 0:
		return out
	for i in 3:
		var letter: String = TRIANGLE_LETTERS[triangle * 3 + i]
		for part in types_of(Ssot.get_text("faction_" + letter, "base_damage_type", "")):
			if not out.has(part):
				out.append(part)
	return out


const TRIANGLE_LETTERS := ["a", "b", "c", "d", "e", "f", "g", "h", "i"]


static func _triangle_of_letter(letter: String) -> int:
	var index: int = TRIANGLE_LETTERS.find(letter)
	@warning_ignore("integer_division")
	return -1 if index < 0 else index / 3


## Pantser: schadefactor voor een kogel die in deze richting vliegt (1 = geen pantser of zijkant).
static func armor_factor(target: Node, bullet_direction: Vector2) -> float:
	match _armor_side(target, bullet_direction):
		1:
			return clampf(_armor_value(target, "armor_front_factor", 1.0), 0.0, MAX_FACTOR)
		-1:
			return clampf(_armor_value(target, "armor_back_factor", 1.0), 0.0, MAX_FACTOR)
	return 1.0


## Ketst deze kogel af? Alleen op de voorkant (bij gebouwen: rondom), met kans armor_ricochet_chance.
static func ricochets(target: Node, bullet_direction: Vector2) -> bool:
	if _armor_side(target, bullet_direction) != 1:
		return false
	var chance: float = clampf(_armor_value(target, "armor_ricochet_chance", 0.0), 0.0, 1.0)
	return chance > 0.0 and randf() < chance


## 1 = voorkant, -1 = achterkant, 0 = zijkant of geen pantser.
static func _armor_side(target: Node, bullet_direction: Vector2) -> int:
	if not is_instance_valid(target) or not target is Node2D or not "faction" in target:
		return 0
	if "faces_player" in target and not bool(target.faces_player):
		return 0
	if _armor_value(target, "armor_front_factor", -1.0) < 0.0 or bullet_direction == Vector2.ZERO:
		return 0
	# Gebouwen hebben geen voor- of achterkant: pantser en afketsen rondom (Daan, 6 dec: Apex-gebouwen
	# ketsten maar aan één kant af).
	if "building_type" in target and not "unit_type" in target:
		return 1
	var half: float = deg_to_rad(clampf(_armor_value(target, "armor_front_angle", 60.0), 0.0, 90.0))
	var facing: Vector2 = Vector2.from_angle((target as Node2D).global_rotation)
	# De kogel komt van voren als hij tegen de neus in vliegt.
	if absf(facing.angle_to(-bullet_direction)) <= half:
		return 1
	if absf(facing.angle_to(bullet_direction)) <= half:
		return -1
	return 0


static func _armor_value(target: Node, column: String, fallback: float) -> float:
	var unit: String = str(target.unit_type) if "unit_type" in target else (str(target.building_type) if "building_type" in target else "")
	# Eigen vijand-rij, dan factie, dan type (zelfde volgorde als de andere factie-kolommen).
	var text: String = EnemyStats.text(stats_faction_of(target), unit, column, "").strip_edges().replace(",", ".")
	if text == "" or not text.is_valid_float():
		return fallback
	return text.to_float()


## Extra factor tegen het schild voor de treffer die zo komt (sticky orb bomb = anti-schild).
static func mark_shield_bonus(target: Node, bonus: float) -> void:
	if is_instance_valid(target):
		target.set_meta(SHIELD_BONUS_META, clampf(bonus, 0.0, MAX_FACTOR))


## Onthoudt het damage type van de treffer die zo komt (voor het schild).
static func mark(target: Node, damage_type: String) -> void:
	if is_instance_valid(target):
		target.set_meta(LAST_TYPE_META, normalize(damage_type))


## Factor van dit damage type tegen schilden (1 = normaal).
static func shield_factor(damage_type: String) -> float:
	return _mean_factor(_parse(Ssot.get_text("world", SHIELD_COLUMN, "")), damage_type)


## Factor tegen het schild voor de treffer die nu binnenkomt (en vergeet het type daarna).
static func shield_factor_for(target: Node) -> float:
	if not is_instance_valid(target) or not target.has_meta(LAST_TYPE_META):
		return 1.0
	var damage_type: String = str(target.get_meta(LAST_TYPE_META))
	target.remove_meta(LAST_TYPE_META)
	var bonus: float = 1.0
	if target.has_meta(SHIELD_BONUS_META):
		bonus = float(target.get_meta(SHIELD_BONUS_META))
		target.remove_meta(SHIELD_BONUS_META)
	return shield_factor(damage_type) * bonus


## Het damage type waarmee een vijand of gebouw zelf aanvalt (rammen, aanraken, ontploffen):
## base_damage_type van zijn rij (eigen vijand-rij, dan factie, dan type). Leeg = physical.
static func attack_type(attacker: Node) -> String:
	if not is_instance_valid(attacker) or not "faction" in attacker:
		return "physical"
	var unit: String = ""
	if "unit_type" in attacker:
		unit = str(attacker.unit_type)
	elif "building_type" in attacker:
		unit = str(attacker.building_type)
	return normalize(EnemyStats.text(stats_faction_of(attacker), unit, "base_damage_type", ""))


## Onthoudt welke factie het doel zo raakt (een vijand die door een andere factie geraakt wordt,
## slaat dan geen alarm over de speler). Lees het uit met take_hit_by().
## De factie waarvan de stats van 'node' komen (zwaktes, weerstanden, damage type). Meestal gewoon
## node.faction; een verliefde vijand (Liefdesdrankje) vecht voor de speler maar houdt de stats van zijn
## oude factie (Daan, 7 dec): die geeft test_body door als stat_faction.
static func stats_faction_of(node: Object) -> String:
	if node == null:
		return ""
	if "stat_faction" in node:
		return str(node.stat_faction)
	return str(node.faction) if "faction" in node else ""


## 'who' is optioneel: de sleutel van de aanvaller voor het speellog (PlayLog.key_of / player_key).
static func mark_attacker(target: Node, attacker_faction: String, who: String = "") -> void:
	if not is_instance_valid(target):
		return
	if attacker_faction != "":
		target.set_meta(HIT_BY_META, attacker_faction)
	if who != "":
		target.set_meta(HIT_WHO_META, who)
	elif target.has_meta(HIT_WHO_META):
		target.remove_meta(HIT_WHO_META)


## De factie die het doel net raakte (PLAYER_SIDE = de speler, "" = iets neutraals), en vergeet het daarna.
static func take_hit_by(target: Node) -> String:
	if not is_instance_valid(target) or not target.has_meta(HIT_BY_META):
		return ""
	var who: String = str(target.get_meta(HIT_BY_META))
	target.remove_meta(HIT_BY_META)
	return who


## De aanvaller-sleutel voor het speellog (zie mark_attacker), en vergeet hem daarna. "" = onbekend.
static func take_hit_who(target: Node) -> String:
	if not is_instance_valid(target) or not target.has_meta(HIT_WHO_META):
		return ""
	var who: String = str(target.get_meta(HIT_WHO_META))
	target.remove_meta(HIT_WHO_META)
	return who


## Schade na resistances, als heel getal voor take_damage. Iets > 0 blijft minimaal 1,
## tenzij het doel immuun is (factor 0).
static func scaled(amount: float, damage_type: String, target: Node) -> int:
	if amount <= 0.0:
		return 0
	mark(target, damage_type)
	ElementReactions.on_hit(target, damage_type)  # stoom, plasma, supergeleiding (7 dec)
	var f: float = factor(damage_type, target)
	if f <= 0.0:
		return 0
	return maxi(1, roundi(amount * f))


static func _text_for(target: Node) -> String:
	if target == Game.active_player or target.is_in_group("player"):
		return Ssot.get_text(PLAYER_ROW, COLUMN, "")
	if "faction" in target:
		var unit: String = ""
		if "unit_type" in target:
			unit = str(target.unit_type)
		elif "building_type" in target:
			unit = str(target.building_type)
		return EnemyStats.text(stats_faction_of(target), unit, COLUMN, "")
	return ""


static func _parse(text: String) -> Dictionary:
	if _cache.has(text):
		return _cache[text]
	var table: Dictionary = {}
	for part in text.split("/", false):
		var pair: PackedStringArray = part.split(":", false)
		if pair.size() != 2:
			push_warning("DamageCalc: '%s' is geen type:factor in %s." % [part, COLUMN])
			continue
		var value: String = pair[1].strip_edges().replace(",", ".")
		if not value.is_valid_float():
			push_warning("DamageCalc: '%s' is geen getal in %s." % [pair[1], COLUMN])
			continue
		table[normalize(pair[0])] = clampf(value.to_float(), 0.0, MAX_FACTOR)
	_cache[text] = table
	return table
