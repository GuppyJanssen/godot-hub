class_name BlobShape
## BlobShape – een grillige, ronde vlek in plaats van een cirkel (Daan 12 dec: "de speciale gebieden hoeven
## niet per se een cirkel te zijn"). Straal per hoek = R × (1 + som van een paar sinusgolven).
## Vast per seed: dezelfde kamer geeft dezelfde vorm.
## Ontwikkelaarsnotities: 3 golven met frequentie 2-5 en samen hooguit ±35%, zodat de vorm nooit
## een gat of een smalle arm krijgt. contains() is goedkoop (één atan2 en drie sin).

const WAVES := 3
const MAX_TOTAL := 0.35


## Maakt de golven: Array van [amplitude, frequentie, fase].
static func make(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var waves: Array = []
	var left: float = MAX_TOTAL
	for i in WAVES:
		var amp: float = rng.randf_range(0.05, left * 0.7)
		left = maxf(0.0, left - amp)
		waves.append([amp, float(rng.randi_range(2, 5)), rng.randf() * TAU])
	return waves


## Factor op de straal bij deze hoek (0,65 – 1,35).
static func factor(waves: Array, angle: float) -> float:
	var f: float = 1.0
	for w in waves:
		f += float(w[0]) * sin(float(w[1]) * angle + float(w[2]))
	return f


## Ligt 'rel' (ten opzichte van het midden) binnen de vlek met basisstraal 'radius'?
static func contains(waves: Array, rel: Vector2, radius: float) -> bool:
	var d: float = rel.length()
	if d <= radius * (1.0 - MAX_TOTAL):
		return true
	if d > radius * (1.0 + MAX_TOTAL):
		return false
	return d <= radius * factor(waves, rel.angle())


## Omtrek als punten (om te tekenen).
static func outline(waves: Array, radius: float, points: int = 64) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		var a: float = TAU * i / points
		out.append(Vector2.from_angle(a) * radius * factor(waves, a))
	return out
