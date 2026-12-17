class_name CarVisual
extends Node3D
## 车子的外观：车身、锅炉、烟囱、司机、轮子，以及装上的装置（看得见的零件）。
## 用简单几何体拼成，之后可以换成 Blender 模型。

var body: Node3D
var wheels: Array = []
var steam: CPUParticles3D
var smoke: CPUParticles3D
var flame: CPUParticles3D
var burst: CPUParticles3D
var whistle: CPUParticles3D


func setup(device_ids: Array) -> void:
	scale = Vector3.ONE * 0.8
	body = Node3D.new()
	add_child(body)
	_mesh_box(Vector3(1.9, 0.6, 3.2), Pal.PLAYER, Vector3(0, 0.85, 0))          # 车身
	_mesh_box(Vector3(2.0, 0.12, 3.3), Pal.BRASS, Vector3(0, 0.6, 0))           # 黄铜饰边
	_mesh_box(Vector3(1.5, 0.5, 0.9), Pal.WOOD, Vector3(0, 1.4, -0.6))          # 座位
	var boiler := _mesh_cyl(0.55, 0.55, 1.4, Pal.BRASS, Vector3(0, 1.75, 0.75), 0.35)
	boiler.name = "Boiler"
	_mesh_cyl(0.6, 0.6, 0.12, Pal.COPPER, Vector3(0, 1.3, 0.75), 0.4)           # 锅炉箍
	_mesh_cyl(0.6, 0.6, 0.12, Pal.COPPER, Vector3(0, 2.2, 0.75), 0.4)
	_mesh_cyl(0.16, 0.2, 1.1, Pal.IRON, Vector3(0, 2.95, 0.75), 0.6)            # 烟囱
	_mesh_cyl(0.28, 0.16, 0.25, Pal.IRON, Vector3(0, 3.55, 0.75), 0.6)
	# 司机：头 + 高礼帽 + 护目镜
	_mesh_sphere(0.33, Color("e7c3a0"), Vector3(0, 2.0, -0.55))
	_mesh_cyl(0.42, 0.42, 0.06, Pal.IRON, Vector3(0, 2.28, -0.55), 0.3)
	_mesh_cyl(0.26, 0.26, 0.5, Pal.IRON, Vector3(0, 2.55, -0.55), 0.3)
	_mesh_box(Vector3(0.5, 0.12, 0.1), Pal.BRASS, Vector3(0, 2.05, -0.86))
	# 车头灯
	_mesh_cyl(0.18, 0.18, 0.15, Pal.BRASS, Vector3(-0.6, 1.0, -1.65), 0.3).rotation.x = PI * 0.5
	_mesh_cyl(0.18, 0.18, 0.15, Pal.BRASS, Vector3(0.6, 1.0, -1.65), 0.3).rotation.x = PI * 0.5

	for p in [Vector3(-1.05, 0.55, -1.05), Vector3(1.05, 0.55, -1.05), Vector3(-1.05, 0.55, 1.1), Vector3(1.05, 0.55, 1.1)]:
		var w := Node3D.new()
		w.position = p
		body.add_child(w)
		var tire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.55
		cm.height = 0.38
		tire.mesh = cm
		tire.material_override = Pal.mat(Pal.WOOD)
		tire.rotation.z = PI * 0.5
		w.add_child(tire)
		var spoke := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.9, 0.12)
		spoke.mesh = bm
		spoke.material_override = Pal.mat(Pal.BRASS, 0.4, 0.6)
		w.add_child(spoke)
		wheels.append(w)

	for id in device_ids:
		_add_device_mesh(id)

	steam = _particles(Pal.STEAM, Vector3(0, 3.7, 0.75), 0.55)
	smoke = _particles(Color(0.25, 0.23, 0.22, 0.6), Vector3(0.3, 1.9, 0.9), 0.3)
	smoke.emitting = false
	flame = _particles(Color("ff9a3c"), Vector3(0, 1.0, 2.2), 0.45)
	flame.emitting = false
	flame.direction = Vector3(0, 0, 1)
	flame.initial_velocity_min = 6.0
	flame.initial_velocity_max = 9.0
	flame.gravity = Vector3.ZERO
	whistle = _particles(Color.WHITE, Vector3(0.45, 2.6, 0.4), 0.7)
	whistle.emitting = false
	whistle.amount = 40
	whistle.direction = Vector3(1, 1, 0)
	whistle.initial_velocity_min = 5.0
	whistle.initial_velocity_max = 8.0
	_mesh_cyl(0.1, 0.14, 0.5, Pal.BRASS, Vector3(0.45, 2.3, 0.4), 0.3)   # 汽笛
	burst = _particles(Color("e0742c"), Vector3(0, 2.0, 0.6), 0.6)
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 60
	burst.spread = 180.0
	burst.initial_velocity_min = 5.0
	burst.initial_velocity_max = 10.0


