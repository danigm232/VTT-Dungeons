extends MeshInstance3D

## Retiro-only contrast around the current native sprite. The body and its
## shadows still use Sprite3D; this mesh only draws pixels outside the body.
const QUAD_PADDING := 1.4
const CONTOUR_CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D frame_texture : filter_linear_mipmap, repeat_disable;
uniform vec4 atlas_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 canvas_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 flip_uv = vec2(0.0);
uniform bool fixed_y = true;
uniform float padding = 1.4;
uniform float figure_opacity = 1.0;

void vertex() {
	if (fixed_y) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 camera_axis = INV_VIEW_MATRIX[2].xyz;
		vec3 side = cross(up, camera_axis);
		vec3 right = length(side) > 0.001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
		vec3 front = normalize(cross(right, up));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
			vec4(front, 0.0), MODEL_MATRIX[3]);
	}
}

float frame_alpha(vec2 uv, vec2 dx, vec2 dy) {
	vec2 frame_uv = (mix(uv, 1.0 - uv, flip_uv) - canvas_rect.xy) / canvas_rect.zw;
	vec2 inside = step(vec2(0.0), frame_uv) * step(frame_uv, vec2(1.0));
	vec2 half_texel = 0.5 / vec2(textureSize(frame_texture, 0)) / atlas_rect.zw;
	vec2 source_uv = atlas_rect.xy + clamp(frame_uv, half_texel, 1.0 - half_texel) * atlas_rect.zw;
	vec2 uv_scale = (1.0 - 2.0 * flip_uv) * atlas_rect.zw / canvas_rect.zw;
	return textureGrad(frame_texture, source_uv, dx * uv_scale, dy * uv_scale).a * inside.x * inside.y;
}

float reach(vec2 uv, vec2 dx, vec2 dy, float radius) {
	vec2 tangent = dx * radius;
	vec2 upright = dy * radius;
	float horizontal = max(frame_alpha(uv + tangent, dx, dy), frame_alpha(uv - tangent, dx, dy));
	float vertical = max(frame_alpha(uv + upright, dx, dy), frame_alpha(uv - upright, dx, dy));
	return max(horizontal, vertical);
}

void fragment() {
	vec2 uv = (UV - 0.5) * padding + 0.5;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float height_px = 1.0 / max(length(vec2(dx.y, dy.y)), 0.001);
	float outside = 1.0 - smoothstep(0.22, 0.50, frame_alpha(uv, dx, dy));
	if (outside <= 0.001) {
		discard;
	}
	float inner = smoothstep(0.22, 0.54, reach(uv, dx, dy, 0.79));
	float outer = smoothstep(0.18, 0.49, reach(uv, dx, dy, 1.15));
	float dark = 0.79 * inner;
	float light = 0.35 * max(0.0, outer - inner);
	float weight = dark + light;
	if (weight < 0.01) {
		discard;
	}
	ALBEDO = (vec3(0.020, 0.017, 0.015) * dark + vec3(0.25, 0.21, 0.17) * light) / weight;
	ALPHA = weight * outside * mix(1.0, 0.42, smoothstep(18.0, 42.0, height_px)) * figure_opacity;
}
"""

static var _shader: Shader
static var _quad: QuadMesh

var _sprite: Sprite3D
var _material: ShaderMaterial
var _texture: Texture2D
var _flip := Vector2(-1, -1)
var _billboard := -1
var _opacity := -1.0

func _ready() -> void:
	name = "KoboldContour"
	_sprite = get_parent() as Sprite3D
	if not _shader:
		_shader = Shader.new()
		_shader.code = CONTOUR_CODE
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * QUAD_PADDING
	mesh = _quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = _shader
	material_override = _material
	_sync_sprite()

func _process(_delta: float) -> void:
	_sync_sprite()

func _sync_sprite() -> void:
	var texture := _sprite.texture
	if not texture or not _sprite.is_visible_in_tree() or _sprite.modulate.a <= 0.0:
		hide()
		return
	show()
	var canvas_size := Vector2(texture.get_size())
	if texture != _texture:
		_update_frame(texture, canvas_size)
	var world_size := canvas_size * _sprite.pixel_size
	if scale.x != world_size.x or scale.y != world_size.y:
		scale = Vector3(world_size.x, world_size.y, 1.0)
	var flip := Vector2(float(_sprite.flip_h), float(_sprite.flip_v))
	if flip != _flip:
		_flip = flip
		_material.set_shader_parameter("flip_uv", flip)
	if _billboard != _sprite.billboard:
		_billboard = _sprite.billboard
		_material.set_shader_parameter("fixed_y", _billboard == BaseMaterial3D.BILLBOARD_FIXED_Y)
	if _opacity != _sprite.modulate.a:
		_opacity = _sprite.modulate.a
		_material.set_shader_parameter("figure_opacity", _opacity)

func _update_frame(texture: Texture2D, canvas_size: Vector2) -> void:
	_texture = texture
	var source := texture
	var atlas_rect := Vector4(0.0, 0.0, 1.0, 1.0)
	var canvas_rect := atlas_rect
	if texture is AtlasTexture and texture.atlas:
		source = texture.atlas
		var source_size := Vector2(source.get_size())
		var region: Rect2 = texture.region
		if region.has_area():
			atlas_rect = Vector4(region.position.x / source_size.x, region.position.y / source_size.y,
				region.size.x / source_size.x, region.size.y / source_size.y)
			canvas_rect = Vector4(texture.margin.position.x / canvas_size.x, texture.margin.position.y / canvas_size.y,
				region.size.x / canvas_size.x, region.size.y / canvas_size.y)
	_material.set_shader_parameter("frame_texture", source)
	_material.set_shader_parameter("atlas_rect", atlas_rect)
	_material.set_shader_parameter("canvas_rect", canvas_rect)
