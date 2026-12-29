class_name CampCoastalKit
extends RefCounted

## Shared coastal, marine, cliff, and sea-cave procedural geometry & shader kit.
## Reused cleanly across:
## - 03 · Playa del pecio (camp-wreck-beach)
## - 04 · Acantilados del Observatorio (camp-cliffs-observatory)
## - 05 · Refugio Cala Pleamar (camp-coastal-refuge)
## NOTE: camp-forest-pleamar (02) is FROZEN and does NOT use or depend on this kit.

const MatKit = preload("res://scripts/camp_material_kit.gd")
const EnvKit = preload("res://scripts/camp_environment_kit.gd")

# ==============================================================================
# 1. SHARED DEPTH-AWARE COASTAL OCEAN + LACY SURF FOAM SHADER (Phases 2, 3, 4)
# ==============================================================================
## Vertex color contract on the ocean mesh:
## - COLOR.r = normalized water depth (0.0 at waterline .. 1.0 at >= 2.6m deep)
## - COLOR.g = rock / headland / shipwreck foam proximity (0.0 .. 1.0)
## - COLOR.b = shelter attenuation (0.0 = open surf waves, 1.0 = sheltered calm cove/pool)
static func create_coastal_ocean_shader(
	deep_color: Color = Color(0.045, 0.19, 0.28, 0.96),
	mid_color: Color = Color(0.09, 0.36, 0.44, 0.88),
	shallow_color: Color = Color(0.24, 0.56, 0.56, 0.34),
	foam_color: Color = Color(0.90, 0.96, 0.98, 1.0),
	wave_amp: float = 0.085,
	speed: float = 1.0,
	exposed: bool = true
) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 deep_col : source_color = vec4(0.045, 0.19, 0.28, 0.96);
uniform vec4 mid_col : source_color = vec4(0.09, 0.36, 0.44, 0.88);
uniform vec4 shallow_col : source_color = vec4(0.24, 0.56, 0.56, 0.34);
uniform vec4 foam_col : source_color = vec4(0.90, 0.96, 0.98, 1.0);
uniform float wave_amp = 0.085;
uniform float speed = 1.0;
uniform float swell_scale = 1.0;
uniform float whitecap_strength = 1.0;
uniform float storm_factor = 0.0;
uniform float tide_energy = 0.5;
uniform float base_roughness = 0.11;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
uniform float horizon_fade_start = 9999.0;
uniform float horizon_fade_end = 10000.0;

varying vec3 wpos;
varying float v_depth;
varying float v_rock_foam;
varying float v_calm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.62 + vnoise(p * 2.13 + vec2(3.7, 1.9)) * 0.38;
}

float wave_field(vec2 xz, float t, float calm) {
	float s1 = sin(dot(xz, vec2(0.18, 0.98)) * 0.62 - t * 1.15);
	float s2 = sin(dot(xz, vec2(-0.52, 0.85)) * 0.95 - t * 1.48);
	float s3 = sin(dot(xz, vec2(0.76, 0.65)) * 1.42 + t * 1.22);
	float cap = fbm2(xz * 0.72 + vec2(t * 0.16, -t * 0.38)) * 2.0 - 1.0;
	float micro = vnoise(xz * 2.35 + vec2(-t * 0.28, -t * 0.52)) * 2.0 - 1.0;
	float raw = s1 * 0.34 + s2 * 0.24 + s3 * 0.14 + cap * 0.20 + micro * 0.08;
	return raw * mix(1.0, 0.38, calm);
}

