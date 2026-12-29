class_name PleamarBasaltKit
extends RefCounted

## Generador procedural modular de arquitectura volcánica de basalto gris oscuro (6 caras)
## para Las Cuevas de Pleamar (Godot 4.7.2 Forward+ · optimizado para GeForce MX350 con MultiMesh).
## Revisión Fase 1.2b:
## - Albedo volcánico pizarra calibrado para ACES Filmic (facetas legibles, sin negro empastado ni tapas blancas).
## - Separación física entre banda de salpicadura húmeda sobre la línea de marea y roca sumergida mate oscura
##   (elimina por completo reflejos cian artificiales bajo el agua en B1).
## - Musgo costero orgánico en terrazas altas del acantilado exterior y tapa limpia de sección arquitectónica.

## Variante ligera para los bloques solapados del litoral. Las vetas y la humedad
## están en coordenadas mundiales para que las juntas no reinicien el dibujo.
const COAST_SHADER := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_tint : source_color;
uniform float base_roughness;
uniform float allow_coastal_moss;
uniform float worn_stair_mode = 0.0;
uniform float sea_level_y;
varying vec3 wp;
varying vec3 world_normal;
varying vec3 shade;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Compensar el estiramiento de los bloques antes de aplicar la base de cada instancia.
	vec3 scale2 = vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
		dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
	NORMAL = normalize(NORMAL / scale2);
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	shade = COLOR.rgb;
}

void fragment() {
	vec3 n = normalize(world_normal);
	// Dos proyecciones oblicuas de escalas distintas evitan el estiramiento en los flancos.
	vec2 face = vec2(wp.x + 0.53 * wp.z, wp.y - 0.36 * wp.z);
	vec2 bed = vec2(wp.z - 0.32 * wp.x, wp.y + 0.41 * wp.x);
	vec3 stone = texture(albedo_tex, face * 0.27).rgb;
	// Desvanecer la proyección que se ve de canto para evitar franjas en el musgo.
	float side = smoothstep(0.20, 0.82, abs(dot(n, vec3(0.31, -0.39, 0.87))));
	vec3 grain = mix(texture(albedo_tex, bed * 0.91).rgb, texture(albedo_tex, face * 1.17).rgb, side);
	vec3 veins = texture(macro_tex, face * 0.16 + bed * 0.014).rgb;
	float lum = dot(stone * 0.46 + veins * 0.32 + grain * 0.22, vec3(0.3,0.6,0.1));
	vec3 rock = base_tint.rgb * shade * mix(vec3(0.43,0.50,0.54),vec3(1.74,1.54,1.34),smoothstep(0.03,0.23,lum));
	float seam = dot(wp,vec3(0.11,0.39,-0.06)) + veins.g * 0.54 + stone.r * 0.32;
	rock *= 1.0 - 0.36 * (1.0 - smoothstep(0.015,0.065,abs(fract(seam)-0.5))) * smoothstep(0.08,0.26,stone.g);
	// La colonia sigue las fisuras, con bordes rotos y goteos verticales.
	float damp = texture(macro_tex, face * vec2(0.076,0.043) + vec2(0.31,0.12)).g;
	float cover = 0.51 * damp + 0.29 * veins.g + 0.20 * grain.g + 0.058 * n.y;
	float moss = smoothstep(0.049,0.106,cover) * smoothstep(0.9,3.8,wp.y) * allow_coastal_moss;
	vec3 lichen = mix(vec3(0.014,0.042,0.026),vec3(0.098,0.153,0.043),smoothstep(0.035,0.28,grain.g + 0.075 * n.y));
	rock = mix(rock,lichen * shade,moss);
	float height = wp.y - sea_level_y + (grain.r - 0.18) * 0.43;
	float wet = 1.0 - smoothstep(0.28,1.45,height);
	float dry = smoothstep(-0.9,0.07,height);
	if (worn_stair_mode > 0.5) {
		// Pizarra expuesta por las pisadas. Sal en los filos y verdín en las grietas húmedas.
		vec3 weathering = texture(macro_tex, wp.xz * 0.63 + vec2(0.07,-0.05) * wp.y).rgb;
		float salt = smoothstep(0.027,0.24,weathering.g + grain.r * 0.19);
		vec3 slate = mix(vec3(0.082,0.108,0.129),vec3(0.224,0.222,0.19),salt);
		float stain = smoothstep(0.08,0.18,damp + grain.g * 0.22) * (1.0 - smoothstep(0.15,2.7,height));
		rock = shade * mix(slate,vec3(0.052,0.088,0.044),stain * 0.78);
		rock *= 0.86 + 1.25 * lum;
		wet *= 0.69;
	}
	ALBEDO = rock * mix(1.0,0.44,wet) * mix(0.3,1.0,dry);
	// El pase de profundidad no necesita muestrear texturas para calcular la rugosidad.
	ROUGHNESS = mix(0.56,base_roughness,smoothstep(0.22,1.4,wp.y - sea_level_y));
	SPECULAR = mix(0.18,0.27,wet) * dry;
}
"""

static func make_basalt_material(
	tint: Color = Color("#55606e"),
	roughness_val: float = 0.84,
	wet_sea_y: float = 0.0,
	is_section_cut_cap: bool = false,
	is_worn_stair: bool = false,
	eroded: bool = false
) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = COAST_SHADER if eroded else """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.34, 0.39, 0.45, 1.0);
uniform vec4 wet_tint : source_color = vec4(0.07, 0.10, 0.13, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.18, 0.30, 0.13, 1.0);
uniform vec4 moss_deep_tint : source_color = vec4(0.09, 0.17, 0.08, 1.0);
uniform vec4 section_cap_tint : source_color = vec4(0.085, 0.112, 0.152, 1.0);
uniform float base_roughness : hint_range(0.05, 1.0) = 0.84;
uniform float sea_level_y = 0.0;
uniform float allow_coastal_moss : hint_range(0.0, 1.0) = 0.0;
uniform float is_section_cap : hint_range(0.0, 1.0) = 0.0;
uniform float worn_stair_mode : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec4 v_inst_color;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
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

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.62 * vnoise(p);
	v += 0.38 * vnoise(p * 2.13 + vec2(3.7, -2.4));
	return v;
}

