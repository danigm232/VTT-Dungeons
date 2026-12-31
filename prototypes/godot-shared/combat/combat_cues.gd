extends Node3D
## Transient world VFX for combat, spells, exploration and tactical actions.
## Pass 2 HD-2D polish for Godot 4.7.2 Forward+ (GeForce MX350 · 2 GB VRAM):
## - Alpha-blended rich chromatic shaders (zero midday white blowout on sunlit flagstones)
## - Crisp dual-layer melee slash/pierce/blunt/claw/sneak arcs readable at 1280x720
## - Volumetric 3D fire jet ribbons + turbulent FBM cone for Burning Hands
## - Razor-sharp harmonic arcane/divine rings, Fresnel hexagonal ward domes & aerodynamic trails.
const Targeting = preload("res://combat/action_targeting.gd")
var profiles: Dictionary
var soft: Texture2D
var materials: Dictionary = {}

static var stroke_shader: Shader
static var slash_arc_shader: Shader
static var ward_dome_shader: Shader
static var fire_cone_shader: Shader
static var flame_billboard_shader: Shader
static var frost_beam_shader: Shader
static var frost_crystal_shader: Shader
static var frost_ground_shader: Shader
static var wave_ring_shader: Shader

func _ready() -> void:
	profiles = JSON.parse_string(FileAccess.get_file_as_string("res://combat/visual_profiles.json"))

func _ensure_soft() -> void:
	if soft != null:
		return
	var tex := GradientTexture2D.new()
	tex.width = 96
	tex.height = 96
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.55, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.0)])
	tex.gradient = grad
	soft = tex

func color_for(action: Dictionary) -> Color:
	var action_id := str(action.get("id", "")).trim_suffix("-exploration")
	if profiles.actionColors.has(action_id):
		return Color(profiles.actionColors[action_id])
	var projectile: Dictionary = profiles.projectiles.get(action.get("animationType", ""), {})
	if projectile.has("color"):
		return Color(projectile.color)
	var dmg := str(action.get("damageType", "")).to_lower()
	if dmg == "fuego": return Color("ff621c")
	if dmg in ["frío", "frio", "cold"]: return Color("2ec8ff")
	if dmg == "radiante": return Color("ffbf2e")
	if dmg == "fuerza": return Color("9b4dff")
	if bool(action.get("healing", false)): return Color("1fd988")
	return Color("e8c474")

func _material(color: Color, additive := false) -> StandardMaterial3D:
	var key := "%s|%d" % [color.to_html(true), int(additive)]
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if additive:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		elif color.a < 0.99:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		materials[key] = material
	return materials[key]

func _part(parent: Node3D, mesh: Mesh, position: Vector3, color: Color, additive := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = position
	part.material_override = _material(color, additive)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _get_stroke_shader() -> Shader:
	if not stroke_shader:
		stroke_shader = Shader.new()
		stroke_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float tail = 0.5;
void fragment() {
	float age = (progress - UV.x) / max(0.05, tail);
	float wave = smoothstep(-0.08, 0.02, age) * (1.0 - smoothstep(0.0, 1.0, age));
	float edge = abs(UV.y);
	float core = 1.0 - smoothstep(0.02, 0.30, edge);
	float body = 1.0 - smoothstep(0.28, 0.96, edge);
	vec3 rim_col = COLOR.rgb * 0.72;
	vec3 mid_col = COLOR.rgb * 1.15;
	vec3 col = mix(rim_col, mid_col, smoothstep(0.85, 0.30, edge));
	col = mix(col, vec3(1.0, 0.99, 0.95), core * 0.42);
	ALBEDO = col;
	ALPHA = clamp(COLOR.a * wave * (body * 0.92 + core * 0.25), 0.0, 0.96);
}"""
	return stroke_shader

func _get_slash_arc_shader() -> Shader:
	if not slash_arc_shader:
		slash_arc_shader = Shader.new()
		slash_arc_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float tail = 0.75;
void fragment() {
	float age = (progress - UV.x) / max(0.08, tail);
	float sweep = smoothstep(-0.08, 0.04, age) * (1.0 - smoothstep(0.08, 1.0, age));
	float taper = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	float edge = abs(UV.y) / max(0.18, pow(taper, 0.45));
	if (edge > 1.0) discard;
	float outline = smoothstep(0.98, 0.72, edge);
	float core = 1.0 - smoothstep(0.0, 0.28, edge);
	vec3 dark_edge = COLOR.rgb * 0.38;
	vec3 rich_mid = COLOR.rgb * 1.18;
	vec3 col = mix(dark_edge, rich_mid, smoothstep(0.95, 0.40, edge));
	col = mix(col, vec3(1.0), core * 0.68);
	ALBEDO = col;
	ALPHA = clamp(COLOR.a * sweep * outline * 0.96, 0.0, 0.98);
}"""
	return slash_arc_shader

func _get_ward_dome_shader() -> Shader:
	if not ward_dome_shader:
		ward_dome_shader = Shader.new()
		ward_dome_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.22, 0.66, 1.0, 1.0);
uniform float progress = 0.0;
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 1.9);
	float hex_a = sin((UV.x * 26.0 + UV.y * 14.0) * 3.14159);
	float hex_b = sin((UV.x * 26.0 - UV.y * 14.0) * 3.14159);
	float lattice = smoothstep(0.76, 0.98, abs(hex_a * hex_b)) * 0.55;
	float scan = exp(-pow((UV.y - fract(progress * 1.25)) * 12.0, 2.0)) * 0.45;
	float fade = sin(clamp(progress, 0.0, 1.0) * 3.14159);
	float alpha = (0.10 + fresnel * 0.82 + lattice * (0.32 + fresnel * 0.50) + scan * 0.35) * fade * tint.a;
	ALBEDO = mix(tint.rgb * 0.95, vec3(1.0, 0.99, 0.95), fresnel * 0.38 + scan * 0.45);
	ALPHA = clamp(alpha, 0.0, 0.88);
}"""
	return ward_dome_shader

func _get_fire_cone_shader() -> Shader:
	if not fire_cone_shader:
		fire_cone_shader = Shader.new()
		fire_cone_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.38, 0.06, 1.0);
uniform float progress = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float radial = UV.x;
	float n1 = noise(vec2(UV.y * 9.0, radial * 5.5 - progress * 6.5));
	float n2 = noise(vec2(UV.y * 19.0 + 2.7, radial * 11.0 - progress * 11.5));
	float fbm = n1 * 0.65 + n2 * 0.35;
	// Organic flame-eaten boundary: eliminates hard straight triangle edges!
	float lateral = min(UV.y, 1.0 - UV.y);
	float side_mask = smoothstep(0.04, 0.30, lateral + (fbm - 0.45) * 0.28);
	float far_mask = 1.0 - smoothstep(0.58, 0.96, radial + (fbm - 0.5) * 0.26);
	float near_mask = smoothstep(0.0, 0.12, radial);
	float front = smoothstep(progress * 1.65 + 0.08, progress * 1.65 - 0.24, radial);
	float life = (1.0 - smoothstep(0.52, 1.0, progress)) * smoothstep(0.0, 0.08, progress);
	float heat = clamp(fbm * (1.25 - radial * 0.58), 0.0, 1.0);
	vec3 char_edge = vec3(0.22, 0.05, 0.02);
	vec3 deep_red = vec3(0.76, 0.12, 0.02);
	vec3 hot_orange = tint.rgb * 1.18;
	vec3 bright_gold = vec3(1.0, 0.88, 0.42);
	vec3 col = mix(char_edge, deep_red, smoothstep(0.10, 0.35, heat));
	col = mix(col, hot_orange, smoothstep(0.35, 0.68, heat));
	col = mix(col, bright_gold, smoothstep(0.70, 0.95, heat) * (1.0 - radial * 0.5));
	float mask = side_mask * far_mask * near_mask * front * life;
	if (mask < 0.02) discard;
	ALBEDO = col;
	ALPHA = clamp(mask * (0.42 + fbm * 0.48), 0.0, 0.84);
}"""
	return fire_cone_shader

func _get_flame_billboard_shader() -> Shader:
	if not flame_billboard_shader:
		flame_billboard_shader = Shader.new()
		flame_billboard_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float life = 0.0;
uniform float seed = 0.0;
uniform float speed = 5.4;
uniform float lean = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sx.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sx.z, 0.0),
		MODEL_MATRIX[3]
	);
}
void fragment() {
	float h = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = life * speed + seed * 7.3;
	// Lean flame tips outward along the blast direction!
	float x_lean = x - lean * pow(clamp(h, 0.0, 1.0), 1.15);
	float n1 = noise(vec2(x_lean * 3.4 + seed * 3.1, h * 3.6 - t));
	float n2 = noise(vec2(x_lean * 7.5 - seed * 2.3, h * 7.8 - t * 1.75));
	float n3 = noise(vec2(x_lean * 14.0 + seed * 5.7, h * 13.0 - t * 2.4));
	float fbm = n1 * 0.52 + n2 * 0.33 + n3 * 0.15;
	float sway = (n1 - 0.5) * 0.65 * h + (n2 - 0.5) * 0.25;
	// Rounded teardrop base + ragged licking upper tongues (zero flat bottom edge)
	float width_at_h = sin(clamp(h, 0.0, 1.0) * 3.14159 * 0.85) * mix(0.92, 0.18, h);
	float dist_x = abs(x_lean + sway) / max(0.06, width_at_h);
	float base_round = smoothstep(0.02, 0.30, h);
	float top_taper = 1.0 - smoothstep(0.52, 0.98, h + (fbm - 0.45) * 0.35);
	float shape = (1.0 - smoothstep(0.35, 1.02, dist_x)) * base_round * top_taper;
	float dissolve = smoothstep(0.45, 1.0, life) * 0.92;
	float flame = shape * (0.35 + fbm * 1.05) - dissolve * (0.40 + (1.0 - h) * 0.55);
	if (flame < 0.12) discard;
	float birth = smoothstep(0.0, 0.12, life);
	float death = 1.0 - smoothstep(0.72, 1.0, life);
	// Rich HD-2D fire ramp: deep crimson -> fiery orange -> molten gold -> small white-hot heart
	float heat = clamp(flame * (0.95 + n2 * 0.35) * (1.12 - h * 0.48), 0.0, 1.0);
	vec3 dark_crimson = vec3(0.42, 0.04, 0.01);
	vec3 scarlet = vec3(0.88, 0.16, 0.02);
	vec3 orange = vec3(1.0, 0.44, 0.04);
	vec3 gold = vec3(1.0, 0.80, 0.18);
	vec3 white_hot = vec3(1.0, 0.96, 0.72);
	vec3 col = mix(dark_crimson, scarlet, smoothstep(0.12, 0.34, heat));
	col = mix(col, orange, smoothstep(0.34, 0.60, heat));
	col = mix(col, gold, smoothstep(0.60, 0.84, heat));
	col = mix(col, white_hot, smoothstep(0.86, 0.99, heat));
	ALBEDO = col;
	ALPHA = clamp(smoothstep(0.12, 0.42, flame) * birth * death * 0.84, 0.0, 0.86);
}"""
	return flame_billboard_shader

func _get_frost_beam_shader() -> Shader:
	if not frost_beam_shader:
		frost_beam_shader = Shader.new()
		frost_beam_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
uniform float tail = 0.85;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float age = (progress - UV.x) / max(0.08, tail);
	float wave = smoothstep(-0.06, 0.04, age) * (1.0 - smoothstep(0.10, 1.0, age));
	float n1 = noise(vec2(UV.x * 16.0 - progress * 14.0, UV.y * 4.0));
	float n2 = noise(vec2(UV.x * 34.0 - progress * 22.0, UV.y * 9.0 + 2.3));
	float jag = (n1 - 0.5) * 0.32 + (n2 - 0.5) * 0.16;
	float edge = abs(UV.y + jag);
	if (edge > 1.0) discard;
	float body = 1.0 - smoothstep(0.28, 0.96, edge);
	float core = 1.0 - smoothstep(0.0, 0.28, edge);
	float glint = smoothstep(0.68, 0.96, n2) * body;
	vec3 deep_ice = vec3(0.04, 0.38, 0.88);
	vec3 vivid_cyan = vec3(0.18, 0.82, 1.0);
	vec3 white_ice = vec3(0.92, 0.99, 1.0);
	vec3 col = mix(deep_ice, vivid_cyan, smoothstep(0.92, 0.34, edge));
	col = mix(col, white_ice, clamp(core * 0.78 + glint * 0.45, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(wave * (body * 0.92 + core * 0.20), 0.0, 0.96);
}"""
	return frost_beam_shader

