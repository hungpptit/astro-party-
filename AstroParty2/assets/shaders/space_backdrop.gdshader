shader_type canvas_item;

uniform int map_theme = 0; // 0 = Aurora Ring, 1 = Debris Foundry, 2 = Rift Basin
uniform float u_time = 0.0;
uniform vec2 arena_size = vec2(1920.0, 1080.0);
uniform vec2 gate_a = vec2(235.0, 540.0);
uniform vec2 gate_b = vec2(1685.0, 540.0);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 3; i++) {
		v += amp * noise2(p);
		p = rot * p * 2.05 + vec2(13.7, 7.1);
		amp *= 0.5;
	}
	return v;
}

float star_layer(vec2 px, float cell, float density, float t) {
	vec2 g = floor(px / cell);
	vec2 f = fract(px / cell) - 0.5;
	float rnd = hash21(g);
	if (rnd < density) {
		return 0.0;
	}
	vec2 offset = vec2(hash21(g + 17.3), hash21(g + 43.9)) - 0.5;
	float d = length(f - offset * 0.72);
	float size = mix(0.03, 0.09, fract(rnd * 19.3));
	float twinkle = 0.68 + 0.32 * sin(t * (1.8 + fract(rnd * 31.7) * 3.0) + rnd * 40.0);
	float core = smoothstep(size, 0.0, d);
	float halo = smoothstep(size * 3.0, 0.0, d) * 0.25;
	return (core + halo) * twinkle;
}

void fragment() {
	vec2 uv = UV;
	vec2 px = uv * arena_size;
	vec2 centered = (px - arena_size * 0.5) / arena_size.y;
	float radial = length(centered);

	vec3 col = vec3(0.02, 0.035, 0.075);

	if (map_theme == 0) {
		// Aurora Ring: Deep cosmic space with flowing emerald-cyan & violet aurora ribbons
		vec3 deep_a = vec3(0.016, 0.031, 0.078);
		vec3 deep_b = vec3(0.035, 0.055, 0.135);
		col = mix(deep_b, deep_a, clamp(radial * 1.1, 0.0, 1.0));

		vec2 p = vec2(uv.x * 3.4, uv.y * 2.2);
		float n1 = fbm(p + vec2(u_time * 0.035, -u_time * 0.018));
		float n2 = fbm(p * 1.6 - vec2(u_time * 0.025, u_time * 0.022));

		float ribbon1 = exp(-pow((uv.y - 0.32 - (n1 - 0.5) * 0.38) * 5.2, 2.0));
		float ribbon2 = exp(-pow((uv.y - 0.72 + (n2 - 0.5) * 0.36) * 5.6, 2.0));

		col += vec3(0.04, 0.26, 0.30) * ribbon1 * (0.45 + 0.55 * n2);
		col += vec3(0.14, 0.08, 0.30) * ribbon2 * (0.45 + 0.55 * n1);
		col += vec3(0.03, 0.14, 0.24) * exp(-radial * 2.2) * 0.45;
	} else if (map_theme == 1) {
		// Debris Foundry: Dark gunmetal furnace space with molten amber nebula haze
		vec3 slate_a = vec3(0.043, 0.033, 0.048);
		vec3 slate_b = vec3(0.085, 0.052, 0.048);
		col = mix(slate_b, slate_a, clamp(radial * 1.05, 0.0, 1.0));

		vec2 p = vec2(uv.x * 3.8, uv.y * 2.5);
		float smoke = fbm(p + vec2(-u_time * 0.04, u_time * 0.01));
		float glow = fbm(p * 1.9 + vec2(u_time * 0.03, -u_time * 0.015));
		float furnace = smoothstep(0.45, 0.85, smoke * 0.65 + glow * 0.45);

		col += vec3(0.28, 0.10, 0.03) * furnace * 0.65;
		col += vec3(0.18, 0.09, 0.02) * smoothstep(0.55, 0.92, glow) * 0.45;

		// Subtle warm vignette glow near left/right foundry edges
		float side_heat = exp(-min(uv.x, 1.0 - uv.x) * 8.5);
		col += vec3(0.18, 0.06, 0.02) * side_heat * (0.65 + 0.35 * sin(u_time * 1.3 + uv.y * 5.0));
	} else {
		// Rift Basin: Abyssal violet-teal void with dimensional ripples from twin gates
		vec3 void_a = vec3(0.024, 0.022, 0.065);
		vec3 void_b = vec3(0.065, 0.032, 0.125);
		col = mix(void_b, void_a, clamp(radial * 1.05, 0.0, 1.0));

		vec2 p = vec2(uv.x * 3.2, uv.y * 2.2);
		float neb1 = fbm(p + vec2(u_time * 0.02, u_time * 0.025));
		float neb2 = fbm(p * 1.8 - vec2(u_time * 0.03, -u_time * 0.015));
		col += vec3(0.14, 0.05, 0.28) * smoothstep(0.35, 0.82, neb1) * 0.65;
		col += vec3(0.02, 0.18, 0.24) * smoothstep(0.45, 0.88, neb2) * 0.55;

		// Subtle spacetime ripple rings emanating from permanent rift gates
		float da = length(px - gate_a);
		float db = length(px - gate_b);
		float wave_a = (0.5 + 0.5 * sin(da * 0.045 - u_time * 2.6)) * exp(-da * 0.0042);
		float wave_b = (0.5 + 0.5 * sin(db * 0.045 - u_time * 2.6)) * exp(-db * 0.0042);
		col += vec3(0.06, 0.26, 0.34) * (wave_a + wave_b) * 0.65;
	}

	// Crisp subtle tactical grid (ultra-low contrast so arena stays clean)
	vec2 grid_d = abs(fract(px / 120.0 + 0.5) - 0.5) * 120.0;
	float grid_line = 1.0 - smoothstep(0.0, 1.4, min(grid_d.x, grid_d.y));
	vec3 grid_tint = (map_theme == 1) ? vec3(0.28, 0.17, 0.11) : ((map_theme == 2) ? vec3(0.16, 0.12, 0.28) : vec3(0.08, 0.18, 0.30));
	col += grid_tint * grid_line * 0.22;

	// Multi-depth starfield with gentle parallax drift
	vec2 drift1 = vec2(u_time * 2.0, u_time * 0.7);
	vec2 drift2 = vec2(u_time * 5.0, -u_time * 1.2);
	float s1 = star_layer(px + drift1, 68.0, 0.83, u_time);
	float s2 = star_layer(px + drift2, 130.0, 0.90, u_time * 1.2 + 3.0);
	vec3 star_tint = (map_theme == 1) ? vec3(1.0, 0.82, 0.66) : ((map_theme == 2) ? vec3(0.84, 0.78, 1.0) : vec3(0.76, 0.92, 1.0));
	col += star_tint * (s1 * 0.42 + s2 * 0.72);

	// Soft edge vignette to frame the combat space
	float vig = smoothstep(1.38, 0.45, length(centered * vec2(0.85, 1.0)));
	col *= mix(0.72, 1.0, vig);

	COLOR = vec4(col, 1.0);
}
