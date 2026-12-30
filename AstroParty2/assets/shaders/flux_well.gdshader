shader_type canvas_item;

uniform vec2 center = vec2(960.0, 540.0);
uniform vec2 arena_size = vec2(1920.0, 1080.0);
uniform float radius = 230.0;
uniform float u_time = 0.0;
uniform float active_amount = 0.0; // 0.0 = warning, 1.0 = active
uniform bool wraps = true;
uniform float intensity = 1.0;

void fragment() {
	vec2 px = UV * arena_size;
	vec2 delta = px - center;
	if (wraps) {
		delta = mod(delta + arena_size * 0.5, arena_size) - arena_size * 0.5;
	}
	float dist = length(delta);
	if (dist > radius + 28.0) {
		discard;
	}

	float norm = dist / max(radius, 1.0);
	float angle = atan(delta.y, delta.x);
	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (active_amount < 0.5) {
		// Warning telegraph: pulsing gravity boundary & contracting ripples
		float pulse = 0.65 + 0.35 * sin(u_time * 9.0);
		float outer_ring = smoothstep(5.0, 0.0, abs(dist - radius));
		float dash = step(0.0, sin(angle * 24.0 - u_time * 4.0));
		float inward = smoothstep(0.18, 0.0, abs(fract(norm * 2.2 + u_time * 1.1) - 0.5)) * (1.0 - norm);
		float core_hint = smoothstep(38.0, 6.0, dist);

		col = mix(vec3(0.65, 0.36, 1.0), vec3(1.0, 0.68, 0.28), outer_ring * 0.75 + core_hint * 0.5);
		alpha = outer_ring * (0.45 + 0.45 * dash) * pulse + inward * 0.26 + core_hint * 0.32 * pulse;
	} else {
		// Active Black Hole Singularity + swirling accretion disk + outer boundary
		float spin = 3.2 * intensity;
		float swirl = angle + 4.8 / (norm + 0.22) - u_time * spin;
		float arms = pow(0.5 + 0.5 * sin(swirl * 3.0), 2.2);
		float fine_arms = pow(0.5 + 0.5 * sin(swirl * 6.0 + norm * 9.0), 3.0);

		// Inward suction bands
		float suction = smoothstep(0.24, 0.0, abs(fract(norm * 3.0 + u_time * 1.6 * intensity) - 0.5));
		float field_falloff = smoothstep(1.02, 0.14, norm);

		// Event horizon core + photon ring
		float horizon = smoothstep(30.0, 22.0, dist);
		float photon = exp(-pow((dist - 31.0) / 7.5, 2.0));
		float outer_ring = smoothstep(4.0, 0.0, abs(dist - radius));
		float dash = 0.55 + 0.45 * sin(angle * 28.0 + u_time * 5.0);

		vec3 disk_col = mix(vec3(0.32, 0.14, 0.78), vec3(0.30, 0.85, 1.0), fine_arms * 0.7 + (1.0 - norm) * 0.45);
		vec3 photon_col = vec3(0.95, 0.90, 1.0);
		vec3 border_col = vec3(0.74, 0.46, 1.0);

		col = disk_col * (arms * 0.65 + fine_arms * 0.45 + suction * 0.32) * field_falloff;
		col += photon_col * photon * 1.35;
		col += border_col * outer_ring * dash * 0.9;
		col = mix(col, vec3(0.015, 0.008, 0.035), horizon);

		alpha = clamp(field_falloff * (0.18 + arms * 0.34 + suction * 0.16) + photon * 0.92 + horizon * 0.95 + outer_ring * 0.75 * dash, 0.0, 0.96);
	}

	COLOR = vec4(col, clamp(alpha, 0.0, 1.0));
}
