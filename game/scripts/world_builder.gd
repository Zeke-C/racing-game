class_name WorldBuilder
extends RefCounted
## 根据 Track 生成 3D 场景：路面、路肩、房子、钟楼、观众、木箱、起终点拱门。

const BUILDING_COLORS := ["a34a32", "c98d4a", "e2d3ad", "7d8f86", "8a5a3c", "b5683f"]


static func build(root: Node3D, track: Track, info: Dictionary) -> Dictionary:
	var crate_nodes: Array = []
	var crowd_nodes: Array = []
	_build_environment(root)
	_build_road(root, track)
	_build_buildings(root, track, info)
	crowd_nodes = _build_crowds(root, track)
	crate_nodes = _build_crates(root, track)
	_build_gate(root, track, info["start_s"] + 4.0, "起点", Color("2f4f6f"))
	_build_gate(root, track, info["finish_s"], "终点", Pal.DANGER)
	_build_tower(root, track, info["tower_s"])
	return {"crates": crate_nodes, "crowds": crowd_nodes}


static func _build_environment(root: Node3D) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("e8d9b5")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1d6")
	e.ambient_light_energy = 0.35
	e.fog_enabled = true
	e.fog_light_color = Color("e8d9b5")
	e.fog_density = 0.0015
	env.environment = e
	root.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe6bf")
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-55, -35, 0)
	root.add_child(sun)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	ground.mesh = pm
	ground.position = Vector3(0, -1.0, 0)
	ground.material_override = Pal.mat(Color("8c9a5b"))
	root.add_child(ground)


static func _surface_color(track: Track, s: float, lat_i: int) -> Color:
	match track.surface_at(s):
		"cobble":
			return Color("8a8178") if (int(s) + lat_i) % 2 == 0 else Color("766d64")
		"bridge":
			return Color("a39886")
		_:
			return Color("a8865c") if int(s / 4.0) % 2 == 0 else Color("a07f56")


static func _build_road(root: Node3D, track: Track) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := track.width * 0.5
	var lanes := 4
	var s := 0.0
	while s < track.length - 1.0:
		var s2 := s + 1.0
		var y1 := track.height_at(s) + 0.02
		var y2 := track.height_at(s2) + 0.02
		for i in lanes:
			var l1 := -half + track.width * i / lanes
			var l2 := -half + track.width * (i + 1) / lanes
			var c := _surface_color(track, s, i)
			_quad(st, track.world_pos(s, l1, y1), track.world_pos(s, l2, y1),
				track.world_pos(s2, l2, y2), track.world_pos(s2, l1, y2), c)
		# 车道虚线
		if int(s) % 4 < 2:
			for i in range(1, lanes):
				var lx := -half + track.width * i / lanes
				_quad(st, track.world_pos(s, lx - 0.08, y1 + 0.01), track.world_pos(s, lx + 0.08, y1 + 0.01),
					track.world_pos(s2, lx + 0.08, y2 + 0.01), track.world_pos(s2, lx - 0.08, y2 + 0.01), Color("efe4c6"))
		# 人行道 + 路肩斜坡
		for side in [-1.0, 1.0]:
			var a: float = half * side
			var b: float = (half + 2.5) * side
			var walk := Color("c2b28c")
			_quad_sided(st, track.world_pos(s, a, y1 + 0.25), track.world_pos(s, b, y1 + 0.25),
				track.world_pos(s2, b, y2 + 0.25), track.world_pos(s2, a, y2 + 0.25), walk, side)
			# 路缘
			_quad_sided(st, track.world_pos(s, a, y1), track.world_pos(s, a, y1 + 0.25),
				track.world_pos(s2, a, y2 + 0.25), track.world_pos(s2, a, y2), Color("8f7d5c"), -side)
			# 外侧往下的斜坡（路基）
			var c2: float = (half + 7.0) * side
			_quad_sided(st, track.world_pos(s, b, y1 + 0.25), track.world_pos(s, c2, -1.0),
				track.world_pos(s2, c2, -1.0), track.world_pos(s2, b, y2 + 0.25), Color("7f8c52"), side)
		s = s2
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	root.add_child(mi)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	# a,b 在 s 处（左→右），c,d 在 s+1 处（右→左）。朝上的顺时针（Godot 正面）
	for v in [a, d, c, a, c, b]:
		st.set_color(col)
		st.add_vertex(v)