void vertex() {
	float t = TIME * speed;
	v_depth = COLOR.r;
	v_rock_foam = COLOR.g;
	v_calm = COLOR.b;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float amp = wave_amp * smoothstep(0.01, 0.22, v_depth) * mix(1.0, 0.22, v_calm);
	float p1 = dot(wp.xz, vec2(0.16, 0.98)) * 0.42 - t * 1.12;
	float p2 = dot(wp.xz, vec2(-0.48, 0.88)) * 0.68 - t * 1.46;
	float p3 = dot(wp.xz, vec2(0.72, 0.68)) * 1.05 + t * 1.88;
	float sw = (sin(p1) * 0.56 + cos(p2) * 0.30 + sin(p3) * 0.14 * (0.4 + storm_factor)) * amp;
	// Desplazamiento orbital Gerstner en tormenta/marea alta
	float pinch = amp * mix(0.20, 0.95, storm_factor);
	VERTEX.z += cos(p1) * pinch * 0.65;
	VERTEX.y += sw;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * speed;
	float eps = 0.24 / max(0.5, swell_scale);
	vec2 sw_xz = wpos.xz * swell_scale;
	float h0 = wave_field(sw_xz, t, v_calm);
	float hx = wave_field(sw_xz + vec2(eps, 0.0), t, v_calm);
	float hz = wave_field(sw_xz + vec2(0.0, eps), t, v_calm);

	// Smooth controlled wave slope (stronger chop in storm & high tide)
	vec2 slope = vec2(h0 - hx, h0 - hz) * mix(0.88, 0.36, v_calm) * mix(0.90, 1.72, storm_factor) * mix(0.88, 1.22, tide_energy);

	// Organic noise-perturbed depth so shore contour is never rigid
	float n_lace = fbm2(wpos.xz * 0.85 + vec2(sin(t * 0.22) * 0.35, -t * 0.28));
	float n_fine = vnoise(wpos.xz * 2.65 + vec2(-t * 0.18, -t * 0.42));
	float swash_osc = sin(t * (1.18 + storm_factor * 1.05) + wpos.x * 0.28 + n_lace * 2.4) * (0.022 + 0.032 * storm_factor + 0.018 * tide_energy) * mix(1.0, 0.30, v_calm);
	float eff_depth = max(0.0, v_depth + (n_lace - 0.5) * 0.045 + swash_osc);

	// Rich coastal color gradient: clear turquoise shallows -> mid emerald-teal -> deep sapphire ocean (darker slate in storm)
	vec3 col = mix(shallow_col.rgb, mid_col.rgb, smoothstep(0.03, 0.34, eff_depth));
	col = mix(col, deep_col.rgb, smoothstep(0.28, 0.88, eff_depth));
	col = mix(col, col * vec3(0.50, 0.60, 0.72), storm_factor * 0.74);

	// Subtle sunlit subsurface turquoise scatter & gentle animated underwater caustics over swimmable shelf
	float sss = smoothstep(0.08, 0.65, h0) * (1.0 - smoothstep(0.35, 0.92, eff_depth));
	float caust_a = vnoise(wpos.xz * 1.45 + vec2(t * 0.32, -t * 0.26));
	float caust_b = vnoise(wpos.xz * 2.75 + vec2(-t * 0.28, t * 0.34));
	float caustics = smoothstep(0.54, 0.86, caust_a * 0.55 + caust_b * 0.45) * (1.0 - smoothstep(0.35, 0.85, eff_depth)) * (1.0 - storm_factor * 0.75);
	col += vec3(0.04, 0.11, 0.10) * sss + vec3(0.06, 0.16, 0.15) * caustics;

	// 1) Leading breaking swash foam right along the curved waterline
	float foam_reach_mul = mix(0.85, 1.55, clamp(storm_factor * 0.65 + tide_energy * 0.45, 0.0, 1.0));
	float shore_band = (1.0 - smoothstep(0.004, 0.095 * foam_reach_mul, eff_depth)) * smoothstep(0.001, 0.018, eff_depth);
	float shore_lace = shore_band * smoothstep(0.26, 0.72, n_lace * 0.62 + n_fine * 0.38);

	// 2) Secondary rolling surf wave lines marching smoothly inward toward the curved shore
	float wave_phase = eff_depth * 24.0 + t * (1.65 + storm_factor * 1.25) + (n_lace - 0.5) * 2.8;
	float roller_crest = pow(max(0.0, sin(wave_phase)), mix(6.0, 3.2, storm_factor)) * smoothstep(0.03, 0.14, eff_depth) * (1.0 - smoothstep(0.18, 0.46 * foam_reach_mul, eff_depth));
	float roller_foam = roller_crest * smoothstep(0.30, 0.74, n_lace * 0.55 + n_fine * 0.45) * mix(0.84, 0.18, v_calm) * foam_reach_mul;

	// 3) Localized churning white cliff/reef crash foam around rocks, headlands & shipwreck hull
	float rock_pulse = 0.68 + 0.48 * pow(sin(t * (1.45 + storm_factor * 1.35) + v_rock_foam * 6.0 + n_lace * 2.0) * 0.5 + 0.5, 1.8);
	float rock_ring = v_rock_foam * smoothstep(0.24, 0.74, n_lace * 0.58 + n_fine * 0.42 + rock_pulse * 0.28) * mix(0.70, 1.55, clamp(storm_factor * 0.72 + tide_energy * 0.45, 0.0, 1.0));

	// 4) Offshore whitecap flecks on deep swell peaks (violent torn whitecaps in storm!)
	float whitecap = smoothstep(mix(0.74, 0.46, storm_factor), 0.93, h0 * 0.55 + n_fine * 0.45) * smoothstep(0.30, 0.76, eff_depth) * mix(0.20, 0.0, v_calm) * whitecap_strength;

	float foam = clamp(shore_lace * 0.92 + roller_foam * 0.90 + rock_ring * 0.72 + whitecap, 0.0, 0.96);
	col = mix(col, foam_col.rgb, foam);

	// Grazing Fresnel sky reflection (calibrated so dusk/night never look muddy or blown out)
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);
	col = mix(col, mix(mid_col.rgb * 1.35, foam_col.rgb * 0.86, 0.55), fresnel * 0.24 * (1.0 - foam * 0.7));

	// Feather alpha seamlessly to 0 at shoreline, and blend distant ocean into atmospheric mist instead of transparent void
	float shore_alpha = smoothstep(0.002, 0.055, eff_depth);
	float depth_alpha = mix(shallow_col.a, deep_col.a, smoothstep(0.05, 0.68, eff_depth));
	float horizon_mix = smoothstep(horizon_fade_start, horizon_fade_end, length(wpos.xz - vec2(18.0, 16.0)));
	vec3 horizon_col = mix(deep_col.rgb * 1.15, vec3(0.24, 0.27, 0.34), 0.65);

	ALBEDO = mix(col, horizon_col, horizon_mix);
	METALLIC = mix(0.06, 0.01, max(foam, horizon_mix));
	ROUGHNESS = mix(mix(base_roughness, 0.56, foam), 0.78, horizon_mix) + wetness * 0.03;
	SPECULAR = mix(mix(0.48, 0.18, foam), 0.10, horizon_mix);
	NORMAL_MAP = vec3(clamp(0.5 + slope.x, 0.14, 0.86), clamp(0.5 + slope.y, 0.14, 0.86), 1.0);
	NORMAL_MAP_DEPTH = mix(mix(0.62, 0.22, foam), 0.10, horizon_mix);
	ALPHA = clamp((depth_alpha + foam * 0.34) * shore_alpha, 0.0, 0.92);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("deep_col", deep_color)
	mat.set_shader_parameter("mid_col", mid_color)
	mat.set_shader_parameter("shallow_col", shallow_color)
	mat.set_shader_parameter("foam_col", foam_color)
	mat.set_shader_parameter("wave_amp", wave_amp)
	mat.set_shader_parameter("speed", speed)
	if exposed:
		MatKit._exposed_shaders.append(mat)
	return mat