vec3 triplanar_sample(sampler2D tex, vec3 wp, vec3 blend, float sc) {
	return texture(tex, wp.zy * sc).rgb * blend.x
		+ texture(tex, wp.xz * sc).rgb * blend.y
		+ texture(tex, wp.xy * sc).rgb * blend.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Compensar el escalado no uniforme (columnas altas) para evitar reflejos especulares en zigzag (40f640f6)
	vec3 scale2 = max(vec3(0.0001), vec3(
		dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
		dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz),
		dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz)
	));
	NORMAL = normalize(NORMAL / scale2);
	v_world_norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_inst_color = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_norm);
	vec3 blend = pow(abs(wn), vec3(3.8));
	blend /= max(0.0001, blend.x + blend.y + blend.z);

	vec3 tex_a = triplanar_sample(albedo_tex, v_world_pos, blend, 0.24);
	vec3 tex_b = triplanar_sample(macro_tex, v_world_pos + vec3(2.3, 1.1, -1.7), blend, 0.14);
	vec3 tex_micro = triplanar_sample(albedo_tex, v_world_pos + vec3(-1.4, 0.7, 2.9), blend, 0.88);
	float lum = dot(tex_a * 0.48 + tex_b * 0.32 + tex_micro * 0.20, vec3(0.299, 0.587, 0.114));

	// Variación tonal y térmica por columna hexagonal (rompe repetición uniforme en acantilados y muros)
	float col_hash = hash21(floor(v_world_pos.xz * 1.18) + floor(v_inst_color.rg * 17.0));
	vec3 mineral_shift = mix(
		vec3(0.84, 0.88, 0.96),
		mix(vec3(1.06, 1.01, 0.94), vec3(0.91, 0.99, 1.10), smoothstep(0.35, 0.85, col_hash)),
		col_hash
	);
	float tone_var = mix(0.76, 1.24, fract(col_hash * 3.73 + v_inst_color.b * 0.5));

	// Estrías horizontales de enfriamiento del basalto + realce de aristas minerales
	float step_groove = pow(abs(sin(v_world_pos.y * 4.188 + col_hash * 6.28)), 9.0);
	float chamfer_rim = smoothstep(0.18, 0.48, wn.y) * (1.0 - smoothstep(0.66, 0.90, wn.y));
	float flat_top = smoothstep(0.84, 0.98, wn.y);

	vec3 base_col = base_tint.rgb * v_inst_color.rgb * mineral_shift * tone_var * mix(0.66, 1.38, lum);
	base_col *= (1.0 - step_groove * 0.34);
	base_col *= mix(1.0, 0.88, flat_top);
	base_col += vec3(chamfer_rim * 0.075);

	// Desgaste natural en escalones tallados en el acantilado (huella más clara + juntas oscuras, cero musgo plano)
	if (worn_stair_mode > 0.5) {
		float tread_wear = flat_top * smoothstep(0.30, 0.80, fbm2(v_world_pos.xz * 1.65));
		float edge_chip = chamfer_rim * (0.6 + 0.4 * vnoise(v_world_pos.xz * 4.5));
		base_col = mix(base_col, base_col * vec3(1.26, 1.23, 1.18) + vec3(0.035), tread_wear * 0.72);
		base_col += vec3(edge_chip * 0.05);
		base_col *= mix(1.0, 0.78, (1.0 - flat_top) * 0.35);
	}

	// Tapa limpia de sección arquitectónica (corte de muros interiores 2.5D estilo Octopath II / BG3, pizarra oscura biselada sin negro #000 · AAA-07)
	if (is_section_cap > 0.5) {
		base_col = mix(base_col * 0.56, section_cap_tint.rgb * mix(0.92, 1.18, lum), flat_top * 0.92);
		base_col += vec3(0.09, 0.12, 0.16) * chamfer_rim * 0.55;
	}

	// Franja oscura húmeda de línea de marea (pleamar/bajamar) + película de microalgas intermareales
	float h_sea = v_world_pos.y - sea_level_y;
	float tidal_noise = (fbm2(v_world_pos.xz * 0.85) - 0.5) * 0.28;
	float wet_band = smoothstep(-0.14, 0.06, h_sea + tidal_noise * 0.4) * (1.0 - smoothstep(0.55, 1.72, h_sea + tidal_noise));
	float algae_line = smoothstep(-0.05, 0.14, h_sea) * (1.0 - smoothstep(0.22, 0.72, h_sea)) * smoothstep(0.42, 0.78, fbm2(v_world_pos.xz * 1.5));
	float submerged = 1.0 - smoothstep(-0.85, 0.03, h_sea);

	base_col = mix(base_col, mix(base_col * 0.40, wet_tint.rgb, 0.52), wet_band * 0.92);
	base_col = mix(base_col, vec3(0.07, 0.12, 0.09), algae_line * 0.45);
	base_col *= mix(1.0, 0.22, submerged);

	// Humedad cavernosa interior en bases de muros (0..2,4 m sobre el suelo de caverna) para reflejar hongos y cristales
	float cave_damp = 0.0;
	if (allow_coastal_moss < 0.05 && is_section_cap < 0.5 && worn_stair_mode < 0.5) {
		float h_cave = abs(v_world_pos.y - 3.25);
		float seep_streaks = fbm2(vec2(v_world_pos.x * 0.75 + v_world_pos.z * 0.75, v_world_pos.y * 0.35));
		cave_damp = (1.0 - smoothstep(0.2, 2.6, h_cave)) * smoothstep(0.35, 0.78, seep_streaks);
		base_col *= mix(1.0, 0.74, cave_damp * 0.65);
	}

	// Vegetación costera y musgo orgánico irregular que cae/cuelga por los bordes de las columnas exteriores
	float moss_mask = 0.0;
	if (allow_coastal_moss > 0.01 && worn_stair_mode < 0.5) {
		float macro_patch = fbm2(v_world_pos.xz * 0.18 + vec2(1.4, -2.1));
		float micro_tuft = fbm2(v_world_pos.xz * 1.25 - vec2(v_world_pos.y * 0.55));
		float hang_tendril = fbm2(vec2((v_world_pos.x - v_world_pos.z) * 1.45, v_world_pos.y * 0.75));
		float moss_alt = smoothstep(2.6, 5.8, h_sea);
		// Evita tapas verdes planas: parches orgánicos quebrados arriba + cortinas de musgo descolgándose por los chaflanes y caras altas
		float top_turf = smoothstep(0.55, 0.88, wn.y) * smoothstep(0.38, 0.74, macro_patch * 0.65 + micro_tuft * 0.35);
		float side_drape = (1.0 - smoothstep(0.75, 0.96, wn.y)) * smoothstep(-0.15, 0.45, wn.y + hang_tendril * 0.55)
			* smoothstep(0.46, 0.78, macro_patch * 0.55 + hang_tendril * 0.45);
		moss_mask = clamp((top_turf * 0.85 + side_drape * 0.95) * moss_alt * allow_coastal_moss, 0.0, 1.0);
		vec3 lush_moss = mix(moss_deep_tint.rgb, moss_tint.rgb * vec3(1.12, 1.18, 0.92), smoothstep(0.32, 0.82, micro_tuft));
		base_col = mix(base_col, lush_moss * mix(0.78, 1.24, lum), moss_mask * 0.88);
	}

	vec3 n_macro = triplanar_sample(normal_tex, v_world_pos, blend, 0.42);
	vec3 n_detail = triplanar_sample(normal_tex, v_world_pos + vec3(1.7, -0.9, 2.3), blend, 1.45);
	vec3 n_map = normalize(mix(n_macro * 2.0 - 1.0, n_detail * 2.0 - 1.0, 0.42)) * 0.5 + 0.5;

	float wet_total = clamp(max(wet_band, cave_damp * 0.72), 0.0, 1.0);
	float r_val = mix(base_roughness, 0.34, wet_total) + step_groove * 0.06 + moss_mask * 0.18;
	r_val = mix(r_val, 0.94, submerged);
	r_val = mix(r_val, 0.90, is_section_cap * 0.85);
	float spec_val = mix(0.20, 0.44, wet_total) * (1.0 - moss_mask * 0.65) * (1.0 - is_section_cap * 0.65);
	spec_val = mix(spec_val, 0.04, submerged);

	ALBEDO = base_col;
	EMISSION = is_section_cap > 0.5 ? (section_cap_tint.rgb * (0.28 + chamfer_rim * 0.35)) : vec3(0.0);
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = mix(1.42, 1.05, moss_mask);
	ROUGHNESS = clamp(r_val, 0.30, 0.98);
	SPECULAR = clamp(spec_val, 0.03, 0.52);
	METALLIC = 0.02;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var alb := load("res://assets/textures/basalt-coastal-albedo-v1.webp") as Texture2D
	var mac := load("res://assets/textures/a1-cliff-rugged-v8.jpg") as Texture2D
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if alb:
		sm.set_shader_parameter("albedo_tex", alb)
	if mac:
		sm.set_shader_parameter("macro_tex", mac)
	if nrm and not eroded:
		sm.set_shader_parameter("normal_tex", nrm)
	sm.set_shader_parameter("base_tint", tint)
	sm.set_shader_parameter("base_roughness", roughness_val)
	sm.set_shader_parameter("sea_level_y", wet_sea_y)
	if not eroded:
		sm.set_shader_parameter("is_section_cap", 1.0 if is_section_cut_cap else 0.0)
	sm.set_shader_parameter("worn_stair_mode", 1.0 if is_worn_stair else 0.0)
	return sm