static func _quad_sided(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, side: float) -> void:
	if side > 0.0:
		_quad(st, a, b, c, d, col)
	else:
		_quad(st, b, a, d, c, col)


static func _place(node: Node3D, track: Track, s: float, lat: float, y: float) -> void:
	node.position = track.world_pos(s, lat, y)
	node.rotation.y = -track.heading_at(s)


static func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Pal.mat(c)
	return mi


static func _build_buildings(root: Node3D, track: Track, info: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1902
	var half := track.width * 0.5
	for side in [-1.0, 1.0]:
		var s := 4.0
		while s < track.length - 4.0:
			var w := rng.randf_range(7.0, 10.0)
			var skip := false
			# 桥上、钟楼旁、弯道内侧不放房子
			if s > 580.0 and s < 630.0:
				skip = true
			if side > 0.0 and absf(s - info["tower_s"]) < 12.0:
				skip = true
			if track.in_crowd_zone(s):
				skip = true   # 观众区放观众，不放房子
			if not skip and absf(track.heading_at(s + w) - track.heading_at(s)) < 0.25:
				var hgt := rng.randf_range(6.0, 13.0)
				var depth := 8.0
				var lat: float = (half + 3.0 + depth * 0.5) * side
				var y := track.height_at(s + w * 0.5) - 1.0
				var col := Color(BUILDING_COLORS[rng.randi() % BUILDING_COLORS.size()])
				var b := _box(Vector3(depth, hgt, w - 0.6), col)
				var holder := Node3D.new()
				_place(holder, track, s + w * 0.5, lat, y)
				root.add_child(holder)
				b.position = Vector3(0, hgt * 0.5, 0)
				holder.add_child(b)
				# 屋顶
				var roof := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(depth + 0.8, 2.6, w - 0.2)
				roof.mesh = pm
				roof.material_override = Pal.mat(Color("5a3b2a") if rng.randf() < 0.6 else Color("4a5560"))
				roof.position = Vector3(0, hgt + 1.3, 0)
				holder.add_child(roof)
				# 窗户（朝路的一面）
				var face: float = -side * depth * 0.5 - side * 0.02
				var rows := int(hgt / 3.2)
				for r in rows:
					for k in int(w / 3.0):
						var win := _box(Vector3(0.05, 1.2, 0.9), Color("3a4a55"))
						win.position = Vector3(face, 2.2 + r * 3.0, -w * 0.5 + 1.5 + k * 3.0)
						holder.add_child(win)
				# 烟囱
				if rng.randf() < 0.5:
					var ch := _box(Vector3(0.8, 2.0, 0.8), Color("6b3a2a"))
					ch.position = Vector3(rng.randf_range(-2, 2), hgt + 2.0, rng.randf_range(-w * 0.3, w * 0.3))
					holder.add_child(ch)
			s += w


static func _build_crowds(root: Node3D, track: Track) -> Array:
	var nodes: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var half := track.width * 0.5
	var colors := [Color("b8342a"), Color("2f4f6f"), Color("d9a521"), Color("4f8a3c"), Color("e9dcb8"), Color("6b3f6b")]
	for z in track.crowd_zones:
		var s: float = z["from"]
		while s < z["to"]:
			for side in [-1.0, 1.0]:
				# 围栏
				var fence := _box(Vector3(0.15, 0.9, 2.0), Pal.WOOD)
				_place(fence, track, s, (half + 2.3) * side, track.height_at(s) + 0.7)
				root.add_child(fence)
				for row in 2:
					if rng.randf() < 0.25:
						continue
					var p := MeshInstance3D.new()
					var cm := CapsuleMesh.new()
					cm.radius = 0.32
					cm.height = 1.5
					p.mesh = cm
					p.material_override = Pal.mat(colors[rng.randi() % colors.size()])
					var base_y := track.height_at(s) + 0.25 + 0.75 + row * 0.5
					_place(p, track, s + rng.randf_range(-0.6, 0.6), (half + 3.2 + row * 1.2) * side, base_y)
					p.set_meta("base_y", base_y)
					p.set_meta("phase", rng.randf() * TAU)
					root.add_child(p)
					nodes.append(p)
			s += 2.0
		# 彩旗
		for side in [-1.0, 1.0]:
			var flag := _box(Vector3(0.1, 1.2, 1.6), Pal.BRASS)
			_place(flag, track, z["from"], (half + 2.3) * side, track.height_at(z["from"]) + 2.0)
			root.add_child(flag)
	return nodes


static func _build_crates(root: Node3D, track: Track) -> Array:
	var nodes: Array = []
	for o in track.obstacles:
		var holder := Node3D.new()
		_place(holder, track, o["s"], o["lat"], track.height_at(o["s"]))
		var c := _box(Vector3(1.4, 1.4, 1.4), Color("9a6b3c"))
		c.position.y = 0.72
		c.rotation.y = randf_range(-0.3, 0.3)
		holder.add_child(c)
		var band := _box(Vector3(1.45, 0.18, 1.45), Color("5a3b22"))
		band.position.y = 0.72
		c.add_child(band)
		band.position = Vector3.ZERO
		root.add_child(holder)
		nodes.append(holder)
	return nodes


static func _build_gate(root: Node3D, track: Track, s: float, _label: String, col: Color) -> void:
	var holder := Node3D.new()
	_place(holder, track, s, 0.0, track.height_at(s))
	root.add_child(holder)
	var half := track.width * 0.5 + 1.0
	for side in [-1.0, 1.0]:
		var post := _box(Vector3(1.0, 7.0, 1.0), Pal.WOOD)
		post.position = Vector3(half * side, 3.5, 0)
		holder.add_child(post)
	var banner := _box(Vector3(half * 2.0 + 1.0, 1.4, 0.3), col)
	banner.position = Vector3(0, 6.6, 0)
	holder.add_child(banner)
	var stripe := _box(Vector3(half * 2.0 + 1.2, 0.25, 0.35), Pal.BRASS)
	stripe.position = Vector3(0, 5.8, 0)
	holder.add_child(stripe)
	# 地上的格子线
	for i in 8:
		var sq := _box(Vector3(track.width / 8.0, 0.03, 0.8), Color.WHITE if i % 2 == 0 else Color.BLACK)
		sq.position = Vector3(-track.width * 0.5 + track.width / 16.0 + i * track.width / 8.0, 0.04, 0)
		holder.add_child(sq)


static func _build_tower(root: Node3D, track: Track, s: float) -> void:
	var holder := Node3D.new()
	var lat := track.width * 0.5 + 6.5
	_place(holder, track, s, lat, track.height_at(s) - 1.0)
	root.add_child(holder)
	var body := _box(Vector3(6, 22, 6), Color("b5683f"))
	body.position.y = 11
	holder.add_child(body)
	var top := _box(Vector3(7, 5, 7), Color("e2d3ad"))
	top.position.y = 24.5
	holder.add_child(top)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(7.6, 5, 7.6)
	roof.mesh = pm
	roof.material_override = Pal.mat(Color("4a5560"))
	roof.position.y = 29.5
	holder.add_child(roof)
	var clock := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 2.2
	cy.bottom_radius = 2.2
	cy.height = 0.3
	clock.mesh = cy
	clock.material_override = Pal.mat(Color("f4ecd6"))
	clock.rotation.z = PI * 0.5
	clock.position = Vector3(-3.6, 24.5, 0)
	holder.add_child(clock)
	var hand := _box(Vector3(0.1, 1.8, 0.2), Pal.INK)
	hand.position = Vector3(-3.8, 25.2, 0)
	holder.add_child(hand)
