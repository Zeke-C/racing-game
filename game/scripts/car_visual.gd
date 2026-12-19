class_name CarVisual
extends Node3D
## 车子的外观。每个部分（车身、锅炉、司机、轮子、装置）都会先找 assets/models/ 里的模型，
## 找不到就用简单几何体代替。装置损坏时会从车上掉下来。

## 默认安装点（车子本地坐标，车头朝 -Z）。车身模型里如果有 mount_xxx 空物件，会用模型里的位置。
const DEFAULT_MOUNTS := {
	"boiler": Vector3(0, 1.05, 0.75),
	"driver": Vector3(0, 1.67, -0.55),
	"wheel_fl": Vector3(-1.05, 0.55, -1.05),
	"wheel_fr": Vector3(1.05, 0.55, -1.05),
	"wheel_rl": Vector3(-1.05, 0.55, 1.1),
	"wheel_rr": Vector3(1.05, 0.55, 1.1),
	"rocket": Vector3(0, 1.1, 2.2),
	"ram": Vector3(0, 0.8, -1.95),
	"spring": Vector3(0, 0.35, 0),
	"whistle": Vector3(0.45, 2.3, 0.4),
	"big_rocket": Vector3(0, 1.75, 2.0),
	"glider": Vector3(0, 1.3, 0.3),
	"firework": Vector3(-0.85, 1.35, 1.1),
	"coal_feeder": Vector3(0.75, 1.4, 0.95),
	"water_cooler": Vector3(-0.75, 1.4, 0.4),
	"repair_kit": Vector3(0.62, 1.3, -1.25),
}
const WHEEL_KEYS := ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]

var body: Node3D
var wheels: Array = []
var mounts := {}
var device_nodes := {}          # 装置 id → Node3D
var dropped := {}
var steam: CPUParticles3D
var smoke: CPUParticles3D
var flame: CPUParticles3D
var burst: CPUParticles3D
var whistle: CPUParticles3D
var sparks: CPUParticles3D


var body_color := Pal.PLAYER
var number := 2


var fixed := {}     # 固定槽零件 id：{"boiler": "boiler_big", ...}


func setup(device_ids: Array, color: Color = Pal.PLAYER, num: int = 2, fixed_ids: Dictionary = {}) -> void:
	fixed = fixed_ids
	body_color = color
	number = num
	scale = Vector3.ONE * 0.8
	body = Node3D.new()
	add_child(body)
	mounts = DEFAULT_MOUNTS.duplicate()

	# 车身
	var body_model := ModelLibrary.instance("body")
	if body_model:
		body.add_child(body_model)
		var found := ModelLibrary.find_mounts(body_model)
		for k in found:
			mounts[k] = body.to_local((found[k] as Node3D).global_position)
	else:
		_placeholder_body()

	# 锅炉（含烟囱）
	var steam_pos := Vector3(0, 3.7, 0.75)
	var boiler := ModelLibrary.instance("boiler")
	if boiler:
		boiler.position = mounts["boiler"]
		body.add_child(boiler)
		steam_pos = mounts["boiler"] + Vector3(0, ModelLibrary.size_of(boiler).end.y + 0.1, 0)
	else:
		_placeholder_boiler()

	# 司机
	var driver := ModelLibrary.instance("driver")
	if driver:
		driver.position = mounts["driver"]
		body.add_child(driver)
	else:
		_placeholder_driver()

	# 轮子：外层节点负责转向，里层负责滚动
	for key in WHEEL_KEYS:
		var steer := Node3D.new()
		steer.position = mounts[key]
		body.add_child(steer)
		var spin := Node3D.new()
		steer.add_child(spin)
		var w := ModelLibrary.instance("wheel")
		if w:
			if String(key).ends_with("l"):
				w.rotation.y = PI   # 左边的轮子翻面，让轮毂朝外
			spin.add_child(w)
		else:
			_placeholder_wheel(spin)
		wheels.append(spin)

	# 装置
	for id in device_ids:
		var holder := Node3D.new()
		holder.position = mounts.get(id, Vector3.ZERO)
		body.add_child(holder)
		var m := ModelLibrary.instance(id)
		if m:
			holder.add_child(m)
		else:
			_placeholder_device(id, holder)
		device_nodes[id] = holder

	# 号码牌（车尾，像赛车选手）
	var plate := _mesh_cyl(0.36, 0.36, 0.06, Color("f4e7c2"), Vector3(0, 1.0, 1.63), 0.6)
	plate.rotation.x = PI * 0.5
	var lbl := Label3D.new()
	lbl.text = str(number)
	lbl.font_size = 96
	lbl.pixel_size = 0.005
	lbl.modulate = Pal.INK
	lbl.outline_size = 0
	lbl.position = Vector3(0, 1.0, 1.67)
	lbl.double_sided = false
	body.add_child(lbl)
	# 汽笛
	if not body_model:
		_mesh_cyl(0.1, 0.14, 0.5, Pal.BRASS, mounts["whistle"], 0.3)

	# 粒子
	steam = _particles(Pal.STEAM, steam_pos, 0.55)
	smoke = _particles(Color(0.25, 0.23, 0.22, 0.6), mounts["boiler"] + Vector3(0.3, 0.9, 0.15), 0.3)
	smoke.emitting = false
	flame = _particles(Color("ff9a3c"), mounts["rocket"] + Vector3(0, 0, 0.9), 0.45)
	flame.emitting = false
	flame.direction = Vector3(0, 0, 1)
	flame.initial_velocity_min = 6.0
	flame.initial_velocity_max = 9.0
	flame.gravity = Vector3.ZERO
	whistle = _particles(Color.WHITE, mounts["whistle"] + Vector3(0, 0.3, 0), 0.7)
	whistle.emitting = false
	whistle.amount = 40
	whistle.direction = Vector3(1, 1, 0)
	whistle.initial_velocity_min = 5.0
	whistle.initial_velocity_max = 8.0
	sparks = _particles(Color("ffd23f"), mounts["firework"] + Vector3(0, 0.4, 0), 0.25)
	sparks.emitting = false
	sparks.amount = 60
	sparks.spread = 50.0
	sparks.initial_velocity_min = 6.0
	sparks.initial_velocity_max = 11.0
	sparks.gravity = Vector3(0, -6, 0)
	sparks.color_ramp = null
	sparks.color = Color("ffb030")
	burst = _particles(Color("e0742c"), mounts["boiler"] + Vector3(0, 1.0, 0), 0.6)
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 60
	burst.spread = 180.0
	burst.initial_velocity_min = 5.0
	burst.initial_velocity_max = 10.0