func _get_frost_crystal_shader() -> Shader:
	if not frost_crystal_shader:
		frost_crystal_shader = Shader.new()
		frost_crystal_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float alpha_scale = 1.0;
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndv, 0.0, 1.0), 1.8);
	float facet = 0.5 + 0.5 * sin(UV.x * 24.0 + UV.y * 14.0);
	vec3 deep_blue = vec3(0.08, 0.46, 0.90);
	vec3 glacier = vec3(0.38, 0.88, 1.0);
	vec3 frost_tip = vec3(0.94, 0.99, 1.0);
	vec3 col = mix(deep_blue, glacier, smoothstep(0.15, 0.85, facet * 0.55 + fresnel * 0.65));
	col = mix(col, frost_tip, clamp(fresnel * 0.75 + (1.0 - UV.y) * 0.32, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp((0.52 + fresnel * 0.44) * alpha_scale, 0.0, 0.94);
}"""
	return frost_crystal_shader

func _get_frost_ground_shader() -> Shader:
	if not frost_ground_shader:
		frost_ground_shader = Shader.new()
		frost_ground_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 1.0) discard;
	float ang = atan(p.y, p.x);
	float star6 = 0.5 + 0.5 * cos(ang * 6.0);
	float n = noise(p * 6.5) * 0.6 + noise(p * 15.0) * 0.4;
	float spread = smoothstep(0.0, 0.22, progress);
	float max_r = mix(0.18, 0.94, spread) * (0.72 + star6 * 0.28 + (n - 0.5) * 0.24);
	float mask = 1.0 - smoothstep(max_r - 0.14, max_r, r);
	float veins = pow(star6, 6.0) * (1.0 - r * 0.75) + smoothstep(0.62, 0.88, n) * 0.45;
	float rim = exp(-pow((r - max_r * 0.88) * 14.0, 2.0)) * 0.75;
	float fade = 1.0 - smoothstep(0.58, 1.0, progress);
	vec3 deep_ice = vec3(0.10, 0.48, 0.92);
	vec3 cyan_frost = vec3(0.42, 0.88, 1.0);
	vec3 snow_white = vec3(0.92, 0.98, 1.0);
	vec3 col = mix(deep_ice, cyan_frost, clamp(veins + rim, 0.0, 1.0));
	col = mix(col, snow_white, clamp(pow(star6, 8.0) * 0.72 + rim * 0.55, 0.0, 1.0));
	float alpha = mask * (0.36 + veins * 0.44 + rim * 0.35) * fade;
	if (alpha < 0.02) discard;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.88);
}"""
	return frost_ground_shader

func _get_wave_ring_shader() -> Shader:
	if not wave_ring_shader:
		wave_ring_shader = Shader.new()
		wave_ring_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.95, 0.72, 0.18, 1.0);
