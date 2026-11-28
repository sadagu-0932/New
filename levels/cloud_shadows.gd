class_name CloudShadows
extends Node2D
## 구름 그림자: 큰 구름 그림자가 바람 따라 천천히 땅 위를 지나간다 (화면 표시 전용, 게임 로직과 무관).
## 화면을 덮는 네모 하나를 셰이더로 칠한다. 셰이더는 세상 좌표(게임 픽셀 단위로 끊음)로 잡음을 읽고
## 가장자리는 4x4 바이어 점묘로 흐리게 → 창 해상도로 그려도 도트처럼 보인다. 수치는 data/world_art.tres

const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float period = 2048.0;
uniform vec2 wind = vec2(5.0, 1.5);
uniform float threshold = 0.56;
uniform float softness = 0.1;
uniform float strength = 0.16;
uniform vec3 tint : source_color = vec3(0.1, 0.12, 0.2);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	// 게임 픽셀 단위로 끊는다 (구름도 한 픽셀씩 움직인다)
	vec2 px = floor(world_pos);
	vec2 drift = floor(TIME * wind);
	float n = texture(noise_tex, (px - drift) / period).r;
	float a = clamp((n - threshold) / softness, 0.0, 1.0);
	float on = step(bayer4(px), a);
	COLOR = vec4(tint, strength * on);
}
"""

## 잡음 무늬 크기 (픽셀) · 무늬가 되풀이되는 세상 거리
const NOISE_SIZE := 256
const PERIOD := 2048.0

var art: WorldArtData
var _material: ShaderMaterial
## 덮는 네모 크기 (화면 크기가 바뀌면 다시 그린다)
var _size: Vector2 = Vector2.ZERO


func _init(data: WorldArtData) -> void:
	name = "Clouds"
	art = data
	z_index = data.cloud_z
	z_as_relative = false


func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 4242
	# 무늬 크기: 구름 하나 ≈ cloud_scale px (무늬 한 장 = PERIOD px)
	noise.frequency = PERIOD / maxf(art.cloud_scale, 1.0) / NOISE_SIZE
	noise.fractal_octaves = 3
	var image := noise.get_seamless_image(NOISE_SIZE, NOISE_SIZE)
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter(&"noise_tex", ImageTexture.create_from_image(image))
	_material.set_shader_parameter(&"period", PERIOD)
	_material.set_shader_parameter(&"wind", art.cloud_wind)
	_material.set_shader_parameter(&"threshold", art.cloud_threshold)
	_material.set_shader_parameter(&"softness", art.cloud_softness)
	_material.set_shader_parameter(&"strength", art.cloud_alpha)
	_material.set_shader_parameter(&"tint", Vector3(art.cloud_color.r, art.cloud_color.g, art.cloud_color.b))
	material = _material


func _process(_delta: float) -> void:
	# 화면을 덮는 네모를 카메라 따라 옮긴다 (무늬는 세상 좌표라 땅에 붙어 있다)
	var vp := get_viewport()
	if vp == null:
		return
	var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	global_position = view.position.floor() - Vector2(8, 8)
	var size := view.size.ceil() + Vector2(16, 16)
	if size != _size:
		_size = size
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, _size), Color.WHITE)