## Material PBR de suelo cavernoso de basalto con relieve mineral, juntas de enfriamiento y
## charcos especulares (ROUGHNESS ~0.08) que reflejan hongos bioluminiscentes y cristales (estilo BG3 Underdark).
static func make_wet_cavern_floor_material(
	dry_tint: Color = Color("#4d5a68"),
	wet_tint: Color = Color("#1b2530"),
	puddle_coverage: float = 0.52
) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 dry_rock_col : source_color = vec4(0.30, 0.35, 0.41, 1.0);
uniform vec4 wet_rock_col : source_color = vec4(0.11, 0.15, 0.19, 1.0);
uniform float puddle_amount : hint_range(0.0, 1.0) = 0.52;

varying vec3 v_wp;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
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

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.07 + vec2(2.3, -4.1);
		a *= 0.5;
	}
	return v;
}

// Grietas Voronoi ligeras para losas naturales de basalto volcánico en el suelo
float voronoi_cracks(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash21(n + g), hash21(n + g + vec2(17.3, 9.1)));
			vec2 r = g + 0.18 + 0.64 * o - f;
			float d = dot(r, r);
			if (d < md1) {
				md2 = md1;
				md1 = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return sqrt(md2) - sqrt(md1);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tex1 = texture(rock_tex, v_wp.xz * 0.30).rgb;
	vec3 tex2 = texture(macro_tex, v_wp.xz * 0.12 + vec2(1.9, -0.7)).rgb;
	float lum = dot(tex1 * 0.60 + tex2 * 0.40, vec3(0.299, 0.587, 0.114));

	float edge_dist = voronoi_cracks(v_wp.xz * 0.72);
	float crack_mask = 1.0 - smoothstep(0.02, 0.11, edge_dist);
	float slab_hash = hash21(floor(v_wp.xz * 0.72));

	// Depresiones húmedas y charcos especulares distribuidos de forma orgánica por la cueva
	float basin_fbm = fbm3(v_wp.xz * 0.24 + vec2(4.2, -1.8));
	float detail_fbm = vnoise(v_wp.xz * 1.15);
	float wet_field = basin_fbm * 0.76 + detail_fbm * 0.24 + crack_mask * 0.18;
	float thresh = mix(0.76, 0.40, puddle_amount);
	float damp_rim = smoothstep(thresh - 0.14, thresh + 0.04, wet_field);
	float puddle_core = smoothstep(thresh + 0.02, thresh + 0.13, wet_field);

	vec3 dry_col = dry_rock_col.rgb * mix(0.84, 1.20, slab_hash) * mix(0.68, 1.36, lum);
	dry_col *= (1.0 - crack_mask * 0.42);
	vec3 damp_col = mix(dry_col * 0.54, wet_rock_col.rgb, 0.48);
	vec3 puddle_col = mix(wet_rock_col.rgb * 0.72, vec3(0.05, 0.09, 0.12), 0.55);

	vec3 col = mix(dry_col, damp_col, damp_rim);
	col = mix(col, puddle_col, puddle_core * 0.82);

	vec3 n1 = texture(normal_tex, v_wp.xz * 0.46).rgb * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, v_wp.xz * 1.42 + vec2(0.4, -0.8)).rgb * 2.0 - 1.0;
	vec3 rock_n = normalize(mix(n1, n2, 0.45));

	// Micro-ondas sutiles en la lámina de agua de los charcos
	float t = mod(TIME * 0.85, 62.8318);
	vec2 rip = vec2(
		sin(v_wp.x * 5.2 + t * 1.4) * cos(v_wp.z * 4.7 - t * 1.1),
		cos(v_wp.x * 4.5 - t * 1.2) * sin(v_wp.z * 5.4 + t * 1.3)
	) * 0.025;
	vec3 puddle_n = normalize(vec3(rip.x, rip.y, 1.0));
	vec3 final_n = normalize(mix(rock_n, puddle_n, puddle_core * 0.93)) * 0.5 + 0.5;

	ALBEDO = col;
	NORMAL_MAP = final_n;
	NORMAL_MAP_DEPTH = mix(1.55, 0.30, puddle_core);
	ROUGHNESS = mix(mix(0.82, 0.30, damp_rim), 0.075, puddle_core);
	SPECULAR = mix(mix(0.24, 0.54, damp_rim), 0.88, puddle_core);
	METALLIC = mix(0.02, 0.07, puddle_core);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var alb := load("res://assets/textures/basalt-coastal-albedo-v1.webp") as Texture2D
	var mac := load("res://assets/textures/a1-cliff-rugged-v8.jpg") as Texture2D
	var nrm := load("res://assets/textures/rock-normal-v1.png") as Texture2D
	if alb:
		sm.set_shader_parameter("rock_tex", alb)
	if mac:
		sm.set_shader_parameter("macro_tex", mac)
	if nrm:
		sm.set_shader_parameter("normal_tex", nrm)
	sm.set_shader_parameter("dry_rock_col", dry_tint)
	sm.set_shader_parameter("wet_rock_col", wet_tint)
	sm.set_shader_parameter("puddle_amount", puddle_coverage)
	return sm

