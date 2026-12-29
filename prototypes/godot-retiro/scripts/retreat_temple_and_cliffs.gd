@tool
class_name RetreatTempleAndCliffs
extends RefCounted

# ==============================================================================
# SEGUNDA AUDITORÍA VISUAL DEL RETIRO DEL DRAGÓN (FASES 1–5)
# - Fase 1: Macizo volcánico continuo bajo A5 (eliminando el bloque negro
#           flotante TemplePlinthCliff), cimentación de mampostería escalonada
#           con contrafuertes funcionales y hombros rocosos estratificados.
# - Fase 2: Arquitectura monumental del Templo de Bahamut A5: cubierta en
#           hiladas de pizarra/piedra con cumbrera, aleros y vigas en grupo
#           cutaway independiente (TempleRoofCutawayGroup), 4 columnas con
#           basas, fustes y capiteles tallados, frontón pétreo con emblema
#           esculpido del Dragón de Platino y muro trasero con hornacina.
# - Fase 3: Interior sagrado A5: pavimento ceremonial con eje y cenefa,
#           pedestal escalonado monumental para Bahamut, mesa de ofrendas,
#           braseros esculpidos con luz cálida y motas ambientales discretas.
# - Fase 4: Geología de acantilados facetados, sustitución de pilares cónicos
#           y suavizado costero Z1/Z2.
# - Fase 5: Jardines en terrazas Z7, bosquete orgánico y arbolado costero.
# ==============================================================================

const Structure = preload("res://scripts/retreat_structure.gd")
const SceneEnhancer = preload("res://scripts/retreat_scene_enhancer.gd")
const UpperArch = preload("res://scripts/retreat_upper_architecture.gd")

# ------------------------------------------------------------------------------
# UTILIDADES GEOMÉTRICAS Y MATERIALES UNIFICADOS
# ------------------------------------------------------------------------------
static func _box(parent: Node3D, box_name: String, pos: Vector3, sz: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, cyl_name: String, pos: Vector3, r_top: float, r_bot: float, height: float, mat: Material, segs: int = 16, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cyl_name
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _emit_quad_vcol(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
	st.set_color(c0); st.set_uv(Vector2(p0.x * 0.14, p0.y * 0.14)); st.add_vertex(p0)
	st.set_color(c1); st.set_uv(Vector2(p1.x * 0.14, p1.y * 0.14)); st.add_vertex(p1)
	st.set_color(c2); st.set_uv(Vector2(p2.x * 0.14, p2.y * 0.14)); st.add_vertex(p2)
	st.set_color(c0); st.set_uv(Vector2(p0.x * 0.14, p0.y * 0.14)); st.add_vertex(p0)
	st.set_color(c2); st.set_uv(Vector2(p2.x * 0.14, p2.y * 0.14)); st.add_vertex(p2)
	st.set_color(c3); st.set_uv(Vector2(p3.x * 0.14, p3.y * 0.14)); st.add_vertex(p3)

static func _hash2(ix: int, iz: int) -> float:
	var h := (ix * 374761393 + iz * 668265263) ^ 1274126177
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xFFFF) / 65535.0

static func _vnoise2(x: float, z: float) -> float:
	var ix := int(floorf(x))
	var iz := int(floorf(z))
	var fx := x - float(ix)
	var fz := z - float(iz)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	return lerpf(
		lerpf(_hash2(ix, iz), _hash2(ix + 1, iz), ux),
		lerpf(_hash2(ix, iz + 1), _hash2(ix + 1, iz + 1), ux),
		uz
	)

static func _fbm2(x: float, z: float) -> float:
	return (
		0.56 * _vnoise2(x, z)
		+ 0.28 * _vnoise2(x * 2.09 + 11.3, z * 2.05 - 6.7)
		+ 0.16 * _vnoise2(x * 4.21 - 4.9, z * 4.17 + 15.2)
	)

# ==============================================================================
# HD-2D PBR SHADER CACHE & MATERIAL FACTORIES (Templo de Bahamut A5)
# - Anti-tiling dual-scale triplanar + desgaste mineral + roughness PBR variable
# - Cubierta de pizarra azulada procedural por teja sin efecto rejilla negra
# - Macizo volcánico estratificado con musgo en repisas y banda húmeda
# - Tapiz tejido azul zafiro con cenefa bordada en hilo de oro
# - Llamas animadas multicapa HDR, brasas vivas pulsantes y haces volumétricos
# ==============================================================================
static var _sh_temple_stone: Shader = null
static var _sh_temple_stone_2s: Shader = null
static var _sh_temple_slate: Shader = null
static var _sh_temple_cliff: Shader = null
static var _sh_temple_tapestry: Shader = null
static var _sh_temple_flame: Shader = null
static var _sh_temple_ember: Shader = null
static var _sh_temple_godray: Shader = null
static var _sculpted_flame_mesh: ArrayMesh = null
static var _temple_weather_mats: Array[ShaderMaterial] = []

static func set_temple_materials_wetness(wet: float) -> void:
	var w := clampf(wet, 0.0, 1.0)
	var alive: Array[ShaderMaterial] = []
	for sm in _temple_weather_mats:
		if is_instance_valid(sm):
			sm.set_shader_parameter("wetness", w)
			alive.append(sm)
	_temple_weather_mats = alive

static func _register_weather_shader_mat(sm: ShaderMaterial) -> void:
	if _temple_weather_mats.size() > 64:
		_temple_weather_mats = _temple_weather_mats.filter(func(m): return is_instance_valid(m))
	_temple_weather_mats.append(sm)

static func _get_temple_stone_shader(twosided: bool = false) -> Shader:
	if twosided and _sh_temple_stone_2s != null:
		return _sh_temple_stone_2s
	if not twosided and _sh_temple_stone != null:
		return _sh_temple_stone
	var cull_mode := "cull_disabled" if twosided else "cull_back"
	var sh := Shader.new()
	sh.code = ("shader_type spatial;\nrender_mode %s, specular_schlick_ggx;\n" % cull_mode) + """
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = true;
uniform bool has_detail_tex = false;
uniform bool has_normal_tex = true;
uniform bool use_vertex_color = false;
uniform bool vertex_color_is_srgb = false;

uniform vec4 base_tint : source_color = vec4(0.80, 0.77, 0.70, 1.0);
uniform vec4 warm_tint : source_color = vec4(0.88, 0.82, 0.72, 1.0);
uniform vec4 cool_tint : source_color = vec4(0.64, 0.68, 0.72, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.28, 0.38, 0.22, 1.0);
uniform float uv_scale = 0.34;
uniform float detail_scale = 0.13;
uniform float roughness_min = 0.48;
uniform float roughness_max = 0.90;
uniform float metallic_val = 0.02;
uniform float specular_val = 0.36;
uniform float normal_strength = 0.62;
uniform float base_ground_y = 27.0;
uniform float ground_ao_height = 0.85;
uniform float ground_ao_strength = 0.26;
uniform float moss_amount = 0.14;
uniform float macro_contrast = 0.16;
uniform float paving_polish = 0.0;
uniform float wetness = 0.0;

varying vec3 v_wpos;
varying vec3 v_wnorm;
varying vec3 v_vcol;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

// Fast dominant-axis triplanar (1 tap on 95% of architectural faces, 3-axis blend only on bevels)
vec3 sample_fast_triplanar(sampler2D tex, vec3 wp, vec3 b, float sc) {
	if (b.y > 0.90) {
		return texture(tex, wp.xz * sc).rgb;
	} else if (b.x > 0.90) {
		return texture(tex, wp.zy * sc).rgb;
	} else if (b.z > 0.90) {
		return texture(tex, wp.xy * sc).rgb;
	}
	return texture(tex, wp.zy * sc).rgb * b.x
		+ texture(tex, wp.xz * sc).rgb * b.y
		+ texture(tex, wp.xy * sc).rgb * b.z;
}

vec2 dominant_uv(vec3 wp, vec3 b) {
	if (b.y >= b.x && b.y >= b.z) return wp.xz;
	if (b.x >= b.z) return wp.zy;
	return wp.xy;
}

vec3 triplanar_normal_ws_fast(sampler2D ntex, vec3 wp, vec3 wn, vec3 b, float sc, float strength) {
	if (b.y >= b.x && b.y >= b.z) {
		vec2 ny = texture(ntex, wp.xz * sc).rg * 2.0 - 1.0;
		return normalize(wn + vec3(ny.x, 0.0, ny.y * sign(wn.y)) * strength);
	} else if (b.x >= b.z) {
		vec2 nx = texture(ntex, wp.zy * sc).rg * 2.0 - 1.0;
		return normalize(wn + vec3(0.0, nx.y, nx.x * sign(wn.x)) * strength);
	}
	vec2 nz = texture(ntex, wp.xy * sc).rg * 2.0 - 1.0;
	return normalize(wn + vec3(nz.x * sign(wn.z), nz.y, 0.0) * strength);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (use_vertex_color) {
		vec3 vc = COLOR.rgb;
		if (vertex_color_is_srgb) {
			vc = mix(vc / 12.92, pow((vc + 0.055) / 1.055, vec3(2.4)), step(0.04045, vc));
		}
		v_vcol = vc;
	} else {
		v_vcol = vec3(1.0);
	}
}

void fragment() {
	vec3 wn = normalize(v_wnorm);
	if (!FRONT_FACING) {
		wn = -wn;
	}
	vec3 wp = v_wpos;
	vec3 b = pow(abs(wn), vec3(4.0));
	b /= max(0.0001, b.x + b.y + b.z);

	// 1. Fast dual-scale anti-tiling albedo (2 texture taps + 1 noise octave)
	vec3 tex_fine = has_albedo_tex ? sample_fast_triplanar(albedo_tex, wp, b, uv_scale) : vec3(0.82);
	vec2 dom_uv = dominant_uv(wp, b);
	mat2 rot_m = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	vec2 macro_uv = rot_m * (dom_uv * detail_scale) + vec2(0.31, 0.17);
	vec3 tex_macro = has_detail_tex
		? texture(detail_tex, macro_uv).rgb
		: (has_albedo_tex ? texture(albedo_tex, macro_uv).rgb : vec3(0.82));
	float macro_n = vnoise(wp.xz * 0.21 + vec2(wp.y * 0.16, -wp.y * 0.11));
	float grime_n = clamp(tex_macro.r * 1.15 - 0.08, 0.0, 1.0);
	vec3 stone_tex = mix(tex_fine, tex_macro, 0.26 + 0.22 * macro_n);

	// 2. Macro mineral tonal shift (warm ochre-limestone vs cool slate-mineral veins)
	vec3 mineral_tint = mix(cool_tint.rgb, warm_tint.rgb, smoothstep(0.24, 0.78, macro_n));
	vec3 col = stone_tex * mix(base_tint.rgb, base_tint.rgb * mineral_tint * 1.24, 0.46) * v_vcol;
	col *= mix(1.0 - macro_contrast, 1.0 + macro_contrast * 0.72, macro_n * 0.65 + grime_n * 0.35);

	// 3. Grounding moisture & crevice darkening near architectural base_ground_y
	float h_above = wp.y - base_ground_y;
	if (ground_ao_strength > 0.001) {
		float base_band = (1.0 - smoothstep(-0.08, ground_ao_height, h_above)) * smoothstep(-0.55, -0.02, h_above);
		float wall_mask = 1.0 - smoothstep(0.65, 0.92, abs(wn.y));
		float ao_w = base_band * mix(0.35, 1.0, wall_mask) * (0.72 + 0.28 * grime_n);
		col *= (1.0 - ao_w * ground_ao_strength);
	}

	// 4. Subtle coastal lichen/moss on upward-facing exterior ledges
	float moss_w = 0.0;
	if (moss_amount > 0.001) {
		float up_face = smoothstep(0.58, 0.92, wn.y);
		float m_patch = smoothstep(0.50, 0.78, vnoise(wp.xz * 0.52 + vec2(3.7, -8.2)) * 0.70 + grime_n * 0.30);
		moss_w = up_face * m_patch * moss_amount;
		col = mix(col, moss_tint.rgb * (0.78 + 0.34 * grime_n), moss_w);
	}

	// 5. Variable PBR roughness: worn sunlit/walked limestone catches warm brazier light softly
	float lum = dot(stone_tex, vec3(0.299, 0.587, 0.114));
	float rough = mix(roughness_max, roughness_min, smoothstep(0.24, 0.80, lum) * 0.72 + (1.0 - grime_n) * 0.28);
	if (paving_polish > 0.01) {
		float d_center = length((wp.xz - vec2(41.8, 69.5)) * vec2(0.14, 0.19));
		float wear_zone = (1.0 - smoothstep(0.25, 1.35, d_center)) * smoothstep(0.75, 0.95, wn.y);
		rough = mix(rough, max(0.38, roughness_min - 0.10), wear_zone * paving_polish);
		float perim = smoothstep(4.8, 7.0, abs(wp.x - 40.5)) + smoothstep(4.5, 6.2, abs(wp.z - 69.5));
		col *= mix(1.0, 0.86, clamp(perim, 0.0, 1.0) * 0.55);
	}
	rough = mix(rough, 0.93, moss_w);

	if (wetness > 0.01) {
		float exposed = smoothstep(0.20, 0.85, wn.y) * 0.65 + 0.35;
		float w_eff = wetness * exposed;
		col *= mix(vec3(1.0), vec3(0.74, 0.78, 0.82), w_eff);
		rough = mix(rough, max(0.24, rough * 0.46), w_eff);
	}

	// 6. Fast 1-tap dominant-axis world-space normal (zero tangent artifacts)
	if (has_normal_tex && normal_strength > 0.01) {
		vec3 wn_f = triplanar_normal_ws_fast(normal_tex, wp, wn, b, uv_scale * 1.05, normal_strength);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn_f, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.24, 0.96);
	METALLIC = metallic_val * (1.0 - moss_w);
	SPECULAR = mix(specular_val, 0.54, wetness * 0.65) * (1.0 - moss_w * 0.55);
}
"""
	if twosided:
		_sh_temple_stone_2s = sh
	else:
		_sh_temple_stone = sh
	return sh

static func _get_temple_slate_shader() -> Shader:
	if _sh_temple_slate != null:
		return _sh_temple_slate
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = true;
uniform bool has_normal_tex = true;
uniform vec4 slate_a : source_color = vec4(0.24, 0.30, 0.36, 1.0);
uniform vec4 slate_b : source_color = vec4(0.32, 0.38, 0.43, 1.0);
uniform vec4 slate_warm : source_color = vec4(0.35, 0.34, 0.31, 1.0);
uniform vec4 lichen_col : source_color = vec4(0.34, 0.43, 0.26, 1.0);
uniform float tile_w = 0.58;
uniform float tile_d = 0.72;
uniform float wetness = 0.0;

varying vec3 v_wpos;
varying vec3 v_wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wp = v_wpos;
	vec3 wn = normalize(v_wnorm);

	// Staggered interlocking stone-slate shingle grid in world XZ
	float row_idx = floor(wp.z / tile_d);
	float row_stagger = mod(row_idx, 2.0) * 0.5;
	vec2 grid_uv = vec2(wp.x / tile_w + row_stagger, wp.z / tile_d);
	vec2 cell = floor(grid_uv);
	vec2 f = fract(grid_uv);

	float h1 = hash21(cell);
	float h2 = hash21(cell + vec2(17.3, 41.9));
	float h3 = hash21(cell * 1.37 + vec2(5.1, 9.2));

	// Per-slate color variation (Atlantic blue-grey slate + subtle mineral iron-ochre tiles)
	vec3 base_tile = mix(slate_a.rgb, slate_b.rgb, h1);
	base_tile = mix(base_tile, slate_warm.rgb, smoothstep(0.68, 0.96, h2) * 0.55);

	// Stone grain texture sampled with per-tile offset to kill all tiling!
	vec3 grain = has_albedo_tex
		? texture(albedo_tex, wp.xz * 0.36 + vec2(h1 * 3.7, h2 * 2.9)).rgb
		: vec3(0.75);
	vec3 col = base_tile * mix(vec3(0.78), grain * 1.48, 0.62);

	// Subtle crisp mortar/seam darkening and overlapping lower lip shadow
	float seam_x = smoothstep(0.0, 0.06, f.x) * smoothstep(1.0, 0.94, f.x);
	float lip_shadow = smoothstep(0.0, 0.14, f.y);
	float top_bevel = smoothstep(0.84, 1.0, f.y) * 0.10;
	col *= mix(0.66, 1.0, seam_x) * mix(0.70, 1.0, lip_shadow);
	col += vec3(0.06, 0.07, 0.08) * top_bevel;

	// Weathering gradient: subtle salt/moss near the lower eaves (distance from ridge z=69.5)
	float eave_dist = clamp(abs(wp.z - 69.5) / 8.5, 0.0, 1.0);
	float moss_n = vnoise(wp.xz * 0.72 + vec2(4.2, -2.1)) * 0.6 + vnoise(wp.xz * 1.9) * 0.4;
	float moss_m = smoothstep(0.56, 0.80, moss_n) * (0.25 + 0.75 * eave_dist) * (1.0 - seam_x * 0.38);
	col = mix(col, lichen_col.rgb * (0.80 + 0.30 * h3), moss_m * 0.52);

	// Per-tile slight normal tilt + stone relief so sunlight/moonlight dances across individual slates!
	vec3 tilt_n = normalize(wn + vec3((h1 - 0.5) * 0.14, 0.0, (h2 - 0.5) * 0.14 - (1.0 - lip_shadow) * 0.25));
	if (has_normal_tex) {
		vec2 nxy = texture(normal_tex, wp.xz * 0.52 + vec2(h2, h1)).rg * 2.0 - 1.0;
		tilt_n = normalize(tilt_n + vec3(nxy.x, 0.0, nxy.y) * 0.42);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt_n, 0.0)).xyz);

	float rough = mix(0.54, 0.78, h3 * 0.65 + (1.0 - seam_x) * 0.35);
	rough = mix(rough, 0.92, moss_m * 0.65);
	if (wetness > 0.01) {
		col *= mix(vec3(1.0), vec3(0.72, 0.78, 0.85), wetness);
		rough = mix(rough, 0.26, wetness * 0.85);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.04;
	SPECULAR = mix(0.32, 0.58, wetness);
}
"""
	_sh_temple_slate = sh
	return sh

static func _get_temple_cliff_shader() -> Shader:
	if _sh_temple_cliff != null:
		return _sh_temple_cliff
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = true;
uniform bool has_normal_tex = true;
uniform float uv_scale = 0.15;
uniform float roughness_base = 0.86;
uniform float normal_strength = 0.88;
uniform float wetness = 0.0;

varying vec3 v_wpos;
varying vec3 v_wnorm;
varying vec3 v_vcol;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	return 0.58 * vnoise(p) + 0.28 * vnoise(p * 2.11 + vec2(5.2, -3.1)) + 0.14 * vnoise(p * 4.29 - vec2(2.7, 8.4));
}

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 b = pow(abs(wn), vec3(3.6));
	b /= max(0.0001, b.x + b.y + b.z);
	vec3 cx = texture(tex, wp.zy * sc).rgb;
	vec3 cy = texture(tex, wp.xz * sc).rgb;
	vec3 cz = texture(tex, wp.xy * sc).rgb;
	return cx * b.x + cy * b.y + cz * b.z;
}

vec3 triplanar_normal_ws(sampler2D ntex, vec3 wp, vec3 wn, vec3 b, float sc, float strength) {
	if (b.y >= b.x && b.y >= b.z) {
		vec2 ny = texture(ntex, wp.xz * sc).rg * 2.0 - 1.0;
		return normalize(wn + vec3(ny.x, 0.0, ny.y * sign(wn.y)) * strength);
	} else if (b.x >= b.z) {
		vec2 nx = texture(ntex, wp.zy * sc).rg * 2.0 - 1.0;
		return normalize(wn + vec3(0.0, nx.y, nx.x * sign(wn.x)) * strength);
	}
	vec2 nz = texture(ntex, wp.xy * sc).rg * 2.0 - 1.0;
	return normalize(wn + vec3(nz.x * sign(wn.z), nz.y, 0.0) * strength);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 vc = COLOR.rgb;
	vc = mix(vc / 12.92, pow((vc + 0.055) / 1.055, vec3(2.4)), step(0.04045, vc));
	v_vcol = vc;
}

void fragment() {
	vec3 wp = v_wpos;
	vec3 wn = normalize(v_wnorm);
	// Fix inward-wound procedural cliff faces so vertical walls receive sunlight, moonlight and firelight!
	if (!FRONT_FACING) {
		wn = -wn;
	}

	vec3 b = pow(abs(wn), vec3(3.6));
	b /= max(0.0001, b.x + b.y + b.z);
	vec3 rock = vec3(0.60);
	if (has_albedo_tex) {
		if (b.y > 0.88) {
			rock = texture(albedo_tex, wp.xz * uv_scale).rgb;
		} else if (b.x > 0.88) {
			rock = texture(albedo_tex, wp.zy * uv_scale).rgb;
		} else if (b.z > 0.88) {
			rock = texture(albedo_tex, wp.xy * uv_scale).rgb;
		} else {
			rock = texture(albedo_tex, wp.zy * uv_scale).rgb * b.x
				 + texture(albedo_tex, wp.xz * uv_scale).rgb * b.y
				 + texture(albedo_tex, wp.xy * uv_scale).rgb * b.z;
		}
	}

	// World-space geological strata bands following the 6 deg coastal dip (lightweight 1-octave noise)
	float macro_n = vnoise(wp.xz * 0.17 + vec2(wp.y * 0.12));
	float strata_coord = (wp.y + (wp.x - 40.5) * 0.10) * 1.15 + macro_n * 1.85;
	float strata_sharp = smoothstep(0.15, 0.85, 0.5 + 0.5 * sin(strata_coord * 2.4));

	vec3 col = rock * v_vcol * mix(vec3(0.92, 0.96, 1.00), vec3(1.22, 1.17, 1.08), strata_sharp * 0.65 + macro_n * 0.35);

	// Natural coastal moss & heather tint on sun-catching rock shelves (muted Mediterranean olive, never neon)
	float ledge_up = smoothstep(0.62, 0.92, wn.y) * smoothstep(6.0, 12.0, wp.y);
	float moss_p = smoothstep(0.50, 0.78, vnoise(wp.xz * 0.38 + vec2(1.9, -4.3)) * 0.70 + rock.r * 0.30);
	float moss_w = ledge_up * moss_p * 0.34;
	col = mix(col, vec3(0.28, 0.35, 0.23) * (0.82 + 0.32 * strata_sharp), moss_w);

	// Tidal spray wet-rock zone near sea level (y < 3.6m)
	float sea_wet = (1.0 - smoothstep(0.6, 3.8, wp.y));
	float eff_wet = clamp(max(sea_wet * 0.85, wetness * 0.80), 0.0, 1.0);
	col *= mix(vec3(1.0), vec3(0.64, 0.70, 0.76), eff_wet);

	float rough = mix(roughness_base + 0.06, roughness_base - 0.16, strata_sharp * 0.55);
	rough = mix(rough, 0.93, moss_w);
	rough = mix(rough, 0.32, eff_wet);

	if (has_normal_tex) {
		vec3 wn_f = triplanar_normal_ws(normal_tex, wp, wn, b, uv_scale * 1.30, normal_strength);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn_f, 0.0)).xyz);
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.26, 0.96);
	METALLIC = 0.02;
	SPECULAR = mix(0.28, 0.52, eff_wet) * (1.0 - moss_w * 0.5);
}
"""
	_sh_temple_cliff = sh
	return sh

static func _get_temple_tapestry_shader() -> Shader:
	if _sh_temple_tapestry != null:
		return _sh_temple_tapestry
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D weave_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_weave_tex = true;
uniform vec4 cloth_deep : source_color = vec4(0.11, 0.23, 0.40, 1.0);
uniform vec4 cloth_mid : source_color = vec4(0.17, 0.34, 0.55, 1.0);
uniform vec4 gold_thread : source_color = vec4(0.84, 0.69, 0.36, 1.0);
uniform vec4 platinum_thread : source_color = vec4(0.78, 0.83, 0.89, 1.0);
uniform vec2 runner_center_xz = vec2(44.65, 69.50);
uniform vec2 runner_half_xz = vec2(2.68, 0.95);

varying vec3 v_wpos;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 local = (v_wpos.xz - runner_center_xz) / max(runner_half_xz, vec2(0.01));
	vec2 al = abs(local);

	// Fine woven linen fabric grain + subtle micro-thread pattern
	vec3 weave = has_weave_tex ? texture(weave_tex, v_wpos.xz * 1.85).rgb : vec3(0.85);
	float thread = 0.92 + 0.08 * sin(v_wpos.x * 58.0) * cos(v_wpos.z * 58.0);

	// Base sapphire cloth with subtle pilgrim footpath darkening down the middle
	float wear = (1.0 - smoothstep(0.0, 0.62, al.y)) * 0.18;
	vec3 base_c = mix(cloth_mid.rgb, cloth_deep.rgb, smoothstep(0.15, 0.95, al.y) * 0.65 + wear);
	base_c *= mix(vec3(0.82), weave * 1.24, 0.55) * thread;

	// Intricate double antique-gold ceremonial border
	float outer_b = step(0.84, al.y) * (1.0 - step(0.93, al.y)) + step(0.92, al.x) * (1.0 - step(0.96, al.x));
	float inner_b = step(0.71, al.y) * (1.0 - step(0.75, al.y)) * (1.0 - step(0.92, al.x));
	float end_b = step(0.85, al.x) * (1.0 - step(0.88, al.x)) * (1.0 - step(0.84, al.y));

	// Sacred Bahamut diamond/scale lattice embroidered along the centerline
	vec2 p_rep = vec2(fract(v_wpos.x * 1.15) - 0.5, local.y * 1.45);
	float diamond_d = abs(p_rep.x) + abs(p_rep.y);
	float diamond_line = (1.0 - smoothstep(0.025, 0.055, abs(diamond_d - 0.42))) * (1.0 - step(0.84, al.x));
	float inner_star = (1.0 - smoothstep(0.0, 0.08, diamond_d)) * (1.0 - step(0.84, al.x));

	float gold_mask = clamp(outer_b + inner_b + end_b + diamond_line * 0.85, 0.0, 1.0);
	float plat_mask = clamp(inner_star * 0.85, 0.0, 1.0);

	vec3 col = mix(base_c, gold_thread.rgb * (0.86 + 0.24 * weave.r), gold_mask);
	col = mix(col, platinum_thread.rgb, plat_mask);

	// Soft edge grounding shadow
	float edge_ao = smoothstep(0.94, 1.0, max(al.x, al.y));
	col *= mix(1.0, 0.68, edge_ao);

	ALBEDO = col;
	ROUGHNESS = mix(0.89, 0.44, max(gold_mask, plat_mask));
	METALLIC = mix(0.0, 0.42, max(gold_mask, plat_mask));
	SPECULAR = mix(0.18, 0.48, max(gold_mask, plat_mask));
}
"""
	_sh_temple_tapestry = sh
	return sh

static func _get_temple_flame_shader() -> Shader:
	if _sh_temple_flame != null:
		return _sh_temple_flame
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 core_color : source_color = vec3(2.8, 2.35, 1.45);
uniform vec3 mid_color : source_color = vec3(2.35, 1.12, 0.24);
uniform vec3 tip_color : source_color = vec3(1.55, 0.34, 0.05);
uniform float intensity = 1.0;

varying float v_seed;
varying float v_h;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_seed = origin.x * 1.37 + origin.z * 2.13 + origin.y * 0.73;
	// UV.y = 0 at base of flame, 1 at flame tip
	v_h = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = TIME * 6.4 + v_seed;
	float sway_x = (sin(t + v_h * 4.2) * 0.065 + cos(t * 1.73 - v_h * 6.5) * 0.032) * v_h * v_h;
	float sway_z = (cos(t * 0.88 + v_h * 3.8) * 0.055 + sin(t * 1.91 + v_h * 5.4) * 0.028) * v_h * v_h;
	float stretch = 1.0 + 0.08 * sin(TIME * 8.2 + v_seed) + 0.04 * cos(TIME * 13.1 + v_seed * 1.7);
	VERTEX.x += sway_x;
	VERTEX.z += sway_z;
	VERTEX.y *= stretch;
}

void fragment() {
	float h = v_h;
	float cx = abs(UV.x - 0.5) * 2.0; // 0 at flame axis, 1 at edge

	// Flowing animated flame tongue noise rising vertically
	vec2 flow_uv = vec2(UV.x * 3.2 + v_seed * 0.31, h * 2.8 - TIME * 2.9);
	float n1 = vnoise(flow_uv);
	float n2 = vnoise(flow_uv * 2.15 + vec2(3.7, -TIME * 1.8));
	float turb = (n1 * 0.65 + n2 * 0.35);

	// Sculpted teardrop silhouette pinched at tip and rounded at base
	float width_env = sin(clamp(pow(h, 0.62), 0.0, 1.0) * 3.14159) * (1.0 - h * 0.25);
	float shape = width_env + (turb - 0.5) * 0.42 * (0.25 + 0.75 * h) - cx;
	float alpha = smoothstep(0.0, 0.26, shape) * smoothstep(0.0, 0.14, h) * smoothstep(1.0, 0.74, h);

	// Temperature gradient: white-gold incandescent core -> rich amber -> crimson-orange tip
	float core_w = smoothstep(0.55, 0.04, cx) * smoothstep(0.62, 0.08, h);
	vec3 col = mix(tip_color, mid_color, smoothstep(0.88, 0.22, h) * (0.65 + 0.35 * turb));
	col = mix(col, core_color, core_w);

	ALBEDO = col * intensity;
	ALPHA = clamp(alpha * 0.92, 0.0, 0.95);
}
"""
	_sh_temple_flame = sh
	return sh

