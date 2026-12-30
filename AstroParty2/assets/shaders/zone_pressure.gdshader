shader_type canvas_item;

uniform vec2 center = vec2(960.0, 540.0);
uniform vec2 arena_size = vec2(1920.0, 1080.0);
uniform float safe_radius = 1120.0;
uniform float target_radius = 320.0;
uniform float u_time = 0.0;
uniform float is_active = 0.0; // 0.0 = warning preview, 1.0 = active storm

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 px = UV * arena_size;
	vec2 delta = px - center;
	float dist = length(delta);
	float angle = atan(delta.y, delta.x);

	if (is_active < 0.5) {
		// Warning preview: faint target safe zone ring at 320px + outer pulse
		float inner_ring = smoothstep(3.5, 0.0, abs(dist - target_radius));
		float dash = step(0.0, sin(angle * 32.0 - u_time * 4.5));
		float outer_edge = smoothstep(0.65, 1.05, length((UV - 0.5) * 2.0));
		float pulse = 0.55 + 0.45 * sin(u_time * 8.0);
		vec3 col = vec3(1.0, 0.34, 0.24);
		float alpha = inner_ring * dash * 0.72 * pulse + outer_edge * 0.22 * pulse;
		if (alpha < 0.005) {
			discard;
		}
		COLOR = vec4(col, alpha);
	} else {
		// Active shrinking plasma storm outside safe_radius
		float edge_dist = dist - safe_radius;
		if (edge_dist < -18.0) {
			// Inside safe zone: optionally draw a whisper-faint final 320px reference ring
			float target_line = smoothstep(2.0, 0.0, abs(dist - target_radius));
			float dash = step(0.0, sin(angle * 24.0));
			if (target_line * dash < 0.01 || safe_radius <= target_radius + 10.0) {
				discard;
			}
			COLOR = vec4(1.0, 0.45, 0.35, target_line * dash * 0.16);
		} else {
			float n = noise2(px * 0.016 + vec2(u_time * 1.4, -u_time * 0.9));
			float scan = 0.5 + 0.5 * sin((px.x + px.y) * 0.14 - u_time * 7.5);
			float outside = smoothstep(-2.0, 6.0, edge_dist);
			float ring_core = exp(-pow(edge_dist / 4.2, 2.0));
			float ring_glow = exp(-abs(edge_dist) / 18.0) * 0.55;

			vec3 storm_col = mix(vec3(0.75, 0.08, 0.14), vec3(1.0, 0.30, 0.12), n * 0.65 + scan * 0.35);
			vec3 ring_col = mix(vec3(1.0, 0.25, 0.22), vec3(1.0, 0.92, 0.85), ring_core);

			vec3 col = storm_col * outside + ring_col * (ring_core * 1.15 + ring_glow);
			float alpha = outside * (0.24 + 0.14 * n + 0.06 * scan) + ring_core * 0.92 + ring_glow * 0.45;
			COLOR = vec4(col, clamp(alpha, 0.0, 0.94));
		}
	}
}