# ==============================================================================
# 2. MULTI-LAYER COASTAL BEACH TERRAIN SHADER (Phase 2 — Playa del pecio)
# ==============================================================================
## Vertex color contract:
## - COLOR.r = moisture (0 = dry upper sand, 0.5 = damp swash, 1.0 = wet shoreline & seabed)
## - COLOR.g = gravel / pebble / wrack band & rocky dune fringe
## - COLOR.b = compacted bivouac camp wear / drag furrow darkening
static func create_beach_terrain_shader(exposed: bool = true) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D tex_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_pebble : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D norm_sand : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Dual rotated world-space UVs completely eliminate tiling grid patterns on broad sand beaches
	vec2 uv_a = wpos.xz * 0.16;
	vec2 uv_b = vec2(wpos.x * 0.78 - wpos.z * 0.62, wpos.x * 0.62 + wpos.z * 0.78) * 0.23 + vec2(0.37, 0.61);
	vec2 uv_fine = wpos.xz * 0.82;

	float n_macro = vnoise(wpos.xz * 0.14) * 0.60 + vnoise(wpos.xz * 0.36) * 0.40;
	float n_mid = vnoise(wpos.xz * 0.92) * 0.58 + vnoise(wpos.xz * 2.35) * 0.42;
	float n_grain = vnoise(wpos.xz * 7.5);

	// Subtle wind-carved sand ripples on dry upper dunes & beach
	float wind_rip = sin(dot(wpos.xz, vec2(0.28, 0.96)) * 5.2 + n_macro * 3.8) * 0.5 + 0.5;

	vec3 s_tex = mix(texture(tex_sand, uv_a).rgb, texture(tex_sand, uv_b).rgb, 0.48);
	// Warm sunlit golden-ochre coastal beach sand (rich warm tone under bright midday sun, never pale white!)
	vec3 sand_light = vec3(0.49, 0.39, 0.25);
	vec3 sand_deep  = vec3(0.38, 0.30, 0.19);
	vec3 dry_sand = mix(sand_deep, sand_light, n_macro) * mix(vec3(0.76), vec3(1.10), s_tex);
	dry_sand *= mix(0.94, 1.05, wind_rip * (1.0 - COLOR.r));

	// Compacted camp sand & subtle foot-traffic tracks
	vec3 camp_sand = dry_sand * vec3(0.84, 0.80, 0.74);

	// Coastal pebble, shell grit & weathered wrack-fringe gravel
	vec3 peb_tex = mix(texture(tex_pebble, uv_b * 1.45).rgb, texture(tex_pebble, uv_fine * 0.55).rgb, 0.42);
	vec3 gravel_col = peb_tex * mix(vec3(0.56, 0.51, 0.42), vec3(0.68, 0.62, 0.51), n_grain);

	// EXP01-R3 + Review 7fa0616a: Rich Stormwreck volcanic basalt strata & lush olive-sage coastal turf hillside!
	// Blends seamlessly with the continuous island slopes and embeds rocks/pines with natural basal AO shadowing.
	float elev_cliff = smoothstep(0.38, 1.85, wpos.y);
	float slope_rock = max(smoothstep(0.92, 0.64, wnrm.y), elev_cliff * 0.94);
	float strata_band = sin(wpos.y * 2.4 + n_macro * 3.6 + wpos.x * 0.14) * 0.5 + 0.5;
	vec3 basalt_col = mix(vec3(0.036, 0.044, 0.052), vec3(0.088, 0.100, 0.112), clamp(n_macro * 0.45 + peb_tex.r * 0.35 + strata_band * 0.25, 0.0, 1.0));
	// Rich Stormwreck olive-sage coastal turf covering upper & mid slopes so hill reads as living terrain, not bare grey!
	vec3 turf_dark = vec3(0.032, 0.062, 0.028);
	vec3 turf_lit  = vec3(0.072, 0.112, 0.046);
	vec3 moss_slope = mix(turf_dark, turf_lit, clamp(n_mid * 0.55 + n_macro * 0.45, 0.0, 1.0)) * mix(0.84, 1.16, n_grain * 0.5 + 0.5);
	float steep_expose = smoothstep(0.84, 0.52, wnrm.y);
	float moss_mask = smoothstep(0.85, 2.85, wpos.y) * (1.0 - steep_expose * 0.62) * smoothstep(0.18, 0.65, n_macro + 0.22);
	// Subtle basal toe AO where hillside meets the golden beach sand so terrain transitions have rich contact depth
	float toe_ao = exp(-pow((wpos.y - 0.65) / 0.55, 2.0)) * 0.26;
	vec3 bluff_col = mix(basalt_col, moss_slope, clamp(moss_mask * 0.88, 0.0, 0.90)) * (1.0 - toe_ao);

	float pebble_w = clamp(COLOR.g * smoothstep(0.22, 0.78, n_mid + COLOR.g * 0.35), 0.0, 0.85);
	vec3 alb = mix(dry_sand, camp_sand, clamp(COLOR.b * (0.65 + n_mid * 0.35), 0.0, 0.82));
	alb = mix(alb, gravel_col, pebble_w * 0.76 * (1.0 - elev_cliff * 0.75));
	alb = mix(alb, bluff_col, clamp(slope_rock * 0.98, 0.0, 1.0));

	// Smooth organic moisture gradient into darker damp swash sand & submerged seabed (ZERO rectangular block!)
	float moist_raw = COLOR.r + (n_mid - 0.5) * 0.14 + (n_macro - 0.5) * 0.08;
	float moist_w = smoothstep(0.08, 0.86, moist_raw);
	vec3 wet_sand = alb * mix(vec3(0.58, 0.54, 0.48), vec3(0.42, 0.45, 0.44), smoothstep(0.55, 1.0, moist_w));
	alb = mix(alb, wet_sand, moist_w);

	// Tiny bleached shell & quartz specks STRICTLY on low sandy beach wrack (ZERO white dots on green hillside!)
	float shell_fleck = smoothstep(0.87, 0.96, n_grain) * smoothstep(0.12, 0.55, COLOR.g + COLOR.r * 0.4) * (1.0 - smoothstep(0.65, 0.92, COLOR.r)) * (1.0 - elev_cliff);
	alb = mix(alb, vec3(0.74, 0.69, 0.58), shell_fleck * 0.38);

	// Rain / snow climate response
	alb = mix(alb, alb * vec3(0.64, 0.68, 0.74), wetness * 0.82);
	alb = mix(alb, vec3(0.80, 0.84, 0.88), snow_cover * clamp(0.45 + n_mid * 0.25 - moist_w * 0.35, 0.08, 0.56));

	// Matte dry sand (0.92..0.96) -> smooth controlled satin wet swash (0.34..0.46, NO zigzag glare!)
	float base_r = mix(0.94, 0.88, pebble_w * 0.5 + slope_rock * 0.4);
	base_r = mix(base_r, 0.38, moist_w);
	float rain_r = mix(base_r, max(0.24, base_r * 0.46), wetness);
	ROUGHNESS = mix(rain_r, 0.85, snow_cover * 0.65);
	METALLIC = 0.01;
	SPECULAR = mix(0.18, 0.44, max(moist_w, wetness * 0.8));

	// Very soft sand normal map (eliminates zigzag specular streaks on wet sand!)
	vec3 n1 = texture(norm_sand, uv_a * 1.4).rgb;
	vec3 n2 = texture(norm_sand, uv_b * 1.6).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = mix(0.32, 0.14, moist_w) + slope_rock * 0.44;
	ALBEDO = alb;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var t_sand := MatKit.load_tex("earth.webp")
	if t_sand == null:
		t_sand = MatKit.load_tex("limestone-v3.webp")
	var t_peb := MatKit.load_tex("coastal-rock.png")
	if t_peb == null:
		t_peb = MatKit.load_tex("earth.webp")
	var n_sand := MatKit.make_organic_normal("cloth", 128)
	if t_sand: mat.set_shader_parameter("tex_sand", t_sand)
	if t_peb: mat.set_shader_parameter("tex_pebble", t_peb)
	if n_sand: mat.set_shader_parameter("norm_sand", n_sand)
	if exposed:
		MatKit._exposed_shaders.append(mat)
	return mat