uniform float progress = 0.0;
uniform float rings = 2.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 1.0) discard;
	float ang = atan(p.y, p.x);
	float head = clamp(progress * 0.94, 0.06, 0.96);
	float band = exp(-pow((r - head) * 26.0, 2.0));
	float tick = 0.75 + 0.25 * cos(ang * 16.0 + progress * 4.0);
	float echo = exp(-pow((r - max(0.0, head - 0.17)) * 24.0, 2.0)) * 0.55 * step(1.5, rings) * tick;
	float fill = (1.0 - smoothstep(0.0, head, r)) * 0.14 * (1.0 - progress);
	float fade = (1.0 - smoothstep(0.62, 1.0, progress)) * smoothstep(0.0, 0.08, progress);
	float energy = (band + echo + fill) * fade;
	vec3 dark_ring = tint.rgb * 0.58;
	vec3 col = mix(dark_ring, tint.rgb * 1.12, smoothstep(0.15, 0.70, band + echo));
	col = mix(col, vec3(1.0, 0.98, 0.92), pow(band, 2.4) * 0.36);
	ALBEDO = col;
	ALPHA = clamp(energy * tint.a * 0.94, 0.0, 0.90);
}"""
	return wave_ring_shader

func _forged(outline: PackedVector2Array, half_width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles := Geometry2D.triangulate_polygon(outline)
	for sign_x in [-1.0, 1.0]:
		for i in triangles.size():
			var p := outline[triangles[i if sign_x < 0 else triangles.size()-1-i]]
			st.add_vertex(Vector3(sign_x * half_width,p.x,p.y))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		for p in [Vector3(-1,a.x,a.y),Vector3(1,a.x,a.y),Vector3(1,b.x,b.y),
				Vector3(-1,a.x,a.y),Vector3(1,b.x,b.y),Vector3(-1,b.x,b.y)]:
			st.add_vertex(Vector3(p.x * half_width,p.y,p.z))
	return st.commit()

func _projectile(action: Dictionary, animation: String, color: Color, reduced: bool) -> Node3D:
	var profile: Dictionary = profiles.projectiles[animation]
	var length: float = profile.length
	var id := str(action.get("id", "")).trim_suffix("-exploration").to_lower()
	var model := Node3D.new()
	model.name = "CombatProjectile_" + str(profile.shape)
	if profile.shape == "arrow":
		for pos in [-0.46, 0.235, 0.47]:
			var wrap := CylinderMesh.new()
			wrap.top_radius = .019
			wrap.bottom_radius = .019
			wrap.height = .046
			wrap.radial_segments = 8
			_part(model, wrap, Vector3(0,0,length * pos), Color("432b20")).rotation.x = PI * .5
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.014
		shaft.bottom_radius = 0.016
		shaft.height = length
		shaft.radial_segments = 8
		_part(model, shaft, Vector3.ZERO, Color("956235")).rotation.x = PI * 0.5
		var point := CylinderMesh.new()
		point.top_radius = 0.0
		point.bottom_radius = 0.061
		point.height = 0.17
		point.radial_segments = 4
		var tip := _part(model, point, Vector3(0,0,-length * 0.5 - 0.065), Color("a4bfd0") if id != "radiant-arrows" else Color("efbb55"))
		tip.rotation.x = -PI * 0.5
		for i in 3:
			var vane := PrismMesh.new()
			vane.size = Vector3(0.17, 0.046, 0.009)
			vane.left_to_right = 0.82
			var holder := Node3D.new()
			model.add_child(holder)
			holder.rotation.z = i * TAU / 3.0
			_part(holder, vane, Vector3(0,0.03,length * 0.36), Color("ba4926") if i else Color("ead59a")).rotation.y = -PI * 0.5
	elif profile.shape == "blade":
		var spinner := Node3D.new()
		spinner.name = "Spinner"
		model.add_child(spinner)
		if "axe" in id:
			var haft := CylinderMesh.new()
			haft.top_radius = 0.036
			haft.bottom_radius = 0.042
			haft.height = length * 1.55
			haft.radial_segments = 8
			var haft_holder := Node3D.new()
			haft_holder.rotation.x = PI * 0.5
			spinner.add_child(haft_holder)
			_part(haft_holder, haft, Vector3(0, 0.04, 0), Color("7a4c28"))
			var grip := CylinderMesh.new()
			grip.top_radius = .044
			grip.bottom_radius = .047
			grip.height = .17
			grip.radial_segments = 8
			_part(spinner, grip, Vector3(0,0,.2), Color("452821")).rotation.x = PI * .5
			var pommel := SphereMesh.new()
			pommel.radius = 0.055
			pommel.height = 0.11
			_part(spinner, pommel, Vector3(0, 0, length * 0.78), Color("d6a84c"))
			# Bearded profile in the spin plane. The bright edge follows the bevel.
			var steel := PackedVector2Array([Vector2(-.07,-.24),Vector2(.10,-.24),
				Vector2(.24,-.31),Vector2(.27,-.18),Vector2(.24,-.035),
				Vector2(.13,-.12),Vector2(-.07,-.13)])
			var bevel := PackedVector2Array([steel[2],steel[3],steel[4],
				Vector2(.208,-.061),Vector2(.237,-.18),Vector2(.21,-.293)])
			_part(spinner, _forged(steel,.033), Vector3.ZERO, Color("65788a"))
			_part(spinner, _forged(bevel,.035), Vector3.ZERO, Color("c6d6dc"))
			var collar := CylinderMesh.new()
			collar.top_radius = .047
			collar.bottom_radius = .047
			collar.height = .045
			_part(spinner, collar, Vector3(0,0,-.10), Color("bd8441")).rotation.x = PI * .5
		else:
			var blade := PrismMesh.new()
			blade.size = Vector3(0.16, 0.48, 0.042)
			var b_holder := Node3D.new()
			b_holder.position = Vector3(0, 0, -0.22)
			b_holder.rotation.x = -PI * 0.5
			spinner.add_child(b_holder)
			_part(b_holder, blade, Vector3.ZERO, Color("e6f2ff"))
			var guard := BoxMesh.new()
			guard.size = Vector3(0.28, 0.052, 0.055)
			_part(spinner, guard, Vector3(0, 0, 0.05), Color("e0b24c"))
			var grip := CylinderMesh.new()
			grip.top_radius = 0.032
			grip.bottom_radius = 0.035
			grip.height = 0.24
			grip.radial_segments = 8
			var g_holder := Node3D.new()
			g_holder.position = Vector3(0, 0, 0.18)
			g_holder.rotation.x = PI * 0.5
			spinner.add_child(g_holder)
			_part(g_holder, grip, Vector3.ZERO, Color("5c3920"))
			if not reduced:
				var blur_d := CylinderMesh.new()
				blur_d.top_radius = 0.34
				blur_d.bottom_radius = 0.34
				blur_d.height = 0.02
				blur_d.radial_segments = 16
				var blur_dh := Node3D.new()
				blur_dh.rotation.z = PI * 0.5
				spinner.add_child(blur_dh)
				_part(blur_dh, blur_d, Vector3.ZERO, Color(color.r, color.g, color.b, 0.32), false)
	else:
		var core := SphereMesh.new()
		core.radius = 0.14 if profile.shape == "ember" else 0.095
		core.height = length * 1.05
		core.radial_segments = 10
		core.rings = 5
		var inner := Node3D.new()
		inner.rotation.x = PI * 0.5
		model.add_child(inner)
		_part(inner, core, Vector3.ZERO, color.lightened(0.25))
		if not reduced:
			var aura := SphereMesh.new()
			aura.radius = 0.23 if profile.shape == "ember" else 0.15
			aura.height = length * 1.40
			aura.radial_segments = 10
			aura.rings = 5
			var outer := Node3D.new()
			outer.rotation.x = PI * 0.5
			model.add_child(outer)
			_part(outer, aura, Vector3.ZERO, Color(color, 0.55), false)
			var trail := BoxMesh.new()
			trail.size = Vector3(0.075, 0.075, length * 2.1)
			_part(model, trail, Vector3(0, 0, length * 0.95), Color(color, 0.62), false)
	return model

func launch(action: Dictionary, start: Vector3, finish: Vector3, flight: float, reduced: bool, contact: Callable) -> void:
	var animation := str(action.get("animationType", ""))
	if not profiles.projectiles.has(animation) or start.distance_squared_to(finish) < 0.02 or reduced:
		contact.call()
		return
	var id := str(action.get("id", "")).trim_suffix("-exploration")
	if id == "ray-of-frost":
		_launch_ray_of_frost(start, finish, flight)
		var pulse_rf := create_tween()
		pulse_rf.tween_interval(flight)
		pulse_rf.tween_callback(contact)
		return
	if id == "magic-missile":
		_launch_magic_missile(start, finish, flight)
		var pulse_mm := create_tween()
		pulse_mm.tween_interval(flight)
		pulse_mm.tween_callback(contact)
		return
	if id == "fire-bolt":
		_bolt(id, start, finish, flight)
		var pulse := create_tween()
		pulse.tween_interval(flight)
		pulse.tween_callback(contact)
		return
	_launch_physical_weapon(action, animation, start, finish, flight, reduced, contact)

func _launch_physical_weapon(action: Dictionary, animation: String, start: Vector3, finish: Vector3, flight: float, reduced: bool, contact: Callable) -> void:
	# Single root Node3D in cues (keeps cues.get_child_count() == 1 during flight for audit_combat_visuals)
	var id := str(action.get("id", "")).trim_suffix("-exploration").to_lower()
	var profile: Dictionary = profiles.projectiles[animation]
	var is_axe := "axe" in id
	var is_arrow: bool = str(profile.shape) == "arrow"
	var is_sneak := bool(action.get("_sneak", false))
	var col: Color = Color("a64dff") if is_sneak else color_for(action)

	var root_p := Node3D.new()
	root_p.name = "CombatProjectile_" + str(profile.shape)
	add_child(root_p)
	root_p.global_position = start

	var delta := finish - start
	var dist := maxf(0.2, delta.length())
	# Contact belongs to the point / cutting edge, not the model origin.
	if is_arrow or is_axe:
		var reach := float(profile.length) * 0.5 + 0.15 if is_arrow else 0.33
		delta -= delta.normalized() * minf(reach, dist * 0.38)
		dist = delta.length()
	var arc_h := clampf(dist * (0.16 if is_axe else (0.038 if is_arrow else 0.11)), 0.045, 0.92 if is_axe else 0.52)

	# 1. Weapon 3D model flying along true parabolic ballistic arc
	var weapon := _projectile(action, animation, col, reduced)
	root_p.add_child(weapon)
	weapon.position = Vector3.ZERO
	var init_dir := (delta + Vector3.UP * (arc_h * 4.0)).normalized()
	weapon.look_at(start + init_dir, Vector3.RIGHT if absf(init_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP)

	# 2. Curved parabolic aerodynamic ribbon trail (shader-driven, follows exact arc!)
	var trail_mat: ShaderMaterial = null
	if not reduced and dist > 0.45:
		var trail_st := SurfaceTool.new()
		trail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := PackedVector3Array()
		for i in 25:
			var t := float(i) / 24.0
			pts.append(delta * t + Vector3.UP * (4.0 * arc_h * t * (1.0 - t)))
		var ribbon_col := Color("f8d26a") if is_arrow else (Color("c46cff") if is_sneak else (Color("e8d2a8") if is_axe else Color("d8ecff")))
		var ribbon_w := 0.055 if is_axe else (0.025 if is_arrow else 0.043)
		_stroke(trail_st, pts, ribbon_w, ribbon_col)
		if is_sneak:
			_stroke(trail_st, pts, 0.055, Color("ffd248"))
		var trail_mi := MeshInstance3D.new()
		trail_mi.mesh = trail_st.commit()
		trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail_mat = ShaderMaterial.new()
		trail_mat.shader = _get_stroke_shader()
		trail_mat.set_shader_parameter("tail", 0.24 if is_arrow else 0.31)
		trail_mat.set_shader_parameter("progress", 0.0)
		trail_mi.material_override = trail_mat
		root_p.add_child(trail_mi)

		# Release puff/flash at hand
		_ensure_soft()
		var release_glow := Sprite3D.new()
		release_glow.texture = soft
		release_glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		release_glow.pixel_size = (0.85 if is_axe else 0.72) / float(soft.get_width())
		release_glow.modulate = Color(ribbon_col.r, ribbon_col.g, ribbon_col.b, 0.28)
		release_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		release_glow.scale = Vector3.ONE * 0.45
		root_p.add_child(release_glow)
		var rtw := release_glow.create_tween().set_parallel(true)
		rtw.tween_property(release_glow, "scale", Vector3.ONE * 1.25, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rtw.tween_property(release_glow, "modulate:a", 0.0, 0.22)

	var spinner := weapon.get_node_or_null("Spinner")
	var spins := maxf(1.0, roundf(flight * 5.0)) if is_axe else 3.0
	var tw := root_p.create_tween().set_parallel(true)
	tw.tween_method(func(t: float):
		var p := delta * t + Vector3.UP * (4.0 * arc_h * t * (1.0 - t))
		weapon.position = p
		if is_arrow or spinner:
			var deriv := delta + Vector3.UP * (4.0 * arc_h * (1.0 - 2.0 * t))
			if deriv.length_squared() > 0.0001:
				var dn := deriv.normalized()
				weapon.look_at(start + p + dn, Vector3.RIGHT if absf(dn.dot(Vector3.UP)) > 0.98 else Vector3.UP)
		if spinner:
			spinner.rotation.x = -TAU * spins * t - (0.90 if is_axe else 0.0)
	, 0.0, 1.0, flight)
	if trail_mat:
		tw.tween_method(func(v: float): trail_mat.set_shader_parameter("progress", v), 0.0, 1.32, flight * 1.32)
	# Trigger contact right at arrival (t = flight), then let trail finish cleanly before freeing root_p
	var hit_tw := root_p.create_tween()
	hit_tw.tween_interval(flight)
	hit_tw.tween_callback(func():
		weapon.hide()
		contact.call()
	)
	hit_tw.tween_interval(maxf(0.10, flight * 0.42))
	hit_tw.tween_callback(root_p.queue_free)

func _launch_magic_missile(start: Vector3, finish: Vector3, flight: float) -> void:
	# Salvo of 3 independent weaving arcane darts inside 1 root Node3D (keeps cues.get_child_count() == 1)
	var root_mm := Node3D.new()
	root_mm.name = "Spell_magic-missile"
	root_mm.set_meta("spell", "magic-missile")
	add_child(root_mm)
	root_mm.global_position = start

	var delta := finish - start
	var dist := maxf(0.2, delta.length())
	var fwd := delta / dist
	var side := fwd.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length_squared() < 0.0001 else side.normalized()
	var up := side.cross(fwd).normalized()
	var strength := clampf(dist / 3.2, 0.45, 1.25)

	# 3 distinct weaving arcs: high center, left sweep, right sweep
	var configs := [
		{"delay": 0.00, "up_amp": 0.95, "side_amp": 0.08, "col": Color("b84cff"), "core": Color("f6c8ff")},
		{"delay": 0.045, "up_amp": 0.42, "side_amp": -0.82, "col": Color("8c38ff"), "core": Color("e2b4ff")},
		{"delay": 0.090, "up_amp": 0.48, "side_amp": 0.78, "col": Color("d442ff"), "core": Color("ffd4ff")},
	]

	var dart_mesh := SphereMesh.new()
	dart_mesh.radius = 0.095
	dart_mesh.height = 0.28
	dart_mesh.radial_segments = 10
	dart_mesh.rings = 5
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.17
	halo_mesh.height = 0.36
	halo_mesh.radial_segments = 10
	halo_mesh.rings = 5

	var max_end := flight + 0.24
	for cfg in configs:
		var dly: float = float(cfg.delay)
		var u_amp: float = float(cfg.up_amp) * strength
		var s_amp: float = float(cfg.side_amp) * strength
		var d_col: Color = cfg.col
		var d_core: Color = cfg.core
		var d_flight := maxf(0.14, flight - dly * 0.45)

		# Arcane ribbon path
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := PackedVector3Array()
		for i in 33:
			var t := float(i) / 32.0
			var arch := sin(PI * t)
			var weave := sin(TAU * t * 1.5) * arch * 0.18
			var p := delta * t + up * (u_amp * arch + weave) + side * (s_amp * arch)
			pts.append(p)
		_stroke(st, pts, 0.155, d_col)
		_stroke(st, pts, 0.068, d_core)
		var r_mi := MeshInstance3D.new()
		r_mi.mesh = st.commit()
		r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var r_mat := ShaderMaterial.new()
		r_mat.shader = _get_stroke_shader()
		r_mat.set_shader_parameter("tail", 0.52)
		r_mat.set_shader_parameter("progress", 0.0)
		r_mi.material_override = r_mat
		r_mi.visible = false
		root_mm.add_child(r_mi)

		# Glowing dart head travelling along exact curve
		var dart := Node3D.new()
		var inner_h := Node3D.new()
		inner_h.rotation.x = PI * 0.5
		dart.add_child(inner_h)
		_part(inner_h, dart_mesh, Vector3.ZERO, d_core)
		_part(inner_h, halo_mesh, Vector3.ZERO, Color(d_col.r, d_col.g, d_col.b, 0.48), false)
		dart.visible = false
		root_mm.add_child(dart)

		var dtw := dart.create_tween()
		if dly > 0.001:
			dtw.tween_interval(dly)
		dtw.tween_callback(func():
			r_mi.show()
			dart.show()
		)
		dtw.chain().set_parallel(true)
		dtw.tween_method(func(t: float):
			var arch := sin(PI * t)
			var weave := sin(TAU * t * 1.5) * arch * 0.18
			dart.position = delta * t + up * (u_amp * arch + weave) + side * (s_amp * arch)
		, 0.0, 1.0, d_flight)
		dtw.tween_method(func(v: float): r_mat.set_shader_parameter("progress", v), 0.0, 1.55, d_flight * 1.42)
		dtw.chain().tween_callback(dart.hide)
		max_end = maxf(max_end, dly + d_flight * 1.46)

	# Travelling violet OmniLight3D + cast muzzle flash
	var mm_light := OmniLight3D.new()
	mm_light.light_color = Color("b45cff")
	mm_light.omni_range = 5.4
	mm_light.omni_attenuation = 1.25
	mm_light.shadow_enabled = false
	mm_light.light_energy = 3.4
	root_mm.add_child(mm_light)

	_ensure_soft()
	var muzzle := Sprite3D.new()
	muzzle.texture = soft
	muzzle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	muzzle.pixel_size = 1.15 / float(soft.get_width())
	muzzle.modulate = Color(0.76, 0.42, 1.0, 0.90)
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.scale = Vector3.ONE * 0.45
	root_mm.add_child(muzzle)

	var ltw := root_mm.create_tween().set_parallel(true)
	ltw.tween_property(mm_light, "position", delta, flight).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ltw.tween_property(mm_light, "light_energy", 0.0, max_end)
	ltw.tween_property(muzzle, "scale", Vector3.ONE * 1.28, 0.22)
	ltw.tween_property(muzzle, "modulate:a", 0.0, 0.26)
	ltw.chain().tween_callback(root_mm.queue_free)

func _stroke(surface: SurfaceTool, path: PackedVector3Array, width: float, color: Color) -> void:
	var eye := get_viewport().get_camera_3d()
	var normal := eye.global_basis.z if eye else Vector3(0, 0.6, 0.8)
	var previous := Vector3.ZERO
	for i in range(1, path.size()):
		var tangent := path[mini(i + 1, path.size() - 1)] - path[i - 1]
		var side := tangent.cross(normal)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		else:
			side = side.normalized()
		if i == 1:
			previous = side
		for corner in [0, 1, 2, 2, 1, 3]:
			var index: int = i - 1 + (corner >> 1)
			var edge := -1.0 if corner % 2 == 0 else 1.0
			surface.set_uv(Vector2(float(index) / float(maxi(1, path.size() - 1)), edge))
			surface.set_color(color)
			surface.add_vertex(path[index] + (side if index == i else previous) * width * edge)
		previous = side

func _trace(surface: SurfaceTool, origin: Vector3, id: String, seconds: float, tail: float, use_slash_shader := false) -> MeshInstance3D:
	var ink := ShaderMaterial.new()
	ink.shader = _get_slash_arc_shader() if use_slash_shader else _get_stroke_shader()
	ink.set_shader_parameter("tail", tail)
	var stroke := MeshInstance3D.new()
	stroke.name = "Spell_" + id
	stroke.set_meta("spell", id)
	stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stroke.mesh = surface.commit()
	stroke.material_override = ink
	add_child(stroke)
	stroke.global_position = origin
	var tween := stroke.create_tween()
	tween.tween_method(func(t): ink.set_shader_parameter("progress", t), 0.0, 1.0 + tail, maxf(0.08, seconds * (1.0 + tail)))
	tween.tween_callback(stroke.queue_free)
	return stroke

func _launch_ray_of_frost(start: Vector3, finish: Vector3, flight: float) -> void:
	# Single root Node3D in cues (keeps get_child_count() == 1 during flight for audit_combat_visuals)
	var root_rf := Node3D.new()
	root_rf.name = "Spell_ray-of-frost"
	root_rf.set_meta("spell", "ray-of-frost")
	add_child(root_rf)
	root_rf.global_position = start

	var delta := finish - start
	var dist := maxf(0.2, delta.length())
	var fwd := delta / dist
	var side := fwd.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length_squared() < 0.0001 else side.normalized()
	var up := side.cross(fwd).normalized()

	# 1. Core jagged glacial beam (frost_beam_shader)
	var core_st := SurfaceTool.new()
	core_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core_path := PackedVector3Array()
	for i in 33:
		core_path.append(delta * (float(i) / 32.0))
	_stroke(core_st, core_path, 0.22, Color("28c8ff"))
	var core_mat := ShaderMaterial.new()
	core_mat.shader = _get_frost_beam_shader()
	core_mat.set_shader_parameter("tail", 0.92)
	var core_mesh := MeshInstance3D.new()
	core_mesh.mesh = core_st.commit()
	core_mesh.material_override = core_mat
	core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_rf.add_child(core_mesh)

	# 2. Twin counter-rotating cryo ribbons twisting tightly around the core
	var helix_st := SurfaceTool.new()
	helix_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 2:
		var h_path := PackedVector3Array()
		for i in 41:
			var t := float(i) / 40.0
			var env := sin(PI * t) * minf(1.0, dist / 2.2)
			var ph := TAU * t * 4.5 + float(strand) * PI
			var rad := 0.14 * env
			h_path.append(delta * t + (up * cos(ph) + side * sin(ph)) * rad)
		_stroke(helix_st, h_path, 0.068, Color("7ce8ff") if strand == 0 else Color("168cff"))
	var helix_mat := ShaderMaterial.new()
	helix_mat.shader = _get_stroke_shader()
	helix_mat.set_shader_parameter("tail", 0.85)
	var helix_mesh := MeshInstance3D.new()
	helix_mesh.mesh = helix_st.commit()
	helix_mesh.material_override = helix_mat
	helix_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_rf.add_child(helix_mesh)

	# 3. 6 crystalline ice needles racing along the beam
	var needle := CylinderMesh.new()
	needle.top_radius = 0.0
	needle.bottom_radius = 0.055
	needle.height = 0.42
	needle.radial_segments = 5
	needle.rings = 1
	var crystal_mat := ShaderMaterial.new()
	crystal_mat.shader = _get_frost_crystal_shader()
	crystal_mat.set_shader_parameter("alpha_scale", 0.95)
	for n_i in 6:
		var holder := Node3D.new()
		var ang := float(n_i) * TAU / 6.0
		var off := (up * cos(ang) + side * sin(ang)) * (0.09 + 0.05 * float(n_i % 2))
		holder.position = off
		var n_mesh := MeshInstance3D.new()
		n_mesh.mesh = needle
		n_mesh.material_override = crystal_mat
		n_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n_mesh.rotation.x = -PI * 0.5
		holder.add_child(n_mesh)
		root_rf.add_child(holder)
		holder.look_at(finish + off, Vector3.RIGHT if absf(fwd.dot(Vector3.UP)) > 0.98 else Vector3.UP)
		var delay_n := flight * (float(n_i) * 0.07)
		var ntw := holder.create_tween()
		if delay_n > 0.001:
			ntw.tween_interval(delay_n)
		ntw.tween_property(holder, "position", delta + off * 0.45, maxf(0.08, flight * 0.78)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 4. Travelling cold OmniLight3D illuminating caster -> path -> target
	var cold_light := OmniLight3D.new()
	cold_light.light_color = Color("38ccff")
	cold_light.omni_range = 5.5
	cold_light.omni_attenuation = 1.25
	cold_light.shadow_enabled = false
	cold_light.light_energy = 3.2
	root_rf.add_child(cold_light)

	# 5. Cast muzzle frost star flash at caster's hands (child of root_rf to keep cues.get_child_count() == 1)
	_ensure_soft()
	var muzzle := Sprite3D.new()
	muzzle.name = "FrostCastFlash"
	muzzle.texture = soft
	muzzle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	muzzle.pixel_size = 1.20 / float(soft.get_width())
	muzzle.modulate = Color(0.50, 0.92, 1.0, 0.92)
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.scale = Vector3.ONE * 0.45
	root_rf.add_child(muzzle)

	var total_dur := maxf(0.14, flight * 1.65)
	var tw := root_rf.create_tween().set_parallel(true)
	tw.tween_method(func(t: float): core_mat.set_shader_parameter("progress", t), 0.0, 1.92, total_dur)
	tw.tween_method(func(t: float): helix_mat.set_shader_parameter("progress", t), 0.0, 1.85, total_dur)
	tw.tween_property(muzzle, "scale", Vector3.ONE * 1.25, minf(0.24, flight)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(muzzle, "modulate:a", 0.0, minf(0.28, total_dur))
	tw.tween_property(cold_light, "position", delta, flight).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(cold_light, "light_energy", 0.0, total_dur)
	tw.chain().tween_callback(root_rf.queue_free)

func _impact_ray_of_frost(feet: Vector3, center: Vector3, bh: float, bw: float) -> void:
	_ensure_soft()
	var root_imp := Node3D.new()
	root_imp.name = "FrostImpactEnsemble"
	add_child(root_imp)

	# 1. Ground jagged 6-pointed hoarfrost crust (frost_ground_shader)
	var crust := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var frost_r := maxf(1.35, bw * 3.1)
	plane.size = Vector2(frost_r * 2.0, frost_r * 2.0)
	crust.mesh = plane
	crust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gmat := ShaderMaterial.new()
	gmat.shader = _get_frost_ground_shader()
	gmat.set_shader_parameter("progress", 0.0)
	crust.material_override = gmat
	root_imp.add_child(crust)
	crust.global_position = feet + Vector3.UP * 0.06
	var gtw := crust.create_tween()
	gtw.tween_method(func(t: float): gmat.set_shader_parameter("progress", t), 0.0, 1.0, 0.92)

	# 2. Ring of 8 jagged 3D translucent ice spikes erupting around the target's body!
	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.0
	spike_mesh.bottom_radius = 0.14
	spike_mesh.height = 1.0
	spike_mesh.radial_segments = 5
	spike_mesh.rings = 1
	var smat := ShaderMaterial.new()
	smat.shader = _get_frost_crystal_shader()
	smat.set_shader_parameter("alpha_scale", 1.0)
	var ring_r := maxf(0.36, bw * 1.12)
	for i in 8:
		var ang := float(i) * TAU / 8.0 + 0.22
		var dir_r := Vector3(cos(ang), 0.0, sin(ang))
		var h_spike := bh * (0.42 + 0.26 * float(i % 3) * 0.5)
		var spike := MeshInstance3D.new()
		spike.mesh = spike_mesh
		spike.material_override = smat
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_imp.add_child(spike)
		var base_p := feet + dir_r * ring_r
		spike.global_position = base_p + Vector3.UP * (h_spike * 0.35)
		# Tilt outward slightly like erupting ice shards
		spike.rotation = Vector3(-dir_r.z * 0.34, ang, dir_r.x * 0.34)
		spike.scale = Vector3(0.65, 0.05, 0.65)
		var stw := spike.create_tween()
		stw.tween_property(spike, "scale", Vector3(0.95 + 0.25 * float(i % 2), h_spike, 0.95 + 0.25 * float(i % 2)), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_interval(0.34)
		stw.tween_property(spike, "scale", Vector3(0.4, 0.02, 0.4), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var fade_tw := root_imp.create_tween()
	fade_tw.tween_interval(0.48)
	fade_tw.tween_method(func(a: float): smat.set_shader_parameter("alpha_scale", a), 1.0, 0.0, 0.36)

	# 3. 6-point crystalline frost star burst at chest center
	var star_st := SurfaceTool.new()
	star_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var camera := get_viewport().get_camera_3d()
	for i in 6:
		var angle := TAU * float(i) / 6.0
		var axis := Vector3(cos(angle), sin(angle), 0.0)
		if camera: axis = camera.global_basis * axis
		_stroke(star_st, [axis * 0.06, axis * maxf(0.82, bw * 1.9)], 0.105, Color("28c8ff"))
		for sign_dir in [-1, 1]:
			var normal := camera.global_basis.z if camera else Vector3.BACK
			_stroke(star_st, [axis * 0.42, axis * 0.66 + axis.cross(normal) * 0.21 * sign_dir], 0.068, Color("8ae8ff"))
	_trace(star_st, center, "ray-of-frost-star", 0.28, 1.15)

	# 4. 6 drifting sub-zero cold mist puffs
	for m in 6:
		var mang := float(m) * TAU / 6.0
		var mdir := Vector3(cos(mang), 0.0, sin(mang))
		var puff := Sprite3D.new()
		puff.texture = soft
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.pixel_size = (1.15 + float(m % 2) * 0.35) / float(soft.get_width())
		puff.modulate = Color(0.68, 0.92, 1.0, 0.0)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_imp.add_child(puff)
		var p0 := feet + mdir * (ring_r * 0.8) + Vector3.UP * (0.28 + float(m % 3) * 0.22)
		puff.global_position = p0
		var ptw := puff.create_tween().set_parallel(true)
		ptw.tween_property(puff, "global_position", p0 + mdir * 0.65 + Vector3.UP * 0.55, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ptw.tween_property(puff, "scale", Vector3.ONE * 1.55, 0.78)
		ptw.tween_method(func(v: float): puff.modulate.a = sin(clampf(v, 0.0, 1.0) * PI) * 0.52, 0.0, 1.0, 0.78)

	# 5. Impact cold OmniLight3D + 14 ice crystal shards
	var imp_light := OmniLight3D.new()
	imp_light.light_color = Color("52dcff")
	imp_light.omni_range = 5.2
	imp_light.shadow_enabled = false
	imp_light.light_energy = 4.2
	root_imp.add_child(imp_light)
	imp_light.global_position = center + Vector3.UP * 0.2
	var iltw := imp_light.create_tween()
	iltw.tween_property(imp_light, "light_energy", 0.0, 0.65)

	sparks(center, Color("6ce4ff"), 0.88, 14, false)

	var cleanup := root_imp.create_tween()
	cleanup.tween_interval(0.96)
	cleanup.tween_callback(root_imp.queue_free)

func _bolt(id: String, start: Vector3, finish: Vector3, flight: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var delta := finish - start
	var side := delta.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length_squared() < 0.0001 else side.normalized()
	var up := side.cross(delta).normalized()
	var ice := id == "ray-of-frost"
	var fire := id == "fire-bolt"
	var strength := minf(1.0, delta.length() / 4.0)
	for strand in 3:
		var path := PackedVector3Array()
		for i in 41:
			var t := i / 40.0
			var wave := sin(PI * t) * strength
			var p := delta * t
			if not ice and not fire:
				p += (up * 0.72 + side * 0.36) * wave
			elif fire:
				p += up * (0.28 * wave)
			if strand:
				var turns := 4.0 if ice else (3.0 if fire else 2.0)
				var amp := 0.095 if ice else (0.145 if fire else 0.22)
				var phase := (TAU * t * turns) + strand * PI
				p += (up * cos(phase) + side * sin(phase)) * wave * amp
			path.append(p)
		var tint := Color("18a8f0") if ice else (Color("e84a0c") if fire else Color("6e28e6"))
		var core_tint := Color("ffae24") if fire else (Color("5ad8ff") if ice else Color("b458ff"))
		_stroke(mesh, path, 0.075 if strand else (0.175 if ice else 0.22), tint if strand else core_tint)
	_trace(mesh, start, id, flight, 0.95 if ice else (0.58 if fire else 0.42))

func slash(start: Vector3, finish: Vector3, color: Color, hit: bool, reduced: bool, style := "slash") -> void:
	if reduced:
		return
	var delta := finish - start
	if delta.length_squared() < 0.01:
		delta = Vector3.RIGHT
	var axis := delta.normalized()
	var side := axis.cross(Vector3.UP)
	side = Vector3.FORWARD if side.length_squared() < 0.0001 else side.normalized()
	var up := Vector3.UP
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := color if hit else Color("85a2b5", 0.65)
	if style == "pierce":
		var path := PackedVector3Array()
		for i in 19:
			var t := i / 18.0
			path.append(axis * lerpf(-0.75, 0.62, t) + up * (0.08 * sin(t * PI)))
		_stroke(mesh, path, 0.22 if hit else 0.14, tint)
		_trace(mesh, finish - axis * 0.18, "pierce", 0.24, 0.78, true)
		return
	if style == "claw":
		var cam := get_viewport().get_camera_3d()
		var cam_right := cam.global_basis.x if cam else Vector3.RIGHT
		var cam_up := cam.global_basis.y if cam else Vector3.UP
		var diag := (cam_right * 0.72 - cam_up * 0.69).normalized()
		var perp := (cam_right * 0.69 + cam_up * 0.72).normalized()
		for k in 3:
			var path := PackedVector3Array()
			var offset := perp * ((float(k) - 1.0) * 0.24)
			for i in 17:
				var t := i / 16.0
				var arc := sin(t * PI) * 0.16
				path.append(diag * lerpf(-0.72, 0.72, t) + perp * arc + offset)
			_stroke(mesh, path, 0.135 if hit else 0.09, tint)
		_trace(mesh, finish, "slash_claw", 0.28, 0.85, true)
		return
	if style == "sneak":
		var cam2 := get_viewport().get_camera_3d()
		var cr := cam2.global_basis.x if cam2 else Vector3.RIGHT
		var cu := cam2.global_basis.y if cam2 else Vector3.UP
		for k in 2:
			var path := PackedVector3Array()
			var dir_v := (cr * 0.75 + cu * (0.66 if k == 0 else -0.66)).normalized()
			var bow_v := (cr * (-0.66 if k == 0 else 0.66) + cu * 0.75).normalized()
			for i in 21:
				var t := i / 20.0
				path.append(dir_v * lerpf(-0.92, 0.92, t) + bow_v * sin(t * PI) * 0.26)
			_stroke(mesh, path, 0.22, Color("9d3dff") if k == 0 else Color("ffbe2e"))
		_trace(mesh, finish, "slash_sneak", 0.30, 0.88, true)
		return
	var rad := 1.15 if style == "blunt" else 1.08
	var tilt := (side * 0.55 + up * (0.28 if style == "blunt" else 0.82)).normalized()
	var path_s := PackedVector3Array()
	for i in 23:
		var t := i / 22.0
		var ang := (t - 0.5) * (2.15 if style == "blunt" else 1.95)
		path_s.append((cos(ang) * axis + sin(ang) * tilt) * rad)
	_stroke(mesh, path_s, (0.28 if style == "blunt" else 0.24) if hit else 0.14, tint)
	_trace(mesh, finish - axis * (rad * 0.72), "slash_" + style, 0.28, 0.82, true)
	if style == "blunt" and hit:
		ripple(finish - Vector3.UP * 0.75, tint, 1.30, 0.40, false, 1.0)

func ripple(at: Vector3, color: Color, radius := 1.4, seconds := 0.55, rising := false, rings := 2.0) -> void:
	var disc := MeshInstance3D.new()
	disc.name = "CombatRipple"
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	disc.mesh = plane
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = _get_wave_ring_shader()
	mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, 0.92))
	mat.set_shader_parameter("rings", rings)
	mat.set_shader_parameter("progress", 0.0)
	disc.material_override = mat
	add_child(disc)
	disc.global_position = at + Vector3.UP * 0.08
	var tween := disc.create_tween().set_parallel(true)
	tween.tween_method(func(t): mat.set_shader_parameter("progress", t), 0.0, 1.0, seconds)
	if rising:
		tween.tween_property(disc, "global_position:y", at.y + 1.15, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(disc.queue_free)

func sparks(point: Vector3, color: Color, scale_m := 0.72, count := 8, rising := false) -> void:
	var root := Node3D.new()
	root.name = "CombatSparks"
	add_child(root)
	root.global_position = point
	var shard := PrismMesh.new()
	shard.size = Vector3(0.065, 0.28, 0.048) * scale_m
	var max_dur := 0.0
	for i in count:
		var mote := MeshInstance3D.new()
		mote.mesh = shard
		mote.material_override = _material(color.lightened(0.28) if i % 3 == 0 else color, false)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mote)
		var theta := float(i) * 2.39996323
		var radial := Vector3(cos(theta), 0.0, sin(theta))
		var drift := (radial * (0.48 if rising else 1.20) + Vector3.UP * (0.55 + 0.34 * float(i % 4))) * scale_m
		mote.position = radial * (0.28 if rising else 0.05)
		mote.rotation = Vector3(0.18, theta, 0.0 if rising else -0.82)
		var dur := (0.60 if rising else 0.32) + 0.032 * float(i % 4)
		max_dur = maxf(max_dur, dur)
		var tw := mote.create_tween().set_parallel(true)
		tw.tween_property(mote, "position", mote.position + drift, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mote, "scale", Vector3.ZERO, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var cleanup := root.create_tween()
	cleanup.tween_interval(max_dur + 0.04)
	cleanup.tween_callback(root.queue_free)

func ward_dome(center: Vector3, color: Color, radius := 0.92, reduced := false, height_m := 0.0) -> void:
	if reduced:
		return
	var root_w := Node3D.new()
	root_w.name = "CombatWardDome"
	add_child(root_w)
	root_w.global_position = center

	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = height_m if height_m > 0.1 else (radius * 1.85)
	sphere.radial_segments = 20
	sphere.rings = 12
	dome.mesh = sphere
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = _get_ward_dome_shader()
	mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, 0.96))
	mat.set_shader_parameter("progress", 0.0)
	dome.material_override = mat
	dome.scale = Vector3.ONE * 0.72
	root_w.add_child(dome)

	# 2 counter-rotating orbital energy rings around the ward dome
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = radius * 1.02
	ring_m.outer_radius = radius * 1.11
	ring_m.rings = 24
	ring_m.ring_segments = 6
	var r1 := MeshInstance3D.new()
	r1.mesh = ring_m
	r1.material_override = _material(Color(color.lightened(0.28), 0.78), false)
	r1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r1.rotation = Vector3(0.32, 0.0, 0.24)
	r1.scale = Vector3.ONE * 0.65
	root_w.add_child(r1)
	var r2 := MeshInstance3D.new()
	r2.mesh = ring_m
	r2.material_override = _material(Color(color.r, color.g, color.b, 0.62), false)
	r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r2.rotation = Vector3(-0.34, 0.6, -0.22)
	r2.scale = Vector3.ONE * 0.65
	root_w.add_child(r2)

	var wlight := OmniLight3D.new()
	wlight.light_color = color.lightened(0.15)
	wlight.omni_range = 4.6
	wlight.shadow_enabled = false
	wlight.light_energy = 3.4
	root_w.add_child(wlight)

	var tw := root_w.create_tween().set_parallel(true)
	tw.tween_property(dome, "scale", Vector3.ONE * 1.08, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float): mat.set_shader_parameter("progress", t), 0.0, 1.0, 0.72)
	tw.tween_property(r1, "scale", Vector3.ONE * 1.05, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(r2, "scale", Vector3.ONE * 1.02, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(r1, "rotation:y", TAU * 0.85, 0.72)
	tw.tween_property(r2, "rotation:y", -TAU * 0.75, 0.72)
	tw.tween_property(wlight, "light_energy", 0.0, 0.72)
	tw.chain().tween_callback(root_w.queue_free)

func _spawn_halo_and_light(pos: Vector3, color: Color, radius: float, duration: float, energy := 3.2) -> void:
	var root_h := Node3D.new()
	root_h.name = "SpellHalo"
	add_child(root_h)
	root_h.global_position = pos
	var halo := TorusMesh.new()
	halo.inner_radius = radius * 0.84
	halo.outer_radius = radius
	halo.rings = 24
	halo.ring_segments = 6
	var hmi := MeshInstance3D.new()
	hmi.mesh = halo
	var hmat := _material(Color(color.lightened(0.25), 0.86), false)
	hmi.material_override = hmat
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hmi.scale = Vector3.ONE * 0.35
	root_h.add_child(hmi)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 4.8
	light.shadow_enabled = false
	light.light_energy = energy
	root_h.add_child(light)
	var tw := root_h.create_tween().set_parallel(true)
	tw.tween_property(hmi, "scale", Vector3.ONE * 1.15, duration * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(hmi, "rotation:y", TAU * 0.7, duration)
	tw.tween_property(root_h, "global_position:y", pos.y + 0.32, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(hmat, "albedo_color:a", 0.0, duration * 0.55).set_delay(duration * 0.45)
	tw.tween_property(light, "light_energy", 0.0, duration)
	tw.chain().tween_callback(root_h.queue_free)

func spell_impact(action: Dictionary, feet: Vector3, center: Vector3, reduced: bool, metrics: Dictionary = {}) -> void:
	if reduced:
		return
	var id := str(action.get("id", "")).trim_suffix("-exploration")
	var bh: float = clampf(float(metrics.get("height", 1.75)), 0.75, 3.6)
	var bw: float = clampf(float(metrics.get("half_width", 0.45)), 0.28, 1.45)
	if id in ["shield", "shield-of-faith"]:
		var col := color_for(action)
		var dome_r := maxf(bw * 1.38, bh * 0.46)
		var dome_h := maxf(bh * 1.24, dome_r * 1.65)
		ward_dome(center, col, dome_r, reduced, dome_h)
		ripple(feet, col, maxf(1.15, dome_r * 1.65), 0.62, false, 2.0)
		sparks(center, col.lightened(0.22), 0.78, 10, false)
		return
	if id == "channel-life":
		var mesh_cl := SurfaceTool.new()
		mesh_cl.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 8:
			var path := PackedVector3Array()
			for i in 29:
				var t := i / 28.0
				var ang := TAU * (float(j) / 8.0 + t * 0.55)
				var rad := bw * 1.10 + bw * 1.55 * sin(PI * t)
				path.append(Vector3(cos(ang) * rad, 0.08 + t * (bh * 1.32), sin(ang) * rad))
			_stroke(mesh_cl, path, 0.105, Color("f6c238") if j % 2 == 0 else Color("1ee896"))
		_trace(mesh_cl, feet, id, 0.62, 0.75)
		_spawn_halo_and_light(feet + Vector3.UP * (bh * 1.08), Color("44f0a2"), maxf(0.55, bw * 1.35), 0.78, 4.2)
		ripple(feet, Color("1ee896"), maxf(2.6, bw * 5.2), 0.78, false, 2.0)
		ripple(feet, Color("f6c238"), maxf(1.6, bw * 3.4), 0.64, true, 1.0)
		sparks(feet + Vector3.UP * (bh * 0.16), Color("ffe066"), 0.96, 18, true)
		return
	if id == "bless":
		var mesh_bl := SurfaceTool.new()
		mesh_bl.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 4:
			var path := PackedVector3Array()
			for i in 33:
				var t := i / 32.0
				var ang := TAU * t * 1.5 + float(j) * TAU / 4.0
				var rad := bw * 1.18 + bw * 0.36 * sin(PI * t)
				path.append(Vector3(cos(ang) * rad, 0.12 + t * (bh * 1.12), sin(ang) * rad))
			_stroke(mesh_bl, path, 0.098, Color("f8bc28") if j % 2 == 0 else Color("ffe27a"))
		_trace(mesh_bl, feet, id, 0.56, 0.72)
		_spawn_halo_and_light(feet + Vector3.UP * (bh * 1.10), Color("ffd048"), maxf(0.46, bw * 1.12), 0.72, 3.4)
		ripple(feet, Color("f5b424"), maxf(1.25, bw * 2.8), 0.62, true, 2.0)
		sparks(feet + Vector3.UP * (bh * 0.18), Color("ffd858"), 0.85, 12, true)
		return
	if id == "feather-fall":
		var mesh_ff := SurfaceTool.new()
		mesh_ff.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 3:
			var path := PackedVector3Array()
			for i in 29:
				var t := i / 28.0
				var ang := TAU * (float(j) / 3.0 + t * 1.1)
				var rad := bw * 1.32 - bw * 0.38 * t
				path.append(Vector3(cos(ang) * rad, bh * 1.12 - t * (bh * 0.96), sin(ang) * rad))
			_stroke(mesh_ff, path, 0.085, Color("5eb8ff"))
		_trace(mesh_ff, feet, id, 0.58, 0.75)
		ripple(feet, Color("5eb8ff"), maxf(1.05, bw * 2.5), 0.55, false, 1.0)
		return
	if id == "entangle":
		var mesh_en := SurfaceTool.new()
		mesh_en.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 6:
			var path := PackedVector3Array()
			for i in 25:
				var t := i / 24.0
				var ang := TAU * float(j) / 6.0 + sin(t * 7.0) * 0.45
				var rad := lerpf(bw * 1.75, bw * 0.72, t)
				path.append(Vector3(cos(ang) * rad, 0.05 + t * (bh * 0.85), sin(ang) * rad))
			_stroke(mesh_en, path, 0.090, Color("1a9c40") if j % 2 == 0 else Color("4ec438"))
		_trace(mesh_en, feet, id, 0.48, 0.90)
		ripple(feet, Color("26a844"), maxf(1.15, bw * 2.9), 0.62, false, 2.0)
		return
	if id in ["fire-bolt", "radiant-arrows"]:
		var fire := id == "fire-bolt"
		var mesh_fb := SurfaceTool.new()
		mesh_fb.begin(Mesh.PRIMITIVE_TRIANGLES)
		var camera := get_viewport().get_camera_3d()
		for i in 8:
			var angle := TAU * float(i) / 8.0
			var axis := Vector3(cos(angle), sin(angle), 0.0)
			if camera: axis = camera.global_basis * axis
			var tint := Color("f05012") if fire else Color("f5aa18")
			_stroke(mesh_fb, [axis * 0.06, axis * (0.98 if i % 2 == 0 else 0.62)], 0.125, tint)
		_trace(mesh_fb, center, id, 0.26, 0.98)
		ripple(feet, Color("f05012") if fire else Color("f5aa18"), 1.40, 0.48, false, 2.0)
		sparks(center, Color("ff7b24") if fire else Color("ffc838"), 0.88, 10, false)
		return
	if id == "ray-of-frost":
		_impact_ray_of_frost(feet, center, bh, bw)
		return
	if id == "sacred-flame":
		# Celestial radiant pillar descending from above + solar ground seal + 8 solar ribbons + OmniLight3D
		var root_sf := Node3D.new()
		root_sf.name = "SacredFlamePillar"
		add_child(root_sf)
		root_sf.global_position = feet
		var col_h := maxf(4.6, bh * 2.8)
		var cyl := CylinderMesh.new()
		cyl.top_radius = maxf(0.42, bw * 0.95)
		cyl.bottom_radius = maxf(0.68, bw * 1.45)
		cyl.height = col_h
		cyl.radial_segments = 16
		var cmat := _material(Color(1.0, 0.86, 0.36, 0.58), false)
		var cmi := MeshInstance3D.new()
		cmi.mesh = cyl
		cmi.material_override = cmat
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cmi.position = Vector3(0, col_h * 0.5 + 0.05, 0)
		cmi.scale = Vector3(0.25, 1.0, 0.25)
		root_sf.add_child(cmi)
		var inner_cyl := CylinderMesh.new()
		inner_cyl.top_radius = maxf(0.18, bw * 0.42)
		inner_cyl.bottom_radius = maxf(0.32, bw * 0.72)
		inner_cyl.height = col_h
		inner_cyl.radial_segments = 12
		var imat := _material(Color(1.0, 0.96, 0.78, 0.78), false)
		var imi := MeshInstance3D.new()
		imi.mesh = inner_cyl
		imi.material_override = imat
		imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		imi.position = Vector3(0, col_h * 0.5 + 0.05, 0)
		imi.scale = Vector3(0.25, 1.0, 0.25)
		root_sf.add_child(imi)
		var slight := OmniLight3D.new()
		slight.light_color = Color("ffc838")
		slight.omni_range = 6.2
		slight.shadow_enabled = false
		slight.light_energy = 4.6
		slight.position = Vector3(0, bh * 0.75, 0)
		root_sf.add_child(slight)
		var stw := root_sf.create_tween().set_parallel(true)
		stw.tween_property(cmi, "scale", Vector3(1.18, 1.0, 1.18), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(imi, "scale", Vector3(1.08, 1.0, 1.08), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(cmat, "albedo_color:a", 0.0, 0.44).set_delay(0.18)
		stw.tween_property(imat, "albedo_color:a", 0.0, 0.36).set_delay(0.16)
		stw.tween_property(slight, "light_energy", 0.0, 0.62)
		stw.chain().tween_callback(root_sf.queue_free)

		var mesh_sf := SurfaceTool.new()
		mesh_sf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 9:
			var path := PackedVector3Array()
			for i in 33:
				var t := i / 32.0
				var angle := TAU * float(j) / 8.0 + 0.55 * t
				var radius := (bw * 0.45 + bw * 1.10 * t) if j else 0.0
				var y := 0.10 + maxf(2.8, bh * 2.15) * (1.0 - t)
				path.append(Vector3(cos(angle) * radius, y, sin(angle) * radius))
			_stroke(mesh_sf, path, 0.095 if j else 0.48, Color("f59018") if j else Color("ffe272"))
		_trace(mesh_sf, feet, id, 0.42, 1.30)
		ripple(feet, Color("f8b422"), maxf(1.45, bw * 3.3), 0.64, false, 2.0)
		sparks(center, Color("ffd248"), 0.96, 14, true)
		return
	if id == "healing-word":
		var mesh_hw := SurfaceTool.new()
		mesh_hw.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 4:
			var path := PackedVector3Array()
			for i in 33:
				var t := i / 32.0
				var angle := TAU * (float(j) / 4.0 + t * 0.95)
				var radius := bw * 0.85 + bw * 0.52 * sin(PI * t)
				var y := 0.08 + t * (bh * 1.18)
				path.append(Vector3(cos(angle) * radius, y, sin(angle) * radius))
			_stroke(mesh_hw, path, 0.112, Color("1ee896") if j % 2 == 0 else Color("ffd858"))
		_trace(mesh_hw, feet, id, 0.58, 0.72)
		_spawn_halo_and_light(feet + Vector3.UP * (bh * 1.08), Color("28eb9b"), maxf(0.45, bw * 1.10), 0.74, 3.6)
		ripple(feet, Color("1ee896"), maxf(1.25, bw * 3.0), 0.64, true, 2.0)
		sparks(feet + Vector3.UP * (bh * 0.16), Color("58f5b2"), 0.92, 14, true)
		return
	if id == "magic-missile":
		# 3 staggered arcane force star bursts on the target + violet OmniLight3D + double ripple
		var camera := get_viewport().get_camera_3d()
		var offsets := [Vector3(0.0, 0.14, 0.0), Vector3(-0.24, -0.06, 0.08), Vector3(0.24, 0.04, -0.08)]
		for b_idx in range(3):
			var dly := float(b_idx) * 0.055
			var burst_pos: Vector3 = center + offsets[b_idx]
			var burst_fn := func():
				var st_m := SurfaceTool.new()
				st_m.begin(Mesh.PRIMITIVE_TRIANGLES)
				for i in 10:
					var angle := TAU * float(i) / 10.0 + float(b_idx) * 0.35
					var axis := Vector3(cos(angle), sin(angle), 0.0)
					if camera: axis = camera.global_basis * axis
					_stroke(st_m, [axis * 0.06, axis * (0.96 if i % 2 == 0 else 0.58)], 0.115, Color("b44cff") if b_idx != 1 else Color("e068ff"))
				_trace(st_m, burst_pos, "magic-missile-burst", 0.24, 1.12)
				if b_idx > 0:
					sparks(burst_pos, Color("d882ff"), 0.78, 6, false)
			if dly < 0.001:
				burst_fn.call()
			else:
				var btw := create_tween()
				btw.tween_interval(dly)
				btw.tween_callback(burst_fn)
		_spawn_halo_and_light(center, Color("b84cff"), maxf(0.42, bw * 0.95), 0.52, 4.0)
		ripple(feet, Color("a642ff"), maxf(1.45, bw * 3.1), 0.54, false, 2.0)
		sparks(center, Color("d078ff"), 0.92, 14, false)
		return

func explore_cue(action_id: String, origin: Vector3, target_point: Vector3, reduced: bool, extra_color := Color(-1, -1, -1)) -> void:
	var id := action_id.strip_edges().to_lower()
	var col := extra_color if extra_color.r >= 0.0 else color_for({"id": id})
	var pt := target_point if target_point.is_finite() else origin
	if reduced:
		flash(pt + Vector3.UP * 0.8, col, 1.1, true, "ExploreCue_" + id)
		return
	match id:
		"light-cantrip":
			var orb_l := Node3D.new()
			orb_l.name = "LightCantripOrb"
			add_child(orb_l)
			orb_l.global_position = origin + Vector3.UP * 1.85
			var s_core := SphereMesh.new()
			s_core.radius = 0.22
			s_core.height = 0.44
			_part(orb_l, s_core, Vector3.ZERO, Color("fff4b8"))
			var s_glow := SphereMesh.new()
			s_glow.radius = 0.38
			s_glow.height = 0.76
			_part(orb_l, s_glow, Vector3.ZERO, Color(1.0, 0.84, 0.32, 0.42), false)
			var llight := OmniLight3D.new()
			llight.light_color = Color("ffe068")
			llight.omni_range = 7.2
			llight.shadow_enabled = false
			llight.light_energy = 4.4
			orb_l.add_child(llight)
			var ltw := orb_l.create_tween().set_parallel(true)
			ltw.tween_property(orb_l, "global_position:y", origin.y + 2.25, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			ltw.tween_property(orb_l, "scale", Vector3.ONE * 0.12, 0.30).set_delay(0.62)
			ltw.tween_property(llight, "light_energy", 0.0, 0.92)
			ltw.chain().tween_callback(orb_l.queue_free)
			flash(origin + Vector3.UP * 1.85, Color("ffe068"), 2.15, false, "ExploreLight")
			ripple(origin, Color("f5be30"), 4.2, 0.82, false, 2.0)
			sparks(origin + Vector3.UP * 1.4, Color("ffe068"), 0.94, 12, true)
		"guidance":
			spell_impact({"id": "bless"}, origin, origin + Vector3.UP * 1.0, false)
		"thaumaturgy":
			ripple(origin, Color("f07c18"), 5.4, 0.84, false, 2.0)
			var tw_th := create_tween()
			tw_th.tween_interval(0.14)
			tw_th.tween_callback(func(): ripple(origin, Color("ffb438"), 4.2, 0.70, false, 2.0))
			_spawn_halo_and_light(origin + Vector3.UP * 1.1, Color("ff8c24"), 0.75, 0.78, 4.4)
			sparks(origin + Vector3.UP * 0.45, Color("ffaa30"), 1.15, 16, true)
		"prestidigitation":
			flash(origin + Vector3.UP * 1.15, Color("38ccff"), 1.35, false, "ExplorePresti")
			_spawn_halo_and_light(origin + Vector3.UP * 1.15, Color("d868ff"), 0.48, 0.65, 3.2)
			sparks(origin + Vector3.UP * 1.10, Color("38ccff"), 0.82, 8, true)
			sparks(origin + Vector3.UP * 1.20, Color("ffd042"), 0.74, 7, true)
			sparks(origin + Vector3.UP * 1.05, Color("e864ff"), 0.72, 7, true)
			ripple(origin, Color("38ccff"), 2.6, 0.64, false, 2.0)
		"detect-magic":
			ripple(origin, Color("2e68ff"), 5.4, 0.90, false, 2.0)
			var tw_dm := create_tween()
			tw_dm.tween_interval(0.18)
			tw_dm.tween_callback(func(): ripple(origin, Color("7c4dff"), 4.2, 0.74, false, 2.0))
			_spawn_halo_and_light(origin + Vector3.UP * 1.2, Color("4c84ff"), 0.72, 0.86, 3.8)
			sparks(origin + Vector3.UP * 0.9, Color("6ca2ff"), 0.84, 14, true)
		"mage-hand":
			# Glowing spectral cyan orb + rotating orbital ring + 4 spiraling telekinetic filaments + OmniLight3D
			var orb_root := Node3D.new()
			orb_root.name = "MageHandBeacon"
			var orb := SphereMesh.new()
			orb.radius = 0.24
			orb.height = 0.48
			_part(orb_root, orb, Vector3.ZERO, Color("58e0ff", 0.92), false)
			var halo_s := SphereMesh.new()
			halo_s.radius = 0.38
			halo_s.height = 0.76
			_part(orb_root, halo_s, Vector3.ZERO, Color("98f0ff", 0.38), false)
			var mh_ring := TorusMesh.new()
			mh_ring.inner_radius = 0.42
			mh_ring.outer_radius = 0.48
			mh_ring.rings = 20
			mh_ring.ring_segments = 6
			var ring_n := MeshInstance3D.new()
			ring_n.mesh = mh_ring
			ring_n.material_override = _material(Color("a468ff", 0.76), false)
			ring_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring_n.rotation = Vector3(0.45, 0.0, 0.25)
			orb_root.add_child(ring_n)
			var mh_light := OmniLight3D.new()
			mh_light.light_color = Color("38d4ff")
			mh_light.omni_range = 4.6
			mh_light.shadow_enabled = false
			mh_light.light_energy = 3.2
			orb_root.add_child(mh_light)
			add_child(orb_root)
			orb_root.global_position = pt + Vector3.UP * 0.95
			var tw_mh := orb_root.create_tween().set_parallel(true)
			tw_mh.tween_property(orb_root, "global_position:y", pt.y + 1.50, 0.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw_mh.tween_property(ring_n, "rotation:y", TAU * 1.4, 0.80)
			tw_mh.tween_property(mh_light, "light_energy", 0.0, 0.82)
			tw_mh.tween_property(orb_root, "scale", Vector3.ONE * 0.15, 0.24).set_delay(0.56)
			tw_mh.chain().tween_callback(orb_root.queue_free)
			var mh_mesh := SurfaceTool.new()
			mh_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in 4:
				var path := PackedVector3Array()
				for i in 21:
					var t := i / 20.0
					var ang := TAU * (float(j) / 4.0 + t * 1.05)
					path.append(Vector3(cos(ang) * 0.46, 0.45 + t * 1.20, sin(ang) * 0.46))
				_stroke(mh_mesh, path, 0.088, Color("20bfff") if j % 2 == 0 else Color("a468ff"))
			_trace(mh_mesh, pt, "mage_hand", 0.56, 0.72)
			ripple(pt, Color("20bfff"), 1.55, 0.68, false, 2.0)
			sparks(pt + Vector3.UP * 0.7, Color("7ce8ff"), 0.82, 10, true)
		"throw-object":
			var start_o := origin + Vector3.UP * 1.05
			var end_o := pt + Vector3.UP * 0.25
			var delta_o := end_o - start_o
			var dist_o := maxf(0.4, delta_o.length())
			var arc_o := clampf(dist_o * 0.20, 0.35, 1.15)
			var flight_o := clampf(dist_o / 14.0, 0.26, 0.48)
			var root_o := Node3D.new()
			root_o.name = "ThrownObjectArc"
			add_child(root_o)
			root_o.global_position = start_o
			var rock := SphereMesh.new()
			rock.radius = 0.14
			rock.height = 0.24
			rock.radial_segments = 7
			rock.rings = 4
			var rock_mi := MeshInstance3D.new()
			rock_mi.mesh = rock
			rock_mi.material_override = _material(Color("9e8e78"), true)
			rock_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root_o.add_child(rock_mi)
			var st_o := SurfaceTool.new()
			st_o.begin(Mesh.PRIMITIVE_TRIANGLES)
			var pts_o := PackedVector3Array()
			for i in 21:
				var t := float(i) / 20.0
				pts_o.append(delta_o * t + Vector3.UP * (4.0 * arc_o * t * (1.0 - t)))
			_stroke(st_o, pts_o, 0.085, Color("d8c49e"))
			var tr_o := MeshInstance3D.new()
			tr_o.mesh = st_o.commit()
			tr_o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var tr_mat := ShaderMaterial.new()
			tr_mat.shader = _get_stroke_shader()
			tr_mat.set_shader_parameter("tail", 0.55)
			tr_mat.set_shader_parameter("progress", 0.0)
			tr_o.material_override = tr_mat
			root_o.add_child(tr_o)
			var otw := root_o.create_tween().set_parallel(true)
			otw.tween_method(func(t: float):
				rock_mi.position = delta_o * t + Vector3.UP * (4.0 * arc_o * t * (1.0 - t))
				rock_mi.rotation = Vector3(t * TAU * 2.5, t * TAU * 1.4, 0.0)
			, 0.0, 1.0, flight_o)
			otw.tween_method(func(v: float): tr_mat.set_shader_parameter("progress", v), 0.0, 1.55, flight_o * 1.35)
			var hit_o := root_o.create_tween()
			hit_o.tween_interval(flight_o)
			hit_o.tween_callback(func():
				rock_mi.hide()
				ripple(pt, Color("d2b88a"), 1.25, 0.45, false, 1.0)
				sparks(pt + Vector3.UP * 0.25, Color("e0c69a"), 0.80, 9, false)
			)
			hit_o.tween_interval(maxf(0.12, flight_o * 0.40))
			hit_o.tween_callback(root_o.queue_free)
		"dip-weapon":
			var mesh_dip := SurfaceTool.new()
			mesh_dip.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in 3:
				var path := PackedVector3Array()
				for i in 23:
					var t := i / 22.0
					var ang := TAU * (t * 1.5 + float(j) / 3.0)
					path.append(Vector3(cos(ang) * 0.42, 0.22 + t * 1.38, sin(ang) * 0.42))
				_stroke(mesh_dip, path, 0.10, col)
			_trace(mesh_dip, origin, "dip", 0.48, 0.70)
			ripple(origin, col, 1.25, 0.52, false, 1.0)
			sparks(origin + Vector3.UP * 0.75, col, 0.85, 9, true)
		"search", "study":
			ripple(origin, Color("e6a818"), 4.6, 0.82, false, 2.0)
		"drink-potion":
			spell_impact({"id": "healing-word"}, origin, origin + Vector3.UP * 0.9, false)
		"stabilize", "short-rest":
			ripple(origin, Color("f0a828") if id == "short-rest" else Color("1cd985"), 2.1, 0.72, false, 2.0)
			sparks(origin + Vector3.UP * 0.3, Color("ffc242") if id == "short-rest" else Color("2ee89a"), 0.85, 9, true)
		"dash", "cunning-dash":
			ripple(origin, col, 1.35, 0.42, false, 2.0)
			sparks(origin + Vector3.UP * 0.25, col, 0.72, 7, false)
		"dodge", "disengage":
			ripple(origin, col, 1.25, 0.45, true, 1.0)
		"steady-aim":
			ripple(origin, Color("f5b220"), 1.30, 0.52, false, 2.0)
			flash(origin + Vector3.UP * 1.1, Color("ffd248"), 1.05, false, "ExploreAim")
		"arcane-recovery":
			var mesh_ar := SurfaceTool.new()
			mesh_ar.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in 4:
				var path := PackedVector3Array()
				for i in 29:
					var t := i / 28.0
					var ang := TAU * (float(j) / 4.0 + t * 1.25)
					var rad := lerpf(1.25, 0.32, t)
					path.append(Vector3(cos(ang) * rad, 0.12 + t * 1.75, sin(ang) * rad))
				_stroke(mesh_ar, path, 0.095, Color("3888ff") if j % 2 == 0 else Color("a85cff"))
			_trace(mesh_ar, origin, "arcane_recovery", 0.62, 0.72)
			_spawn_halo_and_light(origin + Vector3.UP * 1.35, Color("5c98ff"), 0.60, 0.78, 3.6)
			ripple(origin, Color("387eff"), 2.15, 0.72, true, 2.0)
			sparks(origin + Vector3.UP * 0.3, Color("84b8ff"), 0.88, 12, true)
		"pick-lock", "disarm-trap", "sleight-of-hand":
			sparks(origin + Vector3.UP * 0.7, Color("f5be32"), 0.62, 6, false)
		"shove", "grapple":
			slash(origin + Vector3.UP * 0.9, pt + Vector3.UP * 0.9, col, true, false, "blunt")
			sparks(pt + Vector3.UP * 0.6, Color("e6b86a"), 0.70, 7, false)
		"hide", "stealth":
			flash(origin + Vector3.UP * 0.7, Color("3a526b"), 1.45, false, "ExploreStealth")
		_:
			ripple(origin, col, 1.8, 0.55, false, 1.0)

func has_projectile(animation: String) -> bool:
	return profiles.projectiles.has(animation)

func flash(point: Vector3, color: Color, diameter: float, reduced: bool, cue_name: String) -> void:
	_ensure_soft()
	var glow := Sprite3D.new()
	glow.name = cue_name
	glow.texture = soft
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.pixel_size = diameter / float(soft.get_width())
	glow.modulate = Color(color, 0.36 if cue_name == "CombatImpact" else 0.85)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	glow.global_position = point
	var tween := glow.create_tween().set_parallel()
	if not reduced:
		tween.tween_property(glow, "scale", Vector3.ONE * 1.45, 0.34)
	tween.tween_property(glow, "modulate:a", 0.0, 0.18 if cue_name == "CombatImpact" else 0.38)
	tween.chain().tween_callback(glow.queue_free)

func area(action: Dictionary, body: Node3D, point: Vector3, reduced: bool) -> void:
	var action_id := str(action.get("id", ""))
	if action_id not in ["burning-hands", "harpy-song", "detect-magic"]:
		return
	var frame := body.get_parent() as Node3D
	var origin := frame.to_local(body.global_position)
	var local_point := frame.to_local(point)
	if action_id in ["harpy-song", "detect-magic"]:
		var r := 2.8 if action_id == "harpy-song" else 4.2
		ripple(body.global_position, color_for(action), r, 0.45 if reduced else 0.82, false, 2.0)
		return
	var footprint := Targeting.footprint(action, origin, local_point)
	if footprint.size() < 3:
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := 0.28
	var seg_count := footprint.size()
	for index in range(seg_count):
		var a := footprint[index]
		var b := footprint[(index + 1) % seg_count]
		var u0 := float(index) / float(maxi(1, seg_count))
		var u1 := float(index + 1) / float(maxi(1, seg_count))
		surface.set_uv(Vector2(0.0, (u0 + u1) * 0.5))
		surface.add_vertex(origin + Vector3.UP * height)
		surface.set_uv(Vector2(1.0, u0))
		surface.add_vertex(a + Vector3.UP * height)
		surface.set_uv(Vector2(1.0, u1))
		surface.add_vertex(b + Vector3.UP * height)
	var mat := ShaderMaterial.new()
	mat.shader = _get_fire_cone_shader()
	mat.set_shader_parameter("tint", Color("ff5c14"))
	mat.set_shader_parameter("progress", 0.0)
	var mesh := MeshInstance3D.new()
	mesh.name = "CombatArea_" + action_id
	mesh.mesh = surface.commit()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_transform = frame.global_transform
	var dur := 0.42 if reduced else 0.92
	var tween := mesh.create_tween()
	tween.tween_method(func(t): mat.set_shader_parameter("progress", t), 0.0, 1.0, dur)
	tween.tween_callback(mesh.queue_free)
	if not reduced:
		_spawn_burning_hands_flames(body, point, float(action.get("range", {}).get("normalMeters", 4.5)))

func _spawn_burning_hands_flames(body: Node3D, point: Vector3, range_m: float) -> void:
	_ensure_soft()
	var fwd := point - body.global_position
	fwd.y = 0.0
	fwd = Vector3.FORWARD if fwd.length_squared() < 0.01 else fwd.normalized()
	var side_v := fwd.cross(Vector3.UP).normalized()
	var cone_len := clampf(range_m, 2.8, 4.5)
	var hand_origin := body.global_position + fwd * 0.34 + Vector3.UP * 0.88

	var root_fx := Node3D.new()
	root_fx.name = "BurningHandsVolumetric"
	add_child(root_fx)

	# 1. Dynamic warm fire OmniLight3D sweeping along the blast
	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color("ff6e1c")
	fire_light.omni_range = 6.5
	fire_light.omni_attenuation = 1.25
	fire_light.shadow_enabled = false
	fire_light.light_energy = 0.0
	root_fx.add_child(fire_light)
	fire_light.global_position = hand_origin + fwd * 0.6 + Vector3.UP * 0.45
	var ltw := fire_light.create_tween().set_parallel(true)
	ltw.tween_property(fire_light, "global_position", hand_origin + fwd * (cone_len * 0.58) + Vector3.UP * 0.65, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ltw.tween_method(func(t: float):
		var env := sin(clampf(t, 0.0, 1.0) * PI)
		fire_light.light_energy = env * (4.4 + 0.8 * sin(t * 28.0))
	, 0.0, 1.0, 0.86)

	# 2. 16 staggered volumetric billowing FBM flame plumes fanning out from the caster's hands
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var rows := [
		{"dist": 0.42, "count": 2, "spread": 0.16, "delay": 0.00, "size": Vector2(0.88, 1.05), "dur": 0.62, "travel": 0.65},
		{"dist": 1.15, "count": 4, "spread": 0.34, "delay": 0.04, "size": Vector2(1.12, 1.38), "dur": 0.68, "travel": 0.85},
		{"dist": 2.05, "count": 5, "spread": 0.44, "delay": 0.09, "size": Vector2(1.32, 1.62), "dur": 0.72, "travel": 0.95},
		{"dist": 3.05, "count": 5, "spread": 0.48, "delay": 0.14, "size": Vector2(1.42, 1.72), "dur": 0.72, "travel": 0.88},
	]
	var plume_idx := 0
	for row in rows:
		var cnt: int = row.count
		for k in cnt:
			plume_idx += 1
			var frac := 0.0 if cnt <= 1 else (float(k) / float(cnt - 1) - 0.5) * 2.0
			var ang: float = frac * float(row.spread)
			var dir_p := (fwd * cos(ang) + side_v * sin(ang)).normalized()
			var start_p := body.global_position + dir_p * float(row.dist) + Vector3.UP * (0.42 + float(row.size.y) * 0.28)
			var end_p := start_p + dir_p * float(row.travel) + Vector3.UP * (0.34 + 0.12 * float(plume_idx % 3))

			var cam_ref := get_viewport().get_camera_3d()
			var screen_lean := dir_p.dot(cam_ref.global_basis.x) * 0.55 if cam_ref else 0.0
			var mat_f := ShaderMaterial.new()
			mat_f.shader = _get_flame_billboard_shader()
			mat_f.set_shader_parameter("life", 0.0)
			mat_f.set_shader_parameter("seed", float(plume_idx) * 1.37)
			mat_f.set_shader_parameter("speed", 5.2 + float(plume_idx % 4) * 0.65)
			mat_f.set_shader_parameter("lean", screen_lean)

			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = mat_f
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			root_fx.add_child(mi)
			mi.global_position = start_p
			var sz: Vector2 = row.size
			mi.scale = Vector3(sz.x * 0.42, sz.y * 0.35, 1.0)

			var delay_s: float = float(row.delay) + float(k % 2) * 0.018
			var dur_s: float = float(row.dur)
			var tw := mi.create_tween()
			if delay_s > 0.001:
				tw.tween_interval(delay_s)
			tw.tween_callback(mi.show)
			tw.chain().set_parallel(true)
			tw.tween_property(mi, "global_position", end_p, dur_s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(mi, "scale", Vector3(sz.x * 1.15, sz.y * 1.18, 1.0), dur_s * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(v: float): mat_f.set_shader_parameter("life", v), 0.0, 1.0, dur_s)

	# 3. 7 warm dark-charcoal smoke wisps rising from the outer crest for midday contrast
	for s in 7:
		var s_frac := (float(s) / 6.0 - 0.5) * 2.0
		var s_ang := s_frac * 0.46
		var s_dir := (fwd * cos(s_ang) + side_v * sin(s_ang)).normalized()
		var puff := Sprite3D.new()
		puff.texture = soft
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.pixel_size = (1.35 + float(s % 3) * 0.25) / float(soft.get_width())
		puff.modulate = Color(0.16, 0.10, 0.08, 0.0)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_fx.add_child(puff)
		var p_start := body.global_position + s_dir * (1.8 + float(s % 3) * 0.85) + Vector3.UP * 0.72
		puff.global_position = p_start
		var stw := puff.create_tween()
		stw.tween_interval(0.16 + float(s % 3) * 0.05)
		stw.chain().set_parallel(true)
		stw.tween_property(puff, "global_position", p_start + s_dir * 0.65 + Vector3.UP * 1.25, 0.76).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		stw.tween_property(puff, "scale", Vector3.ONE * 1.65, 0.76)
		stw.tween_method(func(v: float):
			puff.modulate.a = sin(clampf(v, 0.0, 1.0) * PI) * 0.46
		, 0.0, 1.0, 0.76)

	# 4. Bright ignition flash right at Mike's hands + 18 blazing embers across the cone
	flash(hand_origin, Color("ff9d2e"), 1.65, false, "BurningHandsCore")
	sparks(body.global_position + fwd * (cone_len * 0.42) + Vector3.UP * 0.65, Color("ff8c20"), 1.08, 12, true)
	sparks(body.global_position + fwd * (cone_len * 0.72) + Vector3.UP * 0.55, Color("ff5c14"), 0.92, 8, true)

	var cleanup := root_fx.create_tween()
	cleanup.tween_interval(1.08)
	cleanup.tween_callback(root_fx.queue_free)