# ===================================================================== 方块代替品
func _placeholder_body() -> void:
	_mesh_box(Vector3(1.9, 0.6, 3.2), body_color, Vector3(0, 0.85, 0))          # 车身
	var trim := Pal.BRASS
	match fixed.get("chassis", ""):
		"chassis_iron": trim = Color("55524e")
		"chassis_alu": trim = Color("c8ccd0")
	_mesh_box(Vector3(2.0, 0.12, 3.3), trim, Vector3(0, 0.6, 0))                # 底盘饰边（颜色代表底盘种类）
	_mesh_box(Vector3(1.5, 0.5, 0.9), Pal.WOOD, Vector3(0, 1.4, -0.6))          # 座位
	_mesh_cyl(0.18, 0.18, 0.15, Pal.BRASS, Vector3(-0.6, 1.0, -1.65), 0.3).rotation.x = PI * 0.5
	_mesh_cyl(0.18, 0.18, 0.15, Pal.BRASS, Vector3(0.6, 1.0, -1.65), 0.3).rotation.x = PI * 0.5


func _placeholder_boiler() -> void:
	var b: Vector3 = mounts["boiler"]
	var kind: String = fixed.get("boiler", "")
	var r := 0.68 if kind == "boiler_big" else 0.55
	var shell := Color("b8733a") if kind == "boiler_high" else Pal.BRASS
	_mesh_cyl(r, r, 1.4, shell, b + Vector3(0, 0.7, 0), 0.35)
	if kind == "boiler_high":
		_mesh_cyl(r + 0.04, r + 0.04, 0.14, Pal.DANGER, b + Vector3(0, 0.7, 0), 0.4)
	_mesh_cyl(0.6, 0.6, 0.12, Pal.COPPER, b + Vector3(0, 0.25, 0), 0.4)
	_mesh_cyl(0.6, 0.6, 0.12, Pal.COPPER, b + Vector3(0, 1.15, 0), 0.4)
	_mesh_cyl(0.16, 0.2, 1.1, Pal.IRON, b + Vector3(0, 1.9, 0), 0.6)
	_mesh_cyl(0.28, 0.16, 0.25, Pal.IRON, b + Vector3(0, 2.5, 0), 0.6)