## Basalto litoral de altura unidad. El giro de cada instancia orienta las fracturas
## y el hombro alto sin generar una malla distinta por piedra.
static func create_sea_worn_mesh(flat: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, 0.39, 0.69, 0.92, 0.99]
	var radii := [0.56, 0.55, 0.62, 0.51, 0.39]
	if flat:
		rings = [0.0, 0.83, 0.976, 1.0]
		radii = [0.51, 0.56, 0.53, 0.46]
	const SIDES := 7
	var rng := RandomNumberGenerator.new()
	rng.seed = 371
	for row in rings.size():
		for i in SIDES:
			var angle := TAU * float(i) / SIDES + rng.randf_range(-0.13, 0.13)
			var t: float = rings[row]
			var r: float = radii[row] * (1.0 + 0.09 * sin(3.0 * angle) + rng.randf_range(-0.14, 0.14))
			var y := t
			if row > 0 and not flat:
				y -= t * (0.5 + 0.5 * cos(angle + 0.45)) * 0.065
				y += rng.randf_range(-0.012, 0.004)
			var drift := 0.0 if flat else t * 0.10
			var point := Vector3(cos(angle) * r + drift, y, sin(angle) * r - drift * 0.6)
			st.add_vertex(point)
	var top := rings.size() * SIDES
	st.add_vertex(Vector3(0.01, 1.0, -0.02))
	st.add_vertex(Vector3.ZERO)
	for i in SIDES:
		var j := (i + 1) % SIDES
		for row in rings.size() - 1:
			var a := row * SIDES + i
			var b := row * SIDES + j
			for idx in [a, b, b + SIDES, a, b + SIDES, a + SIDES]:
				st.add_index(idx)
		for idx in [top, top - SIDES + i, top - SIDES + j, top + 1, j, i]:
			st.add_index(idx)
	st.generate_normals()
	return st.commit()

static func create_hex_column_mesh(radius: float = 0.46, height: float = 1.0, bevel_top: float = 0.08, pivot_at_base: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var y0 := 0.0 if pivot_at_base else -height * 0.5
	var y1 := height if pivot_at_base else height * 0.5
	var ym := y1 - minf(bevel_top, height * 0.20)
	var r_outer := radius
	var r_top := radius * 0.89

	var bot_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i in range(6):
		var ang := deg_to_rad(float(i) * 60.0 + 15.0)
		var cs := cos(ang)
		var sn := sin(ang)
		bot_pts.append(Vector3(cs * r_outer, y0, sn * r_outer))
		mid_pts.append(Vector3(cs * r_outer, ym, sn * r_outer))
		top_pts.append(Vector3(cs * r_top, y1, sn * r_top))

	var top_center := Vector3(0.0, y1, 0.0)
	var bot_center := Vector3(0.0, y0, 0.0)

	for i in range(6):
		var ni := (i + 1) % 6
		var b0 := bot_pts[i]
		var b1 := bot_pts[ni]
		var m0 := mid_pts[i]
		var m1 := mid_pts[ni]
		var t0 := top_pts[i]
		var t1 := top_pts[ni]

		var n_side := (m0 - b0).cross(b1 - b0).normalized()
		if n_side.dot((b0 + b1) * 0.5) < 0.0:
			n_side = -n_side
		_add_quad(st, b0, b1, m1, m0, n_side)

		var n_bev := (t0 - m0).cross(m1 - m0).normalized()
		if n_bev.y < 0.0:
			n_bev = -n_bev
		_add_quad(st, m0, m1, t1, t0, n_bev)

		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(top_center)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(t0)
		st.set_uv(Vector2(1.0, 0.5))
		st.add_vertex(t1)

		st.set_normal(Vector3.DOWN)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(bot_center)
		st.set_uv(Vector2(1.0, 0.5))
		st.add_vertex(b1)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(b0)

	return st.commit()

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tint: Color = Color.WHITE) -> void:
	st.set_normal(n)
	st.set_color(tint)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(d)

static func spawn_hex_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	colors: Array[Color] = [],
	cast_shadows: bool = true
) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		var col := colors[i] if i < colors.size() else Color.WHITE
		mm.set_instance_color(i, col)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi

