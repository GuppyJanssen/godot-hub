class_name ElementStatus
## ElementStatus – wat een element met het doel doet (Daan, 7 dec (16)). Een treffer met:
##   cold      = alles even langzamer: vliegen, schieten, draaien (factor cold_slow, 0.5 = half zo snel)
##   heat      = schade over tijd (heat_dps per seconde, als hitte-schade met resistances)
##   electric  = "onreactief": eerst electric_stun seconden niets (niet bewegen, schieten of draaien),
##               dan electric_gap seconden wel, dan weer electric_stun seconden niet. Zolang het duurt
##               werken schilden niet (vangen niets op, laden niet op) en slaat het doel geen alarm.
## Alles duurt `duration` seconden (Daan: houd voorlopig 5 s aan). Een nieuwe treffer begint de tijd
## opnieuw (stroom: alleen als het vorige patroon voorbij is, anders blijf je eeuwig stilstaan).
## Geldt voor vijanden, gebouwen en de speler.
##
## SSoT, rij world, kolom element_effects (één tekstcel, leeg = standaard), bijvoorbeeld:
##   duration:5/cold_slow:0.5/heat_dps:4/electric_stun:1/electric_gap:2
##
## Ontwikkelaarsnotities:
## - Alles static, per doel een paar metas (tijden in ms). Het uiterlijk is een ElementFx-kind op het doel
##   (alleen zolang er iets te zien is).
## - Vragen: slow_factor(node), is_stunned(node), shock_active(node). Die worden in physics-lussen
##   gebruikt; ze doen alleen een paar has_meta-checks.
## - Schade over tijd gaat via DamageOverTime (type heat); die tikken starten zelf geen nieuwe effecten
##   (ElementReactions.suppress).

const COLD_META := "elem_cold_until"
const SHOCK_META := "elem_shock_start"
const DEFAULTS := {"duration": 5.0, "cold_slow": 0.5, "heat_dps": 4.0, "electric_stun": 1.0, "electric_gap": 2.0}

static var _text: String = "-"
static var _settings: Dictionary = {}


static func setting(key: String) -> float:
	var text: String = Ssot.get_text("world", "element_effects", "")
	if text != _text:
		_text = text
		_settings = DEFAULTS.duplicate()
		for part in text.split("/", false):
			var kv: PackedStringArray = part.split(":", false)
			if kv.size() == 2 and DEFAULTS.has(kv[0].strip_edges()) and kv[1].strip_edges().is_valid_float():
				_settings[kv[0].strip_edges()] = clampf(kv[1].strip_edges().to_float(), 0.0, 1000.0)
	return float(_settings.get(key, DEFAULTS.get(key, 0.0)))


## Een treffer met dit element (één element, al genormaliseerd).
static func apply(target: Node, element: String, attacker_side: String) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	var now: int = Time.get_ticks_msec()
	var duration_ms: int = int(setting("duration") * 1000.0)
	ElementFx.show_on(target, element)  # uiterlijk (7 dec (17)), ook voor de andere elementen
	match element:
		"cold":
			target.set_meta(COLD_META, now + duration_ms)
		"heat":
			DamageOverTime.apply(target, setting("heat_dps"), setting("duration"), "heat", attacker_side)
		"electric":
			if not shock_active(target):
				target.set_meta(SHOCK_META, now)


## 1 = normaal, kleiner = langzamer (ijs).
static func slow_factor(node: Node) -> float:
	if not is_instance_valid(node) or not node.has_meta(COLD_META):
		return 1.0
	if Time.get_ticks_msec() >= int(node.get_meta(COLD_META)):
		node.remove_meta(COLD_META)
		return 1.0
	return clampf(setting("cold_slow"), 0.05, 1.0)


## Loopt er nog een stroom-effect? (Schilden en alarm werken dan niet.)
static func shock_active(node: Node) -> bool:
	if not is_instance_valid(node) or not node.has_meta(SHOCK_META):
		return false
	var t: float = (Time.get_ticks_msec() - int(node.get_meta(SHOCK_META))) / 1000.0
	if t >= _shock_total():
		node.remove_meta(SHOCK_META)
		return false
	return true


## Staat het doel nu stil door stroom? Patroon: stun, gap, stun.
static func is_stunned(node: Node) -> bool:
	if not shock_active(node):
		return false
	var t: float = (Time.get_ticks_msec() - int(node.get_meta(SHOCK_META))) / 1000.0
	var stun: float = setting("electric_stun")
	var gap: float = setting("electric_gap")
	return t < stun or (t >= stun + gap and t < stun + gap + stun)


## Hoe lang schilden en alarm uit staan: de hele duur (5 s), en minstens het stun-patroon.
static func _shock_total() -> float:
	return maxf(setting("duration"), setting("electric_stun") * 2.0 + setting("electric_gap"))