func _placeholder_driver() -> void:
	var d: Vector3 = mounts["driver"]
	_mesh_sphere(0.33, Color("e7c3a0"), d + Vector3(0, 0.33, 0))
	_mesh_cyl(0.42, 0.42, 0.06, Pal.IRON, d + Vector3(0, 0.61, 0), 0.3)
	_mesh_cyl(0.26, 0.26, 0.5, Pal.IRON, d + Vector3(0, 0.88, 0), 0.3)
	_mesh_box(Vector3(0.5, 0.12, 0.1), Pal.BRASS, d + Vector3(0, 0.38, -0.31))


func _placeholder_wheel(parent: Node3D) -> void:
	var kind: String = fixed.get("wheels", "")
	var tire := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.75 if kind == "wheels_bigfoot" else 0.55
	cm.bottom_radius = cm.top_radius
	cm.height = 0.6 if kind in ["wheels_wide", "wheels_bigfoot"] else 0.38
	tire.mesh = cm
	tire.material_override = Pal.mat(Color("2a2522") if kind in ["wheels_wide", "wheels_bigfoot"] else Pal.WOOD)
	tire.rotation.z = PI * 0.5
	parent.add_child(tire)
	var spoke := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.9, 0.12)
	spoke.mesh = bm
	spoke.material_override = Pal.mat(Pal.BRASS, 0.4, 0.6)
	parent.add_child(spoke)


func _placeholder_device(id: String, holder: Node3D) -> void:
	match id:
		"rocket":
			var r := _mesh_cyl(0.3, 0.3, 1.4, Pal.DANGER, Vector3.ZERO, 0.5, holder)
			r.rotation.x = PI * 0.5
			var nozzle := _mesh_cyl(0.22, 0.36, 0.35, Pal.IRON, Vector3(0, 0, 0.8), 0.5, holder)
			nozzle.rotation.x = PI * 0.5
			for side in [-1.0, 1.0]:
				_mesh_box(Vector3(0.05, 0.5, 0.5), Pal.BRASS, Vector3(0.3 * side, 0.2, 0.4), holder)
		"spring":
			for x in [-0.6, 0.6]:
				for i in 4:
					var t := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.inner_radius = 0.18
					tm.outer_radius = 0.26
					t.mesh = tm
					t.material_override = Pal.mat(Color("9aa3a8"), 0.3, 0.8)
					t.position = Vector3(x, -0.05 + i * 0.1, 0.0)
					holder.add_child(t)
			_mesh_box(Vector3(1.8, 0.08, 0.6), Pal.IRON, Vector3(0, -0.1, 0), holder)
		"big_rocket":
			for x in [-0.32, 0.32]:
				var br := _mesh_cyl(0.26, 0.26, 1.6, Color("6b2a22"), Vector3(x, 0, 0), 0.5, holder)
				br.rotation.x = PI * 0.5
				var bn := _mesh_cyl(0.2, 0.32, 0.3, Pal.IRON, Vector3(x, 0, 0.9), 0.5, holder)
				bn.rotation.x = PI * 0.5
			_mesh_box(Vector3(1.0, 0.08, 0.5), Pal.BRASS, Vector3(0, 0.25, 0), holder)
		"glider":
			for side in [-1.0, 1.0]:
				var wing := _mesh_box(Vector3(1.6, 0.06, 1.2), Color("e9dcb8"), Vector3(side * 1.65, 0.0, 0), holder)
				wing.rotation.z = side * 0.15
				_mesh_box(Vector3(1.6, 0.1, 0.08), Pal.WOOD, Vector3(side * 1.65, 0.05, -0.6), holder)
		"firework":
			for i in 3:
				var tube := _mesh_cyl(0.08, 0.08, 0.6, [Pal.DANGER, Pal.BRASS, Pal.BLUEPRINT][i], Vector3(0, 0.1, -0.15 + i * 0.15), 0.5, holder)
				tube.rotation.x = -0.4
		"coal_feeder":
			_mesh_box(Vector3(0.5, 0.45, 0.5), Pal.IRON, Vector3.ZERO, holder)
			_mesh_box(Vector3(0.4, 0.1, 0.4), Color("1a1614"), Vector3(0, 0.25, 0), holder)
		"water_cooler":
			_mesh_cyl(0.22, 0.22, 0.6, Color("4a7a9a"), Vector3.ZERO, 0.4, holder)
			_mesh_cyl(0.05, 0.05, 0.3, Pal.BRASS, Vector3(0, 0.4, 0), 0.4, holder)
		"repair_kit":
			_mesh_box(Vector3(0.5, 0.25, 0.3), Pal.DANGER, Vector3.ZERO, holder)
			_mesh_box(Vector3(0.3, 0.06, 0.06), Pal.IRON, Vector3(0, 0.17, 0), holder)
		"ram":
			var w := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(2.0, 0.9, 0.7)
			w.mesh = pm
			w.material_override = Pal.mat(Color("6d6a66"), 0.4, 0.8)
			w.rotation = Vector3(-PI * 0.5, 0, 0)
			holder.add_child(w)
			for x in [-0.7, 0.0, 0.7]:
				_mesh_sphere(0.08, Pal.BRASS, Vector3(x, 0.0, 0.2), holder)