## Crea una losa/peldaño tallado de basalto volcánico con cara superior plana desgastada,
## borde orgánico redondeado por el oleaje (12 vértices) y contrahuella rugosa para escaleras realistas.
static func create_chiseled_stair_slab_mesh(width_x: float = 1.0, height_y: float = 1.0, depth_z: float = 0.86) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hx := width_x * 0.5
	var hz := depth_z * 0.5
	var bevel := minf(0.065, height_y * 0.24)
	var y_top := height_y
	var y_bev := height_y - bevel
	var y_bot := 0.0

	# Contorno orgánico de 12 lados (esquinas gastadas por el mar y pisadas, sin aspecto de caja poligonal)
	var ring_bot: Array[Vector3] = [
		Vector3(-hx * 0.90, y_bot, -hz * 0.94),
		Vector3(-hx * 0.34, y_bot, -hz * 1.01),
		Vector3( hx * 0.36, y_bot, -hz * 0.99),
		Vector3( hx * 0.92, y_bot, -hz * 0.90),
		Vector3( hx * 1.02, y_bot, -hz * 0.34),
		Vector3( hx * 1.00, y_bot,  hz * 0.38),
		Vector3( hx * 0.90, y_bot,  hz * 0.94),
		Vector3( hx * 0.32, y_bot,  hz * 1.02),
		Vector3(-hx * 0.35, y_bot,  hz * 0.98),
		Vector3(-hx * 0.92, y_bot,  hz * 0.91),
		Vector3(-hx * 1.02, y_bot,  hz * 0.34),
		Vector3(-hx * 1.00, y_bot, -hz * 0.36),
	]
	var ring_mid: Array[Vector3] = []
	var ring_top: Array[Vector3] = []
	for p in ring_bot:
		ring_mid.append(Vector3(p.x, y_bev, p.z))
		ring_top.append(Vector3(p.x * 0.92, y_top, p.z * 0.90))

	var top_c := Vector3(0.0, y_top, 0.0)
	var bot_c := Vector3(0.0, y_bot, 0.0)
	var n_pts := ring_bot.size()
	for i in range(n_pts):
		var ni := (i + 1) % n_pts
		var b0 := ring_bot[i]
		var b1 := ring_bot[ni]
		var m0 := ring_mid[i]
		var m1 := ring_mid[ni]
		var t0 := ring_top[i]
		var t1 := ring_top[ni]

		var n_side := (m0 - b0).cross(b1 - b0).normalized()
		if n_side.dot((b0 + b1) * 0.5) < 0.0:
			n_side = -n_side
		_add_quad(st, b0, b1, m1, m0, n_side)

		var n_bev := (t0 - m0).cross(m1 - m0).normalized()
		if n_bev.y < 0.0:
			n_bev = -n_bev
		_add_quad(st, m0, m1, t1, t0, n_bev)

		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(top_c)
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(t0)
		st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(t1)

		st.set_normal(Vector3.DOWN)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(bot_c)
		st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(b1)
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(b0)

	return st.commit()

## Esculpe una roca/piedra volcánica de basalto realista y orgánica (alta subdivisión 18×26,
## erosión estratificada multi-octava y normales suavizadas + tangentes para relieve normal-map sin aspecto poligonal).
static func create_sculpted_volcanic_rock_mesh(variant: int = 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stacks := 18
	var slices := 26
	var p_seed := float(variant) * 2.37 + 0.85
	var sx := 1.08 + (0.28 if variant == 1 else (-0.10 if variant == 2 else 0.08))
	var sy := 0.58 + (0.28 if variant == 2 else (0.06 if variant == 1 else 0.14))
	var sz := 0.94 + (-0.12 if variant == 1 else (0.20 if variant == 2 else 0.02))

	# Precalcular malla de vértices + normales suaves analíticas por malla continua (cero facetas low-poly)
	var grid_pts: Array = []
	var grid_uvs: Array = []
	for i in range(stacks + 1):
		var row_pts: Array[Vector3] = []
		var row_uvs: Array[Vector2] = []
		var v_f := float(i) / float(stacks)
		# Evitar degeneración en polos para normales y tangentes suaves sin manchas oscuras en la cima
		var phi := lerpf(0.08, PI - 0.08, v_f)
		for j in range(slices + 1):
			var u_f := float(j) / float(slices)
			var th := u_f * TAU
			row_pts.append(_rock_pt(phi, th, p_seed, sx, sy, sz))
			row_uvs.append(Vector2(u_f * 2.0, v_f * 2.0))
		grid_pts.append(row_pts)
		grid_uvs.append(row_uvs)

	var ref_c := Vector3(0.0, sy * 0.24, 0.0)
	for i in range(stacks):
		var r0: Array = grid_pts[i]
		var r1: Array = grid_pts[i + 1]
		var u0: Array = grid_uvs[i]
		var u1: Array = grid_uvs[i + 1]
		for j in range(slices):
			var v00: Vector3 = r0[j]
			var v10: Vector3 = r0[j + 1]
			var v11: Vector3 = r1[j + 1]
			var v01: Vector3 = r1[j]
			var uv00: Vector2 = u0[j]
			var uv10: Vector2 = u0[j + 1]
			var uv11: Vector2 = u1[j + 1]
			var uv01: Vector2 = u1[j]
			_emit_outward_rock_tri(st, v00, v10, v11, uv00, uv10, uv11, ref_c)
			_emit_outward_rock_tri(st, v00, v11, v01, uv00, uv11, uv01, ref_c)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

## Emite un triángulo con winding horario garantizado hacia el exterior (cull_back de Godot 4)
## dejando que SurfaceTool.index()+generate_normals() calcule normales suavizadas orgánicas.
static func _emit_outward_rock_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2,
	center_ref: Vector3
) -> void:
	var cross_v := (b - a).cross(c - a)
	if cross_v.length_squared() < 0.0000001:
		return
	var centroid := (a + b + c) / 3.0
	var out_dir := centroid - center_ref
	# En Godot 4 (front-face horario), (b - a).cross(c - a) apunta HACIA ADENTRO (-normal).
	if cross_v.dot(out_dir) > 0.0:
		var tmp_v := b
		b = c
		c = tmp_v
		var tmp_uv := uv_b
		uv_b = uv_c
		uv_c = tmp_uv
	st.set_color(Color.WHITE)
	st.set_uv(uv_a); st.add_vertex(a)
	st.set_uv(uv_b); st.add_vertex(b)
	st.set_uv(uv_c); st.add_vertex(c)