static func _get_temple_ember_shader() -> Shader:
	if _sh_temple_ember != null:
		return _sh_temple_ember
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

varying vec3 v_wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_wpos.xz * 7.5;
	float n1 = vnoise(p);
	float n2 = vnoise(p * 2.3 + vec2(4.1, -2.7));
	float crack = 1.0 - smoothstep(0.0, 0.26, abs(n1 - 0.5) * 2.0);
	float pulse = 0.72 + 0.28 * sin(TIME * 2.6 + v_wpos.x * 2.4 + v_wpos.z * 1.9 + n2 * 3.0);
	float heat = clamp((crack * 0.85 + n2 * 0.35) * pulse, 0.0, 1.0);

	ALBEDO = mix(vec3(0.08, 0.06, 0.05), vec3(0.35, 0.12, 0.04), heat);
	EMISSION = mix(vec3(0.55, 0.08, 0.01), vec3(2.10, 0.82, 0.16), smoothstep(0.32, 0.92, heat)) * heat * 1.25;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""
	_sh_temple_ember = sh
	return sh

static func _get_temple_godray_shader() -> Shader:
	if _sh_temple_godray != null:
		return _sh_temple_godray
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 ray_color : source_color = vec4(1.0, 0.90, 0.64, 0.072);
uniform float ray_opacity = 1.0;

