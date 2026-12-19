class_name Telescope
extends Control
## 望远镜子画面：圆形黄铜框，平常看其他选手；有精彩动作时切成“新闻片”回放（棕褐色 + 胶片颗粒）。

const SHADER := """
shader_type canvas_item;
uniform float sepia = 0.0;
void fragment() {
	vec2 d = UV - vec2(0.5);
	if (length(d) > 0.5) { discard; }
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 s = vec3(l * 1.07, l * 0.88, l * 0.66);
	float n = fract(sin(dot(floor(UV * 180.0) + floor(TIME * 24.0), vec2(12.9898, 78.233))) * 43758.5453);
	s += (n - 0.5) * 0.14;
	float vig = smoothstep(0.52, 0.25, length(d));
	s *= mix(0.55, 1.0, vig);
	if (fract(UV.x * 3.7 + floor(TIME * 7.0) * 0.37) < 0.006) { s *= 0.6; }
	COLOR = vec4(mix(c, s, sepia), 1.0);
}
"""

var font: Font
var viewport: SubViewport
var camera: Camera3D
var container: SubViewportContainer
var label := ""
var replay := false


func setup(world_from: Viewport, diameter: int) -> void:
	container = SubViewportContainer.new()
	container.stretch = true
	container.position = Vector2(10, 10)
	container.size = Vector2(diameter, diameter)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	container.material = mat
	add_child(container)
	viewport = SubViewport.new()
	viewport.size = Vector2i(diameter, diameter)
	viewport.world_3d = world_from.find_world_3d()
	container.add_child(viewport)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.cull_mask = 1
	viewport.add_child(camera)


func set_replay(on: bool) -> void:
	replay = on
	(container.material as ShaderMaterial).set_shader_parameter("sepia", 1.0 if on else 0.0)
	camera.cull_mask = 3 if on else 1


func look(from: Vector3, at: Vector3) -> void:
	camera.position = from
	camera.look_at(at, Vector3.UP)


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var d := container.size.x if container else 200.0
	var c := Vector2(10 + d * 0.5, 10 + d * 0.5)
	draw_arc(c, d * 0.5 + 4, 0, TAU, 64, Pal.BRASS, 10.0)
	draw_arc(c, d * 0.5 + 9, 0, TAU, 64, Pal.INK_SOFT, 2.0)
	# 刻度
	for i in 24:
		var a := TAU * i / 24.0
		var v := Vector2(cos(a), sin(a))
		draw_line(c + v * (d * 0.5 + 1), c + v * (d * 0.5 + 7), Color("7a5a26"), 2.0)
	if font:
		var lw := 210.0
		var lr := Rect2(c.x - lw * 0.5, 10 + d - 8, lw, 30)
		draw_rect(lr, Pal.DANGER if replay else Pal.INK_SOFT)
		draw_rect(lr, Pal.BRASS, false, 2.0)
		draw_string(font, lr.position + Vector2(0, 21), label, HORIZONTAL_ALIGNMENT_CENTER, lw, 16, Pal.PARCHMENT)