func _add_device_mesh(id: String) -> void:
	match id:
		"rocket":
			var r := _mesh_cyl(0.3, 0.3, 1.4, Pal.DANGER, Vector3(0, 1.1, 1.9), 0.5)
			r.rotation.x = PI * 0.5
			var nozzle := _mesh_cyl(0.22, 0.36, 0.35, Pal.IRON, Vector3(0, 1.1, 2.7), 0.5)
			nozzle.rotation.x = PI * 0.5
			for side in [-1.0, 1.0]:
				_mesh_box(Vector3(0.05, 0.5, 0.5), Pal.BRASS, Vector3(0.3 * side, 1.3, 2.3))
		"spring":
			for x in [-0.6, 0.6]:
				for i in 4:
					var t := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.inner_radius = 0.18
					tm.outer_radius = 0.26
					t.mesh = tm
					t.material_override = Pal.mat(Color("9aa3a8"), 0.3, 0.8)
					t.position = Vector3(x, 0.3 + i * 0.1, 0.0)
					body.add_child(t)
			_mesh_box(Vector3(1.8, 0.08, 0.6), Pal.IRON, Vector3(0, 0.25, 0))
		"ram":
			var w := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(2.0, 0.9, 0.7)
			w.mesh = pm
			w.material_override = Pal.mat(Color("6d6a66"), 0.4, 0.8)
			w.rotation = Vector3(-PI * 0.5, 0, 0)
			w.position = Vector3(0, 0.8, -1.95)
			body.add_child(w)
			for x in [-0.7, 0.0, 0.7]:
				_mesh_sphere(0.08, Pal.BRASS, Vector3(x, 0.8, -1.75))


func _mesh_box(size: Vector3, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Pal.mat(c)
	mi.position = pos
	body.add_child(mi)
	return mi


func _mesh_cyl(top: float, bottom: float, h: float, c: Color, pos: Vector3, rough: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	mi.mesh = cm
	mi.material_override = Pal.mat(c, rough, 0.5 if c == Pal.BRASS or c == Pal.COPPER else 0.0)
	mi.position = pos
	body.add_child(mi)
	return mi


func _mesh_sphere(r: float, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = Pal.mat(c)
	mi.position = pos
	body.add_child(mi)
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


## 每帧更新外观
func sync(sim: CarSim, track: Track) -> void:
	position = track.world_pos(sim.s, sim.lat, sim.y)
	var pitch := atan(sim.prev_slope) if sim.grounded else clampf(atan(sim.vy / maxf(absf(sim.speed), 1.0)) * 0.6, -0.5, 0.5)
	basis = Basis(Vector3.UP, -sim.heading()) * Basis(Vector3.RIGHT, pitch)
	# 转向时车身微微侧倾
	body.rotation.z = lerpf(body.rotation.z, -sim.steer_visual * 0.08 * minf(1.0, absf(sim.speed) / 10.0), 0.2)
	for i in wheels.size():
		var w: Node3D = wheels[i]
		w.rotation.x = -sim.wheel_spin
		if i < 2:
			w.rotation.y = -sim.steer_visual * 0.35
	steam.amount = 24
	steam.speed_scale = 0.5 + sim.pressure / 80.0
	steam.emitting = sim.pressure > 5.0
	smoke.emitting = sim.any_damaged()
	flame.emitting = sim.boost > 0.0
	whistle.emitting = sim.whistling


func explode() -> void:
	burst.restart()
	burst.emitting = true
