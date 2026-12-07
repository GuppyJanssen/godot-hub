extends Node
class_name DamageOverTime
## DamageOverTime – korte schade over tijd na een treffer (Daan, 6 dec (11): zuursproeier).
##
## Een kogel met damage_over_time > 0 hangt bij een treffer dit knooppunt aan het doel. Het doel krijgt
## dan `seconds` lang elke TICK seconden schade (dps × TICK, met resistances via DamageCalc).
## Een nieuwe treffer van hetzelfde damage type ververst de tijd en houdt de hoogste dps aan; er
## stapelt dus niets op (anders werd een snelle sproeier veel te sterk).
##
## SSOT (wapenrij): base_damage_over_time = schade per seconde (leeg/0 = geen DoT).
## Duur: kolom damage_over_time_duration (seconden; leeg = DEFAULT_SECONDS).
##
## Ontwikkelaarsnotities:
## - Eén node per doel per damage type ("DoT_<type>"), dus weinig nodes, ook met veel druppels.
## - Wie de schade doet wordt gemarkeerd (DamageCalc.mark_attacker), zodat vijanden alleen alarm slaan
##   over de speler als de speler het zuur afvuurde.
## - Verdwijnt vanzelf met het doel (kind-node) en na afloop van de tijd. Wordt niet bewaard.
## - Pauze: process_mode erft van het doel, dus de klok staat stil tijdens de pauze.

const TICK := 0.5
const DEFAULT_SECONDS := 2.0
## Veiligheidsgrenzen (geen gameplaywaarden): een typfout in de sheet mag niets kapotmaken.
const MAX_DPS := 10000.0
const MAX_SECONDS := 30.0

var dps: float = 0.0
var seconds_left: float = 0.0
var damage_type: String = "acid"
var attacker_side: String = ""
var _tick_left: float = TICK


## Hangt (of ververst) schade over tijd aan 'target'. Doet niets zonder take_damage of zonder dps.
static func apply(target: Node, new_dps: float, seconds: float, type: String, side: String) -> void:
	if not is_instance_valid(target) or not target.has_method("take_damage") or new_dps <= 0.0 or seconds <= 0.0:
		return
	if target.is_queued_for_deletion():
		return
	var node_name: String = "DoT_" + type.validate_node_name()
	var dot: DamageOverTime = target.get_node_or_null(node_name) as DamageOverTime
	if dot == null:
		dot = DamageOverTime.new()
		dot.name = node_name
		dot.damage_type = type
		target.add_child(dot)
	dot.dps = clampf(maxf(dot.dps, new_dps), 0.0, MAX_DPS)
	dot.seconds_left = clampf(maxf(dot.seconds_left, seconds), 0.0, MAX_SECONDS)
	dot.attacker_side = side


func _process(delta: float) -> void:
	var target: Node = get_parent()
	if not is_instance_valid(target) or seconds_left <= 0.0:
		queue_free()
		return
	seconds_left -= delta
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = TICK
	if attacker_side != "":
		DamageCalc.mark_attacker(target, attacker_side)
	# Een tik van schade over tijd start zelf geen nieuw element-effect of reactie (ElementReactions.suppress).
	ElementReactions.suppress = true
	var amount: int = DamageCalc.scaled(dps * TICK, damage_type, target)
	ElementReactions.suppress = false
	target.take_damage(amount, false, Vector2.ZERO)
	if is_instance_valid(target) and target is Node2D and damage_type == "acid":
		Sfx.play("acid_hiss", (target as Node2D).global_position)
