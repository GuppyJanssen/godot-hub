shader_type canvas_item;
// VisionFog – zwart buiten een cirkel om het schip, met een zachte, iets geditherde rand (pixel-look).
// center en radius in schermpixels (VisionFog.gd rekent de camerazoom mee).

uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform vec2 center = vec2(960.0, 540.0);
uniform float radius = 650.0;
uniform float edge = 0.18;           // breedte van de zachte rand, deel van de straal
uniform float pixel_size = 4.0;      // grootte van de dither-blokjes in de rand
// Ronde 37: extra lichtjes (zichtcirkel om de cursor, flares en bakens). xy = plek, z = straal (schermpixels).
uniform int light_count = 0;
uniform vec3 lights[9];

float bayer(vec2 cell) {
	int idx = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[idx] / 16.0;
}

void fragment() {
	vec2 pos = UV * rect_size;
	vec2 cell = floor(pos / pixel_size);
	float d = distance(pos, center) / max(radius, 1.0);
	float dark = smoothstep(1.0 - edge, 1.0, d);
	for (int i = 0; i < 9; i++) {
		if (i >= light_count) { break; }
		float dl = distance(pos, lights[i].xy) / max(lights[i].z, 1.0);
		dark = min(dark, smoothstep(1.0 - edge, 1.0, dl));
	}
	// Rand in vier treden met dithering, zodat hij blokkerig oogt zoals de rest.
	dark = floor(dark * 4.0 + bayer(cell) * 0.99) / 4.0;
	COLOR = vec4(0.0, 0.0, 0.0, clamp(dark, 0.0, 1.0));
}
