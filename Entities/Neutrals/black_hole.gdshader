shader_type canvas_item;
// BlackHole – zwart gat zoals in Interstellar (Gargantua), in pixelstijl.
// Wat je ziet:
//   1. De schaduw: een zwarte schijf (de waarnemingshorizon, 'core_px').
//   2. De accretieschijf, bijna van opzij gezien: een dunne, gloeiende band die VOOR de schaduw langs
//      loopt. De kant die naar je toe draait is feller (doppler), binnenin heter en witter.
//   3. De achterkant van de schijf, door de zwaartekracht omgebogen: een gloeiende boog over de
//      bovenkant en onder de onderkant van de schaduw (gravitatielens).
//   4. Een dunne fotonring vlak om de schaduw.
//   5. Subtiele draaikolk-slierten verder naar buiten, die langzaam naar binnen draaien.
// Ontwikkelaarsnotities:
// - Alles berekend, geen textures. Grof raster (pixel_size) en een paar kleurtreden voor de pixel-look.
// - De ColorRect is vierkant, gecentreerd op het zwarte gat; rect_size zet BlackHole.gd.
// - Integer-hash (geen sin()-hash), zodat het op elke GPU gelijk is.
// - white_hole = true: het omgekeerde (WhiteHole.gd, Daan 6 dec): fel wit midden in plaats van de
//   schaduw, koel blauwwitte schijf, en de slierten draaien NAAR BUITEN.
// - swirl_speed: hoe snel de kolk-slierten draaien (zwart gat sneller sinds 6 dec: het zuigt harder).

uniform vec2 rect_size = vec2(800.0, 800.0);
uniform float core_px = 60.0;        // straal van de schaduw in pixels
uniform float pixel_size = 4.0;      // wereld-pixels per art-pixel
uniform float tilt = 0.0;            // draaiing van de schijf (radialen)
uniform float spin_speed = 0.5;      // hoe snel de schijf en de kolk draaien
uniform float brightness = 1.0;
uniform float swirl_reach = 9.0;     // tot hoe ver de kolk-slierten lopen (x core_px)
uniform float swirl_speed = 4.0;     // snelheid van de kolk-slierten
uniform float swirl_strength = 0.2;  // hoe goed de slierten te zien zijn
uniform bool white_hole = false;     // omgekeerd: wit gat
// Ronde 43 (Daan 19 dec): de tijd komt van het script (BlackHole/WhiteHole._process), zodat alles stilstaat
// als het spel op pauze staat. Negatief = de gewone shader-klok TIME (hoofdmenu).
uniform float time = -1.0;

