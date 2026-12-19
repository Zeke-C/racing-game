class_name Crowd
extends Node3D
## 观众：看台上的人群 + 人行道上零星的路人。用 MultiMesh 画，几千人也不卡。
## 观众会跟着“观众热度”跳动；你在附近腾空、擦边、爆缸时，附近的人会特别激动。

const COAT_COLORS := ["2b2420", "3b2a1a", "2f4f6f", "6b2a22", "4a3a52", "5a4a3a", "7a6a4a", "1f3a2f"]
const DRESS_COLORS := ["a8322a", "c9a24a", "e9dcb8", "6b3f6b", "4f8a3c", "b5683f", "d9c9a3"]
const SKIN := ["e7c3a0", "d9a87e", "b8865c", "f0d2b4"]

var body_mm: MultiMesh
var head_mm: MultiMesh
var hat_mm: MultiMesh
var base: Array = []       # 每个人：[Transform3D, s, phase, 有没有帽子]
var bursts: Array = []     # [[s, 强度], ...]
var _t := 0.0


func build(track: Track, info: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1888
	var half := track.width * 0.5
	var spots: Array = []   # [s, lat, y]
	# 看台：观众区两旁，3 层
	for z in track.stand_zones:
		var s: float = z["from"]
		while s < z["to"]:
			for side in [-1.0, 1.0]:
				for tier in 3:
					if rng.randf() < 0.12:
						continue
					var lat: float = (half + 3.4 + tier * 1.3) * side
					var y := track.height_at(s) + 0.25 + 0.45 + tier * 0.6
					spots.append([s + rng.randf_range(-0.3, 0.3), lat + rng.randf_range(-0.15, 0.15), y])
			s += 0.95
	# 人行道上的路人（观众区以外，稀稀落落）
	var s2 := 20.0
	while s2 < track.length - 10.0:
		var in_stand := false
		for z in track.stand_zones:
			if s2 >= z["from"] and s2 < z["to"]:
				in_stand = true
		if not in_stand and rng.randf() < 0.55:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			spots.append([s2, (half + rng.randf_range(1.0, 2.2)) * side, track.height_at(s2) + 0.25])
		s2 += rng.randf_range(2.5, 6.0)

	body_mm = _make_mm(_capsule(0.28, 1.05), spots.size())
	head_mm = _make_mm(_sphere(0.2), spots.size())
	hat_mm = _make_mm(_cylinder(0.15, 0.32), spots.size())
	for i in spots.size():
		var sp: Array = spots[i]
		var pos := track.world_pos(sp[0], sp[1], sp[2])
		var x := Transform3D(Basis(), pos)
		var man := rng.randf() < 0.5
		base.append([x, sp[0], rng.randf() * TAU, man])
		body_mm.set_instance_color(i, Color(COAT_COLORS[rng.randi() % COAT_COLORS.size()] if man else DRESS_COLORS[rng.randi() % DRESS_COLORS.size()]))
		head_mm.set_instance_color(i, Color(SKIN[rng.randi() % SKIN.size()]))
		hat_mm.set_instance_color(i, Color("1d1612") if rng.randf() < 0.8 else Color("6b4a2b"))
		_place(i, 0.0)
	for mm in [body_mm, head_mm, hat_mm]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


func _make_mm(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	return mm


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	return m


func _capsule(r: float, h: float) -> Mesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 2
	c.material = _material()
	return c


func _sphere(r: float) -> Mesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	s.material = _material()
	return s


func _cylinder(r: float, h: float) -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.material = _material()
	return c


func _place(i: int, lift: float) -> void:
	var b: Array = base[i]
	var x: Transform3D = b[0]
	var up := Vector3(0, lift, 0)
	body_mm.set_instance_transform(i, Transform3D(Basis(), x.origin + Vector3(0, 0.55, 0) + up))
	head_mm.set_instance_transform(i, Transform3D(Basis(), x.origin + Vector3(0, 1.25, 0) + up))
	if b[3]:
		hat_mm.set_instance_transform(i, Transform3D(Basis(), x.origin + Vector3(0, 1.55, 0) + up))
	else:
		hat_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), x.origin))


## 你在某处做了精彩动作 → 那附近的观众特别激动
func burst(s: float, amount: float) -> void:
	bursts.append([s, amount])


## 每帧更新：只动车子附近 70 米内的人（远处的人看不清，不用动）
func update(dt: float, car_s: float, excite: float) -> void:
	_t += dt
	for b in bursts:
		b[1] = maxf(0.0, b[1] - dt * 0.6)
	bursts = bursts.filter(func(b): return b[1] > 0.01)
	for i in base.size():
		var bs: float = base[i][1]
		if absf(bs - car_s) > 70.0:
			continue
		var local := 0.0
		for b in bursts:
			if absf(bs - b[0]) < 30.0:
				local = maxf(local, b[1])
		var amp := 0.03 + 0.35 * excite + 0.6 * local
		var speed := 7.0 + 5.0 * local
		_place(i, absf(sin(_t * speed + base[i][2])) * amp)
