shader_type canvas_item;

uniform vec2 u_size = vec2(92.0, 92.0);
uniform float u_scale = 1.0;
uniform float u_ship_rot = 0.0;
uniform float u_bank = 0.0;
uniform float u_thrust = 0.5;
uniform float u_dash = 0.0;
uniform float u_hit_flash = 0.0;
uniform float u_muzzle = 0.0;
uniform vec4 u_accent : source_color = vec4(0.38, 0.92, 1.0, 1.0);
uniform float u_time = 0.0;
uniform int u_ship_kind = 0; // 0=Interceptor, 1=Titan, 2=Phantom, 3=Engineer

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(0.0001, dot(ba, ba)), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_triangle(vec2 p, vec2 p0, vec2 p1, vec2 p2) {
	vec2 e0 = p1 - p0, e1 = p2 - p1, e2 = p0 - p2;
	vec2 v0 = p - p0, v1 = p - p1, v2 = p - p2;
	vec2 pq0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
	vec2 pq1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
	vec2 pq2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(
		min(vec2(dot(pq0, pq0), s * (v0.x * e0.y - v0.y * e0.x)),
		    vec2(dot(pq1, pq1), s * (v1.x * e1.y - v1.y * e1.x))),
		vec2(dot(pq2, pq2), s * (v2.x * e2.y - v2.y * e2.x))
	);
	return -sqrt(d.x) * sign(d.y);
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// out_part: 0=empty, 1=lower armor/wings, 2=nacelles/pods, 3=raised spine, 4=glass canopy, 5=gun/utility, 6=LED/nozzle
vec4 eval_interceptor(vec2 p, out int part, out float mat_mask) {
	part = 0;
	mat_mask = 0.0;
	vec2 ap = vec2(p.x, abs(p.y));

	float d_wing = sd_triangle(ap, vec2(15.0, 3.0), vec2(-22.5, 22.0), vec2(-12.5, 3.0));
	float d_notch = sd_triangle(ap, vec2(-12.5, 11.5), vec2(-24.0, 21.5), vec2(-24.5, 10.5));
	d_wing = max(d_wing, -d_notch * 0.45);
	d_wing = min(d_wing, sd_box(ap - vec2(-15.5, 20.6), vec2(7.0, 1.4)) - 0.5);

	float d_nacelle = sd_box(ap - vec2(-14.2, 7.8), vec2(9.2, 3.2)) - 0.8;
	float d_spine_front = sd_triangle(ap, vec2(32.5, 0.0), vec2(3.0, 8.2), vec2(3.0, 0.0));
	float d_spine_mid = sd_box(ap - vec2(-5.5, 0.0), vec2(9.5, 7.2)) - 1.2;
	float d_spine_tail = sd_triangle(ap, vec2(-18.0, 0.0), vec2(-11.0, 6.2), vec2(-11.0, 0.0));
	float d_spine = min(d_spine_front, min(d_spine_mid, d_spine_tail));
	float d_gun = sd_box(ap - vec2(27.5, 0.0), vec2(6.5, 1.55)) - 0.4;

	vec2 cp = (p - vec2(5.8, 0.0)) / vec2(8.6, 4.4);
	float d_canopy = (length(cp) - 1.0) * 5.2;

	float d_hull = min(min(d_wing, d_nacelle), min(d_spine, d_gun));
	if (d_hull > 1.25 && d_canopy > 1.25) {
		return vec4(0.0);
	}

	float h = 0.0;
	if (d_wing <= 1.2) {
		h = 1.6 + clamp(-d_wing / 3.2, 0.0, 1.0) * 1.4;
		if (abs(ap.x + ap.y * 0.65 - 2.0) < 0.75) { h -= 0.35; }
		if (sd_box(ap - vec2(-9.0, 13.5), vec2(3.6, 1.3)) < 0.0) { h -= 0.55; }
		part = 1;
		if (abs(sd_segment(ap, vec2(4.0, 10.5), vec2(-16.5, 19.8))) < 1.15 && d_wing < -0.7) {
			part = 6; mat_mask = 0.85;
		}
	}
	if (d_nacelle <= 0.7) {
		float dy = clamp((ap.y - 7.8) / 3.8, -1.0, 1.0);
		float hz = 2.6 + sqrt(max(0.0, 1.0 - dy * dy)) * 3.6 * clamp((ap.x + 23.5) / 5.0, 0.4, 1.0);
		if (hz > h) { h = hz; part = 2; }
		if (ap.x < -21.2 && abs(ap.y - 7.8) < 2.6) { part = 6; mat_mask = 1.0; }
	}
	if (d_gun <= 0.4 && d_spine > -0.2) {
		float dy = clamp(ap.y / 1.8, -1.0, 1.0);
		float hz = 2.4 + sqrt(max(0.0, 1.0 - dy * dy)) * 1.4;
		if (hz > h) { h = hz; part = 5; }
	}
	if (d_spine <= 0.8) {
		float ridge = 1.0 - smoothstep(0.0, 5.2, ap.y);
		float hz = 4.2 + clamp(-d_spine / 4.2, 0.0, 1.0) * 2.3 + ridge * 1.3;
		if (abs(ap.x + 6.2) < 0.7) { hz -= 0.45; }
		if (abs(ap.x - 19.5 + ap.y * 1.2) < 0.9 && ap.x > 14.5 && ap.x < 24.0 && d_spine < -0.5) {
			part = 6; mat_mask = 0.75;
		} else if (hz >= h) { part = 3; }
		h = max(h, hz);
	}
	if (d_canopy <= 0.45) {
		float r2 = dot(cp, cp);
		h = max(h, 6.9 + sqrt(max(0.0, 1.0 - min(1.0, r2))) * 3.8);
		part = (r2 > 0.76) ? 3 : 4;
	}
	return vec4(h, clamp(1.0 - min(d_hull, d_canopy) * 1.15, 0.0, 1.0), float(part), mat_mask);
}

vec4 eval_titan(vec2 p, out int part, out float mat_mask) {
	part = 0;
	mat_mask = 0.0;
	vec2 ap = vec2(p.x, abs(p.y));

	// Heavy broadside shoulder armor & stepped side plates
	float d_pauldron = sd_box(ap - vec2(-4.5, 13.8), vec2(18.5, 7.6)) - 1.2;
	float d_bevel = sd_triangle(ap, vec2(26.0, 10.5), vec2(10.0, 22.2), vec2(10.0, 10.5));
	float d_armor = min(d_pauldron, d_bevel);
	// Rear central tail notch
	float d_notch = sd_triangle(ap, vec2(-16.0, 0.0), vec2(-25.0, 7.0), vec2(-25.0, 0.0));
	d_armor = max(d_armor, -d_notch * 0.65);

	// Massive twin rear thruster pods
	float d_pod = sd_box(ap - vec2(-16.5, 10.5), vec2(8.0, 4.8)) - 1.0;

	// Heavy multi-tier raised bridge & siege nose
	float d_core = sd_box(ap - vec2(4.0, 0.0), vec2(21.5, 10.2)) - 1.4;
	float d_nose = sd_box(ap - vec2(20.5, 0.0), vec2(5.8, 10.5)) - 0.8;
	float d_spine = min(d_core, d_nose);

	// Twin forward siege rail barrels converging on nose center
	float d_guns = sd_box(ap - vec2(24.5, 4.5), vec2(5.2, 1.85)) - 0.4;

	// Compact armored visor canopy
	vec2 cp = (p - vec2(6.5, 0.0)) / vec2(6.2, 5.4);
	float d_canopy = (length(cp) - 1.0) * 5.0;

	float d_hull = min(min(d_armor, d_pod), min(d_spine, d_guns));
	if (d_hull > 1.25 && d_canopy > 1.25) {
		return vec4(0.0);
	}

	float h = 0.0;
	if (d_armor <= 1.2) {
		h = 2.0 + clamp(-d_armor / 4.2, 0.0, 1.0) * 2.1;
		// Heavy bolted rib grooves
		if (abs(ap.x + 1.5) < 0.85 || abs(ap.x - 9.0) < 0.85) { h -= 0.55; }
		if (sd_box(ap - vec2(-11.0, 17.5), vec2(4.8, 1.6)) < 0.0) { h -= 0.65; }
		part = 1;
		// Shoulder chevron & wingtip heavy armor light
		if (abs(ap.y - 19.6) < 1.25 && ap.x > -15.0 && ap.x < 7.0) {
			part = 6; mat_mask = 0.9;
		}
	}
	if (d_pod <= 0.8) {
		float dy = clamp((ap.y - 10.5) / 5.2, -1.0, 1.0);
		float hz = 3.2 + sqrt(max(0.0, 1.0 - dy * dy)) * 4.2;
		if (hz > h) { h = hz; part = 2; }
		if (ap.x < -21.8 && abs(ap.y - 10.5) < 4.0) { part = 6; mat_mask = 1.0; }
	}
	if (d_guns <= 0.45 && d_spine > -0.2) {
		float hz = 2.9 + clamp(-d_guns / 1.5, 0.0, 1.0) * 1.6;
		if (hz > h) { h = hz; part = 5; }
	}
	if (d_spine <= 0.8) {
		float tier = 1.0 - smoothstep(4.5, 10.5, ap.y);
		float hz = 4.6 + clamp(-d_spine / 4.5, 0.0, 1.0) * 2.2 + tier * 1.6;
		if (abs(ap.x - 17.0) < 0.8) { hz -= 0.5; }
		if (abs(ap.x + 8.5) < 0.8) { hz -= 0.5; }
		if (abs(ap.x - 21.8) < 1.0 && ap.y < 8.5) {
			part = 6; mat_mask = 0.8;
		} else if (hz >= h) { part = 3; }
		h = max(h, hz);
	}
	if (d_canopy <= 0.45) {
		float r2 = dot(cp, cp);
		h = max(h, 7.6 + sqrt(max(0.0, 1.0 - min(1.0, r2))) * 3.0);
		part = (r2 > 0.72) ? 3 : 4;
	}
	return vec4(h, clamp(1.0 - min(d_hull, d_canopy) * 1.15, 0.0, 1.0), float(part), mat_mask);
}

vec4 eval_phantom(vec2 p, out int part, out float mat_mask) {
	part = 0;
	mat_mask = 0.0;
	vec2 ap = vec2(p.x, abs(p.y));

	// Split stealth outer wing blades joined by slender swept spar
	float d_outer_wing = sd_triangle(ap, vec2(8.0, 8.8), vec2(-25.5, 24.8), vec2(-13.0, 9.2));
	float d_spar = sd_box(ap - vec2(-2.0, 7.2), vec2(5.2, 2.2)) - 0.5;
	float d_wings = min(d_outer_wing, d_spar);

	// Razor central fuselage spear (x = -24 .. +34)
	float d_spear_f = sd_triangle(ap, vec2(34.0, 0.0), vec2(-8.0, 6.8), vec2(-8.0, 0.0));
	float d_spear_r = sd_triangle(ap, vec2(-24.0, 0.0), vec2(-8.0, 5.4), vec2(-8.0, 0.0));
	float d_spine = min(d_spear_f, d_spear_r);

	// Single flat central stealth thruster cowl
	float d_exhaust = sd_box(ap - vec2(-21.2, 0.0), vec2(3.4, 4.6)) - 0.5;

	// Dark tinted needle glass canopy
	vec2 cp = (p - vec2(6.5, 0.0)) / vec2(9.2, 3.3);
	float d_canopy = (length(cp) - 1.0) * 4.5;

	float d_hull = min(min(d_wings, d_spine), d_exhaust);
	if (d_hull > 1.25 && d_canopy > 1.25) {
		return vec4(0.0);
	}

	float h = 0.0;
	if (d_wings <= 1.2) {
		h = 1.4 + clamp(-d_wings / 3.0, 0.0, 1.0) * 1.6;
		// Stealth angular facet crease
		if (abs(ap.x + ap.y * 0.85 - 7.5) < 0.7) { h -= 0.35; }
		part = 1;
		// Razor thin accent light slit along wing outer ridge
		if (abs(sd_segment(ap, vec2(1.5, 11.8), vec2(-21.5, 22.8))) < 0.78 && d_wings < -0.6) {
			part = 6; mat_mask = 0.9;
		}
	}
	if (d_exhaust <= 0.6) {
		float hz = 2.6 + clamp(-d_exhaust / 2.2, 0.0, 1.0) * 1.5;
		if (hz > h) { h = hz; part = 2; }
		if (ap.x < -22.8 && ap.y < 3.6) { part = 6; mat_mask = 1.0; }
	}
	if (d_spine <= 0.8) {
		float bevel = 1.0 - smoothstep(0.0, 4.6, ap.y);
		float hz = 3.8 + clamp(-d_spine / 3.2, 0.0, 1.0) * 2.0 + bevel * 1.8;
		if (ap.x > 27.5 && ap.y < 1.8) {
			part = 5;
		} else if (abs(sd_segment(ap, vec2(26.0, 0.9), vec2(10.0, 4.2))) < 0.65 && d_spine < -0.5) {
			part = 6; mat_mask = 0.85;
		} else if (hz >= h) {
			part = 3;
		}
		h = max(h, hz);
	}
	if (d_canopy <= 0.45) {
		float r2 = dot(cp, cp);
		h = max(h, 6.2 + sqrt(max(0.0, 1.0 - min(1.0, r2))) * 2.8);
		part = (r2 > 0.78) ? 3 : 7; // 7 = Obsidian dark stealth glass
	}
	return vec4(h, clamp(1.0 - min(d_hull, d_canopy) * 1.15, 0.0, 1.0), float(part), mat_mask);
}

vec4 eval_engineer(vec2 p, out int part, out float mat_mask) {
	part = 0;
	mat_mask = 0.0;
	vec2 ap = vec2(p.x, abs(p.y));

	// Forward twin mechanical tractor claws (x = 9..28, y = 7..20)
	float d_claw = sd_triangle(ap, vec2(28.0, 19.5), vec2(10.0, 7.0), vec2(6.0, 16.5));
	d_claw = min(d_claw, sd_box(ap - vec2(18.5, 16.0), vec2(8.5, 2.8)) - 0.6);

	// Twin side utility equipment modules + aux thruster nacelles (y = 12.5, x = -20.5..+7)
	float d_pod = sd_box(ap - vec2(-6.8, 13.0), vec2(13.5, 4.6)) - 0.9;

	// Central armored industrial frame + main rear nozzle cowl (x = -15.5..+24)
	float d_body = sd_box(ap - vec2(2.5, 0.0), vec2(16.0, 9.2)) - 1.2;
	float d_prow = sd_triangle(ap, vec2(25.5, 0.0), vec2(12.0, 7.2), vec2(12.0, 0.0));
	float d_spine = min(d_body, d_prow);
	float d_gun = sd_box(ap - vec2(24.0, 0.0), vec2(4.2, 1.6)) - 0.35;

	// Bubble dome technician canopy
	vec2 cp = (p - vec2(6.5, 0.0)) / vec2(6.8, 5.2);
	float d_canopy = (length(cp) - 1.0) * 5.0;

	float d_hull = min(min(d_claw, d_pod), min(d_spine, d_gun));
	if (d_hull > 1.25 && d_canopy > 1.25) {
		return vec4(0.0);
	}

	float h = 0.0;
	if (d_claw <= 1.1) {
		h = 2.0 + clamp(-d_claw / 3.0, 0.0, 1.0) * 1.5;
		part = 1;
		// Glowing tractor coil emitter tips at forward claws
		if (ap.x > 22.5 && ap.y > 13.0) { part = 6; mat_mask = 0.95; }
	}
	if (d_pod <= 0.8) {
		float dy = clamp((ap.y - 13.0) / 4.8, -1.0, 1.0);
		float hz = 2.6 + sqrt(max(0.0, 1.0 - dy * dy)) * 3.8;
		if (abs(ap.x + 2.0) < 0.7 || abs(ap.x - 4.0) < 0.7) { hz -= 0.5; }
		if (hz > h) { h = hz; part = 2; }
		// Aux thruster glow & module coil ring
		if (ap.x < -18.2 && abs(ap.y - 12.5) < 2.8) { part = 6; mat_mask = 0.9; }
		else if (abs(ap.x - 1.0) < 1.3 && abs(ap.y - 13.2) < 2.6) { part = 6; mat_mask = 0.7; }
	}
	if (d_gun <= 0.4 && d_spine > -0.2) {
		float dy = clamp(ap.y / 1.8, -1.0, 1.0);
		float hz = 2.5 + sqrt(max(0.0, 1.0 - dy * dy)) * 1.4;
		if (hz > h) { h = hz; part = 5; }
	}
	if (d_spine <= 0.8) {
		float hz = 4.3 + clamp(-d_spine / 4.0, 0.0, 1.0) * 2.2;
		if (abs(ap.x + 6.0) < 0.8) { hz -= 0.5; }
		if (ap.x < -12.8 && ap.y < 3.4) { part = 6; mat_mask = 1.0; }
		else if (hz >= h) { part = 3; }
		h = max(h, hz);
	}
	if (d_canopy <= 0.45) {
		float r2 = dot(cp, cp);
		h = max(h, 6.6 + sqrt(max(0.0, 1.0 - min(1.0, r2))) * 3.6);
		part = (r2 > 0.74) ? 3 : 4;
	}
	return vec4(h, clamp(1.0 - min(d_hull, d_canopy) * 1.15, 0.0, 1.0), float(part), mat_mask);
}

vec4 eval_ship(vec2 p, out int part, out float mat_mask) {
	if (u_ship_kind == 1) { return eval_titan(p, part, mat_mask); }
	if (u_ship_kind == 2) { return eval_phantom(p, part, mat_mask); }
	if (u_ship_kind == 3) { return eval_engineer(p, part, mat_mask); }
	return eval_interceptor(p, part, mat_mask);
}

void fragment() {
	vec2 p = ((UV - 0.5) * u_size) / max(0.25, u_scale);
	vec2 banked_p = vec2(p.x, p.y / max(0.84, 1.0 - abs(u_bank) * 0.14));

	int part = 0;
	float mat_mask = 0.0;
	vec4 sample_c = eval_ship(banked_p, part, mat_mask);
	float cov = sample_c.y;

	float cs = cos(-u_ship_rot);
	float sn = sin(-u_ship_rot);
	vec2 shadow_dir_world = vec2(4.8, 6.2);
	vec2 shadow_local = vec2(
		shadow_dir_world.x * cs - shadow_dir_world.y * sn,
		shadow_dir_world.x * sn + shadow_dir_world.y * cs
	);
	int sp_tmp = 0;
	float sm_tmp = 0.0;
	vec4 shadow_sample = eval_ship(banked_p - shadow_local, sp_tmp, sm_tmp);
	float shadow_alpha = shadow_sample.y * 0.42 * (1.0 - cov);

	if (cov < 0.02) {
		COLOR = vec4(0.0, 0.0, 0.0, shadow_alpha);
	} else {
		float eps = 0.7;
		int pt1, pt2, pt3, pt4;
		float m1, m2, m3, m4;
		float hL = eval_ship(banked_p - vec2(eps, 0.0), pt1, m1).x;
		float hR = eval_ship(banked_p + vec2(eps, 0.0), pt2, m2).x;
		float hU = eval_ship(banked_p - vec2(0.0, eps), pt3, m3).x;
		float hD = eval_ship(banked_p + vec2(0.0, eps), pt4, m4).x;

		vec3 n = normalize(vec3((hL - hR) / (2.0 * eps), (hU - hD) / (2.0 * eps), 1.35));
		float b_ang = u_bank * 0.42;
		float cb = cos(b_ang);
		float sb = sin(b_ang);
		n = normalize(vec3(n.x, n.y * cb - n.z * sb, n.y * sb + n.z * cb));

		vec3 key_world = normalize(vec3(-0.52, -0.64, 0.56));
		vec3 rim_world = normalize(vec3(0.55, 0.48, 0.36));
		vec3 key_local = vec3(
			key_world.x * cs - key_world.y * sn,
			key_world.x * sn + key_world.y * cs,
			key_world.z
		);
		vec3 rim_local = vec3(
			rim_world.x * cs - rim_world.y * sn,
			rim_world.x * sn + rim_world.y * cs,
			rim_world.z
		);

		vec3 view_dir = vec3(0.0, 0.0, 1.0);
		float diff = max(dot(n, key_local), 0.0);
		float rim_diff = max(dot(n, rim_local), 0.0);
		vec3 half_key = normalize(key_local + view_dir);
		float spec_pow = (part == 4 || part == 7) ? 72.0 : 26.0;
		float spec = pow(max(dot(n, half_key), 0.0001), spec_pow);
		float fresnel = pow(max(1.0 - max(n.z, 0.0), 0.0001), 2.5);

		vec3 base_col = vec3(0.76, 0.84, 0.94);
		vec3 emissive = vec3(0.0);
		float ao = clamp(sample_c.x / 6.5, 0.55, 1.0);

		if (part == 1) {
			vec3 wing_tone = (u_ship_kind == 2) ? vec3(0.24, 0.28, 0.38) : ((u_ship_kind == 1) ? vec3(0.40, 0.48, 0.62) : vec3(0.46, 0.56, 0.70));
			base_col = wing_tone * ao;
		} else if (part == 2) {
			base_col = (u_ship_kind == 3) ? vec3(0.38, 0.44, 0.54) : vec3(0.32, 0.41, 0.55);
		} else if (part == 3) {
			vec3 spine_tone = (u_ship_kind == 2) ? vec3(0.34, 0.40, 0.54) : ((u_ship_kind == 3) ? vec3(0.64, 0.74, 0.88) : vec3(0.70, 0.80, 0.92));
			base_col = mix(spine_tone, u_accent.rgb, (u_ship_kind == 1) ? 0.22 : 0.14);
		} else if (part == 4) {
			base_col = mix(vec3(0.06, 0.14, 0.28), u_accent.rgb * 0.45, fresnel * 0.85);
			emissive = u_accent.rgb * 0.18;
		} else if (part == 7) {
			// Dark obsidian stealth glass for Phantom
			base_col = mix(vec3(0.02, 0.04, 0.09), u_accent.rgb * 0.28, fresnel * 0.75);
			emissive = u_accent.rgb * 0.06;
		} else if (part == 5) {
			base_col = vec3(0.38, 0.44, 0.54);
			emissive = mix(vec3(0.0), vec3(1.0, 0.92, 0.65), u_muzzle * smoothstep(21.0, 31.0, p.x));
		} else if (part == 6) {
			base_col = u_accent.rgb * 0.65;
			float engine_boost = (p.x < -12.0) ? (0.75 + u_thrust * 0.55 + u_dash * 1.1) : 0.95;
			emissive = u_accent.rgb * mat_mask * engine_boost;
			if (p.x < -12.5 && mat_mask > 0.85) {
				emissive = mix(emissive, vec3(1.0, 0.98, 0.9), 0.35 + 0.4 * u_dash);
			}
		}

		vec3 ambient = base_col * vec3(0.24, 0.30, 0.44);
		vec3 key_col = base_col * diff * vec3(1.05, 1.04, 1.02);
		vec3 rim_col = base_col * rim_diff * vec3(0.28, 0.42, 0.68);
		vec3 spec_col = ((part == 4 || part == 7) ? vec3(0.92, 0.97, 1.0) * 1.25 : vec3(0.85, 0.92, 1.0) * 0.62) * spec;
		vec3 rim_edge = u_accent.rgb * fresnel * ((part != 1) ? 0.28 : 0.14);

		vec3 lit = ambient + key_col + rim_col + spec_col + rim_edge + emissive;
		lit = mix(lit, vec3(1.0, 0.92, 0.85) * 1.25, u_hit_flash * 0.85);
		COLOR = vec4(lit, cov);
	}
}