# ==============================================================================
# 3. STRATIFIED BASALT CLIFF + ASTRONOMICAL RUIN TERRAIN SHADER (Phase 3)
# ==============================================================================
# 3. STRATIFIED BASALT CLIFF & ASTRONOMICAL RUIN SHADER (Phase 3 — Opción A AAA)
# ==============================================================================
## Vertex color contract:
## - COLOR.r = ancient carved astronomical ruin plaza / flagstones (0..1)
## - COLOR.g = highland lichen / alpine moss & crevice grass (0..1)
## - COLOR.b = worn pilgrimage trail / cobbled approach & camp gravel (0..1)
static func create_cliff_basalt_shader(exposed: bool = true) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D tex_basalt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_cliff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_flagstone : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_trail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D norm_rock : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(wnrm);
	vec3 tri = pow(an, vec3(4.5));
	tri /= max(0.0001, tri.x + tri.y + tri.z);

	// Triplanar volcanic basalt + rugged cliff rock sampling (zero vertical stretching!)
	vec2 uv_y = wpos.xz * 0.21;
	vec2 uv_x = vec2(wpos.z * 0.17, wpos.y * 0.24);
	vec2 uv_z = vec2(wpos.x * 0.17, wpos.y * 0.24);

	vec3 b_y = texture(tex_basalt, uv_y).rgb;
	vec3 b_x = mix(texture(tex_basalt, uv_x).rgb, texture(tex_cliff, uv_x * 1.15).rgb, 0.58);
	vec3 b_z = mix(texture(tex_basalt, uv_z).rgb, texture(tex_cliff, uv_z * 1.15).rgb, 0.58);
	vec3 basalt_tex = b_x * tri.x + b_y * tri.y + b_z * tri.z;

	float n_macro = vnoise(wpos.xz * 0.14) * 0.58 + vnoise(wpos.xz * 0.38) * 0.42;
	float n_detail = vnoise(wpos.xz * 1.45) * 0.54 + vnoise(wpos.xz * 3.8) * 0.46;

	// Pronounced horizontal basalt terraces + vertical columnar fracture grooves on cliff drops
	float steep = smoothstep(0.78, 0.32, wnrm.y);
	float ledge_n = vnoise(vec2(wpos.x * 0.15, wpos.z * 0.15)) * 2.8;
	float strata_raw = fract((wpos.y + ledge_n) * 0.48);
	float strata_band = smoothstep(0.0, 0.14, strata_raw) * (1.0 - smoothstep(0.84, 0.99, strata_raw));
	float col_seam = abs(sin((wpos.x * 0.85 + wpos.z * 0.62) * 1.35 + vnoise(wpos.xz * 0.35) * 1.6));
	float col_groove = smoothstep(0.04, 0.24, col_seam);
	float cliff_shade = mix(0.66, 1.16, strata_band) * mix(0.76, 1.06, col_groove);

	// Abyssal depth AO (darker wet spray base near sea level, crisp cool slate near plateau rim)
	float depth_ao = mix(0.46, 1.04, smoothstep(-14.2, 0.6, wpos.y));
	float spray_wet = 1.0 - smoothstep(-14.5, -9.2, wpos.y);

	vec3 bedrock = basalt_tex * mix(vec3(0.50, 0.54, 0.60), vec3(0.66, 0.69, 0.73), n_macro);
	vec3 cliff_col = bedrock * cliff_shade * depth_ao * vec3(0.88, 0.92, 0.98);
	vec3 col = mix(bedrock, cliff_col, steep);

	// Highland turf & moss clinging to upper continental slopes, arrival hillsides & flat cliff shelves
	vec3 moss_tex = texture(tex_moss, wpos.xz * 0.28).rgb;
	vec3 lichen_col = moss_tex * mix(vec3(0.36, 0.47, 0.33), vec3(0.52, 0.58, 0.40), n_detail);
	float slope_turf = smoothstep(0.56, 0.88, wnrm.y) * smoothstep(0.45, 3.6, wpos.y) * (0.45 + 0.45 * n_macro);
	float moss_w = clamp(max(COLOR.g + (n_macro - 0.5) * 0.30, slope_turf * 0.82), 0.0, 1.0);
	moss_w = smoothstep(0.22, 0.74, moss_w) * smoothstep(0.46, 0.86, wnrm.y);
	col = mix(col, lichen_col, moss_w * 0.76);

	// Worn pilgrimage trail gravel / weathered highland limestone-slate grit (harmonized with coastal basalt, ZERO rusty orange!)
	vec3 trail_tex = mix(texture(tex_trail, wpos.xz * 0.34).rgb, texture(tex_flagstone, wpos.xz * 0.30).rgb, 0.48);
	vec3 trail_col = trail_tex * mix(vec3(0.46, 0.45, 0.43), vec3(0.58, 0.56, 0.52), n_detail);
	float trail_w = smoothstep(0.18, 0.72, COLOR.b + (n_detail - 0.5) * 0.24) * smoothstep(0.42, 0.82, wnrm.y);
	col = mix(col, trail_col, trail_w * 0.74);

	// Ancient broken radial flagstone plaza & carved astronomical observatory compass (centered at x=19.0, z=12.6)
	vec2 rel_a = wpos.xz - vec2(19.0, 12.6);
	float r_a = length(rel_a);
	float ang_a = atan(rel_a.y, rel_a.x);
	float edge_break = (vnoise(vec2(ang_a * 4.6 + 1.3, r_a * 0.52)) - 0.5) * 0.48 + (n_macro - 0.5) * 0.36;
	vec3 flag_tex = texture(tex_flagstone, wpos.xz * 0.36).rgb;
	vec3 ruin_col = flag_tex * mix(vec3(0.40, 0.42, 0.44), vec3(0.55, 0.53, 0.49), n_macro);
	// Crisp radial flagstone masonry joints + dark weathered mortar crevices
	float ring_joint = 1.0 - smoothstep(0.012, 0.048, abs(fract(r_a * 0.58) - 0.5));
	float block_ring = floor(r_a * 0.58);
	float spoke_joint = pow(max(0.0, abs(cos(ang_a * (8.0 + mod(block_ring, 2.0) * 4.0) + block_ring * 0.4))), 42.0) * smoothstep(1.1, 1.7, r_a) * (1.0 - smoothstep(6.2, 6.7, r_a));
	float mortar = clamp(max(ring_joint * 0.65, spoke_joint * 0.62), 0.0, 1.0);
	ruin_col = mix(ruin_col, ruin_col * vec3(0.46, 0.49, 0.45), mortar * 0.85);
	// Creeping alpine moss inside outer broken flagstone seams
	float seam_moss = mortar * smoothstep(3.6, 6.4, r_a) * smoothstep(0.40, 0.78, n_detail);
	ruin_col = mix(ruin_col, lichen_col * 0.85, seam_moss * 0.72);

	float ruin_w = smoothstep(0.24, 0.74, COLOR.r + edge_break) * (1.0 - steep);
	col = mix(col, ruin_col, ruin_w * 0.92);

	// Recessed carved stone grooves + patinated antique bronze astronomical compass & lunar phase dots
	float d_r1 = abs(r_a - 2.30);
	float d_r2 = abs(r_a - 4.40);
	float d_r3 = abs(r_a - 6.15);
	float ring_bronze = max(1.0 - smoothstep(0.018, 0.068, d_r1), max(1.0 - smoothstep(0.018, 0.072, d_r2), 1.0 - smoothstep(0.024, 0.088, d_r3)));
	float ring_groove = max(1.0 - smoothstep(0.062, 0.135, d_r1), max(1.0 - smoothstep(0.065, 0.145, d_r2), 1.0 - smoothstep(0.080, 0.165, d_r3)));

	// 8 cardinal/ordinal star spokes (thin carved channels, NOT wide painted white bands!)
	float spoke_ang = abs(sin(ang_a * 4.0)) * r_a;
	float spoke_bronze = (1.0 - smoothstep(0.018, 0.058, spoke_ang)) * smoothstep(1.05, 1.45, r_a) * (1.0 - smoothstep(5.95, 6.22, r_a));
	float spoke_groove = (1.0 - smoothstep(0.052, 0.115, spoke_ang)) * smoothstep(1.0, 1.4, r_a) * (1.0 - smoothstep(6.0, 6.3, r_a));

	// Degree calibration ticks & 8 recessed lunar-phase medallions along the middle ring (r=4.40)
	float tick_ang = abs(sin(ang_a * 16.0)) * r_a;
	float ticks = (1.0 - smoothstep(0.014, 0.042, tick_ang)) * smoothstep(4.02, 4.14, r_a) * (1.0 - smoothstep(4.66, 4.78, r_a));
	float phase_ang = mod(ang_a + 3.14159265, 0.78539816) - 0.39269908;
	float phase_d = length(vec2(r_a - 4.40, phase_ang * 4.40));
	float moon_medallion = (1.0 - smoothstep(0.14, 0.21, phase_d)) * smoothstep(0.08, 0.14, phase_d);

	float groove_mask = clamp(max(ring_groove, spoke_groove) * ruin_w, 0.0, 1.0);
	col = mix(col, col * vec3(0.48, 0.49, 0.52), groove_mask * 0.72);

	float inlay_wear = smoothstep(0.16, 0.62, n_detail + 0.22);
	float inlay_mask = clamp(max(max(ring_bronze, spoke_bronze * 0.92), max(ticks * 0.78, moon_medallion * 0.95)) * inlay_wear * ruin_w, 0.0, 1.0);
	vec3 patinated_bronze = mix(vec3(0.54, 0.43, 0.24), vec3(0.72, 0.57, 0.32), n_detail);
	col = mix(col, patinated_bronze, inlay_mask * 0.90);

	// Weather & lower ocean spray modulation
	float eff_wet = clamp(max(wetness, spray_wet * 0.75), 0.0, 1.0);
	col = mix(col, col * vec3(0.66, 0.70, 0.77), eff_wet * 0.80);
	col = mix(col, vec3(0.84, 0.88, 0.93), snow_cover * clamp(0.48 + n_detail * 0.26, 0.14, 0.66) * smoothstep(0.35, 0.85, wnrm.y));

	float base_r = mix(0.86, 0.76, ruin_w);
	base_r = mix(base_r, 0.38, inlay_mask);
	base_r = mix(base_r, 0.93, moss_w * 0.65);
	base_r = mix(base_r, 0.90, trail_w * 0.5);
	float rain_r = mix(base_r, max(0.20, base_r * 0.40), eff_wet);
	ROUGHNESS = mix(rain_r, 0.84, snow_cover * 0.65);
	METALLIC = mix(0.04, 0.62, inlay_mask);
	SPECULAR = mix(0.36, 0.66, max(inlay_mask, eff_wet * 0.65));

	vec3 nx = texture(norm_rock, uv_x * 1.45).rgb;
	vec3 ny = texture(norm_rock, uv_y * 1.45).rgb;
	vec3 nz = texture(norm_rock, uv_z * 1.45).rgb;
	NORMAL_MAP = nx * tri.x + ny * tri.y + nz * tri.z;
	NORMAL_MAP_DEPTH = mix(0.62, 0.92, steep);
	ALBEDO = col;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var t_bas := MatKit.load_tex("basalt-coastal-albedo-v1.webp")
	var t_clf := MatKit.load_tex("a1-cliff-rugged-v8.jpg")
	if t_clf == null: t_clf = MatKit.load_tex("coastal-rock.png")
	var t_flg := MatKit.load_tex("flagstone.webp")
	if t_flg == null: t_flg = MatKit.load_tex("ashlar-v4.webp")
	var t_trl := MatKit.load_tex("path.jpg")
	if t_trl == null: t_trl = MatKit.load_tex("earth.webp")
	var t_mos := MatKit.load_tex("moss.jpg")
	var n_rck := MatKit.load_tex("rock-normal-v1.png")
	if t_bas: mat.set_shader_parameter("tex_basalt", t_bas)
	if t_clf: mat.set_shader_parameter("tex_cliff", t_clf)
	if t_flg: mat.set_shader_parameter("tex_flagstone", t_flg)
	if t_trl: mat.set_shader_parameter("tex_trail", t_trl)
	if t_mos: mat.set_shader_parameter("tex_moss", t_mos)
	if n_rck: mat.set_shader_parameter("norm_rock", n_rck)
	if exposed:
		MatKit._exposed_shaders.append(mat)
	return mat