float hash(vec2 cell) {
	uint x = uint(int(cell.x));
	uint y = uint(int(cell.y));
	uint h = (x * 1597334677u) ^ (y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = h ^ (h >> 13u);
	return float(h) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 4x4 Bayer-dithering, zoals de achtergrond.
float bayer(vec2 cell) {
	int idx = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[idx] / 16.0;
}

void fragment() {
	vec2 cell = floor((UV - 0.5) * rect_size / pixel_size);
	vec2 px = (cell + 0.5) * pixel_size;
	float c = cos(-tilt);
	float s = sin(-tilt);
	vec2 p = vec2(c * px.x - s * px.y, s * px.x + c * px.y) / core_px;   // in eenheden van de schaduw
	float r = length(p);
	float now = time >= 0.0 ? time : TIME;
	float t = now * spin_speed;

	// 1. Schaduw.
	float shadow = 1.0 - smoothstep(0.96, 1.04, r);

	// 2. Accretieschijf bijna van opzij: ellips met hoogte k.
	float k = 0.14;
	float rd = length(vec2(p.x, p.y / k));
	float disk = smoothstep(1.5, 1.9, rd) * (1.0 - smoothstep(4.0, 6.0, rd));
	float ang = atan(p.y / k, p.x);
	// Binnen draait sneller dan buiten (zoals echt), dus de vlekken rekken uit tot strepen.
	float flow = noise(vec2(ang * 4.0 - t * 4.0 / max(rd, 1.0), rd * 2.2));
	float doppler = 1.0 - 0.55 * cos(ang);            // de kant die naar je toe draait is feller
	float disk_i = disk * (0.45 + 0.55 * flow) * doppler * (2.4 / max(rd, 1.0));
	// De achterste helft van de schijf valt achter de schaduw weg.
	if (p.y < 0.0 && r < 1.05) {
		disk_i = 0.0;
	}

	// 3. Gravitatielens: de achterkant van de schijf (die achter het gat ligt) wordt door de zwaartekracht
	//    over de BOVENKANT van de schaduw heen gebogen: een brede gloeiende boog die aan de zijkanten
	//    in de schijf overloopt (zoals in Interstellar en bij Kurzgesagt). Onder de schaduw zie je een
	//    tweede, dunnere en zwakkere boog (de onderkant van de schijf).
	//    Afbeelding: afstand tot de schaduw (r - 1.1) wordt de straal in de schijf (1.5 tot 6).
	float lens_rd = 1.5 + max(r - 1.12, 0.0) * 4.5;
	float lens_ang = atan(p.y, p.x);
	float lens_profile = smoothstep(1.12, 1.22, r) * (1.0 - smoothstep(4.0, 6.0, lens_rd));
	float lens_flow = noise(vec2(lens_ang * 4.0 - t * 4.0 / max(lens_rd, 1.0), lens_rd * 2.2));
	float lens_doppler = 1.0 - 0.55 * cos(lens_ang);
	float top = 1.0 - smoothstep(-0.35, 0.05, p.y / max(r, 0.001));  // 1 boven de schaduw, 0 eronder
	float bottom = smoothstep(-0.05, 0.35, p.y / max(r, 0.001)) * (1.0 - smoothstep(1.15, 1.45, r));
	float lens = lens_profile * (0.45 + 0.55 * lens_flow) * lens_doppler * (2.4 / max(lens_rd, 1.0)) * (top * 1.3 + bottom * 0.45);

	// 4. Fotonring.
	float photon = exp(-pow((r - 1.07) / 0.035, 2.0));

	// 5. Draaikolk: spiraalslierten die langzaam naar binnen draaien, heel zwak.
	//    Wit gat: andersom, de slierten lopen naar buiten.
	// Ronde 43 (Daan 19 dec: "het moet voelen als draaikolk-slierten die dingen opzuigen"): de fase is
	// 3·hoek − 6·ln(r) − tijd. Een vaste fase-lijn draait dan mee met de schijf (hoek omhoog) én schuift
	// naar binnen (r omlaag), zoals water in een afvoerputje; de slierten zijn achterlopende spiralen.
	// Wit gat (dir_sign −1): andersom, naar buiten.
	float dir_sign = white_hole ? -1.0 : 1.0;
	float spiral = sin(atan(p.y, p.x) * 3.0 - log(max(r, 0.001)) * 6.0 - dir_sign * now * abs(swirl_speed));
	// Ronde 38: de slierten vervagen pas vanaf 80% van swirl_reach (eerder 60%), zodat je het gat eerder ziet.
	float swirl = smoothstep(0.75, 1.0, spiral) * smoothstep(2.0, 3.5, r) * (1.0 - smoothstep(swirl_reach * 0.8, swirl_reach, r)) * swirl_strength;

	float glow = lens + photon + disk_i;
	// Kleurtreden met dithering: pixel-art in plaats van een vloeiende gloed.
	glow = floor(clamp(glow, 0.0, 1.6) * 5.0 + bayer(cell)) / 5.0;
	vec3 hot = white_hole ? vec3(0.92, 0.97, 1.0) : vec3(1.0, 0.92, 0.75);
	vec3 warm = white_hole ? vec3(0.45, 0.7, 1.0) : vec3(1.0, 0.55, 0.22);
	vec3 col = mix(warm, hot, clamp(glow - 0.3, 0.0, 1.0)) * glow * brightness;
	col += (white_hole ? vec3(0.75, 0.9, 1.0) : vec3(0.55, 0.45, 0.8)) * swirl;

	float alpha = max(shadow * (1.0 - clamp(disk_i * 2.0, 0.0, 1.0)), clamp(glow, 0.0, 1.0));
	alpha = max(alpha, swirl * 2.0);
	if (white_hole) {
		// Fel wit midden met een zachte gloed naar buiten, in plaats van de zwarte schaduw.
		float core = shadow + (1.0 - smoothstep(1.0, 2.2, r)) * 0.5;
		core = floor(clamp(core, 0.0, 1.0) * 5.0 + bayer(cell)) / 5.0;
		col = mix(col, vec3(1.0), core);
		alpha = max(alpha, core);
	}
	COLOR = vec4(col, alpha);
}
