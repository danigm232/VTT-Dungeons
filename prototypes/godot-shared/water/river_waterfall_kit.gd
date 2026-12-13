class_name RiverWaterfallKit
extends RefCounted

## Sistema modular y reutilizable de agua avanzada (río, nacimiento, cascada, impacto y audio 3D).
## Separado del contenido específico del Retiro para reutilizarse en Cuevas de Pleamar y futuras campañas.
## Parámetros configurables en opts:
##   flow_speed (float), color_shallow (Color), color_deep (Color), foam_intensity (float),
##   particle_count (int), mist_intensity (float), audio_enabled (bool), quality_profile ("low"|"medium"|"high").

static func create_river_material(norm_tex: Texture2D, opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform float flow_speed = 1.05;
uniform vec3 color_shallow = vec3(0.11, 0.30, 0.28);
uniform vec3 color_deep = vec3(0.035, 0.145, 0.175);
uniform vec3 foam_color = vec3(0.80, 0.87, 0.89);
uniform float foam_intensity = 0.72;
uniform float storm_factor = 0.0;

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

void fragment() {
	float edge_dist = min(UV.x, 1.0 - UV.x);
	float edge_fade = smoothstep(0.0, 0.16, edge_dist);
	// Velocidad mayor en el centro del cauce y aceleración hacia el labio (COLOR.g)
	float center_boost = mix(0.68, 1.24, smoothstep(0.0, 0.45, edge_dist));
	float lip_accel = 1.0 + COLOR.g * 0.85;
	float spd = flow_speed * center_boost * lip_accel * (1.0 + storm_factor * 0.35);

	// 3 capas orgánicas de flujo (sin patrones periódicos de lunares)
	vec2 uv1 = vec2(UV.x * 2.1, UV.y * 1.15 - TIME * spd * 0.78);
	vec2 uv2 = vec2(UV.x * 3.8 + 0.27, UV.y * 2.10 - TIME * spd * 1.22);
	vec2 uv3 = vec2(UV.x * 6.4 - 0.19, UV.y * 3.60 - TIME * spd * 1.65);
	vec3 n1 = texture(normal_tex, uv1).xyz * 2.0 - 1.0;
	vec3 n2 = texture(normal_tex, uv2).xyz * 2.0 - 1.0;
	vec3 n3 = texture(normal_tex, uv3).xyz * 2.0 - 1.0;

	vec2 n_comb = (n1.xy * 0.50 + n2.xy * 0.34 + n3.xy * 0.16) * (0.44 + COLOR.r * 0.28);
	NORMAL_MAP = vec3(n_comb * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = mix(0.55, 0.92, clamp(COLOR.r + COLOR.g * 0.5, 0.0, 1.0));

	// Profundidad aparente (depth buffer + perfil transversal del cauce)
	float depth_raw = texture(depth_tex, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	vec4 view_d = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_d.xyz /= view_d.w;
	float water_depth = clamp(VERTEX.z - view_d.z, 0.0, 3.0);
	float depth_t = clamp(water_depth * 0.65 + smoothstep(0.08, 0.42, edge_dist) * 0.48, 0.0, 1.0);

	// Filamentos de espuma orgánica en rápidos, orillas y alrededor de rocas (COLOR.r = rapids/obstacles)
	float f1 = vnoise(vec2(UV.x * 7.5 + n1.x * 1.8, UV.y * 3.2 - TIME * spd * 1.35));
	float f2 = vnoise(vec2(UV.x * 14.0 - n2.y * 2.1, UV.y * 6.5 - TIME * spd * 2.05));
	float filament = smoothstep(0.46, 0.86, f1 * 0.62 + f2 * 0.38);
	float bank_foam = (1.0 - smoothstep(0.03, 0.22, edge_dist)) * smoothstep(0.36, 0.78, f1 * 0.7 + f2 * 0.3);
	float obstacle_foam = smoothstep(0.18, 0.85, COLOR.r) * smoothstep(0.28, 0.74, f1 * 0.55 + f2 * 0.45);
	float lip_foam = smoothstep(0.15, 0.92, COLOR.g) * smoothstep(0.25, 0.75, f2);
	float foam = clamp((filament * 0.24 + bank_foam * 0.52 + obstacle_foam * 0.78 + lip_foam * 0.70) * foam_intensity, 0.0, 0.92);

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);
	vec3 water_col = mix(color_shallow, color_deep, depth_t);
	water_col = mix(water_col, water_col * vec3(0.75, 0.82, 0.86), storm_factor * 0.5);
	water_col = mix(water_col, vec3(0.46, 0.58, 0.62), fresnel * 0.30);

	ALBEDO = mix(water_col, foam_color, foam);
	ROUGHNESS = mix(0.10, 0.64, foam);
	SPECULAR = mix(0.55, 0.14, foam);
	ALPHA = clamp(edge_fade * mix(0.72, 0.94, max(depth_t * 0.75, foam)), 0.0, 0.95);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if norm_tex:
		sm.set_shader_parameter("normal_tex", norm_tex)
	if opts.has("flow_speed"): sm.set_shader_parameter("flow_speed", float(opts["flow_speed"]))
	if opts.has("color_shallow"): sm.set_shader_parameter("color_shallow", opts["color_shallow"])
	if opts.has("color_deep"): sm.set_shader_parameter("color_deep", opts["color_deep"])
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	return sm

static func create_waterfall_material(norm_tex: Texture2D, opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float flow_speed = 1.65;
uniform vec3 color_core = vec3(0.10, 0.31, 0.36);
uniform vec3 foam_color = vec3(0.79, 0.86, 0.89);
uniform float foam_intensity = 0.78;
uniform float layer_opacity = 0.82;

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

void fragment() {
	// Aceleración gravitatoria no lineal a lo largo de la caída (UV.y)
	float grav_v = UV.y * (0.72 + 0.58 * UV.y);
	vec2 uv_n1 = vec2(UV.x * 2.2, grav_v * 2.4 - TIME * flow_speed * 1.15);
	vec2 uv_n2 = vec2(UV.x * 4.5 + 0.37, grav_v * 4.2 - TIME * flow_speed * 1.75);
	vec3 na = texture(normal_tex, uv_n1).xyz * 2.0 - 1.0;
	vec3 nb = texture(normal_tex, uv_n2).xyz * 2.0 - 1.0;

	// Distorsión lateral orgánica rompiendo cualquier banda vertical uniforme
	float warp = (na.x * 0.14 + nb.y * 0.09) * (0.45 + UV.y * 0.75);
	float ux = clamp(UV.x + warp, 0.0, 1.0);
	float edge_x = smoothstep(0.01, 0.24, ux) * smoothstep(0.99, 0.76, ux);
	float edge_y = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.90, UV.y);

	// Fragmentación orgánica en 2 escalas de ruido estirado (gotas, hebras y densidad variable)
	float n_macro = vnoise(vec2(ux * 6.5 + na.x * 1.4, grav_v * 4.6 - TIME * flow_speed * 1.45));
	float n_micro = vnoise(vec2(ux * 15.0 - nb.x * 1.8, grav_v * 10.5 - TIME * flow_speed * 2.35));
	float break_mask = smoothstep(0.22, 0.82, n_macro * 0.58 + n_micro * 0.42);

	// Aumento de aireación en el labio superior, repisa media (UV.y ~ 0.48) e impacto inferior
	float lip_foam = (1.0 - smoothstep(0.0, 0.14, UV.y)) * 0.42;
	float ledge_burst = exp(-pow((UV.y - 0.48) * 6.2, 2.0)) * 0.55;
	float impact_burst = smoothstep(0.76, 0.98, UV.y) * 0.72;
	float foam = clamp((break_mask * 0.62 + lip_foam + ledge_burst + impact_burst) * foam_intensity, 0.0, 0.94);

	NORMAL_MAP = vec3((na.xy * 0.55 + nb.xy * 0.45) * 0.45 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.72;

	// Sombreado PBR integrado con el sol/noche/clima (jamás emisivo ni mágico)
	vec3 col = mix(color_core, foam_color, smoothstep(0.22, 0.86, foam));
	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.72, foam);
	SPECULAR = mix(0.42, 0.14, foam);
	ALPHA = edge_x * edge_y * clamp(0.24 + break_mask * 0.44 + foam * 0.34, 0.0, 0.90) * layer_opacity;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if norm_tex:
		sm.set_shader_parameter("normal_tex", norm_tex)
	if opts.has("flow_speed"): sm.set_shader_parameter("flow_speed", float(opts["flow_speed"]))
	if opts.has("color_core"): sm.set_shader_parameter("color_core", opts["color_core"])
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	if opts.has("layer_opacity"): sm.set_shader_parameter("layer_opacity", float(opts["layer_opacity"]))
	return sm

static func create_plunge_foam_material(opts: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform float foam_intensity = 0.82;
uniform vec3 water_tint = vec3(0.09, 0.32, 0.31);
uniform vec3 foam_color = vec3(0.80, 0.87, 0.89);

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

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	if (r > 1.0) discard;
	float ang = atan(d.y, d.x);
	// Ondas expansivas radiales + burbujas en difusión gradual hacia la laguna
	float n1 = vnoise(vec2(ang * 2.4 + TIME * 0.4, r * 6.0 - TIME * 1.45));
	float n2 = vnoise(vec2(d.x * 7.5 + TIME * 0.5, d.y * 7.5 - TIME * 0.9));
	float ring_wave = sin(r * 15.0 - TIME * 2.9 + n1 * 3.2) * 0.5 + 0.5;
	float core_boil = (1.0 - smoothstep(0.06, 0.46, r)) * (0.68 + 0.32 * n2);
	float outer_bubbles = (1.0 - smoothstep(0.24, 0.96, r)) * smoothstep(0.36, 0.84, ring_wave * 0.52 + n1 * 0.48);
	float foam = clamp((core_boil * 0.86 + outer_bubbles * 0.62) * foam_intensity, 0.0, 0.95);

	ALBEDO = mix(water_tint, foam_color, smoothstep(0.20, 0.82, foam));
	ROUGHNESS = mix(0.22, 0.70, foam);
	SPECULAR = 0.24;
	ALPHA = foam * (1.0 - smoothstep(0.62, 1.0, r)) * 0.72;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if opts.has("foam_intensity"): sm.set_shader_parameter("foam_intensity", float(opts["foam_intensity"]))
	return sm

static func create_impact_vfx(parent: Node3D, base_pos: Vector3, width: float, opts: Dictionary = {}) -> Node3D:
	var vfx_root := Node3D.new()
	vfx_root.name = "WaterfallImpactVFX"
	vfx_root.position = base_pos
	parent.add_child(vfx_root)

	var quality: String = str(opts.get("quality_profile", "medium"))
	var q_mul := 0.55 if quality == "low" else (1.25 if quality == "high" else 1.0)
	var mist_amt := maxi(8, int(round(float(opts.get("particle_count", 24)) * q_mul)))
	var drop_amt := maxi(16, int(round(float(opts.get("drop_count", 42)) * q_mul)))
	var mist_alpha := clampf(float(opts.get("mist_intensity", 0.24)), 0.05, 0.45)

	# 1. Neblina baja y suave pegada a la poza (SHADING_MODE_PER_PIXEL para responder a luz día/noche)
	var mist := GPUParticles3D.new()
	mist.name = "WaterfallPlungeMist"
	mist.position = Vector3(0.0, 0.45, 0.6)
	mist.amount = mist_amt
	mist.lifetime = 2.8
	mist.preprocess = 1.4
	var mpm := ParticleProcessMaterial.new()
	mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mpm.emission_box_extents = Vector3(width * 0.55, 0.45, 1.2)
	mpm.direction = Vector3(0.0, 0.45, 0.85).normalized()
	mpm.spread = 38.0
	mpm.initial_velocity_min = 0.40
	mpm.initial_velocity_max = 1.10
	mpm.gravity = Vector3(0.0, -0.10, 0.0)
	mpm.scale_min = 0.9
	mpm.scale_max = 2.0
	mpm.color = Color(0.84, 0.90, 0.93, mist_alpha)
	mist.process_material = mpm

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.88, 0.93, 0.96, 0.26), Color(0.82, 0.89, 0.92, 0.09), Color(0.80, 0.88, 0.91, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(0.5, 0.0)
	rtex.width = 64
	rtex.height = 64
	var mq := QuadMesh.new()
	mq.size = Vector2(1.75, 1.75)
	var mm := StandardMaterial3D.new()
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.albedo_texture = rtex
	mm.albedo_color = Color(0.88, 0.93, 0.95, 0.42)
	mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mq.material = mm
	mist.draw_pass_1 = mq
	vfx_root.add_child(mist)

	# 2. Gotas desprendidas y salpicaduras balísticas en el impacto
	var drops := GPUParticles3D.new()
	drops.name = "WaterfallSplashDrops"
	drops.position = Vector3(0.0, 0.25, 0.2)
	drops.amount = drop_amt
	drops.lifetime = 0.95
	drops.preprocess = 0.5
	var dpm := ParticleProcessMaterial.new()
	dpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dpm.emission_box_extents = Vector3(width * 0.48, 0.22, 0.85)
	dpm.direction = Vector3(0.0, 0.82, 0.55).normalized()
	dpm.spread = 52.0
	dpm.initial_velocity_min = 1.6
	dpm.initial_velocity_max = 3.4
	dpm.gravity = Vector3(0.0, -7.8, 0.0)
	dpm.scale_min = 0.08
	dpm.scale_max = 0.18
	dpm.color = Color(0.86, 0.92, 0.95, 0.78)
	drops.process_material = dpm
	var dq := QuadMesh.new()
	dq.size = Vector2(0.28, 0.34)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_texture = rtex
	dm.albedo_color = Color(0.90, 0.95, 0.97, 0.85)
	dm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dq.material = dm
	drops.draw_pass_1 = dq
	vfx_root.add_child(drops)

	return vfx_root

static func attach_spatial_water_audio(parent: Node3D, river_pos: Vector3, fall_pos: Vector3, plunge_pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	var audio_root := Node3D.new()
	audio_root.name = "SpatialWaterAudio"
	parent.add_child(audio_root)
	# Tres fuentes espacializadas diferenciadas con atenuación natural (sin duplicar ni saturar)
	var specs := [
		["RiverStreamAudio3D", river_pos, 18.0, 42.0, -16.0, 0.65],
		["WaterfallFallAudio3D", fall_pos, 22.0, 52.0, -13.0, 0.82],
		["WaterfallPlungeAudio3D", plunge_pos, 24.0, 58.0, -11.5, 0.95],
	]
	for sp in specs:
		var p3d := AudioStreamPlayer3D.new()
		p3d.name = str(sp[0])
		p3d.position = sp[1]
		p3d.unit_size = float(sp[2])
		p3d.max_distance = float(sp[3])
		p3d.volume_db = float(sp[4])
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = 16000.0
		gen.buffer_length = 0.25
		p3d.stream = gen
		p3d.set_meta("water_timbre", float(sp[5]))
		audio_root.add_child(p3d)