void fragment() {
	// Ultra-soft volumetric light shaft (zero hard tube edges, never obscures faces or sprites)
	float v_fade = smoothstep(0.0, 0.38, UV.y) * smoothstep(1.0, 0.52, UV.y);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_soft = pow(clamp(ndv, 0.0, 1.0), 3.15);
	float shaft_a = 0.5 + 0.5 * sin(UV.x * 18.8495 + TIME * 0.20);
	float shaft_b = 0.5 + 0.5 * cos(UV.x * 31.4159 - TIME * 0.15 + UV.y * 2.2);
	float shimmer = mix(0.60, 1.10, shaft_a * 0.60 + shaft_b * 0.40);
	ALBEDO = ray_color.rgb;
	ALPHA = ray_color.a * ray_opacity * v_fade * edge_soft * shimmer;
}
"""
	_sh_temple_godray = sh
	return sh

static func make_sculpted_flame_mesh() -> ArrayMesh:
	if _sculpted_flame_mesh != null:
		return _sculpted_flame_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 3 crossed curved teardrop ribbons (0, 60, 120 deg) readable from all 360 camera angles
	var segs_y := 5
	for plane_i in range(3):
		var ang := float(plane_i) * (PI / 3.0)
		var dx := cos(ang)
		var dz := sin(ang)
		for yi in range(segs_y):
			var t0 := float(yi) / float(segs_y)
			var t1 := float(yi + 1) / float(segs_y)
			var w0 := 0.50 * sin(pow(t0, 0.65) * PI)
			var w1 := 0.50 * sin(pow(t1, 0.65) * PI)
			if yi == 0:
				w0 = 0.36
			var p00 := Vector3(-dx * w0, t0, -dz * w0)
			var p10 := Vector3(dx * w0, t0, dz * w0)
			var p11 := Vector3(dx * w1, t1, dz * w1)
			var p01 := Vector3(-dx * w1, t1, -dz * w1)
			# UV.y = 1 at base (t=0), 0 at tip (t=1)
			st.set_uv(Vector2(0.0, 1.0 - t0)); st.add_vertex(p00)
			st.set_uv(Vector2(1.0, 1.0 - t0)); st.add_vertex(p10)
			st.set_uv(Vector2(1.0, 1.0 - t1)); st.add_vertex(p11)
			st.set_uv(Vector2(0.0, 1.0 - t0)); st.add_vertex(p00)
			st.set_uv(Vector2(1.0, 1.0 - t1)); st.add_vertex(p11)
			st.set_uv(Vector2(0.0, 1.0 - t1)); st.add_vertex(p01)
	st.generate_normals()
	_sculpted_flame_mesh = st.commit()
	return _sculpted_flame_mesh

static func create_temple_pbr_stone_material(
	builder: Node3D,
	tint: Color,
	rough_min: float = 0.50,
	rough_max: float = 0.88,
	tex_name: String = "limestone-v3.webp",
	detail_tex_name: String = "ashlar-v4.webp",
	uv_scale: float = 0.34,
	norm_scale: float = 0.60,
	metallic_v: float = 0.02,
	base_ground_y: float = 27.0,
	moss_amount: float = 0.14,
	use_vcol: bool = false,
	paving_polish: float = 0.0,
	register_wetness: bool = true
) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_stone_shader(use_vcol)
	var tex: Texture2D = builder.call("_load_tex", tex_name)
	if tex == null:
		tex = builder.call("_load_tex", "ashlar-v4.webp")
	var dtex: Texture2D = builder.call("_load_tex", detail_tex_name) if not detail_tex_name.is_empty() else null
	var ntex: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	if tex:
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("has_albedo_tex", true)
	else:
		sm.set_shader_parameter("has_albedo_tex", false)
	if dtex:
		sm.set_shader_parameter("detail_tex", dtex)
		sm.set_shader_parameter("has_detail_tex", true)
	else:
		sm.set_shader_parameter("has_detail_tex", false)
	if ntex and norm_scale > 0.0:
		sm.set_shader_parameter("normal_tex", ntex)
		sm.set_shader_parameter("has_normal_tex", true)
	else:
		sm.set_shader_parameter("has_normal_tex", false)
	sm.set_shader_parameter("use_vertex_color", use_vcol)
	sm.set_shader_parameter("base_tint", tint)
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("detail_scale", uv_scale * 0.37)
	sm.set_shader_parameter("roughness_min", rough_min)
	sm.set_shader_parameter("roughness_max", rough_max)
	sm.set_shader_parameter("metallic_val", metallic_v)
	sm.set_shader_parameter("normal_strength", norm_scale)
	sm.set_shader_parameter("base_ground_y", base_ground_y)
	sm.set_shader_parameter("moss_amount", moss_amount)
	sm.set_shader_parameter("paving_polish", paving_polish)
	if register_wetness:
		_register_weather_shader_mat(sm)
	return sm

static func create_temple_slate_roof_material(builder: Node3D, slate_a: Color, slate_b: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_slate_shader()
	var tex: Texture2D = builder.call("_load_tex", "coastal-rock.png")
	if tex == null:
		tex = builder.call("_load_tex", "basalt-coastal-albedo-v1.webp")
	var ntex: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	if tex:
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("has_albedo_tex", true)
	else:
		sm.set_shader_parameter("has_albedo_tex", false)
	if ntex:
		sm.set_shader_parameter("normal_tex", ntex)
		sm.set_shader_parameter("has_normal_tex", true)
	else:
		sm.set_shader_parameter("has_normal_tex", false)
	sm.set_shader_parameter("slate_a", slate_a)
	sm.set_shader_parameter("slate_b", slate_b)
	_register_weather_shader_mat(sm)
	return sm

static func create_temple_volcanic_cliff_material(builder: Node3D, roughness_v: float = 0.86, norm_scale: float = 0.88) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_cliff_shader()
	var tex: Texture2D = builder.call("_load_tex", "basalt-coastal-albedo-v1.webp")
	if tex == null:
		tex = builder.call("_load_tex", "coastal-rock.png")
	var ntex: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	if tex:
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("has_albedo_tex", true)
	else:
		sm.set_shader_parameter("has_albedo_tex", false)
	if ntex:
		sm.set_shader_parameter("normal_tex", ntex)
		sm.set_shader_parameter("has_normal_tex", true)
	else:
		sm.set_shader_parameter("has_normal_tex", false)
	sm.set_shader_parameter("roughness_base", roughness_v)
	sm.set_shader_parameter("normal_strength", norm_scale)
	_register_weather_shader_mat(sm)
	return sm

static func create_temple_tapestry_material(builder: Node3D, center_xz: Vector2 = Vector2(44.65, 69.50), half_xz: Vector2 = Vector2(2.68, 0.95)) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_tapestry_shader()
	var tex: Texture2D = builder.call("_load_tex", "linen-v4.webp")
	if tex:
		sm.set_shader_parameter("weave_tex", tex)
		sm.set_shader_parameter("has_weave_tex", true)
	else:
		sm.set_shader_parameter("has_weave_tex", false)
	sm.set_shader_parameter("runner_center_xz", center_xz)
	sm.set_shader_parameter("runner_half_xz", half_xz)
	return sm

static func create_temple_flame_material(intensity_v: float = 1.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_flame_shader()
	sm.set_shader_parameter("intensity", intensity_v)
	return sm

static func create_temple_ember_bed_material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_ember_shader()
	return sm

static func create_temple_godray_material(col: Color = Color(1.0, 0.90, 0.64, 0.072)) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _get_temple_godray_shader()
	sm.set_shader_parameter("ray_color", col)
	sm.set_shader_parameter("ray_opacity", 1.0)
	return sm

static func create_temple_sanctuary_paving_material(builder: Node3D) -> ShaderMaterial:
	# Pavimento ceremonial interior A5: caliza sagrada anti-tiling armonizada con estilóbato y octógono
	var sm := create_temple_pbr_stone_material(
		builder,
		Color("#d6cbb6"),
		0.48,
		0.84,
		"limestone-v3.webp",
		"ashlar-v4.webp",
		0.28,
		0.54,
		0.03,
		27.0,
		0.0,
		true,
		0.85,
		false
	)
	sm.set_shader_parameter("vertex_color_is_srgb", false)
	sm.set_shader_parameter("warm_tint", Color("#e4d8c2"))
	sm.set_shader_parameter("cool_tint", Color("#98a2ac"))
	sm.set_shader_parameter("ground_ao_strength", 0.0)
	sm.set_shader_parameter("macro_contrast", 0.14)
	sm.set_shader_parameter("specular_val", 0.42)
	return sm

static func create_temple_bahamut_sculpture_material(builder: Node3D) -> ShaderMaterial:
	# Escultura de Bahamut: mármol-caliza noble envejecido con pátina mineral platino y microrelieve
	var sm := create_temple_pbr_stone_material(
		builder,
		Color("#e4ded2"),
		0.40,
		0.70,
		"limestone-v3.webp",
		"ashlar-v4.webp",
		0.40,
		0.48,
		0.12,
		27.15,
		0.0,
		true,
		0.0,
		false
	)
	sm.set_shader_parameter("vertex_color_is_srgb", false)
	sm.set_shader_parameter("warm_tint", Color("#f2ece0"))
	sm.set_shader_parameter("cool_tint", Color("#bec9d6"))
	sm.set_shader_parameter("ground_ao_height", 0.55)
	sm.set_shader_parameter("ground_ao_strength", 0.18)
	sm.set_shader_parameter("specular_val", 0.48)
	return sm

static func create_temple_carved_basalt_material(builder: Node3D) -> ShaderMaterial:
	# Roca tallada del muro trasero de A5: pizarra-basalto volcánico profundo pero legible en día y noche
	var sm := create_temple_pbr_stone_material(
		builder,
		Color("#8d969c"),
		0.60,
		0.90,
		"basalt-coastal-albedo-v1.webp",
		"coastal-rock.png",
		0.20,
		0.76,
		0.04,
		27.0,
		0.14,
		true,
		0.0,
		false
	)
	sm.set_shader_parameter("vertex_color_is_srgb", false)
	sm.set_shader_parameter("warm_tint", Color("#a2a6a2"))
	sm.set_shader_parameter("cool_tint", Color("#647280"))
	sm.set_shader_parameter("ground_ao_height", 1.05)
	sm.set_shader_parameter("ground_ao_strength", 0.28)
	sm.set_shader_parameter("macro_contrast", 0.16)
	return sm

static func _emit_box_mm(parent: Node3D, batch_name: String, xfs: Array[Transform3D], mat: Material, shadow: bool = true) -> MultiMeshInstance3D:
	if xfs.is_empty():
		return null
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

static func _emit_cyl_mm(parent: Node3D, batch_name: String, xfs: Array[Transform3D], mat: Material, segs: int = 12, shadow: bool = true) -> MultiMeshInstance3D:
	if xfs.is_empty():
		return null
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = segs
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

static func _spawn_temple_flame(parent: Node3D, flame_name: String, pos: Vector3, scale_v: Vector3, mat_f: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = flame_name
	mi.mesh = make_sculpted_flame_mesh()
	mi.material_override = mat_f
	mi.position = pos
	mi.scale = scale_v
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# Familia única de materiales de roca y arquitectura noble del sector A5/farallón
static func create_unified_rock_vcol_material(builder: Node3D, roughness_v: float = 0.87, norm_scale: float = 0.72) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = roughness_v
	m.metallic = 0.0
	var tex_basalt: Texture2D = builder.call("_load_tex", "basalt-coastal-albedo-v1.webp")
	if tex_basalt == null:
		tex_basalt = builder.call("_load_tex", "coastal-rock.png")
	var norm_rock: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	if tex_basalt:
		m.albedo_texture = tex_basalt
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.15, 0.15, 0.15)
		m.uv1_triplanar_sharpness = 3.5
	if norm_rock:
		m.normal_enabled = true
		m.normal_texture = norm_rock
		m.normal_scale = norm_scale
	return m

static func create_temple_stone_material(builder: Node3D, tint: Color, roughness_v: float = 0.78, tex_name: String = "limestone-v3.webp", uv_scale: float = 0.34, norm_scale: float = 0.48, metallic_v: float = 0.02) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = roughness_v
	m.metallic = metallic_v
	var tex: Texture2D = builder.call("_load_tex", tex_name)
	if tex == null:
		tex = builder.call("_load_tex", "ashlar-v4.webp")
	var norm_rock: Texture2D = builder.call("_load_tex", "rock-normal-v1.png")
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
		m.uv1_triplanar_sharpness = 3.6
	if norm_rock and norm_scale > 0.0:
		m.normal_enabled = true
		m.normal_texture = norm_rock
		m.normal_scale = norm_scale
	return m

# Bloque rocoso facetado con estratos angulosos (reemplaza conos lisos "dedos" en todo el farallón)
static func make_faceted_cliff_block_mesh(seed_val: int = 409, tiers: int = 5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # Planos de fractura geológica definidos
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var sides := 9
	var base_angles: Array[float] = []
	var base_radii: Array[float] = []
	for s in range(sides):
		base_angles.append((float(s) / float(sides)) * TAU + rng.randf_range(-0.12, 0.12))
		base_radii.append(rng.randf_range(0.46, 0.66))

	var rings: Array = []
	var ring_cols: Array = []
	var strata_palette := [
		Color("#767f82"),
		Color("#8d9696"),
		Color("#a2aaa4"),
		Color("#889191"),
		Color("#adb3a9"),
		Color("#98a290"),
	]
	for ti in range(tiers + 1):
		var f := float(ti) / float(tiers) # 0 = base, 1 = cima plana/inclinada
		# Estrechamiento irregular por escalones de estrato (nunca cono puntiagudo!)
		var step_shrink := 1.0 - f * 0.24 - (0.07 if ti % 2 == 1 else 0.0)
		var ring: Array[Vector3] = []
		var col_row: Array[Color] = []
		var shelf_shift := Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05)) * f
		var base_c: Color = strata_palette[ti % strata_palette.size()]
		for s in range(sides):
			var ang := base_angles[s] + float(ti) * 0.05
			var r := base_radii[s] * step_shrink * rng.randf_range(0.90, 1.10)
			var px := cos(ang) * r + shelf_shift.x
			var pz := sin(ang) * r + shelf_shift.y
			# Buzamiento geológico coherente (~6° hacia +X)
			var dip := -px * 0.11
			var py := f + dip + rng.randf_range(-0.025, 0.025) * (1.0 if ti > 0 and ti < tiers else 0.35)
			ring.append(Vector3(px, py, pz))
			var face_var := clampf((cos(ang) * 0.08 + sin(ang) * 0.06) + rng.randf_range(-0.04, 0.04), -0.12, 0.12)
			var vc := base_c.lightened(face_var) if face_var >= 0.0 else base_c.darkened(-face_var)
			col_row.append(vc)
		rings.append(ring)
		ring_cols.append(col_row)

	for ti in range(tiers):
		var r0: Array = rings[ti]
		var r1: Array = rings[ti + 1]
		var c0: Array = ring_cols[ti]
		var c1: Array = ring_cols[ti + 1]
		for s in range(sides):
			var ns := (s + 1) % sides
			_emit_quad_vcol(st, r0[ns], r0[s], r1[s], r1[ns], c0[ns], c0[s], c1[s], c1[ns])

	# Meseta superior fracturada (plana/ligeramente inclinada con musgo sutil, nunca pincho cónico)
	var top_r: Array = rings[tiers]
	var top_center := Vector3(0.0, 1.03, 0.0)
	var cap_col := Color("#9ea796")
	for s in range(sides):
		var ns := (s + 1) % sides
		st.set_color(cap_col); st.set_uv(Vector2(top_r[ns].x * 0.25, top_r[ns].z * 0.25)); st.add_vertex(top_r[ns])
		st.set_color(cap_col); st.set_uv(Vector2(top_center.x, top_center.z)); st.add_vertex(top_center)
		st.set_color(cap_col); st.set_uv(Vector2(top_r[s].x * 0.25, top_r[s].z * 0.25)); st.add_vertex(top_r[s])

	st.generate_normals()
	return st.commit()

# ==============================================================================
# FASE 1 — MACIZO VOLCÁNICO DEL FARALLÓN A5, CIMENTACIÓN Y HOMBROS ROCOSOS
# ==============================================================================
static func _build_a5_promontory_massif_mesh() -> ArrayMesh:
	# Macizo geológico continuo que desciende desde y=25.25m (bajo la mampostería de A5)
	# hasta y=-2.5m (empotrado bajo el mar), ensanchándose orgánicamente con estratos
	# inclinados, contrafuertes naturales y diaclasas verticales (cero caja negra flotante!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var cx := 40.5
	var cz := 69.3
	var n_rings := 18
	var n_segs := 40
	var y_top := 25.35
	var y_bot := -2.8

	var rings: Array = []
	var cols: Array = []

	for ri in range(n_rings + 1):
		var v := float(ri) / float(n_rings) # 0 = cima (25.35m), 1 = base submarina (-2.8m)
		var y_base := lerpf(y_top, y_bot, v)
		# Ensanchamiento escalonado natural hacia el pie del acantilado
		# Más pronunciado en la base para fundirse con el farallón occidental y el talud sur
		var flare_curve := pow(v, 0.88)
		var strata_bench := sin(v * PI * 7.0) * 0.34 * (1.0 - v * 0.25)
		var hx := lerpf(9.45, 14.2, flare_curve) + strata_bench
		var hz := lerpf(8.15, 11.4, flare_curve) + strata_bench * 0.85

		var ring_pts: Array[Vector3] = []
		var ring_c: Array[Color] = []

		for si in range(n_segs):
			var ang := (float(si) / float(n_segs)) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			# Superelipse rectangular-orgánica (p=3.4 arriba bajo el templo -> p=2.2 abajo en promontorio natural)
			var p_exp := lerpf(3.5, 2.15, flare_curve)
			var denom := pow(pow(absf(ca), p_exp) + pow(absf(sa), p_exp), 1.0 / p_exp)
			var rx := (ca / maxf(0.001, denom)) * hx
			var rz := (sa / maxf(0.001, denom)) * hz

			var wx_est := cx + rx
			var wz_est := cz + rz
			# Espolones y hendiduras verticales geológicas (más libres cuanto más abajo del estilóbato)
			var env := smoothstep(0.02, 0.26, v)
			var ridge_n := (_fbm2(wx_est * 0.14 + 3.1, wz_est * 0.14 - 2.4) - 0.46) * 3.15
			var strata_n := sin((y_base + (wx_est - 40.5) * 0.11) * 1.15 + _vnoise2(wx_est * 0.18, wz_est * 0.18) * 2.2) * 0.62
			var fault_raw := absf(_vnoise2(wx_est * 0.24 + 5.7, wz_est * 0.24 + 1.9) - 0.5) * 2.0
			var fissure := clampf(1.0 - smoothstep(0.0, 0.18, fault_raw), 0.0, 1.0)

			var radial_disp := (ridge_n + strata_n - fissure * 1.15) * env
			# Hombros reforzados hacia Oeste (empotrado en SAL1) y Este (bajo el arranque de la escalinata A5)
			if ca < -0.25:
				radial_disp += 1.65 * flare_curve * (-ca)
			elif ca > 0.30 and sa < 0.45:
				radial_disp += 2.20 * flare_curve * ca
			# Evitar invadir jamás el paso de Z2 al sur (z <= 83.2)
			var dir_xz := Vector2(rx, rz)
			var rlen := dir_xz.length()
			var dir_n := dir_xz / maxf(0.001, rlen)
			var final_x := wx_est + dir_n.x * radial_disp
			var final_z := minf(83.2, wz_est + dir_n.y * radial_disp)

			# Buzamiento suave de estratos en Y (0 en el borde superior para ajustar con la mampostería)
			var y_dip := -(final_x - cx) * 0.085 * env
			var y_jit := (_vnoise2(final_x * 0.30, y_base * 0.40) - 0.5) * 0.42 * env
			var final_y := y_base + y_dip + y_jit
			if ri == 0:
				final_y = y_top
			elif ri == n_rings:
				final_y = y_bot

			ring_pts.append(Vector3(final_x, final_y, final_z))

			# Color de basalto volcánico calibrado (nunca negro carbón; vetas cálidas, estratos y zona húmeda baja)
			var strata_band := 0.5 + 0.5 * sin((final_y + (final_x - cx) * 0.11) * 0.95)
			var base_stone := Color("#7d8789").lerp(Color("#aeb5ad"), clampf(strata_band * 0.65 + (1.0 - v) * 0.25, 0.0, 0.85))
			# Variación mineral sutil
			var warm_v := _vnoise2(final_x * 0.16 + 8.1, final_y * 0.26)
			base_stone = base_stone.lerp(Color("#a7a495"), warm_v * 0.24)
			# Sombra en fisuras verticales y repisas
			base_stone = base_stone.darkened(clampf(fissure * 0.24 + (0.10 if strata_n < -0.25 else 0.0), 0.0, 0.30))
			# Ligeras manchas de musgo costero en repisas soleadas superiores
			if strata_n > 0.28 and final_y > 6.0 and final_y < 24.5 and sa > -0.4:
				var m_noise := _fbm2(final_x * 0.28, final_z * 0.28)
				if m_noise > 0.52:
					base_stone = base_stone.lerp(Color("#697955"), clampf((m_noise - 0.52) * 1.15, 0.0, 0.36))
			# Banda oscura húmeda a nivel del mar (y < 2.8m)
			if final_y < 2.8:
				var wet_t := clampf((2.8 - final_y) / 3.4, 0.0, 1.0)
				base_stone = base_stone.lerp(Color("#475358"), wet_t * 0.65)
			ring_c.append(base_stone)

		rings.append(ring_pts)
		cols.append(ring_c)

	for ri in range(n_rings):
		var r0: Array = rings[ri]
		var r1: Array = rings[ri + 1]
		var c0: Array = cols[ri]
		var c1: Array = cols[ri + 1]
		for si in range(n_segs):
			var ns := (si + 1) % n_segs
			_emit_quad_vcol(st, r0[si], r0[ns], r1[ns], r1[si], c0[si], c0[ns], c1[ns], c1[si])

	# Tapa superior sellada bajo la cimentación de mampostería
	var top_ring: Array = rings[0]
	var top_col := Color("#8c9492")
	var top_c := Vector3(cx, y_top, cz)
	for si in range(n_segs):
		var ns := (si + 1) % n_segs
		st.set_color(top_col); st.set_uv(Vector2(top_ring[si].x * 0.14, top_ring[si].z * 0.14)); st.add_vertex(top_ring[si])
		st.set_color(top_col); st.set_uv(Vector2(top_c.x * 0.14, top_c.z * 0.14)); st.add_vertex(top_c)
		st.set_color(top_col); st.set_uv(Vector2(top_ring[ns].x * 0.14, top_ring[ns].z * 0.14)); st.add_vertex(top_ring[ns])

	st.generate_normals()
	return st.commit()

static func build_a5_promontory_and_foundation(builder: Node3D, parthenon: Node3D, y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202611231

	var mat_cliff := create_temple_volcanic_cliff_material(builder, 0.86, 0.88)
	var mat_masonry_dark := create_temple_pbr_stone_material(builder, Color("#7d817d"), 0.56, 0.90, "basalt-coastal-albedo-v1.webp", "ashlar-v4.webp", 0.28, 0.68, 0.02, y - 2.9, 0.28, false, 0.0, true)
	var mat_masonry_mid := create_temple_pbr_stone_material(builder, Color("#a9a292"), 0.54, 0.86, "ashlar-v4.webp", "limestone-v3.webp", 0.34, 0.58, 0.02, y - 1.0, 0.22, false, 0.0, true)
	var mat_masonry_light := create_temple_pbr_stone_material(builder, Color("#c3b9a6"), 0.50, 0.82, "limestone-v3.webp", "ashlar-v4.webp", 0.36, 0.52, 0.03, y, 0.16, false, 0.0, true)

	var found_root := Node3D.new()
	found_root.name = "A5_PromontoryAndFoundation"
	parthenon.add_child(found_root)

	# 1. Macizo volcánico principal continuo hasta y=-2.8m (reemplaza TemplePlinthCliff)
	var massif := MeshInstance3D.new()
	massif.name = "A5_VolcanicPromontoryMassif"
	massif.mesh = _build_a5_promontory_massif_mesh()
	massif.material_override = mat_cliff
	massif.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	found_root.add_child(massif)

	# 2. Masas rocosas estructurales secundarias y espolones fracturados integrando el macizo
	#    con el acantilado oeste (SAL1), la caída sur hacia el mar y el apoyo este de la escalinata
	var block_a := make_faceted_cliff_block_mesh(511, 5)
	var block_b := make_faceted_cliff_block_mesh(673, 4)
	var block_c := make_faceted_cliff_block_mesh(829, 5)
	var crag_specs := [
		# Gran zócalo inferior sur y suroeste (conectando la base del farallón con el mar)
		[Vector3(33.2, -2.2, 77.6), Vector3(11.5, 16.5, 8.8), Vector3(3.0, 18.0, -4.0), 0],
		[Vector3(41.4, -2.4, 79.2), Vector3(12.8, 15.2, 8.6), Vector3(4.0, -14.0, -5.0), 1],
		[Vector3(48.6, -2.2, 77.4), Vector3(10.8, 17.0, 8.4), Vector3(3.0, 22.0, -3.0), 2],
		# Estratos medios escarpados abrazando la cimentación entre y=11..25m (solapados sin grietas negras centrales!)
		[Vector3(30.4, 11.2, 74.6), Vector3(7.6, 14.0, 7.8), Vector3(5.0, -24.0, -6.0), 2],
		[Vector3(35.6, 12.2, 78.0), Vector3(8.8, 13.0, 6.8), Vector3(6.0, 11.0, -4.0), 0],
		[Vector3(40.2, 11.4, 78.2), Vector3(8.6, 13.4, 7.0), Vector3(5.0, -6.0, -5.0), 2],
		[Vector3(44.8, 12.0, 77.9), Vector3(8.8, 13.2, 6.8), Vector3(5.0, -18.0, -5.0), 1],
		[Vector3(29.8, 13.8, 66.2), Vector3(7.4, 12.0, 8.4), Vector3(4.0, 28.0, -6.0), 1],
		# Contrafuerte rocoso oeste bajo el sendero superior izquierdo (sella peñasco saliente en x~26..30)
		[Vector3(26.2, 12.0, 74.0), Vector3(7.4, 12.8, 7.8), Vector3(4.0, -16.0, -5.0), 0],
		# Repisas y peñascos menores rompiendo el contacto roca-mampostería (erosión natural)
		[Vector3(32.5, 22.4, 77.8), Vector3(4.8, 3.0, 3.4), Vector3(7.0, 15.0, -5.0), 1],
		[Vector3(38.4, 22.0, 78.2), Vector3(5.4, 3.3, 3.4), Vector3(6.0, -12.0, -4.0), 2],
		[Vector3(45.6, 22.2, 77.9), Vector3(5.0, 3.1, 3.3), Vector3(7.0, 24.0, -6.0), 0],
		[Vector3(30.9, 22.5, 71.2), Vector3(3.8, 2.9, 4.8), Vector3(5.0, -20.0, -5.0), 0],
		[Vector3(31.2, 22.8, 63.8), Vector3(3.8, 2.7, 4.4), Vector3(4.0, 14.0, -4.0), 2],
		# Cierre este bajo el rincón SE del templo (enlace suave con la escalinata)
		[Vector3(50.2, 13.5, 74.4), Vector3(7.0, 11.8, 6.4), Vector3(5.0, -16.0, -4.0), 0],
		[Vector3(50.0, 21.8, 72.2), Vector3(4.8, 3.5, 4.8), Vector3(6.0, 19.0, -5.0), 1],
	]
	for ci in range(crag_specs.size()):
		var sp: Array = crag_specs[ci]
		var mi := MeshInstance3D.new()
		mi.name = "A5_MassifShoulder_%d" % ci
		var idx := int(sp[3])
		mi.mesh = block_a if idx == 0 else (block_b if idx == 1 else block_c)
		mi.material_override = mat_cliff
		mi.position = sp[0]
		mi.scale = sp[1]
		mi.rotation_degrees = sp[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		found_root.add_child(mi)

	# 3. Plataforma de mampostería tallada sobre la roca viva (diferencia clara roca natural -> cimentación -> suelo sagrado)
	# 3a. Muro de contención / zócalo de sillería volcánica incrustado en la cima del macizo (y=24.1..25.95)
	_box(found_root, "TempleRetainingPlinth", Vector3(40.5, y - 2.02, 69.5), Vector3(19.0, 1.92, 16.4), mat_masonry_dark)
	# Moldura de separación / imposta de cimentación (y=25.95..26.22)
	_box(found_root, "TempleFoundationStringcourse", Vector3(40.5, y - 0.94, 69.5), Vector3(19.48, 0.26, 16.88), mat_masonry_mid)
	# 3b. Crepidoma escalonada de piedra caliza noble (2 gradas perimetrales bajo el estilóbato y=26.22..27.0)
	_box(found_root, "TempleCrepidomaMid", Vector3(40.5, y - 0.62, 69.5), Vector3(19.24, 0.38, 16.64), mat_masonry_mid)
	_box(found_root, "TempleStylobateDeck", Vector3(40.5, y - 0.24, 69.5), Vector3(18.76, 0.38, 16.16), mat_masonry_light)
	# Bordes perimetrales a cota 27.0m (sin z-fighting y sellando limpiamente el encuentro oeste x=31.2..33.75)
	_box(found_root, "ParthenonRimN", Vector3(40.5, y - 0.015, 62.08), Vector3(18.68, 0.14, 1.16), mat_masonry_light, false)
	_box(found_root, "ParthenonRimS", Vector3(40.5, y - 0.015, 76.48), Vector3(18.68, 0.14, 2.04), mat_masonry_light, false)
	_box(found_root, "ParthenonRimW", Vector3(32.48, y - 0.015, 69.5), Vector3(2.58, 0.14, 15.6), mat_masonry_light, false)
	_box(found_root, "ParthenonRimE_S", Vector3(48.98, y - 0.015, 73.15), Vector3(1.64, 0.14, 8.3), mat_masonry_light, false)
	_box(found_root, "ParthenonRimE_Infill", Vector3(47.74, y - 0.055, 71.75), Vector3(0.92, 0.14, 7.80), mat_masonry_light, false)

	# 3c. Contrafuertes de mampostería SOLO bajo cargas reales (4 esquinas de columnas + 2 ejes medios sur + 2 oeste)
	var buttress_loads := [
		# [pos_xz, size_xz, height, slope_dir_xz]
		[Vector2(31.15, 77.65), Vector2(1.42, 1.42), 4.4, Vector2(-0.5, 0.85)], # Esquina SO
		[Vector2(49.85, 77.65), Vector2(1.42, 1.42), 4.4, Vector2(0.5, 0.85)],  # Esquina SE
		[Vector2(31.15, 61.35), Vector2(1.36, 1.36), 3.6, Vector2(-0.6, -0.6)], # Esquina NO
		[Vector2(37.4, 77.82), Vector2(1.18, 0.96), 3.8, Vector2(0.0, 1.0)],    # Eje sur O
		[Vector2(43.6, 77.82), Vector2(1.18, 0.96), 3.8, Vector2(0.0, 1.0)],    # Eje sur E
		[Vector2(30.92, 66.4), Vector2(0.96, 1.18), 3.5, Vector2(-1.0, 0.0)],   # Eje oeste N
		[Vector2(30.92, 72.6), Vector2(0.96, 1.18), 3.5, Vector2(-1.0, 0.0)],   # Eje oeste S
	]
	var buttress_base_xfs: Array[Transform3D] = []
	var buttress_shaft_xfs: Array[Transform3D] = []
	var buttress_cap_xfs: Array[Transform3D] = []
	for bi in range(buttress_loads.size()):
		var bl: Array = buttress_loads[bi]
		var bp: Vector2 = bl[0]
		var bsz: Vector2 = bl[1]
		var bh: float = float(bl[2])
		var sdir: Vector2 = bl[3]
		var top_b := y - 0.82
		buttress_base_xfs.append(Transform3D(Basis.from_scale(Vector3(bsz.x * 1.14, bh * 0.76, bsz.y * 1.14)), Vector3(bp.x + sdir.x * 0.14, top_b - bh * 0.62, bp.y + sdir.y * 0.14)))
		buttress_shaft_xfs.append(Transform3D(Basis.from_scale(Vector3(bsz.x, bh * 0.50, bsz.y)), Vector3(bp.x, top_b - bh * 0.25, bp.y)))
		var cap_b := Basis.from_euler(Vector3(sdir.y * 0.22, 0.0, -sdir.x * 0.22)) * Basis.from_scale(Vector3(bsz.x + 0.16, 0.22, bsz.y + 0.16))
		buttress_cap_xfs.append(Transform3D(cap_b, Vector3(bp.x + sdir.x * 0.04, top_b + 0.04, bp.y + sdir.y * 0.04)))

	# 3d. Sillares de esquina (quoins) en lote MultiMesh (ahorra ~30 draw calls)
	for q_corner in [Vector2(31.2, 77.5), Vector2(49.8, 77.5), Vector2(31.2, 61.5)]:
		for qi in range(4):
			var qy := y - 1.15 - float(qi) * 0.44
			var qw := 0.84 if qi % 2 == 0 else 0.62
			var qd := 0.62 if qi % 2 == 0 else 0.84
			var qxf := Transform3D(Basis.from_scale(Vector3(qw, 0.40, qd)), Vector3(q_corner.x, qy, q_corner.y))
			if qi % 2 == 0:
				buttress_cap_xfs.append(qxf)
			else:
				buttress_shaft_xfs.append(qxf)

	_emit_box_mm(found_root, "MM_TempleButtressBases", buttress_base_xfs, mat_masonry_dark, true)
	_emit_box_mm(found_root, "MM_TempleButtressShafts", buttress_shaft_xfs, mat_masonry_mid, true)
	_emit_box_mm(found_root, "MM_TempleButtressCapsQuoins", buttress_cap_xfs, mat_masonry_light, true)

	# Vegetación sobria de grieta (helechos y hiedra colgante) en repisas del macizo para dar escala natural
	var fern_xfs: Array[Transform3D] = []
	var fern_cols: Array[Color] = []
	var ivy_xfs: Array[Transform3D] = []
	var f_greens := [Color("#435835"), Color("#516640"), Color("#5d7149"), Color("#394d2e")]
	var ledge_pts := [
		Vector3(33.4, 24.4, 78.2), Vector3(38.9, 24.1, 78.4), Vector3(45.2, 24.3, 78.2),
		Vector3(31.1, 24.4, 71.8), Vector3(36.0, 17.8, 79.4), Vector3(44.6, 16.4, 79.2),
		Vector3(31.2, 16.6, 75.8), Vector3(49.4, 23.6, 74.0)
	]
	for lp in ledge_pts:
		for k in range(3):
			var fsc := rng.randf_range(0.65, 1.15)
			var fb := Basis.from_euler(Vector3(0.10, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(fsc, fsc * 0.85, fsc))
			fern_xfs.append(Transform3D(fb, lp + Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(-0.2, 0.25), rng.randf_range(-0.2, 0.35))))
			fern_cols.append(f_greens[rng.randi() % f_greens.size()])
		for j in range(2):
			var drop := rng.randf_range(1.1, 2.2)
			var ib := Basis.from_euler(Vector3(0.06, rng.randf_range(-0.3, 0.3), 0.0)).scaled(Vector3(0.62, drop, 0.46))
			ivy_xfs.append(Transform3D(ib, lp + Vector3(rng.randf_range(-0.85, 0.85), -0.1, 0.32)))

	var f_mat := StandardMaterial3D.new()
	f_mat.vertex_color_use_as_albedo = true
	f_mat.vertex_color_is_srgb = true
	f_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	f_mat.roughness = 0.86
	f_mat.backlight_enabled = true
	f_mat.backlight = Color(0.09, 0.14, 0.06)
	var mm_f: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_A5PromontoryFerns", SceneEnhancer.make_fern_cluster_mesh(), f_mat, fern_xfs, fern_cols)
	mm_f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	found_root.add_child(mm_f)

	var iv_mat := StandardMaterial3D.new()
	iv_mat.albedo_color = Color("#3e5434")
	iv_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	iv_mat.roughness = 0.88
	var empty_c: Array[Color] = []
	var mm_iv: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_A5PromontoryIvy", SceneEnhancer.make_hanging_ivy_mesh(), iv_mat, ivy_xfs, empty_c)
	mm_iv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	found_root.add_child(mm_iv)

# Reemplaza los 9 pilares cónicos lisos ("dedos") de Retreat_WestCliffButtress por contrafuertes
# geológicos facetados, anclados hasta y=-2.4m y continuos bajo la escalinata de A5 y el enlace Z7/Z9
static func build_west_cliff_buttresses(builder: Node3D, a5_node: Node3D) -> void:
	var buttress_node := Node3D.new()
	buttress_node.name = "Retreat_WestCliffButtress"
	a5_node.add_child(buttress_node)

	var mat_cliff := create_temple_volcanic_cliff_material(builder, 0.86, 0.88)
	var block_a := make_faceted_cliff_block_mesh(919, 5)
	var block_b := make_faceted_cliff_block_mesh(1031, 4)
	var block_c := make_faceted_cliff_block_mesh(1187, 5)

	# Masas rocosas estratificadas anchas en base (todas arrancan en y <= -1.8m o dentro de la ladera,
	# NINGUNA flotando, NINGUNA estirada como dedo cónico vertical!)
	# Respetando estrictamente la pendiente inferior del puente A5 (y_bridge = lerpf(18.0, 27.0, (76.6-x)/26.8))
	var strata_specs := [
		# Gran bancada inferior del farallón entre A5 (x=48) y Z7/A1 oeste (x=72), desde el mar hasta media ladera
		[Vector3(51.4, -2.2, 72.0), Vector3(11.6, 15.8, 9.6), Vector3(3.0, 14.0, -4.0), 0],
		[Vector3(56.8, -2.4, 72.6), Vector3(12.4, 14.4, 9.8), Vector3(4.0, -18.0, -5.0), 1],
		[Vector3(62.4, -2.4, 73.2), Vector3(12.2, 13.4, 9.6), Vector3(3.0, 22.0, -4.0), 2],
		[Vector3(67.8, -2.2, 74.2), Vector3(11.4, 12.6, 9.2), Vector3(4.0, -12.0, -5.0), 0],
		# Estrato medio (y=9..21m) escalonado hacia atrás, cimentando los pilares del viaducto A5
		[Vector3(51.8, 10.6, 68.8), Vector3(9.4, 12.2, 8.2), Vector3(5.0, -15.0, -4.0), 2],
		[Vector3(57.2, 9.4, 68.4), Vector3(10.2, 10.8, 8.6), Vector3(4.0, 19.0, -5.0), 0],
		[Vector3(63.0, 8.4, 68.8), Vector3(10.6, 9.8, 8.8), Vector3(5.0, -21.0, -4.0), 1],
		[Vector3(68.8, 8.6, 69.8), Vector3(9.8, 8.6, 8.2), Vector3(4.0, 11.0, -5.0), 2],
		# Hombro alto de apoyo del tramo superior junto al templo (x=50..55, por debajo de los peldaños y<=24.8m)
		[Vector3(51.2, 19.2, 67.6), Vector3(6.8, 5.2, 6.8), Vector3(4.0, 12.0, -3.0), 1],
		[Vector3(55.4, 17.6, 67.2), Vector3(7.4, 4.8, 6.6), Vector3(5.0, -16.0, -4.0), 0],
		[Vector3(61.0, 15.8, 67.4), Vector3(8.2, 4.4, 6.4), Vector3(4.0, 14.0, -4.0), 2],
		# Transición orgánica hacia Z7 oeste (x=72..77, debajo de y=17.4m)
		[Vector3(73.2, 9.2, 72.4), Vector3(8.6, 7.8, 7.8), Vector3(5.0, -14.0, -5.0), 1],
	]

	for bsi in range(strata_specs.size()):
		var bsp: Array = strata_specs[bsi]
		var b_pos: Vector3 = bsp[0]
		var b_sc: Vector3 = bsp[1]
		var b_rot: Vector3 = bsp[2]
		var idx: int = int(bsp[3])
		var b_wrap := Node3D.new()
		b_wrap.name = "WestCliffButtressWrap_%d" % bsi
		b_wrap.position = b_pos
		b_wrap.rotation_degrees = b_rot
		buttress_node.add_child(b_wrap)

		var bi_inst := MeshInstance3D.new()
		bi_inst.name = "WestCliffButtress_%d" % bsi
		bi_inst.mesh = block_a if idx == 0 else (block_b if idx == 1 else block_c)
		bi_inst.material_override = mat_cliff
		bi_inst.scale = b_sc
		bi_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		b_wrap.add_child(bi_inst)

		# Colisión solo bajo la zona jugable (sin bloquear el paso del puente A5)
		if b_pos.y + b_sc.y < 23.0:
			SceneEnhancer.add_cyl_collider(b_wrap, Vector3(0.0, b_sc.y * 0.45, 0.0), minf(b_sc.x, b_sc.z) * 0.34, b_sc.y)
		SceneEnhancer.tag_camera_occluder(b_wrap)

# ==============================================================================
# FASE 2 — ARQUITECTURA MONUMENTAL DEL TEMPLO A5 (COLUMNAS, CUBIERTA CUTAWAY,
#          FRONTÓN ESCULPIDO DE BAHAMUT Y MURO TRASERO CON HORNACINA)
# ==============================================================================
static func build_a5_monumental_architecture(builder: Node3D, parthenon: Node3D, y: float) -> Node3D:
	var mat_stone_dark := create_temple_pbr_stone_material(builder, Color("#6a7076"), 0.56, 0.88, "basalt-coastal-albedo-v1.webp", "ashlar-v4.webp", 0.30, 0.68, 0.04, y, 0.14, false, 0.0, true)
	var mat_stone_mid := create_temple_pbr_stone_material(builder, Color("#aba393"), 0.52, 0.84, "ashlar-v4.webp", "limestone-v3.webp", 0.36, 0.58, 0.02, y, 0.10, false, 0.0, true)
	var mat_stone_noble := create_temple_pbr_stone_material(builder, Color("#cac0ad"), 0.48, 0.80, "limestone-v3.webp", "ashlar-v4.webp", 0.38, 0.52, 0.03, y, 0.08, false, 0.0, true)
	# Contraste figura-fondo profundo pero táctil en la hornacina de Bahamut (piedra pizarra azul-noche tallada)
	var mat_niche_deep := create_temple_pbr_stone_material(builder, Color("#56667a"), 0.50, 0.82, "limestone-v3.webp", "ashlar-v4.webp", 0.38, 0.62, 0.08, y, 0.0, false, 0.0, false)
	mat_niche_deep.set_shader_parameter("warm_tint", Color("#6c788a"))
	mat_niche_deep.set_shader_parameter("cool_tint", Color("#3c4f66"))
	mat_niche_deep.set_shader_parameter("ground_ao_height", 1.10)
	mat_niche_deep.set_shader_parameter("ground_ao_strength", 0.28)
	# Cubierta de pizarra costera azul-gris procedural por teja (elimina el efecto rejilla negra)
	var mat_slate_a := create_temple_slate_roof_material(builder, Color("#3f4e5c"), Color("#526370"))
	var mat_slate_b := create_temple_slate_roof_material(builder, Color("#465664"), Color("#596975"))
	var mat_slate_ridge := create_temple_pbr_stone_material(builder, Color("#6e777d"), 0.58, 0.88, "limestone-v3.webp", "coastal-rock.png", 0.40, 0.52, 0.04, y + 7.5, 0.24, false, 0.0, true)
	var mat_timber := create_temple_pbr_stone_material(builder, Color("#59402b"), 0.62, 0.88, "oak-v4.webp", "", 0.52, 0.48, 0.0, y + 7.5, 0.0, false, 0.0, false)
	# Platino cepillado y bronce dorado sobrio (sin blanco nuclear quemado)
	var mat_platinum_relief := StandardMaterial3D.new()
	mat_platinum_relief.albedo_color = Color("#b5c0ce")
	mat_platinum_relief.metallic = 0.72
	mat_platinum_relief.roughness = 0.34
	var mat_gold_muted := StandardMaterial3D.new()
	mat_gold_muted.albedo_color = Color("#b48f48")
	mat_gold_muted.metallic = 0.76
	mat_gold_muted.roughness = 0.36
	var mat_bronze_aged := StandardMaterial3D.new()
	mat_bronze_aged.albedo_color = Color("#8a6639")
	mat_bronze_aged.metallic = 0.78
	mat_bronze_aged.roughness = 0.36
	var mat_sconce_flame := create_temple_flame_material(1.05)
	var mat_iron: Material = builder.get("mat_iron")

	var col_height := 7.6
	var col_top_y := y + col_height # 34.6m

	# --------------------------------------------------------------------------
	# 2.1 CUATRO COLUMNAS MONUMENTALES ESCULPIDAS (SIEMPRE VISIBLES EN CUTAWAY!)
	#     Preservan exactamente las 4 posiciones y colisionadores canónicos.
	#     Detalles repetidos (32 estrías, 16 motivos capitel, 12 collares) en MultiMesh!
	# --------------------------------------------------------------------------
	var col_positions: Array[Vector3] = [
		Vector3(32.3, y, 62.55),
		Vector3(32.3, y, 76.45),
		Vector3(48.7, y, 62.55),
		Vector3(48.7, y, 76.45),
	]
	var col_ribs_mid_xfs: Array[Transform3D] = []
	var col_collars_mid_xfs: Array[Transform3D] = []
	var col_neck_bronze_xfs: Array[Transform3D] = []
	for ci in range(col_positions.size()):
		var cp: Vector3 = col_positions[ci]
		var col_grp := Node3D.new()
		col_grp.name = "ParthenonColumn_%d" % ci
		col_grp.position = cp
		parthenon.add_child(col_grp)

		# Basa escalonada en 3 cuerpos (plinto cuadrado + toro inferior + toro superior)
		_box(col_grp, "ParthenonColBaseLow_%d" % ci, Vector3(0.0, 0.16, 0.0), Vector3(1.56, 0.32, 1.56), mat_stone_dark)
		_box(col_grp, "ParthenonColPlinth_%d" % ci, Vector3(0.0, 0.44, 0.0), Vector3(1.32, 0.24, 1.32), mat_stone_mid)
		_cyl(col_grp, "ColBaseTorusLow_%d" % ci, Vector3(0.0, 0.64, 0.0), 0.60, 0.64, 0.18, mat_stone_noble, 16)
		_cyl(col_grp, "ColBaseTorusTop_%d" % ci, Vector3(0.0, 0.80, 0.0), 0.53, 0.58, 0.14, mat_stone_mid, 16)

		# Fuste acanalado en 4 tambores con ligera éntasis (r=0.50 abajo -> 0.43 arriba)
		var shaft := _cyl(col_grp, "ParthenonColShaft_%d" % ci, Vector3(0.0, 0.86 + (col_height - 1.72) * 0.5, 0.0), 0.43, 0.50, col_height - 1.72, mat_stone_noble, 16)
		for fl_i in range(8):
			var fang := (float(fl_i) / 8.0) * TAU
			var r_bas := Basis.from_euler(Vector3(0.0, -fang, 0.0)) * Basis.from_scale(Vector3(0.075, col_height - 1.85, 0.075))
			col_ribs_mid_xfs.append(Transform3D(r_bas, cp + Vector3(cos(fang) * 0.45, 0.86 + (col_height - 1.72) * 0.5, sin(fang) * 0.45)))

		# Anillos de junta entre tambores + astrágalo de bronce envejecido (batched)
		for ring_y in [2.35, 4.15, 5.95]:
			col_collars_mid_xfs.append(Transform3D(Basis.from_scale(Vector3(0.505, 0.12, 0.505)), cp + Vector3(0.0, ring_y, 0.0)))
		col_neck_bronze_xfs.append(Transform3D(Basis.from_scale(Vector3(0.475, 0.12, 0.475)), cp + Vector3(0.0, col_height - 0.96, 0.0)))

		# Capitel tallado monumental: equino acampanado + motivos alados + ábaco doble
		_cyl(col_grp, "ColEchinus_%d" % ci, Vector3(0.0, col_height - 0.70, 0.0), 0.68, 0.46, 0.42, mat_stone_noble, 16)
		for wing_side in [Vector3(0.58, 0.0, 0.0), Vector3(-0.58, 0.0, 0.0), Vector3(0.0, 0.0, 0.58), Vector3(0.0, 0.0, -0.58)]:
			var is_x := absf(wing_side.x) > 0.1
			var wsz := Vector3(0.14, 0.24, 0.72) if is_x else Vector3(0.72, 0.24, 0.14)
			col_ribs_mid_xfs.append(Transform3D(Basis.from_scale(wsz), cp + Vector3(wing_side.x, col_height - 0.62, wing_side.z)))
		_box(col_grp, "ParthenonColAbacusLow_%d" % ci, Vector3(0.0, col_height - 0.36, 0.0), Vector3(1.38, 0.24, 1.38), mat_stone_noble)
		_box(col_grp, "ParthenonColAbacus_%d" % ci, Vector3(0.0, col_height - 0.14, 0.0), Vector3(1.52, 0.28, 1.52), mat_stone_mid)

		# Aplique de antorcha ceremonial de bronce y hierro con llama viva animada
		var inward_x := 0.56 if cp.x < 40.5 else -0.56
		_box(col_grp, "PillarSconceMount_%d" % ci, Vector3(inward_x, 3.20, 0.0), Vector3(0.18, 0.44, 0.22), mat_iron, false)
		_box(col_grp, "PillarSconceArm_%d" % ci, Vector3(inward_x * 1.18, 3.30, 0.0), Vector3(0.28, 0.08, 0.08), mat_bronze_aged, false)
		_cyl(col_grp, "PillarSconceCup_%d" % ci, Vector3(inward_x * 1.36, 3.44, 0.0), 0.13, 0.09, 0.16, mat_bronze_aged, 10, false)
		var p_flm := _spawn_temple_flame(col_grp, "PillarSconceFlame_%d" % ci, Vector3(inward_x * 1.36, 3.52, 0.0), Vector3(0.22, 0.34, 0.22), mat_sconce_flame)
		p_flm.add_to_group("night_flame")
		var p_lt := OmniLight3D.new()
		p_lt.name = "ParthenonPillarLight_%d" % ci
		p_lt.position = Vector3(inward_x * 1.58, 3.92, 0.0)
		p_lt.light_color = Color(1.0, 0.60, 0.22)
		p_lt.light_energy = 1.85
		p_lt.omni_range = 7.4
		p_lt.omni_attenuation = 1.85
		col_grp.add_child(p_lt)
		builder.call("register_flame_fx", p_flm, p_lt, false)

		SceneEnhancer.add_cyl_collider(parthenon, cp + Vector3(0.0, 1.6, 0.0), 0.68, 3.2)
		SceneEnhancer.tag_camera_occluder(shaft)

	_emit_box_mm(parthenon, "MM_ParthenonColFlutesAndMotifs", col_ribs_mid_xfs, mat_stone_mid, false)
	_emit_cyl_mm(parthenon, "MM_ParthenonColCollars", col_collars_mid_xfs, mat_stone_mid, 14, false)
	_emit_cyl_mm(parthenon, "MM_ParthenonColNeckRings", col_neck_bronze_xfs, mat_bronze_aged, 14, false)

	# --------------------------------------------------------------------------
	# 2.2 MURO TRASERO NORTE CON MARCO ARQUITECTÓNICO Y HORNACINA PROFUNDA DE CONTRASTE
	#     La hornacina interior oscura (basalto/lapislázuli tallado) hace que la silueta
	#     de la estatua de Bahamut y de Runara destaquen con jerarquía HD-2D limpia!
	# --------------------------------------------------------------------------
	var rear_wall := Node3D.new()
	rear_wall.name = "TempleRearSanctuaryWall"
	parthenon.add_child(rear_wall)
	var z_rear := 63.48
	_box(rear_wall, "RearWallDado", Vector3(40.5, y + 0.48, z_rear), Vector3(14.6, 0.96, 0.56), mat_stone_mid)
	_box(rear_wall, "RearWallDadoCap", Vector3(40.5, y + 1.00, z_rear + 0.06), Vector3(14.8, 0.14, 0.68), mat_stone_noble)
	for side_x_v in [-1.0, 1.0]:
		var side_x := float(side_x_v)
		var outer_pil_x := 40.5 + side_x * 6.95
		_box(rear_wall, "RearOuterPilaster_%s" % ("W" if side_x < 0.0 else "E"), Vector3(outer_pil_x, y + 3.80, z_rear + 0.02), Vector3(0.84, 5.75, 0.56), mat_stone_mid)
		_box(rear_wall, "RearOuterPilasterCap_%s" % ("W" if side_x < 0.0 else "E"), Vector3(outer_pil_x, y + 6.72, z_rear + 0.08), Vector3(1.02, 0.26, 0.68), mat_stone_noble)
		var wing_x := 40.5 + side_x * 5.05
		_box(rear_wall, "RearWallString_%s" % ("W" if side_x < 0.0 else "E"), Vector3(wing_x, y + 3.65, z_rear + 0.04), Vector3(3.15, 0.20, 0.36), mat_stone_noble)
		_box(rear_wall, "RearWallUpperFrieze_%s" % ("W" if side_x < 0.0 else "E"), Vector3(wing_x, y + 6.45, z_rear + 0.02), Vector3(3.30, 0.44, 0.44), mat_stone_mid)
		var pil_x := 40.5 + side_x * 3.15
		_box(rear_wall, "RearNichePilaster_%s" % ("W" if side_x < 0.0 else "E"), Vector3(pil_x, y + 3.85, z_rear + 0.14), Vector3(0.68, 5.65, 0.54), mat_stone_noble)
		_box(rear_wall, "RearNichePilasterBase_%s" % ("W" if side_x < 0.0 else "E"), Vector3(pil_x, y + 1.24, z_rear + 0.18), Vector3(0.84, 0.34, 0.64), mat_stone_dark)
		_box(rear_wall, "RearNichePilasterCap_%s" % ("W" if side_x < 0.0 else "E"), Vector3(pil_x, y + 6.66, z_rear + 0.20), Vector3(0.88, 0.28, 0.68), mat_stone_noble)
		# Filetes verticales de bronce envejecido enmarcando la estela oscura central
		_box(rear_wall, "RearNicheBronzeTrim_%s" % ("W" if side_x < 0.0 else "E"), Vector3(40.5 + side_x * 1.46, y + 3.78, z_rear + 0.17), Vector3(0.10, 4.65, 0.10), mat_bronze_aged, false)
	_box(rear_wall, "RearNicheLintel", Vector3(40.5, y + 6.96, z_rear + 0.14), Vector3(7.30, 0.50, 0.72), mat_stone_noble)
	_box(rear_wall, "RearNicheCornice", Vector3(40.5, y + 7.30, z_rear + 0.22), Vector3(7.65, 0.22, 0.86), mat_stone_mid)
	# Estela sagrada en piedra oscura azul-pizarra (máxima legibilidad de Bahamut y Runara!)
	_box(rear_wall, "RearNicheSteleFrame", Vector3(40.5, y + 3.75, z_rear + 0.02), Vector3(3.32, 5.05, 0.24), mat_stone_dark, false)
	_box(rear_wall, "RearNicheSteleInner", Vector3(40.5, y + 3.75, z_rear + 0.11), Vector3(2.74, 4.45, 0.14), mat_niche_deep, false)
	_box(rear_wall, "RearNicheSteleArchCap", Vector3(40.5, y + 6.32, z_rear + 0.14), Vector3(3.55, 0.28, 0.36), mat_stone_noble, false)
	# Emblema escultórico del Dragón de Platino en platino cepillado y bronce (cero quemado blanco!)
	var niche_crest := Node3D.new()
	niche_crest.name = "RearNichePlatinumCrest"
	niche_crest.position = Vector3(40.5, y + 5.18, z_rear + 0.24)
	rear_wall.add_child(niche_crest)
	var crest_backing := _cyl(niche_crest, "CrestMedallionBack", Vector3(0.0, 0.0, -0.02), 0.54, 0.56, 0.08, mat_bronze_aged, 8, false)
	crest_backing.rotation.x = PI * 0.5
	var diamond := _box(niche_crest, "CrestShield", Vector3(0.0, 0.0, 0.03), Vector3(0.56, 0.56, 0.08), mat_platinum_relief, false)
	diamond.rotation.z = PI * 0.25
	for ws_v in [-1.0, 1.0]:
		var ws := float(ws_v)
		var wing_a := _box(niche_crest, "CrestWingA_%d" % int(ws), Vector3(ws * 0.72, 0.13, 0.02), Vector3(0.92, 0.13, 0.07), mat_platinum_relief, false)
		wing_a.rotation.z = ws * 0.26
		var wing_b := _box(niche_crest, "CrestWingB_%d" % int(ws), Vector3(ws * 0.62, -0.07, 0.02), Vector3(0.72, 0.10, 0.06), mat_gold_muted, false)
		wing_b.rotation.z = ws * 0.12

	# --------------------------------------------------------------------------
	# 2.3 GRUPO DE CUBIERTA INDEPENDIENTE PARA CUTAWAY (TempleRoofCutawayGroup)
	# --------------------------------------------------------------------------
	var roof_grp := Node3D.new()
	roof_grp.name = "TempleRoofCutawayGroup"
	parthenon.add_child(roof_grp)

	var triglyph_xfs: Array[Transform3D] = []
	for cz_beam in [62.55, 76.45]:
		var sgn_z := -1.0 if cz_beam < 69.5 else 1.0
		_box(roof_grp, "ArchitraveNS_%d" % int(cz_beam), Vector3(40.5, col_top_y + 0.34, cz_beam), Vector3(18.0, 0.68, 1.18), mat_stone_noble)
		_box(roof_grp, "FriezeNS_%d" % int(cz_beam), Vector3(40.5, col_top_y + 0.90, cz_beam), Vector3(17.9, 0.48, 1.12), mat_stone_mid)
		_box(roof_grp, "CorniceNS_%d" % int(cz_beam), Vector3(40.5, col_top_y + 1.28, cz_beam), Vector3(18.9, 0.30, 1.62), mat_stone_noble)
		for tx in range(9):
			var tri_x := lerpf(32.4, 48.6, float(tx) / 8.0)
			triglyph_xfs.append(Transform3D(Basis.from_scale(Vector3(0.46, 0.44, 0.14)), Vector3(tri_x, col_top_y + 0.90, cz_beam + sgn_z * 0.60)))
	for cx_beam in [32.3, 48.7]:
		var sgn_x := -1.0 if cx_beam < 40.5 else 1.0
		_box(roof_grp, "ArchitraveEW_%d" % int(cx_beam), Vector3(cx_beam, col_top_y + 0.34, 69.5), Vector3(1.18, 0.68, 15.2), mat_stone_noble)
		_box(roof_grp, "FriezeEW_%d" % int(cx_beam), Vector3(cx_beam, col_top_y + 0.90, 69.5), Vector3(1.12, 0.48, 15.1), mat_stone_mid)
		_box(roof_grp, "CorniceEW_%d" % int(cx_beam), Vector3(cx_beam, col_top_y + 1.28, 69.5), Vector3(1.62, 0.30, 16.0), mat_stone_noble)
		for tz in range(7):
			var tri_z := lerpf(63.2, 75.8, float(tz) / 6.0)
			triglyph_xfs.append(Transform3D(Basis.from_scale(Vector3(0.14, 0.44, 0.46)), Vector3(cx_beam + sgn_x * 0.60, col_top_y + 0.90, tri_z)))
	_emit_box_mm(roof_grp, "MM_TempleTriglyphs", triglyph_xfs, mat_stone_dark, false)

	var tie_beam_xfs: Array[Transform3D] = []
	for bx_t in [35.0, 37.8, 40.5, 43.2, 46.0]:
		tie_beam_xfs.append(Transform3D(Basis.from_scale(Vector3(0.32, 0.38, 14.2)), Vector3(float(bx_t), col_top_y + 0.92, 69.5)))
	_emit_box_mm(roof_grp, "MM_TempleTieBeams", tie_beam_xfs, mat_timber, true)

	# --------------------------------------------------------------------------
	# 2.4 FRONTÓN PÉTREO TRIANGULAR REAL + RELIEVE DEL DRAGÓN DE PLATINO (ESTE Y OESTE)
	# --------------------------------------------------------------------------
	var ped_base_y := col_top_y + 1.42 # 36.02m
	var roof_half_z := 8.65
	var gable_half_z := 7.65
	var slope_angle := 0.315
	var ridge_rise := gable_half_z * tan(slope_angle)
	var ridge_y := ped_base_y + ridge_rise

	var tympanum_mesh := _make_pediment_triangle_mesh(gable_half_z * 2.0, ridge_rise, 0.72)
	var mat_tympanum := create_temple_pbr_stone_material(builder, Color("#c7beab"), 0.50, 0.82, "limestone-v3.webp", "ashlar-v4.webp", 0.38, 0.50, 0.02, ped_base_y, 0.12, false, 0.0, true)
	for ped_cfg in [[32.3, -1.0, "West"], [48.7, 1.0, "East"]]:
		var px: float = float(ped_cfg[0])
		var sgn_x: float = float(ped_cfg[1])
		var ptag: String = str(ped_cfg[2])
		# Tímpano triangular macizo en piedra tallada (doble cara garantizada en Este y Oeste)
		var tymp := MeshInstance3D.new()
		tymp.name = "TempleTympanum_%s" % ptag
		tymp.mesh = tympanum_mesh
		tymp.material_override = mat_tympanum
		tymp.position = Vector3(px + sgn_x * 0.04, ped_base_y, 69.5)
		tymp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		roof_grp.add_child(tymp)

		# Cornisas rampantes (geison) enmarcando el frontón limpiamente por debajo del tablero de cubierta
		var raking_len := sqrt(gable_half_z * gable_half_z + ridge_rise * ridge_rise) + 0.55
		for sz_sv in [-1.0, 1.0]:
			var sz_s := float(sz_sv)
			var r_mid_z := 69.5 + sz_s * (gable_half_z * 0.5)
			var r_mid_y := ridge_y - (gable_half_z * 0.5) * tan(slope_angle) + 0.08
			var rc := _box(roof_grp, "PedimentRakingCornice_%s_%s" % [ptag, "N" if sz_s < 0.0 else "S"], Vector3(px + sgn_x * 0.24, r_mid_y, r_mid_z), Vector3(0.76, 0.28, raking_len), mat_stone_noble)
			rc.rotation.x = sz_s * slope_angle
		# Moldura horizontal inferior del tímpano
		_box(roof_grp, "PedimentSill_%s" % ptag, Vector3(px + sgn_x * 0.30, ped_base_y + 0.08, 69.5), Vector3(0.42, 0.20, gable_half_z * 2.0 + 0.20), mat_stone_noble)

		# Relieve escultórico integrado del Dragón de Platino (Bahamut) en piedra noble y platino discreto
		var emb := Node3D.new()
		emb.name = "PedimentBahamutEmblem_%s" % ptag
		emb.position = Vector3(px + sgn_x * 0.36, ped_base_y + 1.02, 69.5)
		roof_grp.add_child(emb)

		# Medallón octogonal tallado en piedra (marco arquitectónico sin glow artificial)
		var ring_stone := _cyl(emb, "EmblemStoneRing", Vector3.ZERO, 0.80, 0.84, 0.16, mat_stone_noble, 8, false)
		ring_stone.rotation.z = PI * 0.5
		var ring_inner := _cyl(emb, "EmblemInnerBacking", Vector3(sgn_x * 0.04, 0.0, 0.0), 0.64, 0.64, 0.14, mat_stone_dark, 8, false)
		ring_inner.rotation.z = PI * 0.5
		# Silueta esculpida en bajorrelieve: escudo + cabeza/cuello erguido + 2 pares de alas extendidas en platino y latón sobrio
		var shield := _box(emb, "DragonCrestCore", Vector3(sgn_x * 0.10, 0.0, 0.0), Vector3(0.10, 0.72, 0.72), mat_platinum_relief, false)
		shield.rotation.x = PI * 0.25
		_box(emb, "DragonNeck", Vector3(sgn_x * 0.14, 0.14, 0.0), Vector3(0.10, 0.58, 0.22), mat_platinum_relief, false)
		var head_b := _box(emb, "DragonHead", Vector3(sgn_x * 0.16, 0.44, 0.04), Vector3(0.10, 0.22, 0.32), mat_platinum_relief, false)
		head_b.rotation.x = -0.22
		for w_side_v in [-1.0, 1.0]:
			var w_side := float(w_side_v)
			# Alas principales desplegadas siguiendo la pendiente del frontón (0% intersección con el techo!)
			var w1 := _box(emb, "DragonWingUpper_%d" % int(w_side), Vector3(sgn_x * 0.11, 0.14, w_side * 1.48), Vector3(0.12, 0.26, 2.05), mat_platinum_relief, false)
			w1.rotation.x = w_side * 0.28
			var w2 := _box(emb, "DragonWingMid_%d" % int(w_side), Vector3(sgn_x * 0.10, -0.14, w_side * 1.75), Vector3(0.10, 0.20, 2.55), mat_stone_noble, false)
			w2.rotation.x = w_side * 0.16
			var w3 := _box(emb, "DragonWingTip_%d" % int(w_side), Vector3(sgn_x * 0.10, -0.40, w_side * 2.15), Vector3(0.09, 0.15, 2.75), mat_gold_muted, false)
			w3.rotation.x = w_side * 0.06
			# Estrellas discretas en los ángulos del tímpano
			var star := _box(emb, "PedimentStar_%d" % int(w_side), Vector3(sgn_x * 0.09, -0.42, w_side * 4.35), Vector3(0.08, 0.32, 0.32), mat_platinum_relief, false)
			star.rotation.x = PI * 0.25

	# --------------------------------------------------------------------------
	# 2.5 CUBIERTA ESCALONADA DE TEJAS DE PIZARRA/PIEDRA, ALEROS, PARES Y CUMBRERA
	# --------------------------------------------------------------------------
	var roof_span_x := 19.6 # Aleros generosos E/O protegiendo los frontones
	var slope_len := sqrt(roof_half_z * roof_half_z + (roof_half_z * tan(slope_angle)) * (roof_half_z * tan(slope_angle)))
	var tile_courses := 9
	var course_depth := (slope_len / float(tile_courses)) * 1.20

	var tile_xfs_a: Array[Transform3D] = []
	var tile_xfs_b: Array[Transform3D] = []
	var rib_xfs: Array[Transform3D] = []
	var rafter_xfs: Array[Transform3D] = []

	for side_z in [-1.0, 1.0]:
		var sgn := float(side_z)
		var stag := "N" if sgn < 0.0 else "S"
		var mid_dist := roof_half_z * 0.50
		var mid_y := ridge_y - mid_dist * tan(slope_angle)
		var mid_z := 69.5 + sgn * mid_dist

		# Tablero estructural base bajo las tejas (evita rendijas de luz desde abajo)
		var deck := _box(roof_grp, "ParthenonRoofDeck_%s" % stag, Vector3(40.5, mid_y + 0.02, mid_z), Vector3(roof_span_x - 0.18, 0.18, slope_len), mat_timber)
		deck.rotation.x = sgn * slope_angle
		SceneEnhancer.tag_camera_occluder(deck)

		# 9 hiladas solapadas de losas de pizarra volcánica azul-gris con variación tonal sutil
		# (Basis.from_euler * Basis.from_scale aplica escala LOCAL antes de rotar -> cero cizallamiento!)
		for ci in range(tile_courses):
			var frac := (float(ci) + 0.5) / float(tile_courses)
			var c_dist := frac * roof_half_z
			var cy := ridge_y - c_dist * tan(slope_angle) + 0.20 + (0.015 if ci % 2 == 0 else 0.0)
			var cz := 69.5 + sgn * c_dist
			var c_bas := Basis.from_euler(Vector3(sgn * (slope_angle - 0.025), 0.0, 0.0)) * Basis.from_scale(Vector3(roof_span_x, 0.10, course_depth))
			if ci % 2 == 0:
				tile_xfs_a.append(Transform3D(c_bas, Vector3(40.5, cy, cz)))
			else:
				tile_xfs_b.append(Transform3D(c_bas, Vector3(40.5, cy, cz)))

		# 11 imbrices / tapajuntas longitudinales discretos de pizarra-caliza (sin efecto chapa metálica)
		for ri in range(11):
			var rx := lerpf(31.2, 49.8, float(ri) / 10.0)
			var r_bas := Basis.from_euler(Vector3(sgn * slope_angle, 0.0, 0.0)) * Basis.from_scale(Vector3(0.15, 0.09, slope_len + 0.04))
			rib_xfs.append(Transform3D(r_bas, Vector3(rx, mid_y + 0.24, mid_z)))

		# 13 pares / canecillos de madera oscura visibles bajo el alero saliente
		for rfi in range(13):
			var rfx := lerpf(31.4, 49.6, float(rfi) / 12.0)
			var rf_bas := Basis.from_euler(Vector3(sgn * slope_angle, 0.0, 0.0)) * Basis.from_scale(Vector3(0.18, 0.22, slope_len + 0.22))
			rafter_xfs.append(Transform3D(rf_bas, Vector3(rfx, mid_y - 0.14, mid_z)))

		# Cornisa/fascia de alero con antefijas pétreas discretas
		var eave_z := 69.5 + sgn * (roof_half_z + 0.02)
		var eave_y := ridge_y - roof_half_z * tan(slope_angle) + 0.10
		_box(roof_grp, "TempleEaveFascia_%s" % stag, Vector3(40.5, eave_y, eave_z), Vector3(roof_span_x + 0.16, 0.26, 0.22), mat_stone_noble)

	var bm_unit := BoxMesh.new()
	bm_unit.size = Vector3.ONE
	var empty_roof_cols: Array[Color] = []
	var mm_ta: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_TempleSlateTilesA", bm_unit, mat_slate_a, tile_xfs_a, empty_roof_cols)
	mm_ta.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	roof_grp.add_child(mm_ta)
	var mm_tb: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_TempleSlateTilesB", bm_unit, mat_slate_b, tile_xfs_b, empty_roof_cols)
	mm_tb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	roof_grp.add_child(mm_tb)
	var mm_ribs: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_TempleRoofImbrices", bm_unit, mat_slate_ridge, rib_xfs, empty_roof_cols)
	mm_ribs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	roof_grp.add_child(mm_ribs)
	var mm_raf: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_TempleRoofRafters", bm_unit, mat_timber, rafter_xfs, empty_roof_cols)
	mm_raf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof_grp.add_child(mm_raf)

	# Cumbrera monumental escalonada en piedra clara + remates acróteras esculpidos (reemplaza cilindros dorados simples)
	_box(roof_grp, "ParthenonRidgeBeam", Vector3(40.5, ridge_y + 0.24, 69.5), Vector3(roof_span_x + 0.34, 0.36, 0.78), mat_stone_noble)
	_box(roof_grp, "ParthenonRidgeCap", Vector3(40.5, ridge_y + 0.48, 69.5), Vector3(roof_span_x + 0.46, 0.18, 0.52), mat_slate_ridge)

	# Acróteras pétreas talladas (2 cimeras de cumbrera con cresta platino + 4 esquineras de alero)
	for ax in [31.2, 49.8]:
		var ac := Node3D.new()
		ac.name = "TempleRidgeAcroterion_%d" % int(ax)
		ac.position = Vector3(float(ax), ridge_y + 0.56, 69.5)
		roof_grp.add_child(ac)
		_box(ac, "Base", Vector3(0.0, 0.14, 0.0), Vector3(0.64, 0.28, 0.74), mat_stone_noble)
		var fan := _box(ac, "Crest", Vector3(0.0, 0.54, 0.0), Vector3(0.22, 0.58, 0.58), mat_stone_noble)
		fan.rotation.x = PI * 0.25
		var inlay := _box(ac, "PlatinumCore", Vector3(0.0, 0.54, 0.0), Vector3(0.28, 0.32, 0.32), mat_platinum_relief, false)
		inlay.rotation.x = PI * 0.25
	var eave_corner_y := ridge_y - roof_half_z * tan(slope_angle) + 0.24
	for cx_a in [31.1, 49.9]:
		for cz_a in [69.5 - roof_half_z, 69.5 + roof_half_z]:
			var ca := Node3D.new()
			ca.name = "TempleCornerAcroterion_%d_%d" % [int(cx_a), int(cz_a)]
			ca.position = Vector3(float(cx_a), eave_corner_y, float(cz_a))
			roof_grp.add_child(ca)
			_box(ca, "Plinth", Vector3(0.0, 0.14, 0.0), Vector3(0.52, 0.28, 0.52), mat_stone_noble)
			_box(ca, "Finial", Vector3(0.0, 0.42, 0.0), Vector3(0.28, 0.36, 0.28), mat_slate_ridge)

	return roof_grp

# Prisma triangular limpio para el tímpano del frontón
static func _make_pediment_triangle_mesh(span_z: float, ridge_h: float, thickness_x: float) -> ArrayMesh:
	var hz := span_z * 0.5
	var hx := thickness_x * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var a0 := Vector3(-hx, 0.0, -hz)
	var b0 := Vector3(-hx, 0.0, hz)
	var c0 := Vector3(-hx, ridge_h, 0.0)
	var a1 := Vector3(hx, 0.0, -hz)
	var b1 := Vector3(hx, 0.0, hz)
	var c1 := Vector3(hx, ridge_h, 0.0)
	# Cara -X (Oeste): normal hacia -X (sentido horario visto desde -X)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a0)
	st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(c0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b0)
	# Cara +X (Este): normal hacia +X (sentido horario visto desde +X)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(b1)
	st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(c1)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(a1)
	# Base y caras inclinadas (winding hacia el exterior)
	for q in [[a0, b0, b1, a1], [a1, c1, c0, a0], [b0, c0, c1, b1]]:
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(q[0])
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(q[1])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(q[2])
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(q[0])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(q[2])
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(q[3])
	st.generate_normals()
	return st.commit()

# ==============================================================================
# FASE 3 — INTERIOR SAGRADO A5 (PAVIMENTO CEREMONIAL, ALTAR ESCALONADO,
#          BRASEROS ESCULPIDOS, OFRENDAS Y MOTAS AMBIENTALES)
# ==============================================================================
static func build_a5_sacred_interior(builder: Node3D, a5_node: Node3D, y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202611233

	var interior := Node3D.new()
	interior.name = "A5_SacredInterior"
	a5_node.add_child(interior)

	var mat_stone_pale := create_temple_pbr_stone_material(builder, Color("#cec4b0"), 0.46, 0.80, "limestone-v3.webp", "ashlar-v4.webp", 0.36, 0.48, 0.03, y, 0.0, false, 0.45, false)
	var mat_stone_inlay := create_temple_pbr_stone_material(builder, Color("#8b949e"), 0.44, 0.78, "ashlar-v4.webp", "limestone-v3.webp", 0.42, 0.46, 0.06, y, 0.0, false, 0.55, false)
	var mat_stone_border := create_temple_pbr_stone_material(builder, Color("#5c636b"), 0.50, 0.84, "basalt-coastal-albedo-v1.webp", "ashlar-v4.webp", 0.38, 0.56, 0.05, y, 0.0, false, 0.25, false)
	var mat_carpet_blue := create_temple_tapestry_material(builder, Vector2(44.65, 69.50), Vector2(2.68, 0.95))
	var mat_carpet_trim := StandardMaterial3D.new()
	mat_carpet_trim.albedo_color = Color("#b89a56")
	mat_carpet_trim.roughness = 0.54
	mat_carpet_trim.metallic = 0.48
	var mat_ember_bed := create_temple_ember_bed_material()
	var mat_charcoal := StandardMaterial3D.new()
	mat_charcoal.albedo_color = Color("#1e1816")
	mat_charcoal.roughness = 0.96
	var mat_urn_laurel := StandardMaterial3D.new()
	mat_urn_laurel.albedo_color = Color("#466039")
	mat_urn_laurel.roughness = 0.84
	mat_urn_laurel.backlight_enabled = true
	mat_urn_laurel.backlight = Color(0.10, 0.16, 0.07)
	mat_urn_laurel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_platinum_trim := StandardMaterial3D.new()
	mat_platinum_trim.albedo_color = Color("#c4ceda")
	mat_platinum_trim.metallic = 0.70
	mat_platinum_trim.roughness = 0.30
	var mat_bronze_aged := StandardMaterial3D.new()
	mat_bronze_aged.albedo_color = Color("#8c673a")
	mat_bronze_aged.metallic = 0.78
	mat_bronze_aged.roughness = 0.34
	var mat_temple_flame := create_temple_flame_material(1.12)
	var mat_candle_flame := create_temple_flame_material(1.05)
	var mat_bronze: Material = mat_bronze_aged
	var mat_gold: Material = builder.get("mat_gold")
	var mat_iron: Material = builder.get("mat_iron")
	var mat_flame: Material = builder.get("mat_flame")
	var mat_pottery: Material = builder.get("_mat_pottery_glb") if builder.get("_mat_pottery_glb") else builder.get("mat_cloth_warm")

	# --------------------------------------------------------------------------
	# 3.1 PAVIMENTO CEREMONIAL CON JERARQUÍA ESPACIAL (EJE DE ENTRADA + CENEFAS)
	#     Asentado a y+0.016..0.034m sin alterar navegación ni provocar z-fighting
	# --------------------------------------------------------------------------
	# Cenefa perimetral sobria de piedra azulada enmarcando el recinto sagrado (x=33.7..47.3, z=63.4..75.6)
	_box(interior, "SanctuaryBorderN", Vector3(40.5, y + 0.016, 63.55), Vector3(13.6, 0.022, 0.42), mat_stone_border, false)
	_box(interior, "SanctuaryBorderS", Vector3(40.5, y + 0.016, 75.45), Vector3(13.6, 0.022, 0.42), mat_stone_border, false)
	_box(interior, "SanctuaryBorderW", Vector3(33.90, y + 0.016, 69.50), Vector3(0.42, 0.022, 11.6), mat_stone_border, false)
	_box(interior, "SanctuaryBorderE_S", Vector3(47.10, y + 0.016, 72.30), Vector3(0.42, 0.022, 6.0), mat_stone_border, false)

	# Eje ceremonial desde la llegada de la escalinata este (x=48.8, z=66.0) girando al corazón del altar (40.5, 69.5)
	_box(interior, "CeremonialEntryThreshold", Vector3(48.35, y + 0.020, 66.0), Vector3(2.45, 0.028, 3.65), mat_stone_pale, false)
	_box(interior, "CeremonialAxisEast", Vector3(45.10, y + 0.018, 67.6), Vector3(4.30, 0.024, 2.30), mat_stone_pale, false)
	# Tapiz/corredor ceremonial sobrio azul-pizarra con ribete dorado frente al altar (eje de oración este-oeste)
	_box(interior, "CeremonialRunnerBorder", Vector3(44.65, y + 0.028, 69.50), Vector3(5.60, 0.016, 2.18), mat_carpet_trim, false)
	_box(interior, "CeremonialRunnerCloth", Vector3(44.65, y + 0.034, 69.50), Vector3(5.36, 0.014, 1.90), mat_carpet_blue, false)

	# Rosetón / octógono pavimentado sagrado bajo la estatua de Bahamut (radio 3.1m, centrado en 40.5, 69.5)
	_cyl(interior, "SanctuaryOctagonOuter", Vector3(40.5, y + 0.018, 69.5), 3.35, 3.42, 0.028, mat_stone_border, 8, false)
	_cyl(interior, "SanctuaryOctagonMid", Vector3(40.5, y + 0.025, 69.5), 2.98, 3.04, 0.024, mat_stone_pale, 8, false)
	_cyl(interior, "SanctuaryOctagonInlay", Vector3(40.5, y + 0.032, 69.5), 2.48, 2.52, 0.018, mat_stone_inlay, 8, false)
	# 8 líneas radiales de piedra pálida convergiendo hacia el altar
	for ri in range(4):
		var rad_bar := _box(interior, "SanctuaryRadial_%d" % ri, Vector3(40.5, y + 0.035, 69.5), Vector3(5.75, 0.012, 0.14), mat_stone_pale, false)
		rad_bar.rotation.y = float(ri) * (PI * 0.25)

	# --------------------------------------------------------------------------
	# 3.2 ESTRADO ESCALONADO Y MESA DE OFRENDAS PARA BAHAMUT (PRESERVA ESTATUA + [T])
	#     La estatua .glb (A5__Stone_Bahamut_Quiet_Limestone) está centrada en
	#     (40.5, 27.0, 69.5) con zócalo original ~2.0m x 2.0m. Lo arropamos con
	#     gradas anchas, molduras y altar votivo frontal sin enterrar ni tapar la talla!
	# --------------------------------------------------------------------------
	var dais := Node3D.new()
	dais.name = "BahamutSacredDais"
	dais.position = Vector3(40.5, y, 69.5)
	interior.add_child(dais)

	# Grada inferior octogonal (pisable/baja, h=0.14m) + grada moldurada arropando el plinto original
	_cyl(dais, "DaisStepLower", Vector3(0.0, 0.07, 0.0), 2.38, 2.48, 0.14, mat_stone_pale, 8)
	_cyl(dais, "DaisStepTrim", Vector3(0.0, 0.15, 0.0), 2.24, 2.30, 0.04, mat_stone_inlay, 8, false)
	# Esquinas talladas con relieves de platino rodeando el zócalo existente de la estatua (sin subir más de 0.34m)
	_box(dais, "DaisPlinthCollar", Vector3(0.0, 0.22, 0.0), Vector3(2.44, 0.18, 2.44), mat_stone_pale)
	_box(dais, "DaisPlinthPlatinumBand", Vector3(0.0, 0.32, 0.0), Vector3(2.48, 0.05, 2.48), mat_platinum_trim, false)
	for dc in [Vector2(-1.18, -1.18), Vector2(1.18, -1.18), Vector2(-1.18, 1.18), Vector2(1.18, 1.18)]:
		_box(dais, "DaisCornerPost_%d_%d" % [int(dc.x * 10.0), int(dc.y * 10.0)], Vector3(dc.x, 0.28, dc.y), Vector3(0.28, 0.34, 0.28), mat_stone_border)

	# 4 hendiduras cardinales (N/S/E/O) talladas en el pedestal de Bahamut para ofrendas de incienso (canon p. 11)
	for card in [
		["N", Vector3(0.0, 0.32, -1.24), Vector3(0.42, 0.10, 0.14), Vector3(0.0, 0.0, 0.0)],
		["S", Vector3(0.0, 0.32, 1.24), Vector3(0.42, 0.10, 0.14), Vector3(0.0, PI, 0.0)],
		["W", Vector3(-1.24, 0.32, 0.0), Vector3(0.14, 0.10, 0.42), Vector3(0.0, PI * 0.5, 0.0)],
		["E", Vector3(1.24, 0.32, 0.0), Vector3(0.14, 0.10, 0.42), Vector3(0.0, -PI * 0.5, 0.0)],
	]:
		var ctag: String = str(card[0])
		var cpos: Vector3 = card[1]
		var csz: Vector3 = card[2]
		_box(dais, "CardinalIncenseSlot_%s" % ctag, cpos, csz, mat_stone_border, false)
		_box(dais, "CardinalIncenseTray_%s" % ctag, cpos + Vector3(0.0, 0.045, 0.0), Vector3(csz.x * 0.72, 0.035, csz.z * 0.72), mat_bronze, false)
		var stick := _cyl(dais, "CardinalIncenseStick_%s" % ctag, cpos + Vector3(0.0, 0.11, 0.0), 0.010, 0.012, 0.14, mat_charcoal, 6, false)
		stick.rotation.z = 0.28 if ctag in ["N", "S"] else 0.0
		stick.rotation.x = 0.28 if ctag in ["W", "E"] else 0.0
		_cyl(dais, "CardinalIncenseEmber_%s" % ctag, cpos + Vector3(0.0, 0.17, 0.0), 0.014, 0.014, 0.022, mat_flame, 6, false)

	# Útiles de albañilería de Varnoth junto al zócalo norte-oeste del templo (encaja con su rutina retreat_masonry sin obstruir paso)
	var mason_kit := Node3D.new()
	mason_kit.name = "A5_VarnothMasonryKit"
	mason_kit.position = Vector3(35.44, y, 66.55)
	interior.add_child(mason_kit)
	_box(mason_kit, "DressedAshlarBlock", Vector3(0.0, 0.16, 0.0), Vector3(0.62, 0.32, 0.42), mat_stone_pale)
	var mallet_head := _box(mason_kit, "MasonMalletHead", Vector3(-0.14, 0.36, 0.04), Vector3(0.16, 0.09, 0.09), mat_iron, false)
	var mallet_handle := _cyl(mason_kit, "MasonMalletHandle", Vector3(-0.04, 0.35, 0.04), 0.020, 0.022, 0.24, mat_bronze, 7, false)
	mallet_handle.rotation.z = PI * 0.5
	var resting_chisel := _box(mason_kit, "MasonChisel", Vector3(0.14, 0.335, -0.05), Vector3(0.22, 0.025, 0.035), mat_iron, false)
	for prop: Node3D in [mallet_head, mallet_handle, resting_chisel]:
		prop.add_to_group("dynamic_prop")
	_cyl(mason_kit, "MortarBucket", Vector3(0.46, 0.16, 0.06), 0.14, 0.11, 0.32, mat_stone_border, 10)
	SceneEnhancer.add_box_collider(mason_kit, Vector3(0.16, 0.20, 0.0), Vector3(0.95, 0.40, 0.52))
	var mkip := SceneEnhancer._attach_interactive_prop(mason_kit, "table", "Sillar y herramientas de Varnoth", "[T] Examinar trabajo de albañilería", Vector3.ZERO, "n", "Bloque de caliza recién labrado, mazo y cincel: Varnoth restaura cada grieta que abre el salitre en el templo.")
	mkip.interact_radius = 2.25

	# Mesa/Ara de ofrendas situada delante del altar hacia la entrada este (x=42.85, z=69.5)
	var offering := Node3D.new()
	offering.name = "BahamutOfferingAltar"
	offering.position = Vector3(42.75, y, 69.5)
	interior.add_child(offering)
	_box(offering, "OfferingBase", Vector3(0.0, 0.10, 0.0), Vector3(0.92, 0.20, 1.72), mat_stone_border)
	_box(offering, "OfferingShaft", Vector3(0.0, 0.48, 0.0), Vector3(0.68, 0.62, 1.42), mat_stone_pale)
	_box(offering, "OfferingTableTop", Vector3(0.0, 0.84, 0.0), Vector3(0.98, 0.12, 1.78), mat_stone_pale)
	_box(offering, "OfferingPlatinumInlay", Vector3(0.0, 0.905, 0.0), Vector3(0.76, 0.02, 1.48), mat_platinum_trim, false)
	# Cuenco ceremonial de ofrendas + 2 candelabros votivos + pergamino sagrado
	var offering_bowl := _cyl(offering, "OfferingBowl", Vector3(0.0, 0.98, 0.0), 0.22, 0.13, 0.14, mat_bronze, 12, false)
	offering_bowl.add_to_group("retreat_routine_props")
	offering_bowl.add_to_group("dynamic_prop")
	_cyl(offering, "OfferingIncenseGlow", Vector3(0.0, 1.04, 0.0), 0.14, 0.14, 0.04, mat_flame, 10, false)
	for cz_v in [-0.62, 0.62]:
		_cyl(offering, "VotiveCandleBase_%d" % int(cz_v * 10.0), Vector3(-0.08, 0.96, float(cz_v)), 0.09, 0.12, 0.12, mat_bronze, 10, false)
		_cyl(offering, "VotiveCandleWax_%d" % int(cz_v * 10.0), Vector3(-0.08, 1.12, float(cz_v)), 0.045, 0.048, 0.22, mat_stone_pale, 8, false)
		var vfl := _spawn_temple_flame(offering, "VotiveCandleFlame_%d" % int(cz_v * 10.0), Vector3(-0.08, 1.22, float(cz_v)), Vector3(0.11, 0.19, 0.11), mat_candle_flame)
		vfl.set_meta("always_lit", true)
		builder.call("register_flame_fx", vfl, null, false)
	# Luz cálida íntima de las velas votivas iluminando el altar, el bronce y los héroes cercanos
	var votive_lt := OmniLight3D.new()
	votive_lt.name = "AltarVotiveLight"
	votive_lt.position = Vector3(0.10, 1.48, 0.0)
	votive_lt.light_color = Color(1.0, 0.68, 0.28)
	votive_lt.light_energy = 1.65
	votive_lt.omni_range = 5.4
	votive_lt.omni_attenuation = 1.90
	votive_lt.set_meta("always_lit", true)
	votive_lt.set_meta("day_energy_mult", 0.55)
	votive_lt.set_meta("dusk_energy_mult", 0.92)
	votive_lt.set_meta("night_energy_mult", 1.15)
	offering.add_child(votive_lt)
	builder.call("register_flame_fx", null, votive_lt, false)
	SceneEnhancer.add_box_collider(offering, Vector3(0.0, 0.48, 0.0), Vector3(1.02, 0.96, 1.82))

	# Dos bancos esculpidos de contemplación con apoyos moldurados y cojín ceremonial azul-oro (conserva colisión y asiento exactos)
	for side_z_v in [-1.0, 1.0]:
		var side_z := float(side_z_v)
		var wz := 69.5 + side_z * 3.85
		var bench := Node3D.new()
		bench.name = "TempleContemplationBench_%s" % ("N" if side_z < 0.0 else "S")
		bench.position = Vector3(36.35, y, wz)
		interior.add_child(bench)
		var mat_bench_cushion := create_temple_tapestry_material(builder, Vector2(36.35, wz), Vector2(0.98, 0.23))
		_box(bench, "Seat", Vector3(0.0, 0.45, 0.0), Vector3(2.38, 0.13, 0.64), mat_stone_pale)
		_box(bench, "SeatMoulding", Vector3(0.0, 0.37, 0.0), Vector3(2.22, 0.06, 0.54), mat_stone_inlay, false)
		_box(bench, "SeatCushion", Vector3(0.0, 0.525, 0.0), Vector3(1.96, 0.04, 0.46), mat_bench_cushion, false)
		_box(bench, "LegWBase", Vector3(-0.88, 0.06, 0.0), Vector3(0.42, 0.12, 0.58), mat_stone_border)
		_box(bench, "LegW", Vector3(-0.88, 0.23, 0.0), Vector3(0.30, 0.28, 0.48), mat_stone_inlay)
		_box(bench, "LegEBase", Vector3(0.88, 0.06, 0.0), Vector3(0.42, 0.12, 0.58), mat_stone_border)
		_box(bench, "LegE", Vector3(0.88, 0.23, 0.0), Vector3(0.30, 0.28, 0.48), mat_stone_inlay)
		SceneEnhancer.add_box_collider(bench, Vector3(0.0, 0.28, 0.0), Vector3(2.40, 0.56, 0.66))
		var b_slots: Array[Vector3] = [Vector3(-0.55, 0.535, 0.0), Vector3(0.55, 0.535, 0.0)]
		SceneEnhancer._attach_seat_prop(bench, "bench", "Banco de oración", "[T] Sentarse a meditar", b_slots, Vector3(1.0, 0.0, 0.0), 0.24, "e", false, 2.4)

	# Ánforas votivas nobles de piedra y bronce con laurel discreto flanqueando la hornacina trasera (x=36.95 y 44.05, z=64.25)
	for urn_x in [36.95, 44.05]:
		var u_pos := Vector3(float(urn_x), y, 64.25)
		_box(interior, "VotiveUrnPlinth_%d" % int(urn_x * 10.0), u_pos + Vector3(0.0, 0.14, 0.0), Vector3(0.72, 0.28, 0.72), mat_stone_border)
		_cyl(interior, "VotiveUrnBody_%d" % int(urn_x * 10.0), u_pos + Vector3(0.0, 0.56, 0.0), 0.24, 0.18, 0.58, mat_stone_pale, 12)
		_cyl(interior, "VotiveUrnBand_%d" % int(urn_x * 10.0), u_pos + Vector3(0.0, 0.58, 0.0), 0.25, 0.24, 0.10, mat_bronze, 12, false)
		_cyl(interior, "VotiveUrnRim_%d" % int(urn_x * 10.0), u_pos + Vector3(0.0, 0.88, 0.0), 0.28, 0.22, 0.09, mat_bronze, 12, false)
		var laurel := MeshInstance3D.new()
		laurel.name = "VotiveUrnLaurel_%d" % int(urn_x * 10.0)
		laurel.mesh = SceneEnhancer.make_botanical_shrub_mesh()
		laurel.material_override = mat_urn_laurel
		laurel.position = u_pos + Vector3(0.0, 0.92, 0.0)
		laurel.scale = Vector3(0.65, 0.70, 0.65)
		laurel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		interior.add_child(laurel)
		SceneEnhancer.add_cyl_collider(interior, u_pos + Vector3(0.0, 0.45, 0.0), 0.36, 0.92)

	# --------------------------------------------------------------------------
	# 3.3 CUATRO BRASEROS MONUMENTALES ESCULPIDOS EN PIEDRA Y BRONCE (EN LAS 4 ESQUINAS)
	#     Preservan posiciones y nombre TempleBrazier_0..3 + interacción [T]
	# --------------------------------------------------------------------------
	var brazier_pts := [
		Vector3(34.2, y, 64.4), Vector3(46.8, y, 64.4),
		Vector3(34.2, y, 74.7), Vector3(46.8, y, 74.7),
	]
	var brazier_ribs_xfs: Array[Transform3D] = []
	var brazier_coal_xfs: Array[Transform3D] = []
	for bi in range(brazier_pts.size()):
		var bp: Vector3 = brazier_pts[bi]
		var br := Node3D.new()
		br.name = "TempleBrazier_%d" % bi
		br.position = bp
		a5_node.add_child(br)
		# Pedestal octogonal de piedra tallada + trípode de bronce envejecido + cuenco toroidal con brasas vivas
		_box(br, "BrazierPlinth", Vector3(0.0, 0.11, 0.0), Vector3(0.92, 0.22, 0.92), mat_stone_border)
		_cyl(br, "BrazierBase", Vector3(0.0, 0.32, 0.0), 0.34, 0.42, 0.22, mat_stone_pale, 8)
		_cyl(br, "BrazierStem", Vector3(0.0, 0.68, 0.0), 0.17, 0.23, 0.52, mat_stone_border, 8)
		for leg_i in range(4):
			var lang := float(leg_i) * (PI * 0.5) + PI * 0.25
			var l_bas := Basis.from_euler(Vector3(-sin(lang) * 0.24, 0.0, cos(lang) * 0.24)) * Basis.from_scale(Vector3(0.06, 0.56, 0.06))
			brazier_ribs_xfs.append(Transform3D(l_bas, bp + Vector3(cos(lang) * 0.24, 0.80, sin(lang) * 0.24)))
		_cyl(br, "BrazierBowl", Vector3(0.0, 1.05, 0.0), 0.46, 0.25, 0.26, mat_bronze, 12)
		var rim_t := MeshInstance3D.new()
		rim_t.name = "BrazierRimTorus"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.41
		tm.outer_radius = 0.49
		tm.rings = 16
		tm.ring_segments = 8
		rim_t.mesh = tm
		rim_t.material_override = mat_bronze
		rim_t.position = Vector3(0.0, 1.18, 0.0)
		br.add_child(rim_t)
		# Lecho hundido de carbón y brasas vivas con shader pulsante + llama orgánica multicapa
		_cyl(br, "BrazierCoalBed", Vector3(0.0, 1.13, 0.0), 0.37, 0.34, 0.07, mat_ember_bed, 12, false)
		for ck_i in range(4):
			var cka := float(ck_i) * (PI * 0.5) + float(bi) * 0.45
			var c_bas := Basis.from_euler(Vector3(0.22, cka, 0.18)) * Basis.from_scale(Vector3(0.11, 0.06, 0.09))
			brazier_coal_xfs.append(Transform3D(c_bas, bp + Vector3(cos(cka) * 0.14, 1.18, sin(cka) * 0.14)))
		var f_core := _spawn_temple_flame(br, "BrazierFlame", Vector3(0.0, 1.17, 0.0), Vector3(0.46, 0.66, 0.46), mat_temple_flame)
		f_core.set_meta("manually_lit", true)
		var bl := OmniLight3D.new()
		bl.name = "BrazierLight_%d" % bi
		bl.position = Vector3(0.0, 1.72, 0.0)
		# Temperatura fuego real ~2100K con caída física localizada (crea charcos cálidos en esquinas sin lavar el centro!)
		bl.light_color = Color(1.0, 0.58, 0.18)
		bl.light_energy = 3.25
		bl.omni_range = 11.0
		bl.omni_attenuation = 1.62
		bl.set_meta("manually_lit", true)
		bl.set_meta("day_energy_mult", 0.64)
		bl.set_meta("dusk_energy_mult", 0.94)
		bl.set_meta("night_energy_mult", 1.18)
		br.add_child(bl)
		builder.call("register_flame_fx", f_core, bl, false)
		_attach_soft_temple_brazier_vfx(br, Vector3(0.0, 1.32, 0.0))
		SceneEnhancer.add_cyl_collider(br, Vector3(0.0, 0.68, 0.0), 0.48, 1.36)
		SceneEnhancer.tag_camera_occluder(br)
		SceneEnhancer._attach_interactive_prop(br, "fire", "Brasero de Bahamut", "[T] Avivar brasero sagrado", Vector3.ZERO, "n", "Las brasas sagradas del templo de Bahamut cobran un resplandor dorado.")
	_emit_box_mm(a5_node, "MM_TempleBrazierRibs", brazier_ribs_xfs, mat_bronze, false)
	_emit_box_mm(a5_node, "MM_TempleBrazierCharcoals", brazier_coal_xfs, mat_charcoal, false)

	# Foco escultórico acotado sobre la estatua de Bahamut (SpotLight dirigido: resalta el héroe del altar sin lavar los bordes ni borrar sombras!)
	var altar_spot := SpotLight3D.new()
	altar_spot.name = "BahamutAltarWarmGlow"
	altar_spot.position = Vector3(41.6, y + 5.8, 71.0)
	altar_spot.light_color = Color(1.0, 0.86, 0.62)
	altar_spot.light_energy = 1.75
	altar_spot.spot_range = 10.5
	altar_spot.spot_attenuation = 1.45
	altar_spot.spot_angle = 36.0
	altar_spot.spot_angle_attenuation = 1.55
	altar_spot.shadow_enabled = false
	altar_spot.add_to_group("temple_altar_key")
	interior.add_child(altar_spot)
	altar_spot.look_at_from_position(Vector3(41.6, y + 5.8, 71.0), Vector3(40.5, y + 1.35, 69.5), Vector3.UP)

	# Baño cálido sutil ascendente sobre la hornacina tallada y el emblema de Bahamut (destaca la silueta día y noche)
	var niche_lt := OmniLight3D.new()
	niche_lt.name = "BahamutNicheAccentLight"
	niche_lt.position = Vector3(40.5, y + 3.4, 65.1)
	niche_lt.light_color = Color(1.0, 0.80, 0.50)
	niche_lt.light_energy = 0.88
	niche_lt.omni_range = 6.8
	niche_lt.omni_attenuation = 1.75
	interior.add_child(niche_lt)

	# --------------------------------------------------------------------------
	# 3.4 VFX HD-2D DEL SANTUARIO: POLVO DORADO FINO, HACES DIAGONALES DINÁMICOS E INCIENSO SUTIL
	#     Alturas acotadas estrictamente por debajo de la cubierta (cero fugas sobre el tejado!)
	#     y encuadrados para jamás lavar a Bahamut ni a Runara!
	# --------------------------------------------------------------------------
	var radial_mote_tex := _make_radial_glow_tex(
		Color(1.0, 0.96, 0.84, 0.95),
		Color(1.0, 0.86, 0.52, 0.34),
		Color(1.0, 0.80, 0.42, 0.0),
		48
	)
	var dust := GPUParticles3D.new()
	dust.name = "TempleSanctuaryDustMotes"
	dust.position = Vector3(40.5, y + 2.35, 69.5)
	dust.amount = 38
	dust.lifetime = 6.8
	dust.preprocess = 3.2
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.4, 1.85, 5.2)
	pm.direction = Vector3(0.08, 1.0, -0.05).normalized()
	pm.spread = 38.0
	pm.initial_velocity_min = 0.04
	pm.initial_velocity_max = 0.14
	pm.gravity = Vector3(0.0, 0.012, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.26
	pm.turbulence_noise_scale = 2.6
	pm.scale_min = 0.40
	pm.scale_max = 0.95
	var m_grad := Gradient.new()
	m_grad.colors = PackedColorArray([
		Color(1.0, 0.94, 0.74, 0.0),
		Color(1.0, 0.92, 0.70, 0.64),
		Color(0.98, 0.90, 0.72, 0.46),
		Color(1.0, 0.86, 0.54, 0.0)
	])
	m_grad.offsets = PackedFloat32Array([0.0, 0.22, 0.74, 1.0])
	var m_ramp := GradientTexture1D.new()
	m_ramp.gradient = m_grad
	pm.color_ramp = m_ramp
	dust.process_material = pm
	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.095, 0.095)
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_texture = radial_mote_tex
	mote_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.78)
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.emission_enabled = true
	mote_mat.emission = Color(1.0, 0.84, 0.50)
	mote_mat.emission_texture = radial_mote_tex
	mote_mat.emission_energy_multiplier = 1.05
	mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mote_mesh.material = mote_mat
	dust.draw_pass_1 = mote_mesh
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior.add_child(dust)

	# Dos haces de luz oblicuos suaves entrando entre las columnas este-sur hacia el altar
	# (alineados con la luz direccional, top <= y+6.85m bajo el artesonado, sin mancha blanca sobre Bahamut/Runara!)
	var beam_mat := create_temple_godray_material(Color(1.0, 0.90, 0.64, 0.072))
	var ray_specs := [
		[Vector3(44.2, y + 3.45, 70.9), 0.78, 1.85, 5.8, Vector3(0.28, 0.0, -0.46)],
		[Vector3(38.1, y + 3.40, 71.2), 0.62, 1.55, 5.6, Vector3(0.26, 0.0, -0.46)],
	]
	for rsi in range(ray_specs.size()):
		var rs: Array = ray_specs[rsi]
		var ray_mi := MeshInstance3D.new()
		ray_mi.name = "TempleSanctuaryGodRay_%d" % rsi
		var rcm := CylinderMesh.new()
		rcm.top_radius = float(rs[1])
		rcm.bottom_radius = float(rs[2])
		rcm.height = float(rs[3])
		rcm.radial_segments = 16
		rcm.cap_top = false
		rcm.cap_bottom = false
		ray_mi.mesh = rcm
		ray_mi.material_override = beam_mat
		ray_mi.position = rs[0]
		ray_mi.rotation = rs[4]
		ray_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray_mi.add_to_group("temple_god_ray")
		interior.add_child(ray_mi)

	# Finas volutas translúcidas de incienso sagrado (etéreas, sin tapar a Bahamut ni a Runara!)
	var incense_tex := _make_radial_glow_tex(
		Color(0.92, 0.94, 0.98, 0.22),
		Color(0.84, 0.88, 0.94, 0.07),
		Color(0.82, 0.86, 0.92, 0.0),
		48
	)
	var inc := GPUParticles3D.new()
	inc.name = "TempleAltarIncenseWisps"
	inc.position = Vector3(40.5, y + 0.78, 69.85)
	inc.amount = 14
	inc.lifetime = 3.8
	inc.preprocess = 1.8
	var ipm := ParticleProcessMaterial.new()
	ipm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	ipm.emission_ring_axis = Vector3.UP
	ipm.emission_ring_radius = 1.50
	ipm.emission_ring_inner_radius = 1.35
	ipm.emission_ring_height = 0.12
	ipm.direction = Vector3(0.05, 1.0, -0.04).normalized()
	ipm.spread = 14.0
	ipm.initial_velocity_min = 0.18
	ipm.initial_velocity_max = 0.36
	ipm.gravity = Vector3(0.0, 0.035, 0.0)
	ipm.scale_min = 0.40
	ipm.scale_max = 0.95
	ipm.color_ramp = m_ramp
	inc.process_material = ipm
	var iq := QuadMesh.new()
	iq.size = Vector2(0.32, 0.32)
	var imat := StandardMaterial3D.new()
	imat.albedo_texture = incense_tex
	imat.albedo_color = Color(0.92, 0.94, 0.98, 0.36)
	imat.vertex_color_use_as_albedo = true
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	imat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	iq.material = imat
	inc.draw_pass_1 = iq
	inc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior.add_child(inc)

# ==============================================================================
# FASE 4 — COSTA Z1/Z2: ARRECIFES ESCALONADOS, UNIÓN ROCA-MAR Y APOYO BAJO Z2
#          Rompe el borde recto sumergido en Z1/Z2 y envuelve las losas/contrafuertes
#          del escarpe costero con estratos volcánicos continuos hasta el fondo marino.
# ==============================================================================
static func build_z1_z2_coastal_toe_and_reefs(builder: Node3D, parent: Node3D) -> void:
	var coast_root := Node3D.new()
	coast_root.name = "Z1Z2_CoastalGeologicalReefs"
	parent.add_child(coast_root)

	var mat_rock_dry := create_unified_rock_vcol_material(builder, 0.87, 0.70)
	var mat_rock_wet := create_unified_rock_vcol_material(builder, 0.56, 0.72)
	mat_rock_wet.albedo_color = Color.WHITE
	var block_a := make_faceted_cliff_block_mesh(1423, 4)
	var block_b := make_faceted_cliff_block_mesh(1579, 5)
	var block_c := make_faceted_cliff_block_mesh(1733, 4)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202611234

	# 1. Arrecifes sumergidos y bancadas irregulares a ras de marea a lo largo de x=29..76, z=104..116
	#    Ocultan y rompen por completo la arista recta sumergida del frente costero Z1/Z2 (captura 12)
	var reef_xf: Array[Transform3D] = []
	var reef_col: Array[Color] = []
	var reef_tones: Array[Color] = [
		Color("#9ba7a8"), Color("#8e9a9d"), Color("#aab4b2"), Color("#849194")
	]
	var submerged_specs := [
		# Bancadas bajas sumergidas/semi-sumergidas que sobresalen orgánicamente hacia el mar (z=110.5..116.8)
		[Vector3(31.8, -2.55, 113.4), Vector3(7.2, 2.35, 6.4), Vector3(4.0, 18.0, -3.0)],
		[Vector3(37.6, -2.50, 113.8), Vector3(8.4, 2.65, 7.2), Vector3(3.0, -22.0, -4.0)],
		[Vector3(43.8, -2.45, 112.4), Vector3(7.8, 2.85, 6.8), Vector3(5.0, 26.0, -3.0)],
		[Vector3(49.6, -2.50, 112.9), Vector3(8.6, 2.45, 7.4), Vector3(4.0, -14.0, -4.0)],
		[Vector3(55.4, -2.45, 111.6), Vector3(8.2, 2.75, 6.8), Vector3(3.0, 19.0, -3.0)],
		[Vector3(61.2, -2.50, 111.2), Vector3(8.6, 2.55, 7.0), Vector3(5.0, -25.0, -4.0)],
		[Vector3(67.0, -2.45, 110.8), Vector3(9.0, 2.85, 7.4), Vector3(4.0, 15.0, -3.0)],
		[Vector3(73.4, -2.55, 111.4), Vector3(8.4, 2.40, 6.8), Vector3(3.0, -18.0, -4.0)],
		# Escollos costeros emergentes que quiebran la espuma y dan profundidad geológica real
		[Vector3(34.6, -1.85, 112.8), Vector3(3.6, 2.45, 3.2), Vector3(6.0, 32.0, -5.0)],
		[Vector3(41.8, -1.85, 111.8), Vector3(4.2, 2.75, 3.6), Vector3(4.0, -28.0, -4.0)],
		[Vector3(47.2, -1.90, 113.6), Vector3(3.4, 2.25, 2.9), Vector3(5.0, 44.0, -3.0)],
		[Vector3(53.4, -1.85, 110.9), Vector3(4.6, 2.95, 3.8), Vector3(3.0, -16.0, -5.0)],
		[Vector3(59.6, -1.90, 111.6), Vector3(3.8, 2.35, 3.4), Vector3(6.0, 21.0, -4.0)],
		[Vector3(65.4, -1.80, 109.6), Vector3(5.2, 3.45, 4.4), Vector3(4.0, -34.0, -3.0)],
		[Vector3(70.8, -1.85, 110.2), Vector3(4.4, 2.85, 3.8), Vector3(5.0, 14.0, -5.0)],
		# Rampa sumergida suave hacia mar abierto (rompe el escalón azul-marino recto en primer plano)
		[Vector3(39.4, -3.10, 116.2), Vector3(10.5, 2.10, 6.2), Vector3(2.0, 11.0, -2.0)],
		[Vector3(51.8, -3.15, 115.6), Vector3(11.4, 2.15, 6.6), Vector3(2.0, -15.0, -2.0)],
		[Vector3(64.2, -3.10, 114.2), Vector3(10.8, 2.20, 6.4), Vector3(3.0, 17.0, -2.0)],
	]
	for s_i in range(submerged_specs.size()):
		var sp: Array = submerged_specs[s_i]
		var r_pos: Vector3 = sp[0]
		var r_sc: Vector3 = sp[1]
		var r_rot: Vector3 = sp[2]
		var r_bas := Basis.from_euler(Vector3(deg_to_rad(r_rot.x), deg_to_rad(r_rot.y), deg_to_rad(r_rot.z))) * Basis.from_scale(r_sc)
		reef_xf.append(Transform3D(r_bas, r_pos))
		reef_col.append(reef_tones[s_i % reef_tones.size()])

	var mm_reefs: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z1Z2SubmergedReefs", block_a, mat_rock_wet, reef_xf, reef_col)
	mm_reefs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	coast_root.add_child(mm_reefs)

	# 2. Espolones secos integrados bajo el escarpe Z2 y el aterrizaje a A1 (x=61..73, z=98.5..109)
	#    Envuelve las dos losas planas tipo "tortita" del borde derecho de captura 12 y el bloque marrón bajo la llegada Z2->A1
	var dry_specs := [
		# Apoyo rocoso estratificado bajo los tramos Z2 (x=37..62, sin invadir los peldaños ni barandillas)
		[Vector3(40.2, -1.2, 109.8), Vector3(5.6, 3.1, 4.4), Vector3(4.0, 16.0, -4.0), 0],
		[Vector3(46.2, -1.2, 108.8), Vector3(6.2, 4.2, 4.8), Vector3(3.0, -19.0, -3.0), 1],
		[Vector3(52.4, -1.2, 107.6), Vector3(6.8, 5.4, 5.2), Vector3(5.0, 22.0, -4.0), 2],
		[Vector3(58.4, -1.2, 105.6), Vector3(7.2, 6.8, 5.6), Vector3(4.0, -14.0, -5.0), 0],
		# Macizo envolvente del saliente este de Z2 (cubre las losas planas y une Z2 con el acantilado de A1)
		[Vector3(64.8, -1.4, 105.4), Vector3(8.2, 6.2, 6.8), Vector3(5.0, 18.0, -4.0), 1],
		[Vector3(68.2, 1.2, 103.6), Vector3(7.4, 6.6, 6.0), Vector3(4.0, -24.0, -4.0), 2],
		[Vector3(66.8, 4.2, 101.6), Vector3(5.4, 4.4, 4.4), Vector3(3.0, 12.0, -3.0), 0],
		# Revestimiento pétreo que disimula el zócalo naranja bajo la llegada Z2->A1 (x=66.4, y=6..9, z=99.6..102.2)
		[Vector3(67.2, 5.2, 102.2), Vector3(4.2, 3.6, 3.4), Vector3(4.0, -16.0, -3.0), 1],
		[Vector3(71.4, -1.2, 105.8), Vector3(8.4, 8.8, 6.8), Vector3(5.0, 20.0, -5.0), 2],
	]
	for di in range(dry_specs.size()):
		var dsp: Array = dry_specs[di]
		var inst := MeshInstance3D.new()
		inst.name = "Z2CoastalStrataShoulder_%d" % di
		var midx := int(dsp[3])
		inst.mesh = block_a if midx == 0 else (block_b if midx == 1 else block_c)
		inst.material_override = mat_rock_dry
		inst.position = dsp[0]
		inst.rotation_degrees = dsp[2]
		inst.scale = dsp[1]
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		coast_root.add_child(inst)

	# Helechos y musgo costero en las juntas altas entre Z2 y el macizo rocoso (escala y frescura)
	var fern_xf: Array[Transform3D] = []
	var fern_col: Array[Color] = []
	var f_tones := [Color("#3b532c"), Color("#4c6438"), Color("#5a7144")]
	for fp in [
		Vector3(44.2, 2.6, 108.6), Vector3(51.8, 4.8, 106.8), Vector3(59.4, 6.1, 104.8),
		Vector3(64.6, 5.4, 105.2), Vector3(68.0, 7.6, 103.2), Vector3(70.4, 7.8, 104.8)
	]:
		for k in range(3):
			var fsc := rng.randf_range(0.55, 0.95)
			var fb := Basis.from_euler(Vector3(0.08, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(fsc, fsc * 0.8, fsc))
			fern_xf.append(Transform3D(fb, fp + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.15, 0.2), rng.randf_range(-0.3, 0.4))))
			fern_col.append(f_tones[rng.randi() % f_tones.size()])
	var f_mat := StandardMaterial3D.new()
	f_mat.vertex_color_use_as_albedo = true
	f_mat.vertex_color_is_srgb = true
	f_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	f_mat.roughness = 0.88
	var mm_cf: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z2CoastalCreviceFerns", SceneEnhancer.make_fern_cluster_mesh(), f_mat, fern_xf, fern_col)
	mm_cf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coast_root.add_child(mm_cf)

# ==============================================================================
# FASE 5 — JARDINES Z7 (TERRAZAS DE HIERBAS, JARDINES COLGANTES EN ACANTILADO Y
#          ACCESO AL TEMPLO) + BOSQUETE MEDITERRÁNEO DE LADERA
# ==============================================================================
static func build_z7_terraced_gardens(builder: Node3D, parent: Node3D) -> void:
	var z7_root := Node3D.new()
	z7_root.name = "Z7_TerracedSanctuaryGardens"
	parent.add_child(z7_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202611235

	var mat_wall := create_temple_stone_material(builder, Color("#b6ae9b"), 0.84, "ashlar-v4.webp", 0.38, 0.44, 0.0)
	var mat_coping := create_temple_stone_material(builder, Color("#cfc7b4"), 0.78, "limestone-v3.webp", 0.40, 0.38, 0.02)
	var mat_soil := create_temple_stone_material(builder, Color("#564636"), 0.96, "earth.webp", 0.48, 0.28, 0.0)
	var mat_wood: Material = builder.get("mat_wood")
	var mat_wood_dark: Material = builder.get("mat_wood_dark")
	var mat_pottery: Material = builder.get("_mat_pottery_glb")
	if mat_pottery == null:
		mat_pottery = create_temple_stone_material(builder, Color("#b56c4a"), 0.78, "earth.webp", 0.60, 0.15, 0.0)
	var mat_water: Material = builder.get("mat_pool_water")

	var shrub_xf: Array[Transform3D] = []
	var shrub_col: Array[Color] = []
	var flower_xf: Array[Transform3D] = []
	var flower_col: Array[Color] = []
	var fern_xf: Array[Transform3D] = []
	var fern_col: Array[Color] = []
	var ivy_xf: Array[Transform3D] = []
	var trunk_xf: Array[Transform3D] = []
	var oak_xf: Array[Transform3D] = []
	var oak_col: Array[Color] = []
	var pine_xf: Array[Transform3D] = []
	var pine_col: Array[Color] = []

	var herb_greens: Array[Color] = [
		Color("#3f5935"), Color("#4e693f"), Color("#5d764b"), Color("#6d8259"), Color("#4b6142")
	]
	var lavender_pal: Array[Color] = [
		Color("#8d74c6"), Color("#a58dd6"), Color("#7c64b4"), Color("#d6ccf0")
	]
	var warm_bloom_pal: Array[Color] = [
		Color("#efe5c8"), Color("#e8c86a"), Color("#df9e74"), Color("#9a80ce")
	]
	var olive_greens: Array[Color] = [
		Color("#4a5f3b"), Color("#586d46"), Color("#637750"), Color("#3e5232")
	]
	var pine_greens: Array[Color] = [
		Color("#2b422d"), Color("#364e36"), Color("#40583c")
	]

	var populate_bed := func(center: Vector3, span_x: float, span_z: float, density: int, blooms: Array[Color], with_ivy_south: bool, ivy_drop_max: float) -> void:
		for _i in range(density):
			var ox := rng.randf_range(-span_x * 0.44, span_x * 0.44)
			var oz := rng.randf_range(-span_z * 0.42, span_z * 0.42)
			var sc := rng.randf_range(0.55, 0.98)
			var sb := Basis.from_euler(Vector3(rng.randf_range(-0.10, 0.10), rng.randf_range(0.0, TAU), rng.randf_range(-0.10, 0.10))) * Basis.from_scale(Vector3(sc * 1.12, sc * 0.96, sc * 1.12))
			shrub_xf.append(Transform3D(sb, center + Vector3(ox, 0.03, oz)))
			shrub_col.append(herb_greens[rng.randi() % herb_greens.size()])
			if rng.randf() < 0.78:
				var fsc := rng.randf_range(0.28, 0.46)
				var fb := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(fsc, fsc, fsc))
				flower_xf.append(Transform3D(fb, center + Vector3(ox + rng.randf_range(-0.16, 0.16), sc * 0.42 + 0.05, oz + rng.randf_range(-0.16, 0.16))))
				flower_col.append(blooms[rng.randi() % blooms.size()])
		if with_ivy_south:
			var n_iv := maxi(4, int(round(span_x * 1.8)))
			for j in range(n_iv):
				var ix := lerpf(-span_x * 0.44, span_x * 0.44, float(j) / float(maxi(1, n_iv - 1))) + rng.randf_range(-0.12, 0.12)
				var dr := rng.randf_range(ivy_drop_max * 0.55, ivy_drop_max)
				var ib := Basis.from_euler(Vector3(0.07, rng.randf_range(-0.22, 0.22), rng.randf_range(-0.08, 0.08))) * Basis.from_scale(Vector3(0.54, dr, 0.42))
				ivy_xf.append(Transform3D(ib, center + Vector3(ix, -0.04, span_z * 0.48)))

	# --------------------------------------------------------------------------
	# Z7-A: TERRAZAS ESCALONADAS DE HIERBAS Y LAVANDA (x=73.5..83.2, z=54.4..64.8, y=18.0)
	#       Respeta intacto el sendero MM_Z7SteppingPath (x=79..81.5, z=59..65.4) y Z7_GardenStoneBench!
	# --------------------------------------------------------------------------
	var y_u := 18.0
	var upper_beds := [
		# Bancal bajo oeste (hierbas aromáticas y lavanda junto al sendero)
		{"name": "Z7_BedWestLow", "pos": Vector3(76.4, y_u, 60.4), "sz": Vector3(3.4, 0.42, 3.0), "pal": lavender_pal, "n": 24, "ivy": true},
		# Bancal medio oeste-norte escalonado
		{"name": "Z7_BedWestMid", "pos": Vector3(76.6, y_u + 0.32, 57.0), "sz": Vector3(4.2, 0.78, 2.8), "pal": warm_bloom_pal, "n": 26, "ivy": true},
		# Bancal alto norte (terraza superior junto a la pared del monte con pérgola de hierbas)
		{"name": "Z7_BedNorthHigh", "pos": Vector3(79.4, y_u + 0.58, 54.8), "sz": Vector3(6.6, 1.18, 2.2), "pal": lavender_pal, "n": 32, "ivy": true},
		# Bancal este-norte cerrando el rincón tras el banco Z7
		{"name": "Z7_BedEastCorner", "pos": Vector3(82.4, y_u + 0.22, 57.6), "sz": Vector3(2.2, 0.62, 3.4), "pal": warm_bloom_pal, "n": 18, "ivy": false},
	]
	for ub in upper_beds:
		var bpos: Vector3 = ub["pos"]
		var bsz: Vector3 = ub["sz"]
		var top_y := y_u + bsz.y
		_box(z7_root, ub["name"] + "_Wall", Vector3(bpos.x, y_u + bsz.y * 0.5, bpos.z), bsz, mat_wall)
		_box(z7_root, ub["name"] + "_Coping", Vector3(bpos.x, top_y + 0.04, bpos.z), Vector3(bsz.x + 0.14, 0.09, bsz.z + 0.14), mat_coping)
		_box(z7_root, ub["name"] + "_Soil", Vector3(bpos.x, top_y + 0.05, bpos.z), Vector3(bsz.x - 0.24, 0.08, bsz.z - 0.24), mat_soil, false)
		SceneEnhancer.add_box_collider(z7_root, Vector3(bpos.x, y_u + bsz.y * 0.5, bpos.z), bsz)
		populate_bed.call(Vector3(bpos.x, top_y + 0.08, bpos.z), bsz.x - 0.35, bsz.z - 0.35, int(ub["n"]), ub["pal"], bool(ub["ivy"]), 0.72)

	# Pila/fuente serena tallada en piedra caliza en el claro central de Z7 (x=77.8, z=62.5)
	var basin := Node3D.new()
	basin.name = "Z7_SanctuaryWaterBasin"
	basin.position = Vector3(77.8, y_u, 62.5)
	z7_root.add_child(basin)
	_cyl(basin, "PedestalBase", Vector3(0.0, 0.12, 0.0), 0.52, 0.60, 0.24, mat_wall, 8)
	_cyl(basin, "PedestalStem", Vector3(0.0, 0.42, 0.0), 0.24, 0.30, 0.42, mat_coping, 8)
	_cyl(basin, "BasinBowl", Vector3(0.0, 0.74, 0.0), 0.72, 0.44, 0.26, mat_coping, 10)
	if mat_water:
		_cyl(basin, "BasinWater", Vector3(0.0, 0.84, 0.0), 0.60, 0.58, 0.04, mat_water, 10, false)
	SceneEnhancer.add_cyl_collider(basin, Vector3(0.0, 0.48, 0.0), 0.70, 0.96)

	# Enrejado artesanal de madera para hierbas trepadoras en la terraza norte (z=54.2)
	for tx in [77.2, 79.4, 81.6]:
		_box(z7_root, "Z7TrellisPost_%d" % int(tx * 10.0), Vector3(float(tx), y_u + 1.85, 54.05), Vector3(0.14, 2.35, 0.14), mat_wood_dark)
	_box(z7_root, "Z7TrellisBeamTop", Vector3(79.4, y_u + 2.95, 54.05), Vector3(4.95, 0.14, 0.18), mat_wood)
	_box(z7_root, "Z7TrellisBeamMid", Vector3(79.4, y_u + 2.15, 54.05), Vector3(4.65, 0.08, 0.10), mat_wood, false)
	for sl_i in range(6):
		var sx := lerpf(77.4, 81.4, float(sl_i) / 5.0)
		var ib := Basis.from_euler(Vector3(0.05, 0.0, 0.0)) * Basis.from_scale(Vector3(0.52, 1.35, 0.36))
		ivy_xf.append(Transform3D(ib, Vector3(sx, y_u + 2.90, 54.18)))

	# Ánforas de terracota artesanales en los bordes de Z7
	for amp_p in [Vector3(78.6, y_u, 61.5), Vector3(81.8, y_u, 60.4), Vector3(75.0, y_u, 62.6)]:
		_cyl(z7_root, "Z7Amphora_%d_%d" % [int(amp_p.x * 10.0), int(amp_p.z * 10.0)], amp_p + Vector3(0.0, 0.34, 0.0), 0.20, 0.26, 0.68, mat_pottery, 10)
		_cyl(z7_root, "Z7AmphoraNeck", amp_p + Vector3(0.0, 0.72, 0.0), 0.14, 0.11, 0.16, mat_pottery, 10, false)

	# --------------------------------------------------------------------------
	# Z7-B: FLORA NATURAL DE REPISAS EN EL ACANTILADO SUR (SIN CAJAS FLOTANTES NI INTRUSIÓN EN CELDAS A1!)
	#       Bolsas orgánicas de romero, lavanda, brezo, helechos y cascadas de hiedra sobre las
	#       repisas reales del acantilado visibles en 09, 10 y 11.
	# --------------------------------------------------------------------------
	var cliff_pocket_spots := [
		# Repisas reales bajo Paseo Oeste y enlace del puente A5 (visibles en 09 y 11)
		[Vector3(76.2, 16.4, 73.9), 3.6, 1.4, 16, lavender_pal, 1.65],
		[Vector3(81.5, 16.5, 73.7), 3.4, 1.3, 14, warm_bloom_pal, 1.55],
		[Vector3(71.4, 14.9, 74.6), 3.2, 1.4, 14, warm_bloom_pal, 1.75],
		[Vector3(74.8, 13.6, 79.4), 3.4, 1.5, 14, lavender_pal, 1.45],
		[Vector3(68.2, 12.6, 80.2), 3.0, 1.4, 12, warm_bloom_pal, 1.40],
		# Repisas soleadas a lo largo de la cornisa bajo Paseo Z9 (z=73.4..74.1 -> nunca entra en celdas A1!)
		[Vector3(87.8, 16.5, 73.6), 3.6, 1.2, 14, lavender_pal, 1.55],
		[Vector3(96.4, 16.4, 73.6), 3.8, 1.2, 14, warm_bloom_pal, 1.55],
		[Vector3(107.2, 16.5, 73.6), 3.6, 1.2, 14, lavender_pal, 1.50],
		[Vector3(119.8, 16.4, 73.6), 3.8, 1.2, 14, warm_bloom_pal, 1.55],
		[Vector3(130.6, 16.5, 73.6), 3.6, 1.2, 14, lavender_pal, 1.55],
	]
	for cp_s in cliff_pocket_spots:
		var cpos: Vector3 = cp_s[0]
		var csx := float(cp_s[1])
		var csz := float(cp_s[2])
		var ccnt := int(cp_s[3])
		var cpal: Array[Color] = cp_s[4]
		var cdrop := float(cp_s[5])
		populate_bed.call(cpos, csx, csz, ccnt, cpal, true, cdrop)
		for kf in range(4):
			var fsc := rng.randf_range(0.75, 1.28)
			var fb := Basis.from_euler(Vector3(0.12, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(fsc, fsc * 0.85, fsc))
			fern_xf.append(Transform3D(fb, cpos + Vector3(rng.randf_range(-csx * 0.45, csx * 0.45), rng.randf_range(-0.18, 0.15), rng.randf_range(-0.2, 0.5))))
			fern_col.append(herb_greens[rng.randi() % herb_greens.size()])

	# Árboles mediterráneos orgánicos enraizados EXCLUSIVAMENTE sobre tierra firme de las terrazas Z7-A (y=18.0+, cero troncos flotantes!)
	var garden_trees := [
		{"kind": "cypress", "pos": Vector3(75.3, y_u + 0.32, 56.5), "sc": 0.96},
		{"kind": "cypress", "pos": Vector3(82.4, y_u + 0.22, 56.4), "sc": 0.92},
		{"kind": "pine", "pos": Vector3(74.6, y_u + 0.55, 54.4), "sc": 1.08},
		{"kind": "olive", "pos": Vector3(77.0, y_u + 0.38, 59.8), "sc": 0.72},
		{"kind": "olive", "pos": Vector3(82.2, y_u + 0.22, 58.6), "sc": 0.68},
	]
	for gt in garden_trees:
		var gpos: Vector3 = gt["pos"]
		var gsc := float(gt["sc"])
		var gkind := str(gt["kind"])
		var gyaw := rng.randf_range(0.0, TAU)
		var lean := Vector3(rng.randf_range(-0.07, 0.07), gyaw, rng.randf_range(-0.07, 0.07))
		var bb := Basis.from_euler(lean)
		if gkind == "olive":
			var th := 1.95 * gsc
			trunk_xf.append(Transform3D(bb * Basis.from_scale(Vector3(0.20 * gsc, th, 0.20 * gsc)), gpos + Vector3(0.0, th * 0.46, 0.0)))
			var oc: Color = olive_greens[rng.randi() % olive_greens.size()]
			oak_xf.append(Transform3D(bb * Basis.from_scale(Vector3(1.55 * gsc, 1.18 * gsc, 1.48 * gsc)), gpos + Vector3(0.0, th + 0.35 * gsc, 0.0)))
			oak_col.append(oc)
			oak_xf.append(Transform3D((bb * Basis.from_euler(Vector3(0.0, 1.2, 0.0))) * Basis.from_scale(Vector3(1.12 * gsc, 0.96 * gsc, 1.08 * gsc)), gpos + Vector3(0.38 * gsc, th + 0.72 * gsc, -0.24 * gsc)))
			oak_col.append(oc.lightened(0.08))
		elif gkind == "cypress":
			var th := 3.6 * gsc
			trunk_xf.append(Transform3D(bb * Basis.from_scale(Vector3(0.14 * gsc, th, 0.14 * gsc)), gpos + Vector3(0.0, th * 0.48, 0.0)))
			var cc := pine_greens[0].lightened(0.04)
			pine_xf.append(Transform3D(bb * Basis.from_scale(Vector3(0.68 * gsc, 1.95 * gsc, 0.68 * gsc)), gpos + Vector3(0.0, 1.85 * gsc, 0.0)))
			pine_col.append(cc)
			pine_xf.append(Transform3D((bb * Basis.from_euler(Vector3(0.0, 1.4, 0.0))) * Basis.from_scale(Vector3(0.52 * gsc, 1.85 * gsc, 0.52 * gsc)), gpos + Vector3(0.0, 3.15 * gsc, 0.0)))
			pine_col.append(cc.lightened(0.08))
		else:
			var th := 2.9 * gsc
			trunk_xf.append(Transform3D(bb * Basis.from_scale(Vector3(0.18 * gsc, th, 0.18 * gsc)), gpos + Vector3(0.0, th * 0.48, 0.0)))
			var pc: Color = pine_greens[rng.randi() % pine_greens.size()]
			pine_xf.append(Transform3D(bb * Basis.from_scale(Vector3(1.42 * gsc, 1.15 * gsc, 1.38 * gsc)), gpos + Vector3(0.0, 2.05 * gsc, 0.0)))
			pine_col.append(pc)
			pine_xf.append(Transform3D((bb * Basis.from_euler(Vector3(0.0, 1.1, 0.0))) * Basis.from_scale(Vector3(1.06 * gsc, 1.05 * gsc, 1.02 * gsc)), gpos + Vector3(0.16 * gsc, 3.05 * gsc, -0.10 * gsc)))
			pine_col.append(pc.lightened(0.09))

	# --------------------------------------------------------------------------
	# Z7-C: UMBRAL FLORAL DEL ENFOQUE AL TEMPLO A5 (flanquea puente x=76.8, z=63.2 y 68.8)
	# --------------------------------------------------------------------------
	for ap_z in [63.25, 68.75]:
		var apos := Vector3(76.8, y_u, float(ap_z))
		_box(z7_root, "A5ApproachPlinth_%d" % int(ap_z * 10.0), apos + Vector3(0.0, 0.24, 0.0), Vector3(1.15, 0.48, 0.72), mat_wall)
		_box(z7_root, "A5ApproachCoping_%d" % int(ap_z * 10.0), apos + Vector3(0.0, 0.50, 0.0), Vector3(1.24, 0.08, 0.80), mat_coping)
		_box(z7_root, "A5ApproachSoil_%d" % int(ap_z * 10.0), apos + Vector3(0.0, 0.51, 0.0), Vector3(0.95, 0.06, 0.54), mat_soil, false)
		populate_bed.call(apos + Vector3(0.0, 0.54, 0.0), 0.90, 0.48, 8, lavender_pal, true, 0.65)

	# Emitir MultiMeshes GPU de toda la vegetación de Z7 y terrazas colgantes
	var shrub_mat := StandardMaterial3D.new()
	shrub_mat.vertex_color_use_as_albedo = true
	shrub_mat.vertex_color_is_srgb = true
	shrub_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shrub_mat.roughness = 0.88
	shrub_mat.backlight_enabled = true
	shrub_mat.backlight = Color(0.09, 0.14, 0.06)

	var fl_mat := StandardMaterial3D.new()
	fl_mat.vertex_color_use_as_albedo = true
	fl_mat.vertex_color_is_srgb = true
	fl_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fl_mat.roughness = 0.74

	var iv_mat := StandardMaterial3D.new()
	iv_mat.albedo_color = Color("#3e5534")
	iv_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	iv_mat.roughness = 0.88
	iv_mat.backlight_enabled = true
	iv_mat.backlight = Color(0.07, 0.12, 0.05)

	var mm_sh: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7GardenShrubs", SceneEnhancer.make_botanical_shrub_mesh(), shrub_mat, shrub_xf, shrub_col)
	mm_sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z7_root.add_child(mm_sh)
	if not trunk_xf.is_empty():
		var z7_trunk_body := StaticBody3D.new()
		z7_trunk_body.name = "Z7GardenTrunkColliders"
		z7_root.add_child(z7_trunk_body)
		for txf in trunk_xf:
			var ts: Vector3 = txf.basis.get_scale()
			var tc := CollisionShape3D.new()
			var tshp := CylinderShape3D.new()
			tshp.radius = maxf(0.16, maxf(ts.x, ts.z) * 0.72)
			tshp.height = maxf(1.2, ts.y)
			tc.shape = tshp
			tc.position = txf.origin
			z7_trunk_body.add_child(tc)
	var mm_fl: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7GardenFlowers", SceneEnhancer.make_blossom_cluster_mesh(), fl_mat, flower_xf, flower_col)
	mm_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z7_root.add_child(mm_fl)
	var mm_fe: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7CliffFerns", SceneEnhancer.make_fern_cluster_mesh(), shrub_mat, fern_xf, fern_col)
	mm_fe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z7_root.add_child(mm_fe)
	var empty_iv: Array[Color] = []
	var mm_iv: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7CliffIvy", SceneEnhancer.make_hanging_ivy_mesh(), iv_mat, ivy_xf, empty_iv)
	mm_iv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z7_root.add_child(mm_iv)

	if not trunk_xf.is_empty():
		var tr_m: Mesh = builder.call("_make_organic_tree_trunk_mesh")
		var tr_mat: Material = builder.call("_get_tree_bark_material")
		var empty_tr: Array[Color] = []
		var mm_tr: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7GardenTrunks", tr_m, tr_mat, trunk_xf, empty_tr)
		mm_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		z7_root.add_child(mm_tr)
	if not oak_xf.is_empty():
		var mm_ok: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7GardenOlives", SceneEnhancer.make_lush_canopy_cluster_mesh(), shrub_mat, oak_xf, oak_col)
		mm_ok.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		z7_root.add_child(mm_ok)
	if not pine_xf.is_empty():
		var p_mesh: ArrayMesh = builder.call("_make_pine_tier_mesh")
		var mm_pn: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_Z7GardenConifers", p_mesh, shrub_mat, pine_xf, pine_col)
		mm_pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		z7_root.add_child(mm_pn)

# ==============================================================================
# CANON PDF (p. 27): CEMENTERIO DE BRASTOS EN LOS ACANTILADOS AL NOROESTE
# Pequeña terraza natural conectada a la cima NO (x=44.25..45.75, z=44.25, y=35.50m)
# con tumbas cubiertas de flores silvestres blancas y lápidas sencillas de madera.
# ==============================================================================
static func build_brastos_nw_graveyard(builder: Node3D, parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202611241

	var gy_root := Node3D.new()
	gy_root.name = "NW_BrastosCliffGraveyard"
	parent.add_child(gy_root)

	var y_top := 36.85
	var cx := 45.0
	var cz := 35.85

	var mat_cliff := create_unified_rock_vcol_material(builder, 0.88, 0.72)
	var mat_wall := create_temple_stone_material(builder, Color("#8b877c"), 0.88, "ashlar-v4.webp", 0.34, 0.50, 0.01)
	var mat_flag := create_temple_stone_material(builder, Color("#b3ac9b"), 0.84, "limestone-v3.webp", 0.36, 0.40, 0.01)
	var mat_soil := StandardMaterial3D.new()
	mat_soil.albedo_color = Color("#4d4032")
	mat_soil.roughness = 0.96
	var headstone := preload("res://assets/brastos-plank.tres")
	var mat_plank_a := StandardMaterial3D.new()
	mat_plank_a.albedo_color = Color("#72604d")
	mat_plank_a.roughness = 0.90
	var mat_plank_b := StandardMaterial3D.new()
	mat_plank_b.albedo_color = Color("#5a4c3f")
	mat_plank_b.roughness = 0.92
	var mat_bronze: Material = builder.get("mat_bronze")
	var mat_flame: Material = builder.get("mat_flame")
	var mat_wood_dark: Material = builder.get("mat_wood_dark")

	# 1. Promontorio basáltico macizo 100 % cimentado bajo TODO el perímetro del Cementerio (tope a y<=36.1m para dejar 100% libre la pradera en y=36.85m y la escalinata)
	var cliff_block := make_faceted_cliff_block_mesh(20261124, 5)
	for b_cfg in [
		[Vector3(45.0, 21.8, cz - 0.2), Vector3(16.2, 13.9, 13.6), 0.10],
		[Vector3(38.2, 21.8, cz + 0.1), Vector3(8.4, 13.8, 9.8), -0.32],
		[Vector3(51.8, 21.8, cz + 0.1), Vector3(8.4, 13.8, 9.8), 0.26],
		[Vector3(45.0, 21.8, cz - 5.2), Vector3(14.0, 13.8, 7.2), 0.05],
		[Vector3(39.6, 21.8, cz + 3.4), Vector3(7.6, 13.5, 5.8), -0.18],
		[Vector3(50.4, 21.8, cz + 3.4), Vector3(7.6, 12.35, 5.8), 0.22],
		[Vector3(38.4, 21.8, cz - 3.6), Vector3(7.4, 13.6, 6.6), 0.42],
		[Vector3(51.6, 21.8, cz - 3.6), Vector3(7.4, 13.6, 6.6), -0.40],
	]:
		var cb := MeshInstance3D.new()
		cb.name = "GraveyardCliffBase"
		cb.mesh = cliff_block
		cb.material_override = mat_cliff
		cb.position = b_cfg[0]
		cb.scale = b_cfg[1]
		cb.rotation.y = float(b_cfg[2])
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		gy_root.add_child(cb)

	# 1B. Plaza de cruce de cumbre unificada a y=34.74m (x=49.0..53.9, z=42.6..47.8)
	#     Conecta limpia y accesiblemente (con WalkableGrid 100% continuo):
	#     - Sur (z=47.6): llegada de RusticStair_A5North
	#     - Oeste (x=49.0, z=42.98..45.42): salida 100% abierta hacia RusticStair_A5RidgeW (sin muros ni postes solapados)
	#     - Norte (z=42.65, x=50.0..52.8): arranque directo de la escalinata ancha y suave hacia el Cementerio de Brastos
	var summit_land := Node3D.new()
	summit_land.name = "A5NorthSummitLanding"
	gy_root.add_child(summit_land)
	_box(summit_land, "SummitLandingCore", Vector3(51.45, 31.65, 45.20), Vector3(4.80, 5.90, 5.20), mat_wall)
	_box(summit_land, "SummitLandingDeck", Vector3(51.45, 34.59, 45.20), Vector3(4.90, 0.30, 5.25), mat_flag)
	# Bordillo protector este del rellano de cumbre + farol sobrio en esquina NE
	_box(summit_land, "SummitEastCurb", Vector3(53.85, 35.02, 45.20), Vector3(0.40, 0.56, 5.15), mat_wall)
	_box(summit_land, "SummitEastCurbCap", Vector3(53.85, 35.34, 45.20), Vector3(0.48, 0.12, 5.25), mat_flag)
	SceneEnhancer.add_box_collider(summit_land, Vector3(53.85, 35.40, 45.20), Vector3(0.48, 1.35, 5.25))
	# Bordillo corto SW entre el borde sur de A5RidgeW (z=45.65) y el borde oeste de A5North (z=47.75)
	_box(summit_land, "SummitSouthWestCurb", Vector3(49.18, 35.02, 46.75), Vector3(0.40, 0.56, 2.05), mat_wall)
	_box(summit_land, "SummitSouthWestCurbCap", Vector3(49.18, 35.34, 46.75), Vector3(0.48, 0.12, 2.15), mat_flag)
	SceneEnhancer.add_box_collider(summit_land, Vector3(49.18, 35.40, 46.75), Vector3(0.48, 1.35, 2.15))
	_box(summit_land, "SummitCornerPillar", Vector3(53.75, 35.38, 42.85), Vector3(0.56, 1.15, 0.56), mat_flag)
	# Completar la cuña entre el muro diagonal y el peto este del rellano.
	var join_a := Vector3(52.79, 34.74, 41.71)
	var join_b := Vector3(53.75, 34.74, 42.85)
	var join_mid := join_a.lerp(join_b, 0.5)
	var join_angle := atan2(join_b.x - join_a.x, join_b.z - join_a.z)
	var joint := _box(summit_land, "EastDiagonalJoint", join_mid - Vector3.UP * 0.46, Vector3(0.52, 1.94, 1.61), mat_wall)
	joint.rotation.y = join_angle
	var coping := _box(summit_land, "EastDiagonalCoping", join_mid + Vector3.UP * 0.57, Vector3(0.56, 0.12, 1.65), mat_flag)
	coping.rotation.y = join_angle
	SceneEnhancer.add_segment_barrier(summit_land, join_a, join_b, 0.36, 1.17)
	var sl_flm := _cyl(summit_land, "SummitCornerLanternFlame", Vector3(53.75, 36.10, 42.85), 0.055, 0.075, 0.20, mat_flame, 7, false)
	sl_flm.add_to_group("night_flame")
	var sl_lt := OmniLight3D.new()
	sl_lt.name = "SummitCornerLanternLight"
	sl_lt.position = Vector3(53.75, 36.42, 42.85)
	sl_lt.light_color = Color(1.0, 0.78, 0.42)
	sl_lt.light_energy = 1.45
	sl_lt.omni_range = 12.0
	summit_land.add_child(sl_lt)
	builder.call("register_flame_fx", sl_flm, sl_lt, false)

	# Eje directo y 100% caminable (pendiente 24.7°, ancho 2.96m) uniendo el borde norte del rellano de cumbre
	# (51.40, 34.74, 42.65) con la entrada SE del Cementerio (48.85, 36.85, 38.85), dejando >1.2m libres junto a RusticStair_A5RidgeW
	var st_a := Vector3(51.40, 34.74, 42.65)
	var st_b := Vector3(48.85, y_top, 38.85)
	var st_vec := st_b - st_a
	var st_horiz := Vector2(st_vec.x, st_vec.z)
	var st_run := st_horiz.length() # ~4.58m -> pendiente 24.7° (WalkableGrid normal.y=0.908, dy/1.5m=0.69m <= 0.85m!)
	var st_dir2 := st_horiz.normalized()
	var st_perp2 := Vector2(-st_dir2.y, st_dir2.x)
	var st_yaw := atan2(st_dir2.x, st_dir2.y)
	var st_mid_2d := Vector2((st_a.x + st_b.x) * 0.5, (st_a.z + st_b.z) * 0.5)

	# 2. Pradera costera amplia y serena en la cima del acantilado (+58 %, con sendero curvo y vistas abiertas al mar)
	var st_turf := SurfaceTool.new()
	st_turf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_r := 64
	var rings := 12
	var rad_x := 7.45
	var rad_z := 6.25
	var ring_pts: Array = []
	for ri in range(rings + 1):
		var rf := float(ri) / float(rings)
		var row: Array = []
		for si in range(segs_r):
			var ang := (float(si) / float(segs_r)) * TAU
			var organic := 1.0 + 0.08 * sin(ang * 3.0 + 0.4) + 0.045 * cos(ang * 5.0 - 0.9)
			var rx := cos(ang) * rad_x * rf * organic
			var rz := sin(ang) * rad_z * rf * organic
			var wx := cx + rx
			var wz := cz + rz
			var edge_drop := smoothstep(0.78, 1.0, rf) * 0.54
			var micro_h := sin(wx * 0.65) * cos(wz * 0.60) * 0.055 * (1.0 - smoothstep(0.68, 1.0, rf))
			var wy := y_top + micro_h - edge_drop
			# Recortar la pradera bajo la escalera, incluyendo la última contrahuella.
			var access := Vector2(wx - st_a.x, wz - st_a.z)
			var progress := clampf(access.dot(st_dir2) / st_run, 0.0, 1.0)
			var shoulder := smoothstep(1.40, 2.14, absf(access.dot(st_perp2)))
			var limit := lerpf(st_a.y, st_b.y, progress) - 0.16
			wy = lerpf(minf(wy, limit), wy, maxf(shoulder, smoothstep(st_run, st_run + 0.48, access.dot(st_dir2))))
			var col_in := Color("#5e7b49").lerp(Color("#728c56"), 0.5 + 0.5 * sin(wx * 0.55 + wz * 0.45))
			var col_path := Color("#8b7f68")
			var path_w := (1.0 - smoothstep(0.55, 1.65, absf(wx - cx))) * smoothstep(cz - 1.8, cz + 5.2, wz)
			var col_v := col_in.lerp(col_path, path_w * 0.54).lerp(Color("#5d645c"), smoothstep(0.78, 1.0, rf))
			row.append([Vector3(wx, wy, wz), col_v])
		ring_pts.append(row)
	for ri in range(rings):
		for si in range(segs_r):
			var sn := (si + 1) % segs_r
			var a0: Array = ring_pts[ri][si]
			var a1: Array = ring_pts[ri][sn]
			var b1: Array = ring_pts[ri + 1][sn]
			var b0: Array = ring_pts[ri + 1][si]
			# Winding horario visto desde +Y para normal apuntando arriba (corrige pradera invisible por backface culling!)
			st_turf.set_color(a0[1]); st_turf.set_uv(Vector2(a0[0].x * 0.3, a0[0].z * 0.3)); st_turf.add_vertex(a0[0])
			st_turf.set_color(b1[1]); st_turf.set_uv(Vector2(b1[0].x * 0.3, b1[0].z * 0.3)); st_turf.add_vertex(b1[0])
			st_turf.set_color(a1[1]); st_turf.set_uv(Vector2(a1[0].x * 0.3, a1[0].z * 0.3)); st_turf.add_vertex(a1[0])
			st_turf.set_color(a0[1]); st_turf.set_uv(Vector2(a0[0].x * 0.3, a0[0].z * 0.3)); st_turf.add_vertex(a0[0])
			st_turf.set_color(b0[1]); st_turf.set_uv(Vector2(b0[0].x * 0.3, b0[0].z * 0.3)); st_turf.add_vertex(b0[0])
			st_turf.set_color(b1[1]); st_turf.set_uv(Vector2(b1[0].x * 0.3, b1[0].z * 0.3)); st_turf.add_vertex(b1[0])
	st_turf.generate_normals()
	var turf_mi := MeshInstance3D.new()
	turf_mi.name = "GraveyardNaturalMeadow"
	turf_mi.mesh = st_turf.commit()
	var mat_meadow := StandardMaterial3D.new()
	mat_meadow.vertex_color_use_as_albedo = true
	mat_meadow.vertex_color_is_srgb = true
	mat_meadow.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_meadow.roughness = 0.94
	var tex_earth: Texture2D = builder.call("_load_tex", "earth.webp")
	if tex_earth:
		mat_meadow.albedo_texture = tex_earth
	turf_mi.material_override = mat_meadow
	turf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	gy_root.add_child(turf_mi)
	# Losas físicas de la pradera inscritas en el óvalo (Safe_Graveyard_Landing_* -> WalkableGrid 100% continuo y cero saliente sobre la escalinata SE!)
	for gy_col_spec in [
		["Safe_Graveyard_Landing_Core", Vector3(44.8, y_top - 0.14, 35.2), Vector3(9.6, 0.28, 7.6)],
		["Safe_Graveyard_Landing_West", Vector3(42.6, y_top - 0.14, 36.8), Vector3(6.6, 0.28, 5.4)],
		["Safe_Graveyard_Landing_Entry", Vector3(47.6, y_top - 0.14, 38.2), Vector3(3.2, 0.28, 1.8)],
	]:
		var gsb := SceneEnhancer.add_box_collider(gy_root, gy_col_spec[1], gy_col_spec[2])
		gsb.name = str(gy_col_spec[0])

	# Faldón rocoso continuo bajo el borde exterior de la pradera (dejando abierta la embocadura SE de la escalinata)
	var st_skirt := SurfaceTool.new()
	st_skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_ring: Array = ring_pts[rings]
	for si in range(segs_r):
		var sn := (si + 1) % segs_r
		var top_a: Vector3 = outer_ring[si][0]
		var top_b: Vector3 = outer_ring[sn][0]
		var mid_sk := (top_a + top_b) * 0.5
		var rel_sk := Vector2(mid_sk.x - st_a.x, mid_sk.z - st_a.z)
		var along_sk := rel_sk.dot(st_dir2)
		var lat_sk := absf(rel_sk.dot(st_perp2))
		if along_sk >= -0.5 and along_sk <= st_run + 1.2 and lat_sk < 2.25:
			continue
		var out_a := (Vector3(top_a.x - cx, 0.0, top_a.z - cz)).normalized()
		var out_b := (Vector3(top_b.x - cx, 0.0, top_b.z - cz)).normalized()
		var bot_a := top_a + out_a * 0.85 + Vector3(0.0, -4.6, 0.0)
		var bot_b := top_b + out_b * 0.85 + Vector3(0.0, -4.6, 0.0)
		_emit_quad_vcol(st_skirt, top_a, top_b, bot_b, bot_a, Color("#5a6258"), Color("#5a6258"), Color("#3e4544"), Color("#3e4544"))
	st_skirt.generate_normals()
	var skirt_mi := MeshInstance3D.new()
	skirt_mi.name = "GraveyardRimSkirt"
	skirt_mi.mesh = st_skirt.commit()
	skirt_mi.material_override = mat_cliff
	skirt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	gy_root.add_child(skirt_mi)

	# Escalinata accesible de 10 peldaños de piedra caliza con cimentación maciza y muretes laterales (batched MultiMesh)
	var core_box := _box(gy_root, "GraveyardStairCore", Vector3(st_mid_2d.x, 32.65, st_mid_2d.y), Vector3(3.35, 4.10, st_run + 0.65), mat_wall)
	core_box.rotation.y = st_yaw
	var gy_steps_n := 10
	var gy_wall_xfs: Array[Transform3D] = []
	var gy_flag_xfs: Array[Transform3D] = []
	for st_i in range(gy_steps_n):
		var frac := (float(st_i) + 0.5) / float(gy_steps_n)
		var sp := st_a.lerp(st_b, frac)
		var step_h := maxf(0.36, (sp.y - st_a.y) + 0.40)
		gy_flag_xfs.append(Transform3D(Basis.from_euler(Vector3(0.0, st_yaw, 0.0)) * Basis.from_scale(Vector3(2.96, step_h, st_run / float(gy_steps_n) + 0.22)), Vector3(sp.x, sp.y - step_h * 0.5, sp.z)))
	for cheek_s in [-1.0, 1.0]:
		var chk_off := st_perp2 * (float(cheek_s) * 1.68)
		var heel := st_a + Vector3(chk_off.x, 0.0, chk_off.y)
		var orientation := Basis(Vector3.UP, st_yaw)
		gy_wall_xfs.append(Transform3D(orientation.scaled_local(Vector3(0.40, 0.90, 0.54)), heel))
		gy_flag_xfs.append(Transform3D(orientation.scaled_local(Vector3(0.48, 0.12, 0.58)), heel + Vector3.UP * 0.50))
		for ci in range(4):
			var cf := lerpf(0.16, 0.92, float(ci) / 3.0)
			var cp := st_a.lerp(st_b, cf)
			gy_wall_xfs.append(Transform3D(Basis.from_euler(Vector3(0.0, st_yaw, 0.0)) * Basis.from_scale(Vector3(0.40, 1.15, st_run * 0.25 + 0.14)), Vector3(cp.x + chk_off.x, cp.y - 0.15, cp.z + chk_off.y)))
			gy_flag_xfs.append(Transform3D(Basis.from_euler(Vector3(0.0, st_yaw, 0.0)) * Basis.from_scale(Vector3(0.48, 0.11, st_run * 0.25 + 0.18)), Vector3(cp.x + chk_off.x, cp.y + 0.46, cp.z + chk_off.y)))
		var c_p0 := st_a.lerp(st_b, 0.14) + Vector3(chk_off.x, 0.1, chk_off.y)
		var c_p1 := st_a.lerp(st_b, 0.96) + Vector3(chk_off.x, 0.1, chk_off.y)
		SceneEnhancer.add_segment_barrier(gy_root, c_p0, c_p1, 0.34, 1.35)

	# Rampa física continua exacta alineada al eje de la escalinata (Safe_Ramp_GraveyardAccess -> WalkableGrid 100% conectado, cara superior enrasada de st_a a st_b!)
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = "Safe_Ramp_GraveyardAccess"
	var ramp_cs := CollisionShape3D.new()
	var ramp_box := BoxShape3D.new()
	ramp_box.size = Vector3(2.96, 0.30, st_vec.length() + 0.12)
	ramp_cs.shape = ramp_box
	ramp_sb.add_child(ramp_cs)
	gy_root.add_child(ramp_sb)
	var ramp_fwd := st_vec.normalized()
	var ramp_right := Vector3.UP.cross(ramp_fwd).normalized()
	var ramp_up := ramp_fwd.cross(ramp_right).normalized()
	var ramp_mid := (st_a + st_b) * 0.5 - ramp_up * 0.15
	ramp_sb.transform = Transform3D(Basis(ramp_right, ramp_up, ramp_fwd), ramp_mid)

	# Muros bajos de piedra caliza y basalto rodeando todo el perímetro del Cementerio (batched MultiMesh)
	var wall_root := Node3D.new()
	wall_root.name = "GraveyardPerimeterWall"
	gy_root.add_child(wall_root)
	var wall_segs := 30
	var wrx := 6.72
	var wrz := 5.52
	for wi in range(wall_segs):
		var a0 := (float(wi) / float(wall_segs)) * TAU
		var a1 := (float(wi + 1) / float(wall_segs)) * TAU
		var org0 := 1.0 + 0.06 * sin(a0 * 3.0 + 0.4) + 0.03 * cos(a0 * 5.0 - 0.9)
		var org1 := 1.0 + 0.06 * sin(a1 * 3.0 + 0.4) + 0.03 * cos(a1 * 5.0 - 0.9)
		var p0 := Vector3(cx + cos(a0) * wrx * org0, y_top, cz + sin(a0) * wrz * org0)
		var p1 := Vector3(cx + cos(a1) * wrx * org1, y_top, cz + sin(a1) * wrz * org1)
		var mid := (p0 + p1) * 0.5
		var rel_w := Vector2(mid.x - st_a.x, mid.z - st_a.z)
		var along_w := rel_w.dot(st_dir2)
		var lat_w := absf(rel_w.dot(st_perp2))
		if along_w >= 0.0 and along_w <= st_run + 1.5 and lat_w < 2.20:
			continue
		var seg_vec := p1 - p0
		var seg_len := Vector2(seg_vec.x, seg_vec.z).length() + 0.14
		var seg_yaw := atan2(seg_vec.x, seg_vec.z)
		var wh := 0.72 + rng.randf_range(-0.05, 0.06)
		gy_wall_xfs.append(Transform3D(Basis.from_euler(Vector3(0.0, seg_yaw, 0.0)) * Basis.from_scale(Vector3(0.46, wh + 0.24, seg_len)), Vector3(mid.x, y_top + wh * 0.5 - 0.18, mid.z)))
		gy_flag_xfs.append(Transform3D(Basis.from_euler(Vector3(0.0, seg_yaw, 0.0)) * Basis.from_scale(Vector3(0.56, 0.11, seg_len + 0.04)), Vector3(mid.x, y_top + wh - 0.03, mid.z)))
		SceneEnhancer.add_segment_barrier(wall_root, p0 + Vector3(0.0, 0.1, 0.0), p1 + Vector3(0.0, 0.1, 0.0), 0.46, 1.05)
	_emit_box_mm(wall_root, "MM_GraveyardMasonryWalls", gy_wall_xfs, mat_wall, true)
	_emit_box_mm(wall_root, "MM_GraveyardStepsAndCaps", gy_flag_xfs, mat_flag, true)
	# Pilares bajos de piedra flanqueando al milímetro la embocadura SE del muro perimetral en lo alto de la escalinata
	for gp_s in [-1.0, 1.0]:
		var pier_pt := st_a.lerp(st_b, 0.94)
		var pier_off := st_perp2 * (float(gp_s) * 1.72)
		var gp_m := _box(wall_root, "GraveyardEntryPier_%s" % ("W" if gp_s < 0.0 else "E"), Vector3(pier_pt.x + pier_off.x, y_top + 0.44, pier_pt.z + pier_off.y), Vector3(0.58, 1.04, 0.58), mat_wall)
		gp_m.rotation.y = st_yaw
		var gp_c := _box(wall_root, "GraveyardEntryPierCap_%s" % ("W" if gp_s < 0.0 else "E"), Vector3(pier_pt.x + pier_off.x, y_top + 1.00, pier_pt.z + pier_off.y), Vector3(0.70, 0.13, 0.70), mat_flag)
		gp_c.rotation.y = st_yaw

	# Lajas desgastadas semienterradas guiando en curva suave desde la llegada SE de la escalinata hasta la tumba de Brastos
	for step_i in range(8):
		var frac_s := float(step_i) / 7.0
		var sp_g := Vector2(st_b.x, st_b.z).lerp(Vector2(cx, cz - 0.35), frac_s)
		sp_g.x += sin(frac_s * PI) * 0.42
		var sl := _box(gy_root, "GraveyardStepSlab_%d" % step_i, Vector3(sp_g.x, y_top + 0.018, sp_g.y), Vector3(0.94 + rng.randf_range(-0.10, 0.12), 0.045, 0.56), mat_flag, false)
		sl.rotation.y = st_yaw * (1.0 - frac_s) + rng.randf_range(-0.14, 0.14)

	# Afloramientos bajos de basalto natural rodeando el borde ampliado del acantilado (100% fuera de la boca SE de la escalinata!)
	var rim_rock_mesh := SceneEnhancer.make_basalt_outcrop_mesh(20261213)
	for rk_cfg in [
		[Vector3(cx - 5.65, y_top + 0.04, cz - 3.0), Vector3(1.35, 0.72, 1.20), 0.4],
		[Vector3(cx - 5.95, y_top + 0.02, cz + 0.1), Vector3(1.45, 0.78, 1.45), 1.3],
		[Vector3(cx - 5.30, y_top + 0.04, cz + 3.4), Vector3(1.25, 0.64, 1.25), -0.6],
		[Vector3(cx + 5.65, y_top + 0.04, cz - 2.9), Vector3(1.35, 0.72, 1.20), 2.1],
		[Vector3(cx + 5.95, y_top + 0.02, cz + 0.2), Vector3(1.45, 0.78, 1.35), -1.1],
		[Vector3(cx + 5.85, y_top + 0.04, cz + 1.85), Vector3(1.10, 0.54, 1.05), 0.8],
		[Vector3(cx - 3.30, y_top - 0.08, cz - 5.05), Vector3(1.55, 0.46, 1.05), 0.2],
		[Vector3(cx + 3.35, y_top - 0.08, cz - 5.00), Vector3(1.50, 0.44, 1.00), -0.3],
		[Vector3(cx - 3.15, y_top + 0.02, cz + 4.75), Vector3(1.25, 0.56, 0.95), 0.9],
		[Vector3(cx - 0.35, y_top + 0.02, cz + 5.20), Vector3(1.15, 0.48, 0.88), -0.7],
	]:
		var rm := MeshInstance3D.new()
		rm.name = "GraveyardRimBasalt"
		rm.mesh = rim_rock_mesh
		rm.material_override = mat_cliff
		rm.position = rk_cfg[0]
		rm.scale = rk_cfg[1]
		rm.rotation.y = float(rk_cfg[2])
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		gy_root.add_child(rm)

	# Dos cipreses/pinos costeros sobrios enmarcando los flancos laterales (jamás tapan el horizonte marino norte)
	var pine_mesh: ArrayMesh = builder.call("_make_pine_tier_mesh")
	var gy_tree_trunks: Array[Transform3D] = []
	var gy_tree_canopies: Array[Transform3D] = []
	var gy_tree_cols: Array[Color] = []
	for t_cfg in [
		[Vector3(cx - 5.25, y_top - 0.05, cz + 0.85), 1.08, 0.08],
		[Vector3(cx + 5.20, y_top - 0.05, cz + 1.05), 1.02, -0.06],
	]:
		var tp: Vector3 = t_cfg[0]
		var tsc: float = float(t_cfg[1])
		var lean_z: float = float(t_cfg[2])
		var tb := Basis.from_euler(Vector3(0.03, rng.randf_range(0.0, TAU), lean_z))
		gy_tree_trunks.append(Transform3D(tb * Basis.from_scale(Vector3(0.18 * tsc, 3.2 * tsc, 0.18 * tsc)), tp + Vector3(0.0, 1.55 * tsc, 0.0)))
		gy_tree_canopies.append(Transform3D(tb * Basis.from_scale(Vector3(1.28 * tsc, 1.38 * tsc, 1.24 * tsc)), tp + Vector3(0.0, 2.35 * tsc, 0.0)))
		gy_tree_cols.append(Color("#2d4530"))
		gy_tree_canopies.append(Transform3D((tb * Basis.from_euler(Vector3(0.0, 1.2, 0.0))) * Basis.from_scale(Vector3(0.92 * tsc, 1.25 * tsc, 0.90 * tsc)), tp + Vector3(0.08 * tsc, 3.45 * tsc, -0.05 * tsc)))
		gy_tree_cols.append(Color("#3a543a"))
		SceneEnhancer.add_cyl_collider(gy_root, tp + Vector3(0.0, 1.4, 0.0), 0.28, 2.8)
	var tr_cyl: Mesh = builder.call("_make_organic_tree_trunk_mesh")
	var tr_mat: Material = builder.call("_get_tree_bark_material")
	var empty_tr_c: Array[Color] = []
	var mm_gtr: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_GraveyardPineTrunks", tr_cyl, tr_mat, gy_tree_trunks, empty_tr_c)
	mm_gtr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	gy_root.add_child(mm_gtr)
	var gy_canopy_mat: Material = builder.call("_make_graveyard_canopy_material")
	var mm_gcn: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_GraveyardPineCanopies", pine_mesh, gy_canopy_mat, gy_tree_canopies, gy_tree_cols)
	mm_gcn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	gy_root.add_child(mm_gcn)

	# Banco humilde de meditación en madera y piedra mirando a las tumbas y al mar norte (sin estorbar el acceso SE)
	var med_bench := Node3D.new()
	med_bench.name = "GraveyardContemplationBench"
	med_bench.position = Vector3(cx + 4.35, y_top, cz - 0.35)
	med_bench.rotation.y = deg_to_rad(-65.0)
	gy_root.add_child(med_bench)
	_box(med_bench, "BenchSeat", Vector3(0.0, 0.44, 0.0), Vector3(1.58, 0.09, 0.42), mat_plank_a)
	for lx in [-0.56, 0.56]:
		_box(med_bench, "BenchStoneFoot_%d" % int(lx > 0.0), Vector3(lx, 0.21, 0.0), Vector3(0.24, 0.42, 0.38), mat_wall)
	SceneEnhancer.add_box_collider(med_bench, Vector3(0.0, 0.30, 0.0), Vector3(1.62, 0.60, 0.46))
	var gy_bench_slots: Array[Vector3] = [Vector3(-0.38, 0.49, 0.0), Vector3(0.38, 0.49, 0.0)]
	SceneEnhancer._attach_seat_prop(med_bench, "bench", "Banco del acantilado", "[T] Sentarse a contemplar el mar", gy_bench_slots, Vector3(0.0, 0.0, -1.0), 0.24, "nw", false, 2.35)

	# Farol sereno de bronce sobre el pilar este de entrada al Cementerio (sin postes duplicados ni barreras invisibles bloqueando el paso SE)
	var lantern_pier_pt := st_a.lerp(st_b, 0.86) + Vector3(st_perp2.x * 1.92, 0.0, st_perp2.y * 1.92)
	_cyl(gy_root, "GraveyardLanternBase", Vector3(lantern_pier_pt.x, y_top + 1.10, lantern_pier_pt.z), 0.10, 0.12, 0.09, mat_bronze, 8, false)
	var gy_flm := _cyl(gy_root, "GraveyardLanternFlame", Vector3(lantern_pier_pt.x, y_top + 1.23, lantern_pier_pt.z), 0.04, 0.052, 0.17, mat_flame, 7, false)
	gy_flm.add_to_group("night_flame")
	var gy_lt := OmniLight3D.new()
	gy_lt.name = "GraveyardLanternLight"
	gy_lt.position = Vector3(lantern_pier_pt.x, y_top + 1.52, lantern_pier_pt.z)
	gy_lt.light_color = Color(0.95, 0.84, 0.62)
	gy_lt.light_energy = 1.25
	gy_lt.omni_range = 12.0
	gy_root.add_child(gy_lt)
	builder.call("register_flame_fx", gy_flm, gy_lt, false)

	# 3. Ocho tumbas humildes y espaciadas con planchas sencillas de madera y abundantes flores silvestres blancas (PDF p. 27)
	var flower_xf: Array[Transform3D] = []
	var flower_col: Array[Color] = []
	var shrub_xf: Array[Transform3D] = []
	var shrub_col: Array[Color] = []
	var white_bloom_pal: Array[Color] = [Color("#f8f7f0"), Color("#efede2"), Color("#fcfcf8"), Color("#e6eeeb")]
	var turf_greens: Array[Color] = [Color("#4c683d"), Color("#5d7848"), Color("#425b36"), Color("#687b4e")]

	var grave_specs := [
		{"name": "BrastosGrave", "pos": Vector3(45.0, y_top, cz - 2.15), "yaw": 0.02, "is_brastos": true},
		{"name": "GraveNW", "pos": Vector3(41.65, y_top, cz - 1.75), "yaw": 0.16, "is_brastos": false},
		{"name": "GraveNE", "pos": Vector3(48.25, y_top, cz - 1.85), "yaw": -0.14, "is_brastos": false},
		{"name": "GraveMidW", "pos": Vector3(41.15, y_top, cz + 0.75), "yaw": 0.12, "is_brastos": false},
		{"name": "GraveMidE", "pos": Vector3(48.65, y_top, cz + 0.55), "yaw": -0.18, "is_brastos": false},
		{"name": "GraveSW", "pos": Vector3(42.20, y_top, cz + 2.75), "yaw": 0.08, "is_brastos": false},
		{"name": "GraveFarNW", "pos": Vector3(43.20, y_top, cz - 3.60), "yaw": 0.07, "is_brastos": false},
		{"name": "GraveFarNE", "pos": Vector3(46.95, y_top, cz - 3.55), "yaw": -0.09, "is_brastos": false},
	]
	for gi in range(grave_specs.size()):
		var gs: Dictionary = grave_specs[gi]
		var gpos: Vector3 = gs["pos"]
		var gyaw := float(gs["yaw"])
		var is_b := bool(gs["is_brastos"])
		var gnode := Node3D.new()
		gnode.name = str(gs["name"])
		gnode.position = gpos
		gnode.rotation.y = gyaw
		gy_root.add_child(gnode)

		# Túmulo bajo redondeado de tierra natural y hierba
		var mound_w := 0.90 if is_b else 0.76
		var mound_l := 1.58 if is_b else 1.38
		var mound := _cyl(gnode, "Mound", Vector3(0.0, 0.045, 0.22), mound_w * 0.48, mound_w * 0.56, 0.11, mat_soil, 10, false)
		mound.scale = Vector3(1.0, 1.0, mound_l / maxf(0.1, mound_w))
		# Plancha sencilla de madera desgastada por el salitre (sin ornamentación gótica)
		var plank_h := 0.88 if is_b else rng.randf_range(0.64, 0.78)
		var plank := MeshInstance3D.new()
		plank.name = "WoodHeadstone"
		plank.mesh = headstone
		plank.material_override = mat_plank_a if gi % 2 == 0 else mat_plank_b
		plank.scale = Vector3(0.55 if is_b else 0.41, plank_h * 1.18, 0.50)
		plank.position = Vector3(0.0, plank_h * 0.55, -0.56)
		gnode.add_child(plank)
		plank.rotation.z = rng.randf_range(-0.09, 0.09) if not is_b else 0.03
		plank.rotation.x = rng.randf_range(-0.05, 0.07)
		if is_b:
			var epitaph := Label3D.new()
			epitaph.name = "Epitaph"
			epitaph.text = "Brastos"
			epitaph.font_size = 48
			epitaph.pixel_size = 0.005
			epitaph.outline_size = 5
			epitaph.modulate = Color("#eed6a2")
			epitaph.outline_modulate = Color("#35251c")
			epitaph.position = Vector3(0, 0.19, 0.108)
			epitaph.scale.y = 0.55
			plank.add_child(epitaph)
			# Pequeñas piedras de orilla al pie de la plancha de Brastos (sin marcador intrusivo)
			for st_x in [-0.20, 0.02, 0.22]:
				var peb := _cyl(gnode, "BrastosPebble", Vector3(float(st_x), 0.05, -0.40 + rng.randf_range(-0.04, 0.05)), 0.06, 0.08, 0.08, mat_flag, 6, false)
				peb.rotation.y = rng.randf_range(0.0, TAU)
			SceneEnhancer.add_box_collider(gnode, Vector3(0.0, 0.45, -0.56), Vector3(0.48, 0.90, 0.22))
			var bip := SceneEnhancer._attach_interactive_prop(gnode, "shrine", "Tumba de Brastos", "[T] Examinar tumba de Brastos", Vector3.ZERO, "n", "Plancha de madera gastada por el salitre con el nombre «Brastos», cubierta de flores silvestres blancas. Aquí descansa el esposo de Aleitha, capitana del Rosa de los Vientos.")
			bip.set_meta("secret_id", "brastos_grave")
			bip.interact_radius = 2.65
			# Partículas de niebla serena sobre las rocas septentrionales al romperse la maldición (PDF p. 27)
			var mist := GPUParticles3D.new()
			mist.name = "BrastosCurseMistParticles"
			mist.position = Vector3(0.0, 0.65, -1.8)
			mist.amount = 36
			mist.lifetime = 4.6
			mist.emitting = false
			var mpm := ParticleProcessMaterial.new()
			mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			mpm.emission_box_extents = Vector3(5.2, 0.9, 3.8)
			mpm.direction = Vector3(0.35, 0.25, -0.85).normalized()
			mpm.spread = 28.0
			mpm.initial_velocity_min = 0.25
			mpm.initial_velocity_max = 0.72
			mpm.gravity = Vector3(0.0, 0.04, 0.0)
			mpm.scale_min = 1.6
			mpm.scale_max = 3.2
			mpm.color = Color(0.86, 0.92, 0.96, 0.22)
			mist.process_material = mpm
			var mq := QuadMesh.new()
			mq.size = Vector2(2.1, 2.1)
			var mm := StandardMaterial3D.new()
			mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			mm.albedo_texture = _make_radial_glow_tex(Color(0.90, 0.95, 0.98, 0.42), Color(0.84, 0.91, 0.96, 0.16), Color(0.82, 0.90, 0.95, 0.0), 64)
			mm.albedo_color = Color(0.88, 0.94, 0.98, 0.65)
			mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mq.material = mm
			mist.draw_pass_1 = mq
			gnode.add_child(mist)
		else:
			SceneEnhancer.add_box_collider(gnode, Vector3(0.0, 0.36, -0.56), Vector3(0.38, 0.72, 0.18))

		# Abundantes flores silvestres blancas cubriendo cada túmulo (PDF p. 27)
		var n_fl := 14 if is_b else 9
		for fi in range(n_fl):
			var fx := gpos.x + rng.randf_range(-mound_w * 0.56, mound_w * 0.56)
			var fz := gpos.z + 0.22 + rng.randf_range(-mound_l * 0.52, mound_l * 0.52)
			var fsc := rng.randf_range(0.24, 0.44)
			var fb := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(fsc, fsc * 0.88, fsc))
			flower_xf.append(Transform3D(fb, Vector3(fx, y_top + 0.11, fz)))
			flower_col.append(white_bloom_pal[rng.randi() % white_bloom_pal.size()])
		for si in range(4):
			var sx := gpos.x + rng.randf_range(-mound_w * 0.65, mound_w * 0.65)
			var sz := gpos.z + 0.20 + rng.randf_range(-mound_l * 0.58, mound_l * 0.58)
			var ssc := rng.randf_range(0.28, 0.48)
			var sb := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(ssc, ssc * 0.62, ssc))
			shrub_xf.append(Transform3D(sb, Vector3(sx, y_top + 0.08, sz)))
			shrub_col.append(turf_greens[rng.randi() % turf_greens.size()])

	# Hierba costera y abundantes flores blancas silvestres salpicando toda la pradera ampliada + pétalos en la brisa marina
	for wi in range(56):
		var ang_w := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(1.6, 5.25)
		var wx := cx + cos(ang_w) * rr * 1.04
		var wz := cz + sin(ang_w) * rr * 0.88
		var access := Vector2(wx - st_a.x, wz - st_a.z)
		if access.dot(st_dir2) < st_run + 0.62 and absf(access.dot(st_perp2)) < 1.88:
			continue
		if absf(wx - cx) < 0.90 and wz > cz + 0.8:
			continue
		var ssc := rng.randf_range(0.32, 0.60)
		shrub_xf.append(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(ssc, ssc * 0.65, ssc)), Vector3(wx, y_top + 0.06, wz)))
		shrub_col.append(turf_greens[wi % turf_greens.size()])
		if wi % 3 != 2:
			var fsc := rng.randf_range(0.26, 0.44)
			flower_xf.append(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)) * Basis.from_scale(Vector3(fsc, fsc * 0.88, fsc)), Vector3(wx + 0.14, y_top + 0.09, wz - 0.10)))
			flower_col.append(white_bloom_pal[wi % white_bloom_pal.size()])

	var petals := GPUParticles3D.new()
	petals.name = "GraveyardDriftingPetals"
	petals.position = Vector3(cx, y_top + 1.1, cz)
	petals.amount = 24
	petals.lifetime = 6.5
	petals.preprocess = 3.0
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ppm.emission_box_extents = Vector3(5.2, 0.9, 4.4)
	ppm.direction = Vector3(0.72, 0.18, 0.45).normalized()
	ppm.spread = 32.0
	ppm.initial_velocity_min = 0.22
	ppm.initial_velocity_max = 0.52
	ppm.gravity = Vector3(0.0, -0.06, 0.0)
	ppm.turbulence_enabled = true
	ppm.turbulence_noise_strength = 0.35
	ppm.scale_min = 0.55
	ppm.scale_max = 1.15
	petals.process_material = ppm
	var pq := QuadMesh.new()
	pq.size = Vector2(0.11, 0.08)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = _make_radial_glow_tex(Color(0.99, 0.98, 0.94, 0.95), Color(0.96, 0.95, 0.90, 0.50), Color(0.94, 0.93, 0.88, 0.0), 32)
	pmat.albedo_color = Color(0.98, 0.97, 0.92, 0.82)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pq.material = pmat
	petals.draw_pass_1 = pq
	petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gy_root.add_child(petals)

	var gy_shrub_mat := StandardMaterial3D.new()
	gy_shrub_mat.vertex_color_use_as_albedo = true
	gy_shrub_mat.vertex_color_is_srgb = true
	gy_shrub_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gy_shrub_mat.roughness = 0.88
	var gy_fl_mat := StandardMaterial3D.new()
	gy_fl_mat.vertex_color_use_as_albedo = true
	gy_fl_mat.vertex_color_is_srgb = true
	gy_fl_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gy_fl_mat.roughness = 0.72
	var mm_gsh: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_GraveyardGrass", SceneEnhancer.make_botanical_shrub_mesh(), gy_shrub_mat, shrub_xf, shrub_col)
	mm_gsh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gy_root.add_child(mm_gsh)
	var mm_gfl: MultiMeshInstance3D = builder.call("_make_multimesh_batch", "MM_GraveyardWhiteWildflowers", SceneEnhancer.make_blossom_cluster_mesh(), gy_fl_mat, flower_xf, flower_col)
	mm_gfl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gy_root.add_child(mm_gfl)

# ==============================================================================
# HITO DM (PDF p. 12): APAREJOS DE PESCA ABANDONADOS ("Reaparición de zombis")
# ==============================================================================
static func build_zombie_reappearance_gear(builder: Node3D, parent: Node3D) -> Node3D:
	var gear := Node3D.new()
	gear.name = "Z2_ZombieReappearanceGear"
	gear.position = Vector3(36.2, 1.50, 108.65)
	gear.visible = false
	parent.add_child(gear)

	var mat_wood: Material = builder.get("mat_wood")
	var mat_wood_dark: Material = builder.get("mat_wood_dark")
	var mat_rope := StandardMaterial3D.new()
	mat_rope.albedo_color = Color("#b89e72")
	mat_rope.roughness = 0.92
	var mat_wicker := StandardMaterial3D.new()
	mat_wicker.albedo_color = Color("#9b7c52")
	mat_wicker.roughness = 0.90
	var mat_fish := StandardMaterial3D.new()
	mat_fish.albedo_color = Color("#98aeb8")
	mat_fish.metallic = 0.38
	mat_fish.roughness = 0.34

	# 2 cañas de pescar caídas en diagonal en el descansillo inferior de Z2
	var rod_a := _cyl(gear, "DroppedFishingRodA", Vector3(-0.35, 0.06, -0.18), 0.014, 0.026, 2.05, mat_wood, 7)
	rod_a.rotation = Vector3(0.05, 0.58, PI * 0.5)
	var rod_b := _cyl(gear, "DroppedFishingRodB", Vector3(0.28, 0.07, 0.22), 0.012, 0.024, 1.85, mat_wood_dark, 7)
	rod_b.rotation = Vector3(-0.04, -0.72, PI * 0.5)
	# Cesto de pesca volcado + 3 peces plateados desparramados + carrete de sedal
	var creel := _cyl(gear, "OverturnedCreel", Vector3(0.08, 0.17, -0.04), 0.22, 0.18, 0.42, mat_wicker, 10)
	creel.rotation = Vector3(0.0, 0.45, PI * 0.46)
	for f_cfg in [[Vector3(0.42, 0.045, -0.12), 0.35], [Vector3(0.56, 0.045, 0.08), -0.62], [Vector3(0.32, 0.045, 0.18), 1.15]]:
		var fish := _box(gear, "SpilledFish", f_cfg[0], Vector3(0.30, 0.055, 0.10), mat_fish, false)
		fish.rotation.y = float(f_cfg[1])
	_cyl(gear, "FishingLineCoil", Vector3(-0.48, 0.05, 0.24), 0.14, 0.14, 0.08, mat_rope, 10, false)
	var gip := SceneEnhancer._attach_interactive_prop(gear, "table", "Aparejos de pesca abandonados", "[T] Examinar aparejos tirados", Vector3.ZERO, "s", "Cañas de pescar, cesto volcado y captura reciente: Tarak y Blepp soltaron el equipo al huir cuesta arriba perseguidos por tres marineros ahogados.")
	gip.interact_radius = 2.65
	return gear

# ==============================================================================
# HITO DM (PDF p. 13): REVELACIÓN DE RUNARA EN A5 + LLAVE DE PIEDRA LUNAR
# ==============================================================================
static func build_a5_runara_revelation_fx(builder: Node3D, a5_node: Node3D, y: float) -> Node3D:
	var rev := Node3D.new()
	rev.name = "A5_RunaraRevelationFx"
	rev.visible = false
	a5_node.add_child(rev)

	# Halo radiante animado con shader de runas doradas + motas ascendentes dracónicas
	var aura_sh := Shader.new()
	aura_sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float pulse = 0.72 + 0.28 * sin(TIME * 2.2 + UV.x * 18.8495);
	float band = 0.5 + 0.5 * cos(UV.x * 37.699 - TIME * 1.6);
	ALBEDO = mix(vec3(1.0, 0.76, 0.30), vec3(1.0, 0.95, 0.72), band * 0.65);
	ALPHA = clamp((0.36 + 0.34 * band) * pulse, 0.0, 0.78);
}
"""
	var mat_aura := ShaderMaterial.new()
	mat_aura.shader = aura_sh
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "BronzeDragonSanctuaryHalo"
	var tm := TorusMesh.new()
	tm.inner_radius = 3.05
	tm.outer_radius = 3.30
	tm.rings = 36
	tm.ring_segments = 10
	ring_mi.mesh = tm
	ring_mi.material_override = mat_aura
	ring_mi.position = Vector3(40.5, y + 0.10, 69.5)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rev.add_child(ring_mi)

	var rev_motes := GPUParticles3D.new()
	rev_motes.name = "RunaraRevelationMotes"
	rev_motes.position = Vector3(40.5, y + 0.4, 69.5)
	rev_motes.amount = 38
	rev_motes.lifetime = 3.4
	rev_motes.preprocess = 1.5
	var rpm := ParticleProcessMaterial.new()
	rpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	rpm.emission_ring_axis = Vector3.UP
	rpm.emission_ring_radius = 3.20
	rpm.emission_ring_inner_radius = 2.65
	rpm.emission_ring_height = 0.25
	rpm.direction = Vector3.UP
	rpm.spread = 14.0
	rpm.initial_velocity_min = 0.55
	rpm.initial_velocity_max = 1.35
	rpm.gravity = Vector3(0.0, 0.12, 0.0)
	rpm.scale_min = 0.55
	rpm.scale_max = 1.25
	rev_motes.process_material = rpm
	var rq := QuadMesh.new()
	rq.size = Vector2(0.22, 0.22)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = _make_radial_glow_tex(Color(1.0, 0.96, 0.76, 1.0), Color(1.0, 0.80, 0.36, 0.45), Color(1.0, 0.70, 0.22, 0.0), 48)
	rmat.albedo_color = Color(1.0, 0.90, 0.55, 0.90)
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rq.material = rmat
	rev_motes.draw_pass_1 = rq
	rev_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rev.add_child(rev_motes)

	var drac_light := OmniLight3D.new()
	drac_light.name = "RunaraDragonPresenceLight"
	drac_light.position = Vector3(40.5, y + 4.4, 69.5)
	drac_light.light_color = Color(1.0, 0.80, 0.40)
	drac_light.light_energy = 3.2
	drac_light.omni_range = 18.0
	rev.add_child(drac_light)

	# Llave de piedra lunar resplandeciente sobre el ara de ofrendas (x=42.75, y+0.94, z=69.5)
	var key_node := Node3D.new()
	key_node.name = "MoonstoneKeyDisplay"
	key_node.position = Vector3(42.75, y + 0.94, 69.5)
	rev.add_child(key_node)
	var mat_velvet := StandardMaterial3D.new()
	mat_velvet.albedo_color = Color("#243b57")
	mat_velvet.roughness = 0.92
	var mat_moonstone := StandardMaterial3D.new()
	mat_moonstone.albedo_color = Color("#dceeff")
	mat_moonstone.roughness = 0.14
	mat_moonstone.metallic = 0.25
	mat_moonstone.emission_enabled = true
	mat_moonstone.emission = Color("#82c6ff")
	mat_moonstone.emission_energy_multiplier = 1.65
	_box(key_node, "VelvetCushion", Vector3(0.0, 0.03, 0.28), Vector3(0.32, 0.06, 0.24), mat_velvet, false)
	_cyl(key_node, "MoonstoneKeyBow", Vector3(-0.07, 0.085, 0.28), 0.048, 0.048, 0.025, mat_moonstone, 12, false)
	_box(key_node, "MoonstoneKeyShaft", Vector3(0.04, 0.085, 0.28), Vector3(0.16, 0.022, 0.028), mat_moonstone, false)
	_box(key_node, "MoonstoneKeyBit", Vector3(0.10, 0.085, 0.31), Vector3(0.04, 0.022, 0.05), mat_moonstone, false)
	var key_lt := OmniLight3D.new()
	key_lt.name = "MoonstoneKeyGlow"
	key_lt.position = Vector3(0.0, 0.26, 0.28)
	key_lt.light_color = Color(0.62, 0.85, 1.0)
	key_lt.light_energy = 1.35
	key_lt.omni_range = 4.5
	key_node.add_child(key_lt)
	var kip := SceneEnhancer._attach_interactive_prop(key_node, "secret", "Llave de piedra lunar", "[T] Examinar llave de piedra lunar", Vector3.ZERO, "w", "La llave tallada en piedra lunar que Runara confía al grupo tras revelar su forma de dragona de bronce: abre el acceso al Observatorio oriental.")
	kip.set_meta("secret_id", "moonstone_key")
	kip.interact_radius = 2.65
	return rev