# ==============================================================================
# 4. COVE + COASTAL TRAIL + SEA-CAVE FLOOR TERRAIN SHADER (Phase 4)
# ==============================================================================
## Vertex color contract:
## - COLOR.r = coastal trail dirt/stone steps (0..1)
## - COLOR.g = cove warm sand / gravel beach (0..1)
## - COLOR.b = damp water/tidepool/seepage wetness (0..1)
## - COLOR.a = interior cave shelter mask (1.0 = sheltered interior rock floor, immune to rain/snow!)
static func create_cove_cave_terrain_shader(exposed: bool = true) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_trail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D norm_rock : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(wnrm);
	vec3 tri = pow(an, vec3(4.0));
	tri /= max(0.0001, tri.x + tri.y + tri.z);

	vec2 uv_y = wpos.xz * 0.22;
	vec2 uv_x = vec2(wpos.z * 0.22, wpos.y * 0.26);
	vec2 uv_z = vec2(wpos.x * 0.22, wpos.y * 0.26);

	float n_macro = vnoise(wpos.xz * 0.18) * 0.60 + vnoise(wpos.xz * 0.45) * 0.40;
	float n_detail = vnoise(wpos.xz * 1.45) * 0.56 + vnoise(wpos.xz * 3.6) * 0.44;
	float steep = smoothstep(0.78, 0.38, wnrm.y);

	// 1) Coastal cliff rock & dry cave floor rock
	vec3 r_tri = texture(tex_rock, uv_x).rgb * tri.x + texture(tex_rock, uv_y).rgb * tri.y + texture(tex_rock, uv_z).rgb * tri.z;
	vec3 cliff_ext = r_tri * mix(vec3(0.68, 0.67, 0.61), vec3(0.82, 0.79, 0.72), n_macro);
	vec3 cave_floor = r_tri * mix(vec3(0.56, 0.54, 0.50), vec3(0.68, 0.64, 0.58), n_detail);

	// 2) Warm golden-ochre cove beach sand & pebbles (calibrated for ACES midday sun!)
	vec3 s_tex = mix(texture(tex_sand, uv_y * 0.85).rgb, texture(tex_sand, uv_y * 1.32 + vec2(0.37, 0.51)).rgb, 0.45);
	vec3 cove_sand = mix(vec3(0.41, 0.33, 0.22), vec3(0.54, 0.44, 0.30), n_macro) * mix(vec3(0.78), vec3(1.12), s_tex);

	// 3) Compacted warm earth & stone coastal path curving down from upper ridge
	vec3 t_tex = texture(tex_trail, uv_y * 1.15).rgb;
	vec3 trail_col = t_tex * mix(vec3(0.56, 0.47, 0.36), vec3(0.68, 0.58, 0.45), n_detail);

	// 4) Coastal bluff moss & grass patches on upper flat ledges
	vec3 m_tex = texture(tex_moss, uv_y * 1.1).rgb;
	vec3 bluff_moss = m_tex * mix(vec3(0.46, 0.60, 0.36), vec3(0.60, 0.72, 0.44), n_macro);

	float cave_mask = smoothstep(0.25, 0.75, COLOR.a);
	float sand_w = smoothstep(0.15, 0.78, COLOR.g + (n_detail - 0.5) * 0.22) * (1.0 - steep);
	float trail_w = smoothstep(0.20, 0.75, COLOR.r + (n_detail - 0.5) * 0.18) * (1.0 - steep);
	float top_grass = smoothstep(1.35, 2.8, wpos.y) * smoothstep(0.62, 0.88, wnrm.y) * (1.0 - trail_w) * (1.0 - cave_mask);

	vec3 col = mix(cliff_ext, cave_floor, cave_mask);
	col = mix(col, bluff_moss, top_grass * 0.72);
	col = mix(col, cove_sand, sand_w);
	col = mix(col, trail_col, trail_w);

	// Damp shoreline sand, tidepool basins & wet eastern spring seepage
	float damp_w = smoothstep(0.12, 0.82, COLOR.b + (n_detail - 0.5) * 0.14);
	col = mix(col, col * vec3(0.56, 0.59, 0.58), damp_w * 0.82);

	// Weather affects ONLY exterior areas (sheltered cave chambers stay dry!)
	float ext_exposure = 1.0 - cave_mask;
	float eff_wet = wetness * ext_exposure;
	float eff_snow = snow_cover * ext_exposure * smoothstep(0.40, 0.82, wnrm.y);
	col = mix(col, col * vec3(0.66, 0.70, 0.75), eff_wet * 0.80);
	col = mix(col, vec3(0.84, 0.88, 0.92), eff_snow * clamp(0.45 + n_detail * 0.25, 0.14, 0.60));

	float base_r = mix(0.88, 0.92, sand_w);
	base_r = mix(base_r, 0.26, damp_w);
	float rain_r = mix(base_r, max(0.20, base_r * 0.42), eff_wet);
	ROUGHNESS = mix(rain_r, 0.84, eff_snow * 0.65);
	METALLIC = 0.03;
	SPECULAR = mix(0.28, 0.54, max(damp_w, eff_wet));

	vec3 nx = texture(norm_rock, uv_x * 1.35).rgb;
	vec3 ny = texture(norm_rock, uv_y * 1.35).rgb;
	vec3 nz = texture(norm_rock, uv_z * 1.35).rgb;
	NORMAL_MAP = nx * tri.x + ny * tri.y + nz * tri.z;
	NORMAL_MAP_DEPTH = mix(0.54, 0.20, sand_w * (1.0 - steep));
	ALBEDO = col;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var t_rck := MatKit.load_tex("a1-cliff-organic-v7.png")
	if t_rck == null: t_rck = MatKit.load_tex("coastal-rock.png")
	var t_snd := MatKit.load_tex("earth.webp")
	if t_snd == null: t_snd = MatKit.load_tex("limestone-v3.webp")
	var t_trl := MatKit.load_tex("path.jpg")
	if t_trl == null: t_trl = MatKit.load_tex("earth.webp")
	var t_mos := MatKit.load_tex("moss.jpg")
	var n_rck := MatKit.load_tex("rock-normal-v1.png")
	if t_rck: mat.set_shader_parameter("tex_rock", t_rck)
	if t_snd: mat.set_shader_parameter("tex_sand", t_snd)
	if t_trl: mat.set_shader_parameter("tex_trail", t_trl)
	if t_mos: mat.set_shader_parameter("tex_moss", t_mos)
	if n_rck: mat.set_shader_parameter("norm_rock", n_rck)
	if exposed:
		MatKit._exposed_shaders.append(mat)
	return mat

