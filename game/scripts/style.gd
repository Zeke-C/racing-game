class_name Style
extends RefCounted
## 画面风格（还在挑风格时用来比较）。按 F2 切换，或命令行 -- --style=N。

const NAMES := ["暖色玩具", "卡通描边", "复古版画", "明亮平涂", "黄昏电影"]


static func apply(style: int, root: Node3D) -> void:
	if style == 0:
		return
	var env: Environment = null
	var sun: DirectionalLight3D = null
	for ch in root.get_children():
		if ch is WorldEnvironment:
			env = (ch as WorldEnvironment).environment
		elif ch is DirectionalLight3D:
			sun = ch
	match style:
		1:  # 卡通描边
			_walk(root, func(m: StandardMaterial3D): _toon(m); _outline(m, Color("2a1a10"), 0.035))
			env.fog_density = 0.0008
			env.ambient_light_energy = 0.55
			sun.light_energy = 0.8
		2:  # 复古版画：棕褐单色 + 粗墨线
			_walk(root, func(m: StandardMaterial3D):
				_toon(m)
				m.albedo_color = _sepia(m.albedo_color)
				if m.vertex_color_use_as_albedo:
					m.vertex_color_use_as_albedo = false
					m.albedo_color = Color("c8b088")
				_outline(m, Color("2b1b0e"), 0.05))
			env.background_color = Color("efe2c4")
			env.fog_light_color = Color("efe2c4")
			env.fog_density = 0.004
			env.ambient_light_color = Color("fff4dc")
			env.ambient_light_energy = 0.6
			sun.light_color = Color("fff0d0")
		3:  # 明亮平涂：高饱和、天空蓝、几乎没有雾
			_walk(root, func(m: StandardMaterial3D):
				_toon(m)
				m.albedo_color = _saturate(m.albedo_color, 1.5)
				if m.vertex_color_use_as_albedo:
					m.vertex_color_use_as_albedo = false
					m.albedo_color = Color("c99c72")
				_outline(m, Color("1d2a3a"), 0.02))
			env.background_color = Color("8fd3ff")
			env.fog_enabled = false
			env.ambient_light_color = Color("ffffff")
			env.ambient_light_energy = 0.7
			sun.light_color = Color.WHITE
			sun.light_energy = 0.7
		4:  # 黄昏电影：低角度橘色阳光、紫色环境光、长影子
			env.background_color = Color("f0a368")
			env.fog_light_color = Color("e98d5a")
			env.fog_density = 0.005
			env.ambient_light_color = Color("7a6aa8")
			env.ambient_light_energy = 0.45
			sun.light_color = Color("ffa45c")
			sun.light_energy = 1.25
			sun.rotation_degrees = Vector3(-14, -60, 0)


static func _walk(node: Node, f: Callable) -> void:
	var stack := [node]
	var seen := {}
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and not (n is CPUParticles3D):
			var m = (n as MeshInstance3D).material_override
			if m is StandardMaterial3D and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not seen.has(m):
				seen[m] = true
				f.call(m)
		for ch in n.get_children():
			stack.append(ch)


static func _toon(m: StandardMaterial3D) -> void:
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.metallic = 0.0
	m.roughness = 1.0


static func _outline(m: StandardMaterial3D, c: Color, width: float) -> void:
	var o := StandardMaterial3D.new()
	o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	o.albedo_color = c
	o.cull_mode = BaseMaterial3D.CULL_FRONT
	o.grow = true
	o.grow_amount = width
	m.next_pass = o


static func _sepia(c: Color) -> Color:
	var l := c.get_luminance()
	return Color("3b2a1a").lerp(Color("eadbb8"), clampf(l * 1.05, 0.0, 1.0))


static func _saturate(c: Color, k: float) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * k, 0.0, 1.0), clampf(c.v * 1.1, 0.0, 1.0), c.a)