static func _rock_pt(phi: float, th: float, p_seed: float, sx: float, sy: float, sz: float) -> Vector3:
	var sp := sin(phi)
	var cp := cos(phi)
	var ct := cos(th)
	var st_v := sin(th)
	# Dirección unitaria esférica para desplazamiento 3D continuo sin costuras en th=0/TAU
	var dir := Vector3(sp * ct, cp, sp * st_v)
	# FBM trigonométrico multi-octava 3D: masa asimétrica + estratos volcánicos + grietas/relieve pétreo realista
	var macro := 0.16 * sin(dir.x * 2.5 + p_seed) * cos(dir.z * 2.2 - p_seed * 0.7) \
		+ 0.12 * cos(dir.y * 3.0 + dir.x * 2.0 + p_seed * 1.3)
	var strata := 0.085 * sin(dir.y * 7.4 + dir.x * 2.5 - dir.z * 2.1 + p_seed) \
		+ 0.065 * cos(dir.x * 5.6 - dir.z * 5.1 + p_seed * 1.9)
	var crag := 0.048 * sin(dir.x * 11.2 + dir.y * 9.4 + p_seed * 0.5) * cos(dir.z * 10.6 - dir.y * 7.8) \
		+ 0.026 * sin(dir.x * 16.5 - dir.z * 15.2 + dir.y * 12.4 + p_seed * 2.3)
	var disp := clampf(1.0 + macro + strata + crag, 0.68, 1.36)

	# Ligero ensanchamiento hacia la base para asiento natural de canto rodado/bloque costero
	var base_flare := lerpf(1.18, 0.86, clampf(cp * 0.5 + 0.5, 0.0, 1.0))
	var raw_y := (cp * 0.48 + 0.44) * sy * disp
	# Base suavemente aplanada y semienterrada (-0.10 m) + cima suavizada sin quiebre brusco de normal
	var y := maxf(-0.10, raw_y)
	return Vector3(dir.x * sx * disp * base_flare * 0.64, y, dir.z * sz * disp * base_flare * 0.64)

## Hilada fracturada. Las juntas comparten sus extremos para no abrir huecos
## transitables. La altura del bisel es independiente del desnivel hasta el mar.
## `sea_edge_idx`: lado expuesto al precipicio marino (-1 ninguno, 0..3 índice de lado) con erosión más abrupta y verdín resbaladizo.
static func append_coastal_tread(
	st: SurfaceTool,
	frame: Transform3D,
	width: float,
	depth: float,
	rng: RandomNumberGenerator,
	sea_edge_idx: int = -1
) -> void:
	var pieces := rng.randi_range(2, 3) if width > 1.85 else rng.randi_range(1, 2)
	var left := Vector2.ONE * (-width * 0.5)
	var half := depth * 0.5
	for part in pieces:
		var cut := width * (float(part + 1) / pieces - 0.5)
		var right := Vector2.ONE * cut
		if part < pieces - 1:
			right += Vector2(rng.randf_range(-0.30, 0.30), rng.randf_range(-0.30, 0.30)) * width / pieces
		var corners := [
			Vector3(left.x, 0, -half), Vector3(right.x, 0, -half),
			Vector3(right.y, 0, half), Vector3(left.y, 0, half)
		]
		var center := Vector3((left.x + left.y + right.x + right.y) * 0.25, 0, 0)
		left = right
		var lift := Vector3.UP * rng.randf_range(-0.024, 0.020)
		var core := frame * (center + lift)
		var tone := rng.randf_range(0.72, 1.09)
		var rim := PackedVector3Array()
		var lip := PackedVector3Array()
		for i in 4:
			var a: Vector3 = corners[i]
			var b: Vector3 = corners[(i + 1) % 4]
			var is_sea_side := (sea_edge_idx == i)
			# Dos esquinas rotas y una muesca de profundidad variable; más mordida y quebrada en el filo al vacío marino.
			for fraction in [rng.randf_range(0.05, 0.21), rng.randf_range(0.32, 0.68), rng.randf_range(0.79, 0.95)]:
				var p := a.lerp(b, fraction)
				var chip := rng.randf_range(0.02, 0.11)
				if is_sea_side:
					chip += rng.randf_range(0.06, 0.20)
				if fraction > 0.3 and fraction < 0.7 and rng.randf() < (0.48 if is_sea_side else 0.26):
					chip += rng.randf_range(0.14, 0.26)
				var v := frame * (p.lerp(center, chip) + lift)
				var lip_drop := rng.randf_range(0.065, 0.14) if is_sea_side else rng.randf_range(0.045, 0.095)
				rim.append(v.lerp(core, 0.09 if is_sea_side else 0.07) - Vector3.UP * rng.randf_range(0.004, 0.032))
				lip.append(v - Vector3.UP * lip_drop)
		for i in rim.size():
			var j := (i + 1) % rim.size()
			var side_id := int(i / 3)
			var is_sea_seg := (sea_edge_idx == side_id)
			var outer := Vector3.UP.cross(lip[j] - lip[i]).normalized()
			st.set_uv(Vector2.ZERO)
			st.set_normal(Vector3.UP)
			st.set_color(Color(tone, tone * 0.99, tone * 0.96))
			st.add_vertex(core)
			var shade := (0.28 if is_sea_seg else (0.34 if i < 3 else 0.78)) * tone
			st.set_color(Color(shade * (0.88 if is_sea_seg else 1.0), shade * (1.04 if is_sea_seg else 1.0), shade * 0.96))
			st.add_vertex(rim[i])
			st.add_vertex(rim[j])
			var edge := Color(0.24, 0.34, 0.30) if is_sea_seg else (Color(0.34, 0.39, 0.42) if i < 3 else Color(0.96, 0.92, 0.84))
			_add_quad(st, lip[i], lip[j], rim[j], rim[i], (outer + Vector3.UP).normalized(), edge)
			var drop := Vector3.DOWN * (0.52 if is_sea_seg else 0.39)
			_add_quad(st, lip[i] + drop, lip[j] + drop, lip[j], lip[i], outer, Color(0.28, 0.34, 0.38))

static func add_coastal_treads(parent: Node3D, id: String, st: SurfaceTool, material: Material) -> void:
	var surface := MeshInstance3D.new()
	surface.name = id
	surface.mesh = st.commit()
	surface.material_override = material
	parent.add_child(surface)