# ==============================================================================
# 5. CONTINUOUS OCEAN MESH BUILDER WITH DEPTH & ROCK-FOAM BAKING
# ==============================================================================
static func build_coastal_ocean_mesh(
	parent: Node3D,
	node_name: String,
	x_min: float,
	x_max: float,
	z_min: float,
	z_max: float,
	nx: int,
	nz: int,
	water_y: float,
	seabed_fn: Callable,
	foam_sources: Array, # Array of Vector3(x, z, radius)
	calm_fn: Callable,
	mat: Material
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	var cols: Array = []
	for iz in range(nz + 1):
		var vz := lerpf(z_min, z_max, float(iz) / float(nz))
		var p_row: Array[Vector3] = []
		var c_row: Array[Color] = []
		for ix in range(nx + 1):
			var vx := lerpf(x_min, x_max, float(ix) / float(nx))
			var bed_y := float(seabed_fn.call(vx, vz))
			var depth_m := maxf(0.0, water_y - bed_y)
			var norm_depth := clampf(depth_m / 3.4, 0.0, 1.0)
			var rock_foam := 0.0
			for fs in foam_sources:
				var fv: Vector3 = fs
				var dist := Vector2(vx - fv.x, vz - fv.y).length()
				if dist < fv.z * 1.42:
					rock_foam = maxf(rock_foam, 1.0 - smoothstep(fv.z * 0.34, fv.z * 1.36, dist))
			var calm_v := float(calm_fn.call(vx, vz)) if calm_fn.is_valid() else 0.0
			p_row.append(Vector3(vx, water_y, vz))
			c_row.append(Color(norm_depth, clampf(rock_foam, 0.0, 1.0), clampf(calm_v, 0.0, 1.0), 1.0))
		pts.append(p_row)
		cols.append(c_row)

	for iz in range(nz):
		for ix in range(nx):
			var a: Vector3 = pts[iz][ix]
			var b: Vector3 = pts[iz][ix + 1]
			var c: Vector3 = pts[iz + 1][ix + 1]
			var d: Vector3 = pts[iz + 1][ix]
			var ca: Color = cols[iz][ix]
			var cb: Color = cols[iz][ix + 1]
			var cc: Color = cols[iz + 1][ix + 1]
			var cd: Color = cols[iz + 1][ix]
			# Skip quads completely inland where all 4 corners have zero depth
			if ca.r <= 0.0001 and cb.r <= 0.0001 and cc.r <= 0.0001 and cd.r <= 0.0001:
				continue
			st.set_normal(Vector3.UP); st.set_color(ca); st.set_uv(Vector2(a.x * 0.1, a.z * 0.1)); st.add_vertex(a)
			st.set_normal(Vector3.UP); st.set_color(cb); st.set_uv(Vector2(b.x * 0.1, b.z * 0.1)); st.add_vertex(b)
			st.set_normal(Vector3.UP); st.set_color(cc); st.set_uv(Vector2(c.x * 0.1, c.z * 0.1)); st.add_vertex(c)
			st.set_normal(Vector3.UP); st.set_color(ca); st.set_uv(Vector2(a.x * 0.1, a.z * 0.1)); st.add_vertex(a)
			st.set_normal(Vector3.UP); st.set_color(cc); st.set_uv(Vector2(c.x * 0.1, c.z * 0.1)); st.add_vertex(c)
			st.set_normal(Vector3.UP); st.set_color(cd); st.set_uv(Vector2(d.x * 0.1, d.z * 0.1)); st.add_vertex(d)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# ==============================================================================
# 6. SHARED LAYERED ROCK OUTCROP & MULTIMESH MATERIAL HELPERS
# ==============================================================================
static func make_multimesh_rock_mat(tex_name: String, tint: Color, roughness: float = 0.86, uv_scale: float = 0.45, exposed: bool = true) -> StandardMaterial3D:
	var mat := MatKit.make_textured_mat(tex_name, tint, roughness, "rock", Vector3(uv_scale, uv_scale, uv_scale), true, exposed)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat

static func make_multimesh_wood_mat(tint: Color, exposed: bool = true) -> StandardMaterial3D:
	var mat := MatKit.make_wood_mat(tint, exposed)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat

static func append_rock_cluster_mm(
	env_kit: EnvKit,
	mm_keys: Array[String],
	center: Vector3,
	base_scale: Vector3,
	yaw: float,
	seed_v: float,
	sub_count: int = 3,
	color_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
) -> void:
	if mm_keys.is_empty():
		return
	var k0: String = mm_keys[posmod(int(absf(seed_v) * 7.0), mm_keys.size())]
	var b0 := Basis.from_euler(Vector3(sin(seed_v) * 0.08, yaw, cos(seed_v * 1.3) * 0.08)).scaled_local(base_scale)
	env_kit.append_multimesh(k0, Transform3D(b0, center), color_tint)
	for i in range(1, sub_count):
		var a := yaw + float(i) * (TAU / float(max(2, sub_count - 1))) + sin(seed_v + float(i) * 1.9) * 0.45
		var dist_f := 0.42 + fmod(absf(seed_v * 0.73 + float(i) * 0.37), 0.32)
		var off := Vector3(cos(a) * base_scale.x * dist_f, -base_scale.y * (0.14 + float(i % 2) * 0.10), sin(a) * base_scale.z * dist_f)
		var sc_f := lerpf(0.68, 0.42, float(i) / float(max(2, sub_count)))
		var sub_sc := Vector3(base_scale.x * sc_f * (0.85 + fmod(float(i) * 0.31, 0.35)), base_scale.y * sc_f * (0.72 + fmod(float(i) * 0.27, 0.38)), base_scale.z * sc_f * (0.88 + fmod(float(i) * 0.19, 0.28)))
		var ki: String = mm_keys[posmod(int(absf(seed_v) * 5.0) + i, mm_keys.size())]
		var bi := Basis.from_euler(Vector3(sin(a) * 0.14, a + float(i) * 0.7, cos(a) * 0.12)).scaled_local(sub_sc)
		var tint_i := color_tint.darkened(0.04 * float(i % 2)) if i % 2 == 1 else color_tint.lightened(0.04)
		env_kit.append_multimesh(ki, Transform3D(bi, center + off), tint_i)

static func add_oriented_cyl(parent: Node3D, a: Vector3, b: Vector3, r_bot: float, r_top: float, mat: Material, segs: int = 7, cast_sh: bool = true, node_name: String = "") -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	if length < 0.02:
		return null
	var y_ax := d / length
	var ref := Vector3.UP if absf(y_ax.y) < 0.94 else Vector3.FORWARD
	var x_ax := ref.cross(y_ax).normalized()
	var z_ax := x_ax.cross(y_ax).normalized()
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var cm := CylinderMesh.new()
	cm.bottom_radius = r_bot; cm.top_radius = r_top; cm.height = length; cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(x_ax, y_ax, z_ax), (a + b) * 0.5)
	parent.add_child(mi)
	return mi