func _mesh_box(size: Vector3, c: Color, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Pal.mat(c)
	mi.position = pos
	(parent if parent else body).add_child(mi)
	return mi


func _mesh_cyl(top: float, bottom: float, h: float, c: Color, pos: Vector3, rough: float, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	mi.mesh = cm
	mi.material_override = Pal.mat(c, rough, 0.5 if c == Pal.BRASS or c == Pal.COPPER else 0.0)
	mi.position = pos
	(parent if parent else body).add_child(mi)
	return mi


func _mesh_sphere(r: float, c: Color, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = Pal.mat(c)
	mi.position = pos
	(parent if parent else body).add_child(mi)
	return mi


func _particles(c: Color, pos: Vector3, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = size * 0.5
	sm.height = size
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	sm.material = m
	p.mesh = sm
	p.position = pos
	p.amount = 24
	p.lifetime = 1.2
	p.direction = Vector3(0, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(c, 0.9))
	grad.set_color(1, Color(c, 0.0))
	p.color_ramp = grad
	p.local_coords = false
	body.add_child(p)
	return p


# ===================================================================== 每帧
func sync(sim: CarSim, track: Track) -> void:
	position = track.world_pos(sim.s, sim.lat, sim.y)
	var pitch := atan(sim.prev_slope) if sim.grounded else clampf(atan(sim.vy / maxf(absf(sim.speed), 1.0)) * 0.6, -0.5, 0.5)
	basis = Basis(Vector3.UP, -sim.heading()) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3.ONE * 0.8)
	# 左右移动时车身微微侧倾
	body.rotation.z = lerpf(body.rotation.z, -sim.steer_visual * 0.08 * minf(1.0, absf(sim.speed) / 10.0), 0.2)
	for i in wheels.size():
		var spin: Node3D = wheels[i]
		spin.rotation.x = -sim.wheel_spin
		if i < 2:
			(spin.get_parent() as Node3D).rotation.y = -sim.steer_visual * 0.35
	steam.speed_scale = 0.5 + sim.pressure / 80.0
	steam.emitting = sim.pressure > 5.0
	smoke.emitting = sim.any_damaged()
	var rocket_ok := (device_nodes.has("rocket") and not dropped.has("rocket")) or (device_nodes.has("big_rocket") and not dropped.has("big_rocket"))
	flame.emitting = sim.boost > 0.0 and rocket_ok
	sparks.emitting = sim.firework_t > 0.0
	if device_nodes.has("glider") and not dropped.has("glider"):
		var g: Node3D = device_nodes["glider"]
		g.scale.x = lerpf(g.scale.x, 1.5 if sim.gliding else 1.0, 0.2)
	whistle.emitting = sim.whistling
	# 坏掉的装置从车上掉下来
	for d in sim.devices:
		var id: String = d["id"]
		if d["dur"] <= 0 and device_nodes.has(id) and not dropped.has(id):
			dropped[id] = true
			_drop(device_nodes[id], track.height_at(sim.s))


func _drop(node: Node3D, ground_y: float) -> void:
	var gt := node.global_transform
	node.get_parent().remove_child(node)
	get_parent().add_child(node)
	node.global_transform = gt
	var tw := node.create_tween().set_parallel()
	tw.tween_property(node, "global_position:y", ground_y + 0.3, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "rotation:z", node.rotation.z + randf_range(-2.0, 2.0), 0.6)
	tw.tween_property(node, "rotation:x", node.rotation.x + randf_range(-1.0, 1.0), 0.6)


## 设定渲染层（回放用的车放在第 2 层，主镜头看不到）
func set_layer(mask: int) -> void:
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VisualInstance3D:
			(n as VisualInstance3D).layers = mask
		stack.append_array(n.get_children())


func explode() -> void:
	burst.restart()
	burst.emitting = true