static func build_basalt_staircase(
	parent: Node3D,
	stair_name: String,
	waypoints: Array[Vector3],
	width_m: float,
	hex_mesh: Mesh,
	material: Material,
	rng: RandomNumberGenerator,
	add_flank_buttresses: bool = true,
	flank_material: Material = null
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = stair_name
	body.set_meta("climbable_basalt", true)
	parent.add_child(body)

	var slab_mesh := create_chiseled_stair_slab_mesh(1.0, 1.0, 0.86)
	var treads := SurfaceTool.new()
	var weather := RandomNumberGenerator.new()
	weather.seed = stair_name.hash()
	if flank_material:
		treads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slab_xforms: Array[Transform3D] = []
	var slab_cols: Array[Color] = []
	var curb_xforms: Array[Transform3D] = []
	var curb_cols: Array[Color] = []

	for seg_i in range(waypoints.size() - 1):
		var p0 := waypoints[seg_i]
		var p1 := waypoints[seg_i + 1]
		var delta := p1 - p0
		var horiz := Vector3(delta.x, 0.0, delta.z)
		var seg_len := horiz.length()
		if seg_len < 0.15:
			continue
		var dir := horiz / seg_len
		var right := Vector3(-dir.z, 0.0, dir.x)
		var step_yaw := atan2(dir.x, dir.z)

		var slope_vec := p1 - p0
		var slope_len := slope_vec.length()
		var mid := (p0 + p1) * 0.5
		var ramp_col := CollisionShape3D.new()
		ramp_col.name = "Safe_Ramp_%s_%d" % [stair_name, seg_i]
		var box := BoxShape3D.new()
		box.size = Vector3(width_m, 0.44, slope_len + 0.28)
		ramp_col.shape = box

		var z_axis := slope_vec.normalized()
		var x_axis := right.normalized()
		var y_axis := z_axis.cross(x_axis).normalized()
		if y_axis.y < 0.0:
			y_axis = -y_axis
			x_axis = -x_axis
		ramp_col.transform = Transform3D(Basis(x_axis, y_axis, z_axis), mid - y_axis * 0.22)
		body.add_child(ramp_col)

		# Peldaños tallados nítidos y anchos con huella plana (cadencia natural de ~0,56 m de huella)
		var step_count := maxi(4, roundi(seg_len / 0.56))
		var stones_per_step := maxi(2, roundi(width_m / 1.18))
		var stone_w := width_m / float(stones_per_step)
		var sea_side_sign := 1.0 if right.z >= 0.0 else -1.0
		# Lado local expuesto al mar (+X -> índice 1, -X -> índice 3) para bordes erosionados/peligrosos
		var sea_edge_local := 1 if sea_side_sign > 0.0 else 3
		for s in range(step_count + 1):
			var t := float(s) / float(step_count)
			var center_pt := p0.lerp(p1, t)
			var riser_y := roundf(center_pt.y / 0.26) * 0.26
			var tread_y := lerpf(center_pt.y, riser_y, 0.72)
			var cliff_meander := sin(center_pt.x * 0.42 + center_pt.z * 0.31) * 0.14
			if flank_material and (s > 0 or seg_i == 0):
				var yaw := step_yaw + weather.randf_range(-0.075, 0.075)
				# Ligero estrechamiento irregular en tramos expuestos al vacío marino sin romper el ancho caminable
				var at := Vector3(center_pt.x, tread_y, center_pt.z) + right * (cliff_meander + weather.randf_range(-0.11, 0.09))
				var span := width_m * weather.randf_range(0.78, 1.05)
				append_coastal_tread(treads, Transform3D(Basis(Vector3.UP, yaw), at), span, seg_len / step_count + 0.12, weather, sea_edge_local)

			for l in range(stones_per_step):
				var lt := (float(l) + 0.5) / float(stones_per_step) - 0.5
				var lat_off := lt * (width_m - stone_w * 0.08)
				var top_y := tread_y + rng.randf_range(-0.022, 0.018)
				var base_y := -4.65
				var h := maxf(1.0, top_y - base_y)
				var w_var := stone_w * rng.randf_range(0.96, 1.07)
				var d_var := rng.randf_range(0.94, 1.12)
				var pos := Vector3(center_pt.x, base_y, center_pt.z) + right * lat_off + dir * rng.randf_range(-0.03, 0.03)
				var basis := Basis(Vector3.UP, step_yaw + rng.randf_range(-0.045, 0.045)).scaled(Vector3(w_var, h, d_var))
				if flank_material:
					# Núcleo rocoso retraído bajo los peldaños (elimina el muro liso de puente/viaducto)
					pos -= right * sea_side_sign * 0.34
					basis = Basis(Vector3.UP, step_yaw + weather.randf_range(-0.08, 0.08)) * Basis.from_scale(Vector3(stone_w * 0.72, h - 0.34, 0.84))
				slab_xforms.append(Transform3D(basis, pos))
				var shade := rng.randf_range(0.88, 1.12)
				if flank_material:
					shade *= 0.34
				slab_cols.append(Color(shade * 0.94, shade * 0.98, shade * 1.04, 1.0))

			# En las escaleras exteriores, esculpir nervios y crestas de acantilado erosionado BAJO los peldaños
			# (rompe la pared vertical plana y crea repisas cortadas al vacío + escollos dentados en la rompiente)
			if flank_material and (s % 2 == 0):
				var rib_exposure := smoothstep(-0.35, 0.65, sin(center_pt.x * 0.78 + center_pt.z * 0.52))
				# Bloque de sustento orgánico retranqueado bajo el borde marino (a veces socavado por las olas -> corte vertical peligroso!)
				var under_top := tread_y - lerpf(0.32, 1.85, rib_exposure) + weather.randf_range(-0.22, 0.16)
				if under_top > -0.6:
					var under_h := maxf(1.0, under_top - (-4.65))
					var under_pos := Vector3(center_pt.x, -4.65, center_pt.z) + right * (sea_side_sign * (width_m * 0.30 + weather.randf_range(-0.18, 0.22)))
					var usc := weather.randf_range(0.95, 1.55)
					var u_rot := Basis(Vector3.UP, weather.randf_range(0.0, TAU)).scaled(Vector3(usc, under_h, usc * weather.randf_range(0.92, 1.38)))
					curb_xforms.append(Transform3D(u_rot, under_pos))
					var ush := weather.randf_range(0.68, 0.94)
					curb_cols.append(Color(ush * 0.94, ush * 0.98, ush * 1.05, 1.0))
				# Colmillos rocosos bajos en la espuma justo al pie de la caída (sensación de peligro real al caer al mar)
				if weather.randf() < 0.62:
					var fang_dist := width_m * 0.65 + weather.randf_range(0.45, 2.10)
					var fang_pos := Vector3(center_pt.x, -0.85, center_pt.z) + right * (sea_side_sign * fang_dist) + dir * weather.randf_range(-0.4, 0.4)
					var fang_h := weather.randf_range(0.95, 2.25)
					var fang_sc := weather.randf_range(0.55, 1.18)
					var fang_b := Basis(Vector3.UP, weather.randf_range(0.0, TAU)).rotated(Vector3.RIGHT, weather.randf_range(-0.16, 0.16)).scaled(Vector3(fang_sc, fang_h, fang_sc * weather.randf_range(0.75, 1.25)))
					curb_xforms.append(Transform3D(fang_b, fang_pos))
					var fsh := weather.randf_range(0.70, 0.92)
					curb_cols.append(Color(fsh * 0.92, fsh * 0.96, fsh * 1.04, 1.0))

			# Talud de bloques solapados por debajo de los peldaños.
			if add_flank_buttresses and (s % 2 == 0):
				for side_s: float in [-1.0, 1.0]:
					var shoulder_off := side_s * (width_m * 0.54 + rng.randf_range(0.10, 0.34))
					var shoulder_top := tread_y - rng.randf_range(0.20, 0.68)
					if shoulder_top > -4.0:
						var sh_h := maxf(1.0, shoulder_top - (-4.65))
						var sh_pos := Vector3(center_pt.x, -4.65, center_pt.z) + right * shoulder_off
						var sc := rng.randf_range(0.88, 1.22)
						var spin := rng.randf_range(0.0, TAU)
						var flank := Basis(Vector3.UP, spin).scaled(Vector3(sc, sh_h, sc))
						if flank_material:
							# En la cara de mar desaparecen tramos del talud y queda el canto al aire sobre la rompiente.
							if right.z * side_s > 0.0:
								var exposure := smoothstep(-0.52, 0.65, sin(center_pt.x * 0.88 + center_pt.z * 0.47))
								sh_h -= maxf(0.0, shoulder_top + 0.65) * exposure * 0.82
								shoulder_top = sh_h - 4.65
							flank = Basis(Vector3.UP, step_yaw) * Basis(Vector3.UP, spin).scaled(Vector3(sc, sh_h, sc * 1.55))
						curb_xforms.append(Transform3D(flank, sh_pos))
						var shade2 := rng.randf_range(0.74, 0.96)
						curb_cols.append(Color(shade2 * 0.95, shade2 * 0.98, shade2 * 1.04, 1.0))
						if flank_material and shoulder_top > 0.55:
							var foot := sh_pos + right * side_s * (sc * 0.52)
							foot.y = -0.80
							var height := (shoulder_top - foot.y) * lerpf(0.24, 0.78, spin / TAU)
							var talus := Basis(Vector3.UP, step_yaw) * Basis(Vector3.UP, -spin).scaled(Vector3(sc * 1.55, height, sc * 2.25))
							curb_xforms.append(Transform3D(talus, foot))
							curb_cols.append(Color(shade2, shade2, shade2 * 1.05))

	if flank_material:
		add_coastal_treads(body, stair_name + "_WornTreads", treads, material)
	spawn_hex_multimesh(body, stair_name + "_ChiseledSteps", slab_mesh, material, slab_xforms, slab_cols, true)
	if not curb_xforms.is_empty():
		spawn_hex_multimesh(body, stair_name + "_HexCurbs", hex_mesh, flank_material if flank_material else material, curb_xforms, curb_cols, true)
	return body

## Construye un arco monumental o de túnel con columnas hexagonales de basalto colgantes
## formando una bóveda real abierta sin pilares atravesando las pasarelas ni el canal navegable.
static func append_basalt_portal_arch(
	from_world: Vector3,
	to_world: Vector3,
	floor_y: float,
	clear_height: float,
	crown_thickness: float,
	xforms: Array[Transform3D],
	cols: Array[Color],
	rng: RandomNumberGenerator,
	depth_rows: int = 3
) -> void:
	var span_vec := to_world - from_world
	span_vec.y = 0.0
	var span_len := span_vec.length()
	if span_len < 0.5:
		return
	var tangent := span_vec / span_len
	var normal := Vector3(-tangent.z, 0.0, tangent.x)
	var arch_cols := maxi(8, roundi(span_len / 0.65))

	for i in range(arch_cols + 1):
		var u := float(i) / float(arch_cols)
		var arch_profile := sin(u * PI)
		var base_pt := from_world.lerp(to_world, u)
		# Arco abovedado real: luz completa de 12 m en el centro y bajada escalonada solo en los extremos exteriores
		var soffit_y := floor_y + clear_height * (0.24 + 0.76 * pow(arch_profile, 0.52))
		var top_y := floor_y + clear_height + crown_thickness + (1.0 - arch_profile) * 2.2
		var half_rows := float(depth_rows - 1) * 0.5
		for row_d in range(depth_rows):
			var depth_off := (float(row_d) - half_rows) * 0.72
			var drop := rng.randf_range(0.0, 1.05) + absf(float(row_d) - half_rows) * 0.25
			# Solo las jambas exteriores (u <= 0.08 o u >= 0.92) bajan al agua; toda la boca queda despejada
			var y_low := maxf(floor_y + 2.6, soffit_y - drop) if (u > 0.08 and u < 0.92) else (floor_y - 4.6)
			var h := maxf(1.2, top_y - y_low)
			var pos := Vector3(base_pt.x, y_low, base_pt.z) + normal * depth_off
			var r_sc := rng.randf_range(0.92, 1.28)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(r_sc, h, r_sc))
			xforms.append(Transform3D(basis, pos))
			var sh := rng.randf_range(0.78, 1.06)
			cols.append(Color(sh * 0.95, sh * 0.98, sh * 1.04, 1.0))