static func _make_radial_glow_tex(inner_c: Color, mid_c: Color, outer_c: Color, sz: int = 64) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([inner_c, mid_c, outer_c])
	g.offsets = PackedFloat32Array([0.0, 0.40, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = sz
	t.height = sz
	return t

static func _attach_soft_temple_brazier_vfx(brazier: Node3D, origin: Vector3) -> void:
	var spark_tex := _make_radial_glow_tex(Color(1.0, 0.94, 0.68, 1.0), Color(1.0, 0.56, 0.14, 0.48), Color(0.95, 0.28, 0.04, 0.0), 32)
	var smoke_tex := _make_radial_glow_tex(Color(0.88, 0.86, 0.84, 0.16), Color(0.80, 0.80, 0.82, 0.05), Color(0.75, 0.78, 0.80, 0.0), 48)

	var sparks := GPUParticles3D.new()
	sparks.name = "BrazierGoldenSparks"
	sparks.position = origin
	sparks.amount = 14
	sparks.lifetime = 2.15
	sparks.preprocess = 0.9
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.20
	spm.direction = Vector3(0.10, 1.0, -0.06).normalized()
	spm.spread = 32.0
	spm.initial_velocity_min = 0.36
	spm.initial_velocity_max = 0.88
	spm.gravity = Vector3(0.0, 0.10, 0.0)
	spm.turbulence_enabled = true
	spm.turbulence_noise_strength = 0.35
	spm.turbulence_noise_scale = 3.2
	spm.scale_min = 0.40
	spm.scale_max = 1.00
	var s_grad := Gradient.new()
	s_grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.58, 0.0),
		Color(1.0, 0.78, 0.30, 0.95),
		Color(1.0, 0.42, 0.10, 0.65),
		Color(0.85, 0.18, 0.04, 0.0)
	])
	s_grad.offsets = PackedFloat32Array([0.0, 0.14, 0.65, 1.0])
	var s_ramp := GradientTexture1D.new()
	s_ramp.gradient = s_grad
	spm.color_ramp = s_ramp
	sparks.process_material = spm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.062, 0.062)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = spark_tex
	smat.albedo_color = Color(1.0, 0.82, 0.38, 0.95)
	smat.vertex_color_use_as_albedo = true
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.65, 0.20)
	smat.emission_texture = spark_tex
	smat.emission_energy_multiplier = 1.65
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sq.material = smat
	sparks.draw_pass_1 = sq
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brazier.add_child(sparks)

	var smoke := GPUParticles3D.new()
	smoke.name = "BrazierIncenseSmoke"
	smoke.position = origin + Vector3(0.0, 0.32, 0.0)
	smoke.amount = 7
	smoke.lifetime = 3.0
	smoke.preprocess = 1.2
	var kpm := ParticleProcessMaterial.new()
	kpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	kpm.emission_sphere_radius = 0.16
	kpm.direction = Vector3(0.08, 1.0, -0.05).normalized()
	kpm.spread = 16.0
	kpm.initial_velocity_min = 0.22
	kpm.initial_velocity_max = 0.46
	kpm.gravity = Vector3(0.0, 0.04, 0.0)
	kpm.scale_min = 0.45
	kpm.scale_max = 1.15
	smoke.process_material = kpm
	var kq := QuadMesh.new()
	kq.size = Vector2(0.38, 0.38)
	var kmat := StandardMaterial3D.new()
	kmat.albedo_texture = smoke_tex
	kmat.albedo_color = Color(0.88, 0.86, 0.84, 0.22)
	kmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	kmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	kmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	kmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	kq.material = kmat
	smoke.draw_pass_1 = kq
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brazier.add_child(smoke)
