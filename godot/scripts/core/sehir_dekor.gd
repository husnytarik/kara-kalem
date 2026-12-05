extends Node3D
# Sokak donanımı: lamba direkleri ve ağaçlar (data/sokak_ag.json, tools/sehir_uret2.py üretir).
# MultiMesh kullanır, yani yüzlerce nesne tek çizim çağrısıdır.

var harita: Node3D

const Yukleme := preload("res://scripts/ui/yukleme.gd")
const Olcu := preload("res://scripts/core/yol_olcu.gd")

func _ready() -> void:
	var f := FileAccess.open("res://data/sokak_ag.json", FileAccess.READ)
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	for k in ["lamba", "agac"]:
		d[k] = (d.get(k, []) as Array).filter(func(p): return Vector2(p[0], p[1]).distance_to(Vector2(74.0, 46.0)) > 19.0)
	_yol_oku()
	d["lamba"] = _kenara(d["lamba"], 0.55)
	d["agac"] = _kenara(d["agac"], 1.45)
	_su_kur()
	Yukleme.nefes()
	for g in d.get("iskele", []):
		Yukleme.nefes()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var der: float = g["d"]
		if is_equal_approx(g["renk"][2], 0.32):   # yol köprüsü: genişleyen cadde ve kaldırım sığsın
			der += Olcu.EK + Olcu.KALDIRIM * 2.0 - 0.8
		bm.size = Vector3(g["w"], 1.0, der)
		mi.mesh = bm
		var mt := StandardMaterial3D.new()
		var c: Array = g["renk"]
		mt.albedo_color = Color(c[0], c[1], c[2])
		mt.roughness = 0.9
		mi.material_override = mt
		mi.position = Vector3(g["x"], g["y"] - 0.5, g["z"])
		mi.add_to_group("iskele")
		add_child(mi)
	var direk := CylinderMesh.new()
	direk.top_radius = 0.12
	direk.bottom_radius = 0.18
	direk.height = 5.0
	_az_ucgen(direk, 6)
	_coklu(direk, d.get("lamba", []), 2.5, Color(0.12, 0.12, 0.13), false, false)
	var kafa := SphereMesh.new()
	kafa.radius = 0.28
	kafa.height = 0.56
	_az_ucgen(kafa, 8, 4)
	_coklu(kafa, d.get("lamba", []), 5.2, Color(1.0, 0.85, 0.5), true, false)
	Yukleme.nefes()
	_isik_havuzlari(d.get("lamba", []))
	Yukleme.nefes()
	var govde := CylinderMesh.new()
	govde.top_radius = 0.22
	govde.bottom_radius = 0.3
	govde.height = 2.6
	_az_ucgen(govde, 6)
	_coklu(govde, d.get("agac", []), 1.3, Color(0.28, 0.2, 0.14), false)
	var tepe := SphereMesh.new()
	tepe.radius = 1.6
	tepe.height = 3.0
	_az_ucgen(tepe, 10, 6)
	_coklu(tepe, d.get("agac", []), 3.7, Color(0.2, 0.38, 0.18), false)

# Gece lamba altında sıcak ışık havuzu + lamba başında hale (additive, MultiMesh). Parlaklık sokak.gd _atmosfer'den meta ile ayarlanır.
func _isik_havuzlari(noktalar: Array) -> void:
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gr.colors = PackedColorArray([Color(1, 0.8, 0.45, 1), Color(1, 0.65, 0.3, 0.25), Color(1, 0.6, 0.25, 0.0)])
	var tx := GradientTexture2D.new()
	tx.gradient = gr
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 128
	tx.height = 128
	var havuz := PlaneMesh.new()
	havuz.size = Vector2(16, 16)
	var hale := QuadMesh.new()
	hale.size = Vector2(3.2, 3.2)
	var mats: Array = []
	for tur in 2:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tx
		m.albedo_color = Color(1, 1, 1, 0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tur == 1:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.no_depth_test = false
		mats.append(m)
		var mesh: Mesh = havuz if tur == 0 else hale
		mesh.surface_set_material(0, m)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = noktalar.size()
		for k in noktalar.size():
			var x: float = noktalar[k][0]
			var z: float = noktalar[k][1]
			var y: float = harita.yuk(x, z, false) + (0.25 if tur == 0 else 5.2)
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	harita.set_meta("lamba_mat", mats)

var _yol_hash := {}   # 16 m hücre -> Array[[eksen noktası, yarım asfalt]]

func _yol_oku() -> void:
	var f := FileAccess.open("res://data/yol_ag.json", FileAccess.READ)
	if f == null:
		return
	for y in JSON.parse_string(f.get_as_text()):
		var h := Olcu.asfalt(float(y["w"])) * 0.5
		for q in y["pts"]:
			var m := Vector2(q[0], q[1])
			var k := Vector2i(floori(m.x / 16.0), floori(m.y / 16.0))
			if not _yol_hash.has(k):
				_yol_hash[k] = []
			_yol_hash[k].append([m, h])

# Direk ve ağaçları genişleyen asfaltın dışına, kaldırıma iter; kavşak içinde kalanı atar.
func _kenara(noktalar: Array, pay: float) -> Array:
	var out: Array = []
	for q in noktalar:
		var m := Vector2(q[0], q[1])
		var temiz := false
		for tur in 3:
			var en := 0.0
			var itme := Vector2.ZERO
			var k := Vector2i(floori(m.x / 16.0), floori(m.y / 16.0))
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for e in _yol_hash.get(k + Vector2i(dx, dz), []):
						var fark: Vector2 = m - (e[0] as Vector2)
						var eksik: float = float(e[1]) + pay - fark.length()
						if eksik > en and fark.length() > 0.05:
							en = eksik
							itme = fark.normalized() * eksik
			if en < 0.15:
				temiz = true
				break
			m += itme
		if temiz and m.distance_to(Vector2(q[0], q[1])) < 4.0:
			out.append([m.x, m.y])
	return out

# Binlerce kopya çizilir: varsayılan küre (4000+ üçgen) ekran kartını boşuna yorar.
func _az_ucgen(m: PrimitiveMesh, dilim: int, halka: int = 0) -> void:
	m.set("radial_segments", dilim)
	m.set("rings", halka)

func _coklu(mesh: Mesh, noktalar: Array, yuk: float, renk: Color, isik: bool, golge: bool = true) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = renk
	m.roughness = 0.9
	if isik:
		m.emission_enabled = true
		m.emission = renk
		m.emission_energy_multiplier = 1.4
	mesh.surface_set_material(0, m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = noktalar.size()
	for k in noktalar.size():
		var x: float = noktalar[k][0]
		var z: float = noktalar[k][1]
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(x, harita.yuk(x, z, false) + yuk, z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if not golge:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# Göl ve nehir: tek büyük saydam su düzlemi (arazi suyun altında çukur kalır).
func _su_kur() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1336.0, 1188.0)
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.10, 0.27, 0.38, 0.88)
	mt.roughness = 0.12
	mt.metallic = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mt
	mi.position = Vector3(0, 0, 78)
	add_child(mi)
