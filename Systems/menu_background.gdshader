shader_type canvas_item;
// Placeholder-achtergrond voor het hoofdmenu en het game-over-scherm: donkere ruimte met een
// trage nevel en sterren die zacht twinkelen. Alles uit ruis berekend, geen plaatjes nodig.
// Rustig gehouden (laag contrast) zodat de knoppen goed leesbaar blijven.

uniform vec3 tint = vec3(0.23, 0.2, 0.33);
uniform float drift_speed = 0.004;
uniform float star_density = 0.0025;
uniform float pixel_size = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy / pixel_size);
	vec2 uv = px * pixel_size / 600.0 + vec2(TIME * drift_speed, TIME * drift_speed * 0.4);
	float n = fbm(uv * 1.5);
	float n2 = fbm(uv * 3.0 + vec2(5.2, 1.3));
	vec3 col = vec3(0.01, 0.01, 0.025);
	col += tint * smoothstep(0.45, 0.85, n) * 0.55;
	col += tint.bgr * smoothstep(0.55, 0.9, n2) * 0.25;
	// Sterren: vast per art-pixel, met een trage twinkel.
	float s = hash(px);
	if (s < star_density) {
		float tw = 0.6 + 0.4 * sin(TIME * (0.5 + s * 600.0) + s * 1000.0);
		col += vec3(0.75, 0.78, 0.9) * tw;
	}
	// Vignet: randen iets donkerder, zodat het midden (de knoppen) rustig blijft.
	vec2 c = SCREEN_UV - 0.5;
	col *= 1.0 - dot(c, c) * 0.9;
	COLOR = vec4(col, 1.0);
}
