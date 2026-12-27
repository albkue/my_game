extends SceneTree
## Builds the prop scenes in scenes/props/ from code. Each prop is a few named parts (MeshInstance3D), one surface
## per material, so a part can be hidden (a burnt roof, a missing ladder). References: docs/art/props.md.
##   Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tools/build_props.gd

const AssetLoader := preload("res://scenes/systems/asset_loader.gd")
const OUT := "res://scenes/props"

## Khmer texts for the hanging signs: market, entrance, rice noodles, fresh fish, krama, sweets.
const SIGNS := {
	"sign_market": "ផ្សារ", "sign_entrance": "ច្រកចូល", "sign_noodles": "នំបញ្ចុក",
	"sign_fish": "ត្រីស្រស់", "sign_krama": "ក្រមា", "sign_sweets": "នំអន្សម",
}

## Props that ride on the water, and the seconds one slow rise and fall takes. Only the look moves.
const AFLOAT := {"raft_house_a": 5.2, "raft_house_b": 6.1, "raft_house_c": 5.7, "fish_cage": 4.3, "ducks": 3.1}

var _materials := {}
var _parts := {}  # part name -> {material name -> SurfaceTool}
var _part := ""
var _shift := 0.0  # moves each piece to another stretch of its texture


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT + "/materials")
	_make_materials()
	for prop: String in ["stilt_house", "lean_to", "canoe", "fish_trap", "ox_cart", "water_jars", "oil_lamp", "scaffold", "capstan", "relief_bay",
			"noodle_stall", "fish_stall", "sweets_stall", "krama_rack", "kite",
			"old_channel", "old_channel_broken", "root_spill", "root_arch", "root_tree",
			"pagoda_hall", "stupa", "rest_hall", "boat_landing", "offerings", "temple_banner", "channel_outlet",
			"raft_house_a", "raft_house_b", "raft_house_c", "fish_cage", "net_rack", "ducks"]:
		_parts = {}
		call("_" + prop)
		_save(prop)
	for sign: String in SIGNS:
		_parts = {}
		_sign()
		_save(sign, SIGNS[sign])
	quit()


# ---------------------------------------------------------------- materials

func _make_materials() -> void:
	for spec: Array in [
		["timber", "timber"], ["timber_dark", "timber_dark"], ["thatch", "thatch"], ["thatch_dark", "thatch_dark"],
		["weave", "bamboo"], ["sandstone", "sandstone"], ["krama_red", "krama_red"], ["krama_indigo", "krama_indigo"],
		["bark", "bark_pale"], ["moss", "moss"], ["sandstone_block", "sandstone_block"], ["laterite_block", "laterite_block"], ["silt", "canal_bed"], ["canopy", "moss"], ["roof_tile", "yellow_tile"], ["laterite", "laterite"],
	]:
		_keep(spec[0], AssetLoader.load_pbr_material("prop_" + spec[0], spec[1], Color(0.68, 0.63, 0.66) if spec[0] == "roof_tile" else Color.WHITE, 0.9, Vector3.ONE, 1.0, 0.0, false))
	for spec: Array in [
		["pole", Color(0.60, 0.50, 0.30), 0.80, 0.0], ["rope", Color(0.52, 0.43, 0.29), 0.95, 0.0],
		["glaze", Color(0.25, 0.16, 0.10), 0.38, 0.0], ["terracotta", Color(0.52, 0.31, 0.20), 0.88, 0.0],
		["bronze", Color(0.42, 0.31, 0.16), 0.45, 0.8], ["char", Color(0.14, 0.13, 0.12), 0.96, 0.0],
		["stone_trim", Color(0.60, 0.55, 0.46), 0.92, 0.0],
		["leaf", Color(0.27, 0.36, 0.16), 0.70, 0.0], ["herb", Color(0.38, 0.50, 0.20), 0.85, 0.0],
		["noodle", Color(0.88, 0.84, 0.74), 0.75, 0.0], ["gravy", Color(0.62, 0.55, 0.24), 0.45, 0.0],
		["fish", Color(0.46, 0.47, 0.43), 0.40, 0.0], ["prahok", Color(0.45, 0.35, 0.28), 0.60, 0.0],
		["palm_sugar", Color(0.60, 0.38, 0.17), 0.80, 0.0], ["custard", Color(0.80, 0.58, 0.24), 0.60, 0.0],
		["puddle", Color(0.13, 0.17, 0.14), 0.12, 0.0], ["fern", Color(0.24, 0.33, 0.14), 0.85, 0.0],
		["plaster", Color(0.63, 0.56, 0.43), 0.92, 0.0], ["gold", Color(0.70, 0.52, 0.20), 0.42, 0.7], ["saffron", Color(0.52, 0.31, 0.11), 0.92, 0.0],
		["lotus", Color(0.80, 0.52, 0.50), 0.70, 0.0], ["wax", Color(0.84, 0.76, 0.56), 0.60, 0.0],
		["door_teal", Color(0.20, 0.27, 0.25), 0.90, 0.0], ["door_ochre", Color(0.42, 0.29, 0.15), 0.90, 0.0], ["net", Color(0.36, 0.33, 0.27), 0.95, 0.0],
		["duck", Color(0.62, 0.55, 0.42), 0.85, 0.0], ["duck_dark", Color(0.24, 0.20, 0.15), 0.85, 0.0],
		["paper", Color(0.70, 0.60, 0.42), 0.90, 0.0], ["paper_ochre", Color(0.56, 0.32, 0.14), 0.90, 0.0],
	]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec[1]
		mat.roughness = spec[2]
		mat.metallic = spec[3]
		if str(spec[0]).begins_with("paper") or spec[0] in ["fern", "saffron"]:
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_keep(spec[0], mat)
	for cloth: String in ["krama_red", "krama_indigo"]:
		(_materials[cloth] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		_keep(cloth, _materials[cloth])
	var khmer := SystemFont.new()  # the same fonts as ui_theme.tres
	khmer.font_names = PackedStringArray(["Noto Sans Khmer", "Khmer UI", "Khmer Sangam MN", "Leelawadee UI"])
	khmer.font_weight = 600
	var sign_font := FontVariation.new()
	sign_font.fallbacks = [khmer]
	ResourceSaver.save(sign_font, OUT + "/materials/sign_font.tres")
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color(0.95, 0.62, 0.24)
	flame.emission_enabled = true
	flame.emission = Color(0.90, 0.48, 0.14)
	flame.emission_energy_multiplier = 1.4
	_keep("flame", flame)


func _keep(id: String, mat: Material) -> void:
	var path := "%s/materials/%s.tres" % [OUT, id]
	ResourceSaver.save(mat, path)
	mat.take_over_path(path)
	_materials[id] = mat


# ---------------------------------------------------------------- pieces

func _tool(mat: String) -> SurfaceTool:
	var part: Dictionary = _parts.get_or_add(_part, {})
	if not part.has(mat):
		part[mat] = SurfaceTool.new()
		part[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
	return part[mat]


## Adds a primitive. `along` is the way the grain runs and `down` the way the texture's rows run, both in the
## piece's own axes; one texture covers `metres`.
func _put(mat: String, mesh: PrimitiveMesh, at: Transform3D, along: Vector3, down: Vector3, metres := 2.0, around := 0.0) -> void:
	var st := _tool(mat)
	var arrays := mesh.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	_shift = fmod(_shift + 0.377, 1.0)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var n := normals[i]
		var u := along
		var v := down
		if absf(n.dot(v)) > 0.7:
			v = along.cross(down)
		elif absf(n.dot(u)) > 0.7:
			u = along.cross(down)
		var uv := Vector2(points[i].dot(u), points[i].dot(v))
		if around > 0.0 and absf(n.dot(along)) < 0.7:
			uv.y = uvs[i].x * around
		st.set_normal((at.basis * n).normalized())
		st.set_uv(uv / metres + Vector2(_shift, _shift * 0.618))
		st.add_vertex(at * points[i])


func _box(mat: String, size: Vector3, at: Vector3, rot := Vector3.ZERO, down := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var along := [Vector3.RIGHT, Vector3.UP, Vector3.BACK][size.max_axis_index()] as Vector3
	if down == Vector3.ZERO:
		down = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][3 - size.max_axis_index() - size.min_axis_index()] if size.max_axis_index() != size.min_axis_index() else Vector3.UP
		if down == along:
			down = Vector3.UP if along != Vector3.UP else Vector3.RIGHT
	elif along == down or along == -down:
		along = Vector3.RIGHT if absf(down.x) < 0.5 else Vector3.BACK
	_put(mat, mesh, Transform3D(Basis.from_euler(rot), at), along, down)


## A round piece from one point to another.
func _pole(mat: String, from: Vector3, to: Vector3, r_from: float, r_to := -1.0, sides := 7) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r_from
	mesh.top_radius = r_to if r_to >= 0.0 else r_from
	mesh.height = from.distance_to(to)
	mesh.radial_segments = sides
	mesh.rings = 0
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	_put(mat, mesh, Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5), Vector3.UP, Vector3.RIGHT, 2.0, TAU * r_from)


## A bamboo pole with its joints.
func _cane(from: Vector3, to: Vector3, r: float) -> void:
	_pole("pole", from, to, r, r * 0.88, 6)
	var count := int(from.distance_to(to) / 0.42)
	var dir := (to - from).normalized()
	for i in range(1, count + 1):
		var at := from.lerp(to, float(i) / (count + 1))
		_pole("rope", at - dir * 0.008, at + dir * 0.008, r * 1.12, -1.0, 6)


func _ring(mat: String, at: Vector3, normal: Vector3, r: float, thick: float, rings := 20) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = r - thick
	mesh.outer_radius = r + thick
	mesh.rings = rings
	mesh.ring_segments = 6
	_put(mat, mesh, Transform3D(Basis(Quaternion(Vector3.UP, normal)), at), Vector3.RIGHT, Vector3.BACK)


## A turned shape: (radius, height) from the foot up; the winding faces outwards.
func _turned(mat: String, at: Vector3, profile: Array[Vector2], sides := 16) -> void:
	var rows := []
	for p in profile:
		var row := PackedVector3Array()
		for s in sides + 1:
			var a := TAU * s / sides
			row.append(at + Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		rows.append(row)
	_skin(mat, rows)


## Joins rows of points into a smooth surface.
func _skin(mat: String, rows: Array, flip := false, uv_step := Vector2(0.12, 0.05)) -> void:
	var piece := SurfaceTool.new()
	piece.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows.size() - 1:
		for c in rows[r].size() - 1:
			var quad := [[r, c], [r, c + 1], [r + 1, c + 1], [r, c], [r + 1, c + 1], [r + 1, c]]
			if flip:
				quad.reverse()
			for q: Array in quad:
				piece.set_uv(Vector2(q[0], q[1]) * uv_step)
				piece.add_vertex(rows[q[0]][q[1]])
	piece.generate_normals()
	var arrays := piece.commit_to_arrays()
	var st := _tool(mat)
	for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		st.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
		st.set_uv(arrays[Mesh.ARRAY_TEX_UV][i])
		st.add_vertex(arrays[Mesh.ARRAY_VERTEX][i])


## One roof slope of thatch in overlapping layers. `ridge` and `eave` are the middles of its upper and lower edge.
func _thatch(mat: String, ridge: Vector3, eave: Vector3, width: float, layers := 3) -> void:
	var fall := eave - ridge
	var down := fall.normalized()
	var side := Vector3.UP.cross(down).normalized()  # along the ridge
	var up := down.cross(side)
	var basis := Basis(side, up, down)
	for i in layers:
		var length := fall.length() / layers + 0.16
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width + 0.02 * i, 0.09, length)
		var middle := ridge + fall * ((i + 0.5) / layers) + up * (0.10 - 0.035 * i)
		_put(mat, mesh, Transform3D(basis * Basis(Vector3.RIGHT, 0.05), middle), Vector3.RIGHT, Vector3.BACK)


func _lash(at: Vector3, dir := Vector3.UP, r := 0.055) -> void:
	_pole("rope", at - dir * 0.05, at + dir * 0.05, r, -1.0, 6)


# ---------------------------------------------------------------- the props (metres, feet at y = 0)

## Commoner's house, 4 x 3 m, door and ladder on +X. Parts: Posts, Floor, Walls, Roof, Ladder, Under.
func _stilt_house() -> void:
	const DECK := 1.10
	const EAVE := 2.45
	const RIDGE := 3.75
	_part = "Posts"
	for x: float in [-1.7, -0.45, 0.8, 1.75]:
		for z: float in [-1.25, 1.25]:
			_pole("timber_dark", Vector3(x, 0, z), Vector3(x, EAVE + 0.05, z), 0.10, 0.08)
		_pole("timber_dark", Vector3(x, 0, 0), Vector3(x, DECK, 0), 0.10, 0.09)
	_part = "Floor"
	for z: float in [-1.25, 0.0, 1.25]:
		_box("timber_dark", Vector3(3.8, 0.14, 0.12), Vector3(0, DECK - 0.12, z))
	for i in 11:
		_box("timber", Vector3(0.33, 0.05, 2.8), Vector3(-1.75 + i * 0.35, DECK, 0))
	for z: float in [-1.32, 1.32]:  # the veranda's rail
		_cane(Vector3(0.85, DECK + 0.55, z), Vector3(1.80, DECK + 0.55, z), 0.03)
	_part = "Walls"
	const TOP := EAVE - DECK
	for z: float in [-1.22, 1.22]:
		_box("weave", Vector3(2.45, TOP, 0.05), Vector3(-0.45, DECK + TOP * 0.5, z))
		for y: float in [0.12, 0.68, 1.22]:
			_box("timber_dark", Vector3(2.5, 0.06, 0.08), Vector3(-0.45, DECK + y, z))
	_box("weave", Vector3(0.05, TOP, 2.4), Vector3(-1.68, DECK + TOP * 0.5, 0))
	_box("weave", Vector3(0.05, TOP, 0.80), Vector3(0.78, DECK + TOP * 0.5, -0.80))
	_box("weave", Vector3(0.05, TOP, 0.80), Vector3(0.78, DECK + TOP * 0.5, 0.80))
	_box("char", Vector3(0.02, TOP - 0.1, 0.80), Vector3(0.70, DECK + TOP * 0.5, 0))  # the dark inside
	for z: float in [-0.42, 0.42]:
		_box("timber_dark", Vector3(0.10, TOP, 0.08), Vector3(0.80, DECK + TOP * 0.5, z))
	_box("timber_dark", Vector3(0.10, 0.08, 0.92), Vector3(0.80, EAVE - 0.08, 0))
	for x: float in [-1.68, 0.78]:  # gables, narrowing to the ridge
		for i in 4:
			_box("weave", Vector3(0.05, 0.30, 2.5 * (1.0 - (i + 0.55) / 4.2)), Vector3(x, EAVE + 0.14 + i * 0.29, 0))
	_part = "Roof"
	for side: float in [-1.0, 1.0]:
		_thatch("thatch", Vector3(0, RIDGE, side * 0.03), Vector3(0, EAVE - 0.22, side * 1.72), 4.35)
		_box("timber_dark", Vector3(4.2, 0.09, 0.09), Vector3(0, EAVE, side * 1.25))
	_pole("timber_dark", Vector3(-2.3, RIDGE + 0.02, 0), Vector3(2.3, RIDGE + 0.02, 0), 0.06)
	_box("thatch_dark", Vector3(4.4, 0.10, 0.50), Vector3(0, RIDGE + 0.12, 0))
	for x: float in [-1.6, -0.5, 0.6, 1.7]:  # sticks that pin the ridge down
		_cane(Vector3(x - 0.05, RIDGE - 0.12, -0.36), Vector3(x + 0.05, RIDGE + 0.34, 0.14), 0.022)
		_cane(Vector3(x + 0.05, RIDGE - 0.12, 0.36), Vector3(x - 0.05, RIDGE + 0.34, -0.14), 0.022)
	_part = "Ladder"
	for z: float in [-0.24, 0.24]:
		_pole("timber_dark", Vector3(2.42, 0, z), Vector3(1.86, DECK + 0.45, z), 0.04)
	for i in 4:
		var t := (i + 0.7) / 5.4
		_pole("timber", Vector3(2.42 - 0.56 * t, (DECK + 0.45) * t, -0.29), Vector3(2.42 - 0.56 * t, (DECK + 0.45) * t, 0.29), 0.032)
	_part = "Under"
	_jar(Vector3(-1.1, 0, -0.6), 0.52)
	_jar(Vector3(-0.75, 0, -0.95), 0.40)
	_basket(Vector3(0.3, 0, 0.6), 0.25)
	_basket(Vector3(-0.1, 0, 0.85), 0.19)
	for i in 5:  # firewood
		_pole("timber_dark", Vector3(-1.45, 0.06 + 0.09 * (i / 3), 0.55 + 0.13 * (i % 3)), Vector3(-0.65, 0.06 + 0.09 * (i / 3), 0.58 + 0.13 * (i % 3)), 0.05)


## Camp shelter, 3 x 2 m, open to +Z: palm leaf on salvaged, partly charred posts. Parts: Frame, Roof, Bed.
func _lean_to() -> void:
	_part = "Frame"
	for x: float in [-1.35, 0.0, 1.35]:
		_pole("char" if x == 0.0 else "timber_dark", Vector3(x, 0, 0.82), Vector3(x + 0.04, 1.85, 0.80), 0.06, 0.045)
		_cane(Vector3(x, 0.32, -1.02), Vector3(x, 2.02, 1.08), 0.035)
		_lash(Vector3(x + 0.04, 1.80, 0.80))
	for x: float in [-1.35, 1.35]:
		_pole("timber_dark", Vector3(x, 0, -0.86), Vector3(x, 0.52, -0.86), 0.055)
	_pole("timber_dark", Vector3(-1.55, 1.82, 0.80), Vector3(1.55, 1.86, 0.80), 0.05)
	_pole("char", Vector3(-1.55, 0.48, -0.84), Vector3(1.55, 0.46, -0.84), 0.05)
	_part = "Roof"
	_thatch("thatch_dark", Vector3(0, 2.00, 1.08), Vector3(0, 0.30, -1.10), 3.15, 4)
	for y: float in [0.85, 1.55]:
		_cane(Vector3(-1.6, y + 0.16, (y - 1.14) * 1.28), Vector3(1.6, y + 0.16, (y - 1.14) * 1.28), 0.022)
	_part = "Bed"
	_box("weave", Vector3(1.7, 0.03, 0.85), Vector3(-0.45, 0.03, 0.05), Vector3(0, 0.06, 0))
	_basket(Vector3(0.95, 0, -0.15), 0.21)
	_jar(Vector3(1.10, 0, 0.35), 0.36)


## Dugout, 3.4 m along X. It floats with the water near y = -0.04: the keel is below that and the floor above.
## Parts: Hull, Fittings.
func _canoe() -> void:
	_part = "Hull"
	var outside := []
	var inside := []
	for i in 15:
		var t := i / 14.0 * 2.0 - 1.0
		var half := 0.33 * pow(1.0 - pow(absf(t), 2.6), 0.6) + 0.015
		var keel := -0.10 + 0.27 * pow(absf(t), 3.0)
		var rim := 0.20 + 0.17 * pow(absf(t), 3.2)
		var outer := PackedVector3Array()
		var inner := PackedVector3Array()
		for j in 9:
			var a := PI * j / 8.0
			outer.append(Vector3(t * 1.7, rim - sin(a) * (rim - keel), -cos(a) * half))
			inner.append(Vector3(t * 1.62, rim - sin(a) * maxf(rim - keel - 0.11, 0.01), -cos(a) * maxf(half - 0.045, 0.004)))
		outside.append(outer)
		inside.append(inner)
	_skin("timber_dark", outside, true)
	_skin("timber", inside)
	for edge in [0, 8]:  # the rim between the two skins
		var out_row := PackedVector3Array()
		var in_row := PackedVector3Array()
		for i in 15:
			out_row.append(outside[i][edge])
			in_row.append(inside[i][edge])
		_skin("timber", [out_row, in_row], edge == 8)
	_part = "Fittings"
	for bench: Array in [[-0.80, 0.52], [0.05, 0.62], [0.90, 0.50]]:
		_box("timber", Vector3(0.20, 0.035, bench[1]), Vector3(bench[0], 0.17, 0))
	_pole("timber", Vector3(-0.95, 0.23, 0.10), Vector3(0.45, 0.25, 0.02), 0.018)
	_box("timber", Vector3(0.42, 0.02, 0.14), Vector3(0.62, 0.255, 0.01))


## Basket trap of split bamboo, 0.95 m along X, mouth on +X. Part: Trap.
func _fish_trap() -> void:
	_part = "Trap"
	const Y := 0.23
	var radius := func(t: float) -> float: return lerpf(0.045, 0.22, minf(pow(t, 0.55) * 1.05, 1.0))
	for i in 14:
		var a := TAU * i / 14.0
		var last := Vector3(-0.48, Y + cos(a) * 0.045, sin(a) * 0.045)
		for s in range(1, 5):
			var t := s / 4.0
			var r: float = radius.call(t)
			var next := Vector3(-0.48 + 0.96 * t, Y + cos(a) * r, sin(a) * r)
			_pole("pole", last, next, 0.008, -1.0, 4)
			last = next
		_pole("pole", last, Vector3(0.14, Y + cos(a) * 0.07, sin(a) * 0.07), 0.006, 0.003, 4)  # the throat fish cannot leave by
	for t: float in [0.0, 0.18, 0.40, 0.62, 0.84, 1.0]:
		_ring("rope", Vector3(-0.48 + 0.96 * t, Y, 0), Vector3.RIGHT, radius.call(t), 0.012, 14)


## Two-wheeled cart, shafts towards +Z. Parts: Wheels, Bed, Shafts, Load.
func _ox_cart() -> void:
	const AXLE := 0.66
	_part = "Wheels"
	_pole("timber_dark", Vector3(-0.98, AXLE, 0), Vector3(0.98, AXLE, 0), 0.055)
	for x: float in [-0.82, 0.82]:
		_ring("timber_dark", Vector3(x, AXLE, 0), Vector3.RIGHT, 0.60, 0.055, 24)
		_pole("timber", Vector3(x - 0.13, AXLE, 0), Vector3(x + 0.13, AXLE, 0), 0.11, -1.0, 10)
		for i in 12:
			var a := TAU * i / 12.0
			var spoke := Vector3(0, cos(a), sin(a))
			_pole("timber", Vector3(x, AXLE, 0) + spoke * 0.09, Vector3(x, AXLE, 0) + spoke * 0.57, 0.024, 0.020, 5)
	_part = "Bed"
	for i in 6:
		_box("timber", Vector3(0.19, 0.04, 1.75), Vector3(-0.50 + i * 0.20, AXLE + 0.13, -0.05))
	for z: float in [-0.80, 0.0, 0.70]:
		_box("timber_dark", Vector3(1.24, 0.08, 0.08), Vector3(0, AXLE + 0.08, z))
	for x: float in [-0.60, 0.60]:
		for i in 7:
			_pole("timber_dark", Vector3(x, AXLE + 0.14, -0.88 + i * 0.28), Vector3(x * 1.10, AXLE + 0.58, -0.88 + i * 0.28), 0.020, -1.0, 5)
		for y: float in [0.34, 0.58]:
			var out := x * (1.0 + 0.10 * (y - 0.14) / 0.44)
			_pole("timber", Vector3(out, AXLE + y, -0.95), Vector3(out, AXLE + y, 0.86), 0.028)
	_part = "Shafts"
	for x: float in [-0.42, 0.42]:
		_pole("timber_dark", Vector3(x, AXLE + 0.05, -0.85), Vector3(x * 0.55, AXLE + 0.03, 1.55), 0.045)
		_pole("timber_dark", Vector3(x * 0.55, AXLE + 0.03, 1.55), Vector3(x * 0.22, AXLE + 0.32, 2.35), 0.042, 0.032)
	_pole("timber", Vector3(-0.78, AXLE + 0.30, 2.25), Vector3(0.78, AXLE + 0.30, 2.25), 0.040)
	for x: float in [-0.66, -0.34, 0.34, 0.66]:
		_pole("timber_dark", Vector3(x, AXLE + 0.32, 2.25), Vector3(x, AXLE + 0.02, 2.25), 0.018, -1.0, 5)
	_lash(Vector3(0, AXLE + 0.30, 2.25), Vector3.RIGHT, 0.055)
	_pole("timber_dark", Vector3(0, 0, 1.42), Vector3(0, AXLE + 0.05, 1.36), 0.030)  # the prop that keeps it level when unyoked
	_part = "Load"
	_basket(Vector3(-0.25, AXLE + 0.15, -0.35), 0.25)
	_basket(Vector3(0.24, AXLE + 0.15, -0.50), 0.20)
	_jar(Vector3(0.18, AXLE + 0.15, 0.18), 0.48)


## Three jars and a dipper. Parts: Jars, Dipper.
func _water_jars() -> void:
	_part = "Jars"
	_jar(Vector3(0, 0, 0), 0.62)
	_jar(Vector3(0.45, 0, 0.18), 0.46)
	_jar(Vector3(-0.34, 0, 0.30), 0.36, "terracotta")
	_part = "Dipper"
	_turned("timber_dark", Vector3(0.45, 0.47, 0.18), [Vector2(0.005, 0.0), Vector2(0.05, 0.01), Vector2(0.065, 0.05), Vector2(0.055, 0.05), Vector2(0.045, 0.02)], 10)
	_pole("pole", Vector3(0.50, 0.51, 0.18), Vector3(0.80, 0.60, 0.22), 0.010, -1.0, 5)


## A saucer lamp on a turned stand. Parts: Stand, Flame.
func _oil_lamp() -> void:
	_part = "Stand"
	_turned("bronze", Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.105, 0.0), Vector2(0.105, 0.015), Vector2(0.06, 0.035), Vector2(0.022, 0.06),
		Vector2(0.020, 0.14), Vector2(0.036, 0.155), Vector2(0.020, 0.17), Vector2(0.018, 0.27), Vector2(0.035, 0.285), Vector2(0.085, 0.315),
		Vector2(0.095, 0.335), Vector2(0.085, 0.335), Vector2(0.04, 0.310), Vector2(0.0, 0.305)], 14)
	_pole("rope", Vector3(0.03, 0.315, 0), Vector3(0.088, 0.348, 0), 0.007, -1.0, 5)
	_part = "Flame"
	_turned("flame", Vector3(0.090, 0.345, 0), [Vector2(0.0, 0.0), Vector2(0.009, 0.010), Vector2(0.007, 0.026), Vector2(0.0, 0.050)], 6)


## Scaffold of poles, 2.4 x 1.2 m, decks at 1.3 and 2.6 m. Parts: Frame, Decks, Ladder.
func _scaffold() -> void:
	_part = "Frame"
	for x: float in [-1.1, 0.0, 1.1]:
		for z: float in [-0.5, 0.5]:
			_cane(Vector3(x, 0, z), Vector3(x + 0.03, 3.5, z), 0.045)
			for y: float in [1.22, 2.52]:
				_lash(Vector3(x + 0.01, y, z), Vector3.UP, 0.062)
	for y: float in [1.22, 2.52]:
		for z: float in [-0.5, 0.5]:
			_cane(Vector3(-1.32, y, z + 0.05), Vector3(1.32, y, z + 0.05), 0.038)
		for x: float in [-1.1, 0.0, 1.1]:
			_cane(Vector3(x + 0.05, y + 0.05, -0.68), Vector3(x + 0.05, y + 0.05, 0.68), 0.034)
	_cane(Vector3(-1.32, 3.35, -0.45), Vector3(1.32, 3.35, -0.45), 0.034)
	_cane(Vector3(-1.1, 0.12, -0.56), Vector3(1.1, 2.45, -0.56), 0.030)
	_cane(Vector3(1.1, 0.12, -0.60), Vector3(-1.1, 2.45, -0.60), 0.030)
	_part = "Decks"
	for y: float in [1.32, 2.62]:
		for i in 4:
			_box("timber", Vector3(2.45, 0.045, 0.26), Vector3(0.03 * (i % 2), y, -0.42 + i * 0.28))
	_part = "Ladder"
	for z: float in [0.62, 0.98]:
		_cane(Vector3(1.55, 0, z), Vector3(0.85, 2.95, z), 0.032)
	for i in 9:
		var t := (i + 0.8) / 10.0
		_pole("pole", Vector3(1.55 - 0.70 * t, 2.95 * t, 0.58), Vector3(1.55 - 0.70 * t, 2.95 * t, 1.02), 0.020, -1.0, 5)


## Upright drum turned by four bars, for hauling stone. Parts: Frame, Drum (turn it about Y), Rope.
func _capstan() -> void:
	_part = "Frame"
	for z: float in [-0.55, 0.55]:
		_box("timber_dark", Vector3(2.1, 0.18, 0.20), Vector3(0, 0.09, z))
	for x: float in [-0.70, 0.70]:
		_box("timber_dark", Vector3(0.20, 0.16, 1.45), Vector3(x, 0.24, 0))
	_box("timber", Vector3(1.6, 0.10, 0.34), Vector3(0, 0.27, 0))
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.55, 0.55]:
			_pole("timber", Vector3(x, 0, z), Vector3(x * 0.98, 0.42, z), 0.045, 0.05)  # stakes against the pull
	_part = "Drum"
	_turned("timber", Vector3(0, 0.32, 0), [Vector2(0.0, 0.0), Vector2(0.20, 0.0), Vector2(0.20, 0.06), Vector2(0.145, 0.12), Vector2(0.135, 0.34),
		Vector2(0.15, 0.50), Vector2(0.19, 0.56), Vector2(0.19, 0.84), Vector2(0.15, 0.88), Vector2(0.0, 0.88)], 12)
	_ring("rope", Vector3(0, 0.90, 0), Vector3.UP, 0.19, 0.016, 14)
	_pole("timber_dark", Vector3(-1.45, 1.02, 0), Vector3(1.45, 1.02, 0), 0.042)
	_pole("timber_dark", Vector3(0, 1.10, -1.45), Vector3(0, 1.10, 1.45), 0.042)
	_part = "Rope"
	for i in 6:
		_ring("rope", Vector3(0, 0.47 + i * 0.042, 0), Vector3.UP, 0.158, 0.021, 14)
	_pole("rope", Vector3(0.0, 0.47, 0.165), Vector3(2.4, 0.16, 0.165), 0.020)
	for i in 3:
		_ring("rope", Vector3(-1.15, 0.02 + i * 0.035, 0.05 * i), Vector3.UP, 0.24 - 0.02 * i, 0.02, 14)


## Gallery wall bay, 2.4 m wide, face on +Z. Parts: Wall, Plate (swap it with AssetLoader.set_relief).
func _relief_bay() -> void:
	_part = "Wall"
	_box("sandstone", Vector3(2.4, 3.0, 0.40), Vector3(0, 1.5, -0.20), Vector3.ZERO, Vector3.DOWN)
	for step: Array in [[0.0, 0.22, 0.20], [0.22, 0.12, 0.13], [0.34, 0.08, 0.17], [0.42, 0.10, 0.09], [2.62, 0.08, 0.08], [2.70, 0.12, 0.15], [2.82, 0.18, 0.21]]:
		_box("stone_trim", Vector3(2.4, step[1], step[2]), Vector3(0, step[0] + step[1] * 0.5, step[2] * 0.5))
	for x: float in [-1.07, 1.07]:
		_box("stone_trim", Vector3(0.24, 2.12, 0.10), Vector3(x, 1.57, 0.05))
		_box("stone_trim", Vector3(0.14, 2.12, 0.135), Vector3(x, 1.57, 0.0675))


# ---------------------------------------------------------------- old channels and the roots over them (after Ta Prohm)

## 3 x 3 m of channel running along Z. It lies on the ground: raised stone banks and a dark bed make it read as sunk.
## Set pieces end to end every 3 m. Parts: Banks, Bed, Growth.
func _old_channel() -> void:
	_channel(3, false)


func _old_channel_broken() -> void:
	_channel(8, true)


func _channel(seed_value: int, broken: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_part = "Banks"
	for side: float in [-1.0, 1.0]:
		for i in 4:
			if broken and side > 0.0 and i in [1, 2]:
				continue
			for course in 2:
				if course == 1 and rng.randf() < (0.5 if broken else 0.2):
					continue
				_box("laterite_block" if course == 0 else "sandstone_block", Vector3(0.36, 0.26, 0.71 + rng.randf_range(-0.04, 0.03)),
					Vector3(side * (1.30 + course * 0.05 + rng.randf_range(-0.03, 0.03)), 0.12 + course * 0.25, -1.125 + i * 0.75),
					Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.07, 0.07), side * rng.randf_range(-0.05, 0.05)))
	if broken:  # what fell in
		for at: Array in [[0.55, -0.45, 0.5], [0.20, 0.35, -0.3], [0.80, 0.30, 1.1]]:
			_box("sandstone_block", Vector3(0.36, 0.25, 0.66), Vector3(at[0], 0.13, at[1]), Vector3(0.12, at[2], 0.16))
		_box("timber_dark", Vector3(0.95, 0.05, 0.42), Vector3(-0.45, 0.16, -0.75), Vector3(0.10, 0.5, 0.28))  # a sluice board
	_part = "Bed"
	_box("silt", Vector3(2.5, 0.04, 3.0), Vector3(0, 0.05, 0))
	for i in 2:
		_puddle(Vector3(rng.randf_range(-0.5, 0.3), 0.074, -0.8 + i * 1.5), rng)
	_part = "Growth"
	for i in 7:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		if not broken or side < 0.0:
			_moss(Vector3(side * 1.18, 0.262, rng.randf_range(-1.3, 1.3)), rng.randf_range(0.10, 0.20))
	for i in 3:
		_fern(Vector3(rng.randf_range(0.85, 1.05) * (-1.0 if i % 2 == 0 else 1.0), 0.06, rng.randf_range(-1.2, 1.2)), 0.34, rng)


## Standing water with a ragged edge, longer than it is wide.
func _puddle(at: Vector3, rng: RandomNumberGenerator) -> void:
	var middle := PackedVector3Array()
	var edge := PackedVector3Array()
	var shift := rng.randf() * TAU
	for i in 21:
		var a := TAU * i / 20.0
		var r := 0.34 + 0.09 * sin(a * 2.0 + shift) + 0.06 * sin(a * 3.0 - shift * 2.0) + 0.03 * sin(a * 7.0 + shift)
		middle.append(at)
		edge.append(at + Vector3(cos(a) * r, 0, sin(a) * r * 1.7))
	_skin("puddle", [middle, edge], true)


## Roots pouring over a 3 m stone bank towards +Z. Parts: Stone, Roots, Growth.
func _root_spill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	_part = "Stone"
	for i in 4:
		for course in 2:
			_box("laterite_block" if course == 0 else "sandstone_block", Vector3(0.71, 0.30, 0.46), Vector3(-1.125 + i * 0.75 + course * 0.06, 0.15 + course * 0.29, 0), Vector3(0, rng.randf_range(-0.05, 0.05), 0))
	_part = "Roots"
	for i in 8:
		var x := -1.30 + i * 0.37 + rng.randf_range(-0.08, 0.08)
		var wander := rng.randf_range(-0.28, 0.28)
		var reach := rng.randf_range(0.95, 1.65)
		_root([Vector3(x * 0.7, -0.30, -0.85), Vector3(x * 0.85, 0.22, -0.52), Vector3(x, 0.66, -0.12), Vector3(x + wander * 0.4, 0.58, 0.26),
			Vector3(x + wander * 0.7, 0.20, 0.46), Vector3(x + wander, 0.11, reach * 0.75), Vector3(x + wander * 1.7, -0.02, reach)], rng.randf_range(0.10, 0.17), 0.022)
	for i in 3:  # two that run along the top and tie the others together
		_root([Vector3(-1.45 + i * 0.7, 0.62, -0.10), Vector3(-0.7 + i * 0.5, 0.72, 0.06), Vector3(0.2 + i * 0.4, 0.68, 0.02), Vector3(1.0 + i * 0.25, 0.60, 0.16)], 0.075, 0.03)
	_part = "Growth"
	for i in 6:
		_moss(Vector3(rng.randf_range(-1.3, 1.3), 0.58, rng.randf_range(-0.12, 0.16)), rng.randf_range(0.10, 0.18))
	for x: float in [-1.35, 0.35, 1.30]:
		_fern(Vector3(x, 0.02, 0.50), 0.36, rng)


## An arch of roots over a 3 m channel that runs along Z: 2.1 m clear in the middle. Part: Roots, Growth.
func _root_arch() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_part = "Roots"
	for i in 7:
		var z := -0.50 + i * 0.165
		var lift := 2.30 + 0.28 * sin(i * 1.9)
		var lean := rng.randf_range(-0.22, 0.22)
		_root([Vector3(-2.35 + 0.12 * (i % 3), -0.04, z * 1.9), Vector3(-1.85, 0.75, z * 1.3), Vector3(-1.25, lift - 0.35, z), Vector3(lean, lift, z * 0.8 + lean * 0.4),
			Vector3(1.25, lift - 0.45, -z), Vector3(1.80, 0.70, -z * 1.3), Vector3(2.25 + 0.15 * (i % 2), -0.04, -z * 2.0)], 0.19 - 0.013 * i, 0.085)
	for i in 6:  # thin ones hanging down
		var x := -0.95 + i * 0.38
		_root([Vector3(x, 2.35, 0.1 * sin(i)), Vector3(x + 0.05, 1.95, 0.12), Vector3(x - 0.04, 1.75 - 0.12 * (i % 3), 0.10)], 0.028, 0.008)
	_part = "Growth"
	for x: float in [-2.1, 2.0]:
		_fern(Vector3(x, 0, 0.75), 0.42, rng)


## A great tree seated on a ruined wall 3.2 m long, its roots running down the +Z face. The crown leans to -Z, away from
## whoever stands in front. Parts: Wall, Trunk, Roots, Growth, Crown.
func _root_tree() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	_part = "Wall"
	for course in 5:
		for i in 5:
			if course >= 3 and (i == 0 or (i == 4 and course == 4)):
				continue
			_box("laterite_block" if course < 2 else "sandstone_block", Vector3(0.63, 0.30, 0.66), Vector3(-1.28 + i * 0.64 + 0.10 * (course % 2), 0.15 + course * 0.30, 0), Vector3(0, rng.randf_range(-0.04, 0.04), 0))
	for at: Array in [[-1.75, 0.75, 0.6], [1.85, 0.55, -0.4], [-1.95, 0.10, 0.2]]:
		_box("sandstone_block", Vector3(0.60, 0.29, 0.44), Vector3(at[0], 0.14, at[1]), Vector3(0.10, at[2], 0.08))
	_part = "Trunk"
	_root([Vector3(0.05, 1.20, 0.02), Vector3(0.05, 1.75, 0.0), Vector3(0.0, 2.8, -0.05), Vector3(0.10, 4.6, -0.30), Vector3(0.05, 6.8, -0.85)], 0.78, 0.40, 14)
	for limb: Array in [[Vector3(-1.5, 8.0, -1.6)], [Vector3(1.6, 8.2, -1.7)], [Vector3(0.1, 8.6, -2.4)]]:
		_root([Vector3(0.06, 6.2, -0.70), Vector3(0.05, 6.9, -0.90).lerp(limb[0], 0.35), limb[0]], 0.30, 0.10)
	_part = "Roots"
	for i in 9:  # down the front, like wax
		var x := -1.25 + i * 0.31
		var wander := rng.randf_range(-0.20, 0.20)
		var reach := rng.randf_range(1.2, 2.3)
		_root([Vector3(x * 0.28, 2.35, 0.25), Vector3(x * 0.60, 1.72, 0.42), Vector3(x * 0.95, 1.20, 0.47), Vector3(x + wander, 0.62, 0.50), Vector3(x * 1.1 + wander, 0.17, 0.72),
			Vector3(x * 1.35 + wander, 0.11, reach * 0.75), Vector3(x * 1.7 + wander * 2.0, -0.03, reach)], rng.randf_range(0.17, 0.27), 0.035)
	for i in 5:  # and the back
		var x := -1.1 + i * 0.55
		_root([Vector3(x * 0.30, 2.25, -0.25), Vector3(x * 0.75, 1.55, -0.46), Vector3(x, 0.70, -0.50), Vector3(x * 1.2, 0.08, -0.80), Vector3(x * 1.5, -0.03, -1.55)], 0.21, 0.04)
	for side: float in [-1.0, 1.0]:  # along the top of the wall and off its end
		_root([Vector3(side * 0.40, 1.85, 0.05), Vector3(side * 1.05, 1.55, 0.10), Vector3(side * 1.55, 1.10, 0.12), Vector3(side * 1.80, 0.40, 0.15), Vector3(side * 2.30, -0.03, 0.35)], 0.24, 0.05)
	_part = "Growth"
	for i in 9:
		_moss(Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(0.93, 1.50), rng.randf_range(0.25, 0.34)), rng.randf_range(0.09, 0.17))
	for x: float in [-1.6, 0.9, 1.7]:
		_fern(Vector3(x, 0, 0.85), 0.42, rng)
	_part = "Crown"
	for i in 12:  # many ragged clumps of leaf rather than a few balls
		var a := i * 2.4
		var out := 0.42 + 1.95 * sqrt(i / 12.0)
		var at := Vector3(cos(a) * out, 8.75 - 0.10 * out * out + rng.randf_range(-0.25, 0.35), -2.0 + sin(a) * out * 0.8)
		_clump(at, rng.randf_range(0.80, 1.12), rng)


## A lump of foliage: a sphere pushed in and out, so its outline is broken.
func _clump(at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var shift := rng.randf() * TAU
	var rows := []
	for i in 7:
		var up := PI * i / 6.0
		var row := PackedVector3Array()
		for s in 10:
			var a := TAU * s / 9.0
			var bump := r * (1.0 + 0.20 * sin(a * 4.0 + shift + up * 3.0) + 0.13 * sin(a * 7.0 - up * 5.0 + shift))
			row.append(at + Vector3(cos(a) * sin(up) * bump, -cos(up) * bump * 0.72, sin(a) * sin(up) * bump))
		rows.append(row)
	_skin("canopy", rows, false, Vector2(0.22, 0.30))


## A root: a smooth tapering tube through the points, squashed where it runs along the ground.
func _root(points: Array, r_from: float, r_to: float, sides := 7, mat := "bark") -> void:
	var path := Curve3D.new()
	for i in points.size():
		var before: Vector3 = points[maxi(i - 1, 0)]
		var after: Vector3 = points[mini(i + 1, points.size() - 1)]
		path.add_point(points[i], (before - after) / 6.0, (after - before) / 6.0)
	var steps := (points.size() - 1) * (3 if r_from > 0.215 else 2)
	var rows := []
	var side := Vector3.ZERO
	for i in steps + 1:
		var t := float(i) / steps
		var at := path.sample_baked(t * path.get_baked_length(), true)
		var ahead := path.sample_baked(minf(t + 0.02, 1.0) * path.get_baked_length(), true)
		var back := path.sample_baked(maxf(t - 0.02, 0.0) * path.get_baked_length(), true)
		var dir := (ahead - back).normalized()
		if side == Vector3.ZERO:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - dir * side.dot(dir)).normalized()  # carried along, so the tube never twists
		var up := side.cross(dir)
		var r := lerpf(r_from, r_to, pow(t, 0.8)) * (1.0 + 0.10 * sin(t * 17.0 + r_from * 90.0))
		if sides > 7:  # a trunk: drawn in at its foot, where the roots take over
			r *= lerpf(0.45, 1.0, smoothstep(0.0, 0.10, t))
		var flat := lerpf(1.0, 0.62, clampf(1.0 - absf(dir.y) * 2.0, 0.0, 1.0)) if r_from < 0.5 else 1.0
		var row := PackedVector3Array()
		for s in sides + 1:
			var a := TAU * s / sides
			var out := side * cos(a) + up * sin(a)
			out.y *= flat
			row.append(at + out * r)
		rows.append(row)
	_tube(mat, rows, r_from, path.get_baked_length())


## Like _skin, with the bark's grooves along the tube.
func _tube(mat: String, rows: Array, r: float, length: float) -> void:
	var turned := []  # columns first, so U runs round and V runs along
	for c in rows[0].size():
		var column := PackedVector3Array()
		for row: PackedVector3Array in rows:
			column.append(row[c])
		turned.append(column)
	_skin(mat, turned, true, Vector2(maxf(roundf(TAU * r / 0.9 * 2.0), 1.0) * 0.5 / (rows[0].size() - 1), length / 1.6 / (rows.size() - 1)))


func _moss(at: Vector3, r: float) -> void:
	var pad := SphereMesh.new()
	pad.radius = r
	pad.height = r * 0.28
	pad.radial_segments = 8
	pad.rings = 3
	_put("moss", pad, Transform3D(Basis(Vector3.UP, at.x * 7.0), at), Vector3.RIGHT, Vector3.BACK, 1.0)


func _fern(at: Vector3, tall: float, rng: RandomNumberGenerator) -> void:
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * tall * 0.13
		var rows := []
		for step in 5:
			var t := step / 4.0
			var middle := at + out * tall * t + Vector3.UP * tall * (0.95 * t - 0.75 * t * t)
			rows.append(PackedVector3Array([middle - side * (1.0 - t) * (0.4 + t * 2.0), middle + side * (1.0 - t) * (0.4 + t * 2.0)]))
		_skin("fern", rows)


# ---------------------------------------------------------------- the river pagoda (after present-day Khmer pagodas)

## Main hall, 8 x 6 m with the stairs on +X (they reach 1.3 m further), 6.2 m high. The doors stay shut: there is no
## inside and no image. Parts: Base, Hall, Roof, Finials.
func _pagoda_hall() -> void:
	const FLOOR := 0.90
	const TOP := 3.30
	_part = "Base"
	_box("laterite", Vector3(8.0, 0.45, 6.0), Vector3(0, 0.225, 0), Vector3.ZERO, Vector3.DOWN)
	_box("plaster", Vector3(8.1, 0.09, 6.1), Vector3(0, 0.47, 0))
	_box("plaster", Vector3(7.3, 0.36, 5.3), Vector3(0, 0.68, 0))
	_box("stone_trim", Vector3(7.45, 0.08, 5.45), Vector3(0, FLOOR - 0.04, 0))
	for i in 5:
		_box("stone_trim", Vector3(0.36, 0.18 * (5 - i), 1.7), Vector3(3.82 + i * 0.29, 0.09 * (5 - i), 0))
	for z: float in [-1.02, 1.02]:  # naga rails: the body runs down the stairs and rears up at the foot
		_root([Vector3(3.55, 1.22, z), Vector3(4.1, 1.10, z), Vector3(4.75, 0.62, z), Vector3(5.20, 0.42, z), Vector3(5.48, 0.62, z), Vector3(5.50, 1.02, z)], 0.115, 0.10, 8, "plaster")
		for i in 5:  # five small hoods in a fan
			var a := (i - 2) * 0.42
			_root([Vector3(5.50, 0.92, z), Vector3(5.52, 1.10 + 0.04 * cos(a), z + sin(a) * 0.12), Vector3(5.57, 1.22 + 0.12 * cos(a), z + sin(a) * 0.25)], 0.060, 0.028, 6, "gold" if i == 2 else "plaster")
	_part = "Hall"
	_box("plaster", Vector3(5.6, TOP - FLOOR + 0.35, 3.7), Vector3(-0.35, (FLOOR + TOP) * 0.5 + 0.17, 0))
	_box("stone_trim", Vector3(5.75, 0.16, 3.85), Vector3(-0.35, FLOOR + 0.08, 0))
	for x: float in [-3.35, -1.95, -0.55, 0.85, 2.25, 3.40]:
		for z: float in [-2.42, 2.42]:
			_column(Vector3(x, FLOOR, z), TOP - FLOOR)
	for x: float in [-3.35, 3.40]:
		for z: float in [-0.85, 0.85]:
			_column(Vector3(x, FLOOR, z), TOP - FLOOR)
	_box("timber_dark", Vector3(0.10, 1.95, 1.20), Vector3(2.47, FLOOR + 0.98, 0), Vector3.ZERO, Vector3.BACK)  # doors, shut
	_box("gold", Vector3(0.05, 1.90, 0.035), Vector3(2.53, FLOOR + 0.98, 0))
	for z: float in [-0.68, 0.68]:
		_box("gold", Vector3(0.14, 2.10, 0.12), Vector3(2.49, FLOOR + 1.05, z))
	var over := PrismMesh.new()
	over.size = Vector3(1.75, 0.55, 0.12)
	_put("gold", over, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2.50, FLOOR + 2.36, 0)), Vector3.RIGHT, Vector3.UP)
	for z: float in [-1.87, 1.87]:
		for x: float in [-2.35, -0.95, 0.45]:  # windows with turned bars
			_box("char", Vector3(0.62, 0.98, 0.05), Vector3(x, FLOOR + 1.25, z))
			for i in 5:
				_pole("timber", Vector3(x - 0.24 + i * 0.12, FLOOR + 0.78, z * 1.015), Vector3(x - 0.24 + i * 0.12, FLOOR + 1.72, z * 1.015), 0.024, -1.0, 5)
			for y: float in [0.74, 1.76]:
				_box("timber_dark", Vector3(0.78, 0.08, 0.10), Vector3(x, FLOOR + y, z))
	_part = "Roof"
	for side: float in [-1.0, 1.0]:
		_tiles(Vector3(0, 4.02, side * 1.75), Vector3(0, 3.18, side * 3.02), 7.9)
	for side: float in [-1.0, 1.0]:  # the skirt closes round the two ends
		_tiles(Vector3(side * 2.95, 4.02, 0), Vector3(side * 4.05, 3.18, 0), 4.4)
	for tier: Array in [[6.7, 3.92, 5.25, 1.95], [5.1, 4.22, 5.72, 1.72], [3.5, 4.58, 6.20, 1.45]]:  # length, eave, ridge, half width
		for side: float in [-1.0, 1.0]:
			_tiles(Vector3(0, tier[2], side * 0.03), Vector3(0, tier[1], side * tier[3]), tier[0])
		for end: float in [-1.0, 1.0]:
			var gable := PrismMesh.new()
			gable.size = Vector3(tier[3] * 1.86, tier[2] - tier[1] - 0.05, 0.08)
			_put("saffron", gable, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(end * (tier[0] * 0.5 - 0.16), (tier[1] + tier[2]) * 0.5 - 0.03, 0)), Vector3.RIGHT, Vector3.UP)
			for side: float in [-1.0, 1.0]:  # gilded edge boards
				var from := Vector3(end * (tier[0] * 0.5 + 0.02), tier[2] + 0.10, 0)
				var to := Vector3(end * (tier[0] * 0.5 + 0.02), tier[1] + 0.06, side * tier[3])
				_pole("gold", from, to, 0.055, -1.0, 5)
	_pole("plaster", Vector3(-1.75, 6.27, 0), Vector3(1.75, 6.27, 0), 0.07)
	_part = "Finials"
	for tier: Array in [[6.7, 3.92, 5.25, 1.95], [5.1, 4.22, 5.72, 1.72], [3.5, 4.58, 6.20, 1.45]]:
		for end: float in [-1.0, 1.0]:
			var tip := Vector3(end * tier[0] * 0.5, tier[2] + 0.10, 0)
			_root([tip - Vector3(end * 0.10, 0.05, 0), tip + Vector3(end * 0.16, 0.20, 0), tip + Vector3(end * 0.10, 0.52, 0), tip + Vector3(end * 0.30, 0.88, 0)], 0.075, 0.014, 6, "gold")
			for side: float in [-1.0, 1.0]:
				var low := Vector3(end * tier[0] * 0.5, tier[1] + 0.06, side * tier[3])
				_root([low, low + Vector3(end * 0.06, 0.02, side * 0.16), low + Vector3(end * 0.10, 0.24, side * 0.26)], 0.055, 0.012, 5, "gold")


## Round painted column with a gilt ring at head and foot.
func _column(foot: Vector3, tall: float) -> void:
	_pole("timber", foot, foot + Vector3.UP * tall, 0.125, 0.115, 10)
	_pole("plaster", foot, foot + Vector3.UP * 0.16, 0.175, 0.15, 10)
	_pole("gold", foot + Vector3.UP * (tall - 0.22), foot + Vector3.UP * (tall - 0.05), 0.130, 0.165, 10)


## One slope of glazed tiles, `ridge` and `eave` being the middles of its upper and lower edge.
func _tiles(ridge: Vector3, eave: Vector3, width: float) -> void:
	var down := (eave - ridge).normalized()
	var side := Vector3.UP.cross(down).normalized()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 0.09, ridge.distance_to(eave) + 0.10)
	_put("roof_tile", mesh, Transform3D(Basis(side, down.cross(side), down), (ridge + eave) * 0.5), Vector3.RIGHT, Vector3.BACK, 1.6)


## Stupa, 3 x 3 m, 4.2 m high. Parts: Base, Bell, Spire.
func _stupa() -> void:
	_part = "Base"
	for step: Array in [[3.0, 0.0, 0.30, "laterite"], [2.5, 0.30, 0.28, "plaster"], [2.05, 0.58, 0.26, "plaster"], [1.65, 0.84, 0.24, "plaster"]]:
		_box(step[3], Vector3(step[0], step[2], step[0]), Vector3(0, step[1] + step[2] * 0.5, 0))
		_box("stone_trim", Vector3(step[0] + 0.08, 0.05, step[0] + 0.08), Vector3(0, step[1] + step[2] - 0.02, 0))
	for x: float in [-1.12, 1.12]:
		for z: float in [-1.12, 1.12]:
			_turned("plaster", Vector3(x, 0.58, z), [Vector2(0.10, 0), Vector2(0.11, 0.10), Vector2(0.05, 0.22), Vector2(0.06, 0.26), Vector2(0.0, 0.46)], 8)
	_part = "Bell"
	_turned("plaster", Vector3(0, 1.08, 0), [Vector2(0.78, 0), Vector2(0.80, 0.08), Vector2(0.72, 0.12), Vector2(0.74, 0.20), Vector2(0.66, 0.26), Vector2(0.62, 0.55),
		Vector2(0.54, 0.86), Vector2(0.36, 1.08), Vector2(0.24, 1.14), Vector2(0.0, 1.15)], 20)
	_box("plaster", Vector3(0.44, 0.18, 0.44), Vector3(0, 2.28, 0))
	_part = "Spire"
	var rings: Array[Vector2] = [Vector2(0.17, 0.0)]
	for i in 8:
		rings.append(Vector2(0.205 - i * 0.020, 0.05 + i * 0.11))
		rings.append(Vector2(0.150 - i * 0.017, 0.11 + i * 0.11))
	_turned("plaster", Vector3(0, 2.36, 0), rings, 12)
	_turned("gold", Vector3(0, 3.24, 0), [Vector2(0.04, 0), Vector2(0.065, 0.10), Vector2(0.03, 0.22), Vector2(0.036, 0.28), Vector2(0.0, 0.92)], 8)


## Open hall for resting and eating, 4 x 3 m, 3.4 m high, step on +Z. Parts: Floor, Posts, Roof, Things.
func _rest_hall() -> void:
	_part = "Floor"
	for i in 10:
		_box("timber", Vector3(0.375, 0.06, 2.8), Vector3(-1.71 + i * 0.38, 0.50, 0))
	for z: float in [-1.25, 1.25]:
		_box("timber_dark", Vector3(3.85, 0.14, 0.12), Vector3(0, 0.40, z))
	_box("laterite_block", Vector3(1.0, 0.24, 0.40), Vector3(0, 0.12, 1.68))
	_part = "Posts"
	for x: float in [-1.75, 0.0, 1.75]:
		for z: float in [-1.28, 1.28]:
			_pole("timber_dark", Vector3(x, 0, z), Vector3(x, 2.42, z), 0.085, 0.075, 8)
	for z: float in [-1.28, 1.28]:
		_box("timber_dark", Vector3(4.0, 0.12, 0.10), Vector3(0, 2.40, z))
	_pole("timber", Vector3(-1.75, 0.92, -1.28), Vector3(1.75, 0.92, -1.28), 0.028, -1.0, 6)
	_part = "Roof"
	for side: float in [-1.0, 1.0]:
		_tiles(Vector3(0, 3.38, side * 0.03), Vector3(0, 2.28, side * 1.72), 4.3)
		for end: float in [-1.0, 1.0]:
			_pole("timber_dark", Vector3(end * 2.16, 3.46, 0), Vector3(end * 2.16, 2.34, side * 1.72), 0.045, -1.0, 5)
	for end: float in [-1.0, 1.0]:
		_root([Vector3(end * 2.05, 3.42, 0), Vector3(end * 2.28, 3.58, 0), Vector3(end * 2.24, 3.80, 0), Vector3(end * 2.40, 4.02, 0)], 0.055, 0.012, 6, "gold")
	_part = "Things"
	_box("weave", Vector3(1.5, 0.02, 1.0), Vector3(-0.85, 0.54, -0.25))
	_box("weave", Vector3(1.3, 0.02, 0.9), Vector3(0.95, 0.54, 0.15), Vector3(0, 0.12, 0))
	_turned("glaze", Vector3(0.95, 0.55, 0.15), [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.115, 0.06), Vector2(0.10, 0.12), Vector2(0.03, 0.15), Vector2(0, 0.17)], 12)
	for i in 3:
		_bowl(Vector3(0.62 + i * 0.30, 0.55, 0.42 - 0.08 * (i % 2)))
	_pole("timber", Vector3(1.40, 0.95, -0.95), Vector3(1.40, 0.95, -0.45), 0.22, -1.0, 14)  # a drum on its rest
	for z: float in [-0.96, -0.44]:
		_ring("rope", Vector3(1.40, 0.95, z), Vector3.BACK, 0.215, 0.016, 16)
	for z: float in [-0.88, -0.52]:
		_box("timber_dark", Vector3(0.46, 0.22, 0.05), Vector3(1.40, 0.64, z))


## Landing for boats: a paved 3 x 2 m head on the bank, steps into the water and a 3 m jetty towards +Z.
## The bank's edge is at z = 1. Parts: Steps, Jetty, Things.
func _boat_landing() -> void:
	_part = "Steps"
	for i in 4:
		_box("sandstone_block", Vector3(0.74, 0.14, 1.95), Vector3(-1.125 + i * 0.75, 0.07, 0), Vector3.ZERO, Vector3.RIGHT)
	for i in 3:
		_box("laterite_block", Vector3(3.0, 0.16, 0.34), Vector3(0, 0.02 - i * 0.12, 1.12 + i * 0.32))
	for x: float in [-1.38, 1.38]:
		_box("plaster", Vector3(0.26, 0.62, 0.26), Vector3(x, 0.31, 0.84))
		_turned("plaster", Vector3(x, 0.62, 0.84), [Vector2(0.16, 0), Vector2(0.17, 0.05), Vector2(0.13, 0.12), Vector2(0.15, 0.20), Vector2(0.05, 0.36), Vector2(0, 0.42)], 10)  # lotus buds
	_part = "Jetty"
	for i in 11:
		_box("timber", Vector3(1.12, 0.045, 0.255), Vector3(0.0, 0.17, 1.10 + i * 0.27))
	for z: float in [1.35, 2.55, 3.80]:
		for x: float in [-0.52, 0.52]:
			_pole("timber_dark", Vector3(x, -0.8, z), Vector3(x, 0.62 if z > 3.0 else 0.20, z), 0.055, 0.05)
	for x: float in [-0.46, 0.46]:
		_box("timber_dark", Vector3(0.08, 0.10, 2.9), Vector3(x, 0.10, 2.45))
	_part = "Things"
	for i in 3:
		_ring("rope", Vector3(0.52, 0.34 + i * 0.045, 3.80), Vector3.UP, 0.065, 0.02, 10)
	for x: float in [-0.95, 0.95]:  # lotus in jars
		_turned("glaze", Vector3(x, 0.14, 0.55), [Vector2(0, 0), Vector2(0.15, 0), Vector2(0.22, 0.14), Vector2(0.20, 0.27), Vector2(0.23, 0.30), Vector2(0.19, 0.30), Vector2(0.17, 0.24)], 12)
		_turned("puddle", Vector3(x, 0.40, 0.55), [Vector2(0.185, 0), Vector2(0, 0.002)], 12)
		for i in 3:
			var a := i * 2.1 + x
			var top := Vector3(x + cos(a) * 0.10, 0.66 + 0.10 * i, 0.55 + sin(a) * 0.10)
			_pole("leaf", Vector3(x + cos(a) * 0.05, 0.38, 0.55 + sin(a) * 0.05), top, 0.008, -1.0, 4)
			_lotus(top, 0.065)


## Low table of offerings. Parts: Table, Offerings, Flame.
func _offerings() -> void:
	_part = "Table"
	_box("timber_dark", Vector3(1.10, 0.05, 0.50), Vector3(0, 0.42, 0))
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.19, 0.19]:
			_pole("timber_dark", Vector3(x, 0, z), Vector3(x, 0.40, z), 0.026, -1.0, 6)
	_box("saffron", Vector3(0.40, 0.012, 0.52), Vector3(0, 0.452, 0))
	_part = "Offerings"
	_turned("bronze", Vector3(0, 0.455, 0.05), [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.085, 0.07), Vector2(0.075, 0.10), Vector2(0.065, 0.085), Vector2(0, 0.085)], 12)
	for i in 3:  # three sticks of incense
		_pole("rope", Vector3(-0.022 + i * 0.022, 0.54, 0.05), Vector3(-0.030 + i * 0.030, 0.74, 0.05), 0.0035, -1.0, 4)
	for x: float in [-0.36, 0.36]:
		_turned("glaze", Vector3(x, 0.445, -0.08), [Vector2(0, 0), Vector2(0.035, 0), Vector2(0.055, 0.06), Vector2(0.03, 0.13), Vector2(0.04, 0.16), Vector2(0.03, 0.16)], 10)
		for i in 3:
			var top := Vector3(x + (i - 1) * 0.06, 0.78 + 0.05 * (i % 2), -0.08)
			_pole("leaf", Vector3(x, 0.58, -0.08), top, 0.006, -1.0, 4)
			_lotus(top, 0.048)
	for x: float in [-0.19, 0.19]:
		_pole("wax", Vector3(x, 0.445, 0.14), Vector3(x, 0.58, 0.14), 0.014, -1.0, 7)
	_tray(Vector3(0.36, 0.445, 0.13), 0.09)
	_heap("custard", Vector3(0.36, 0.48, 0.13), 0.06, 6)  # fruit
	_bowl(Vector3(-0.38, 0.445, 0.14))
	_heap("noodle", Vector3(-0.38, 0.485, 0.14), 0.045, 5)  # rice
	_part = "Flame"
	for x: float in [-0.19, 0.19]:
		_turned("flame", Vector3(x, 0.582, 0.14), [Vector2(0, 0), Vector2(0.008, 0.010), Vector2(0.006, 0.022), Vector2(0, 0.042)], 6)


## Long cloth banner on a bamboo pole, 5 m high. Parts: Pole, Cloth.
func _temple_banner() -> void:
	_part = "Pole"
	_cane(Vector3.ZERO, Vector3(0, 5.0, 0), 0.045)
	_root([Vector3(0, 4.92, 0), Vector3(0.22, 5.16, 0), Vector3(0.52, 5.12, 0), Vector3(0.66, 4.90, 0)], 0.022, 0.012, 5, "pole")
	_part = "Cloth"
	for piece in 7:
		var rows := []
		for r in 4:
			var y := 4.80 - piece * 0.46 - r * 0.145
			var drift := 0.05 * sin(y * 2.3)
			rows.append(PackedVector3Array([Vector3(0.44 + drift, y, 0.04 * sin(y * 3.0)), Vector3(0.84 + drift, y, 0.04 * sin(y * 3.0 + 0.6))]))
		_skin("saffron" if piece % 2 == 0 else "paper", rows)
		_pole("pole", rows[0][0], rows[0][1], 0.012, -1.0, 5)


## Where an old channel meets the river: 3 x 1 m, open towards +Z. Parts: Stone, Water.
func _channel_outlet() -> void:
	_part = "Stone"
	for side: float in [-1.0, 1.0]:
		_box("laterite_block", Vector3(0.40, 0.34, 1.05), Vector3(side * 1.30, 0.13, 0), Vector3(0, side * 0.06, 0))
		_box("sandstone_block", Vector3(0.44, 0.26, 0.50), Vector3(side * 1.32, 0.42, -0.24), Vector3(0, side * 0.10, side * 0.05))
	for i in 3:
		_box("sandstone_block", Vector3(0.80, 0.12, 0.34), Vector3(-0.82 + i * 0.82, 0.02, 0.46), Vector3(0.10, 0.05 * (i - 1), 0))
	_box("silt", Vector3(2.4, 0.05, 0.90), Vector3(0, 0.045, -0.06))
	_part = "Water"
	_skin("puddle", [
		PackedVector3Array([Vector3(-0.30, 0.076, -0.50), Vector3(-0.42, 0.076, 0.0), Vector3(-0.55, 0.076, 0.40), Vector3(-0.62, -0.10, 0.66)]),
		PackedVector3Array([Vector3(0.22, 0.076, -0.50), Vector3(0.30, 0.076, 0.0), Vector3(0.50, 0.076, 0.40), Vector3(0.60, -0.10, 0.66)])], true)


## A closed lotus bud with two rows of petals.
func _lotus(at: Vector3, r: float) -> void:
	_turned("lotus", at, [Vector2(0, -r * 0.4), Vector2(r * 0.65, 0), Vector2(r * 0.60, r * 0.7), Vector2(r * 0.18, r * 1.5), Vector2(0, r * 1.7)], 7)
	for i in 5:
		var a := TAU * i / 5.0
		_turned("lotus", at + Vector3(cos(a), 0, sin(a)) * r * 0.55, [Vector2(0, -r * 0.2), Vector2(r * 0.30, r * 0.3), Vector2(0, r * 1.15)], 4)


# ---------------------------------------------------------------- floating houses (after the villages of the Tonle Sap)
# Heights are measured from the bank: the water lies at y = -0.18 and the raft decks at 0.12, level with the walkways.

## Teal door, ridge along X, hammock on the porch.
func _raft_house_a() -> void:
	_raft("thatch", "door_teal", false)
	var rows := []
	for i in 9:  # a hammock
		var t := i / 8.0
		var y := 1.10 - 0.42 * sin(t * PI)
		rows.append(PackedVector3Array([Vector3(-1.70 + 1.55 * t, y + 0.05, 0.74), Vector3(-1.70 + 1.55 * t, y - 0.03, 0.98), Vector3(-1.70 + 1.55 * t, y + 0.05, 1.22)]))
	_skin("krama_indigo", rows, true, Vector2(0.45, 0.5))
	_jar(Vector3(1.25, 0.15, 1.15), 0.46)
	_jar(Vector3(1.62, 0.15, 0.95), 0.34, "terracotta")
	_basket(Vector3(0.75, 0.15, 1.25), 0.17)


## Ochre door, ridge along Z, washing on a line.
func _raft_house_b() -> void:
	_raft("thatch_dark", "door_ochre", true)
	_pole("rope", Vector3(-1.78, 1.42, 1.28), Vector3(0.35, 1.42, 1.28), 0.006, -1.0, 4)
	_cane(Vector3(0.35, 0.14, 1.28), Vector3(0.35, 1.50, 1.28), 0.022)
	for wash: Array in [[-1.45, 0.42, 0.62, "krama_red"], [-0.92, 0.50, 0.48, "paper"], [-0.35, 0.38, 0.70, "krama_indigo"]]:
		var rows := []
		for r in 5:
			var y := 1.43 - r * float(wash[2]) / 4.0
			rows.append(PackedVector3Array([Vector3(wash[0] - wash[1] * 0.5, y, 1.28 + 0.02 * r), Vector3(wash[0], y, 1.29 + 0.03 * sin(r * 1.4)), Vector3(wash[0] + wash[1] * 0.5, y, 1.28 + 0.02 * r)]))
		_skin(wash[3], rows, false, Vector2(0.35, 0.45))
	_turned("terracotta", Vector3(1.35, 0.15, 1.05), [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.17, 0.10), Vector2(0.15, 0.15), Vector2(0, 0.13)], 12)  # a clay stove and its pot
	_turned("glaze", Vector3(1.35, 0.28, 1.05), [Vector2(0, 0), Vector2(0.09, 0.0), Vector2(0.14, 0.08), Vector2(0.10, 0.16), Vector2(0.12, 0.18), Vector2(0, 0.17)], 12)
	_basket(Vector3(1.68, 0.15, 1.25), 0.15)


## Teal door, open side with fish drying, herbs in pots.
func _raft_house_c() -> void:
	_raft("thatch", "door_teal", true)
	for x: float in [0.75, 1.80]:
		_cane(Vector3(x, 0.14, 1.22), Vector3(x, 1.28, 1.22), 0.022)
	for y: float in [0.80, 1.24]:
		_cane(Vector3(0.65, y, 1.22), Vector3(1.90, y, 1.22), 0.016)
		for i in 5:
			_fish(Vector3(0.86 + i * 0.21, y - 0.16, 1.24), 0.26, 0.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 3:
		var at := Vector3(-1.72 + i * 0.30, 0.15, 1.27)
		_turned("terracotta", at, [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.11, 0.16), Vector2(0.09, 0.16), Vector2(0, 0.13)], 9)
		_fern(at + Vector3(0, 0.13, 0), 0.24, rng)
	_fish_basket(Vector3(-0.55, 0.15, 1.15))


## 4 x 3 m raft with a hut on it, porch and door on +Z. Leaves _part at "Things". Parts: Raft, Hut, Roof, Things.
func _raft(roof: String, door: String, turned: bool) -> void:
	const DECK := 0.12
	_part = "Raft"
	for z in 7:  # bundled bamboo that carries it
		_pole("pole", Vector3(-2.02 + 0.05 * (z % 2), -0.13, -1.32 + z * 0.44), Vector3(2.00 + 0.05 * (z % 3), -0.13, -1.32 + z * 0.44), 0.135, 0.125, 7)
	for x: float in [-1.75, -0.6, 0.6, 1.75]:
		_box("timber_dark", Vector3(0.10, 0.09, 3.0), Vector3(x, 0.045, 0))
	for i in 12:
		_box("timber", Vector3(3.92 - 0.06 * (i % 3), 0.04, 0.235), Vector3(0.02 * (i % 2), DECK, -1.375 + i * 0.25), Vector3.ZERO, Vector3.BACK)
	_part = "Hut"
	const TOP := 1.72
	var tall := TOP - DECK
	for x: float in [-1.35, 1.35]:
		for z: float in [-1.30, 0.42]:
			_pole("timber_dark", Vector3(x, DECK, z), Vector3(x, TOP + 0.05, z), 0.05, 0.045, 6)
		_box("weave", Vector3(0.04, tall, 1.70), Vector3(x, DECK + tall * 0.5, -0.44))
	_box("weave", Vector3(2.70, tall, 0.04), Vector3(0, DECK + tall * 0.5, -1.30))
	_box("weave", Vector3(1.55, tall, 0.04), Vector3(-0.57, DECK + tall * 0.5, 0.42))
	_box("weave", Vector3(0.35, tall, 0.04), Vector3(1.17, DECK + tall * 0.5, 0.42))
	_box("char", Vector3(0.80, tall, 0.02), Vector3(0.60, DECK + tall * 0.5, 0.36))
	_box(door, Vector3(0.74, 1.32, 0.05), Vector3(0.32, DECK + 0.68, 0.62), Vector3(0, 1.15, 0))  # standing half open
	for x: float in [0.20, 1.00]:
		_box("timber_dark", Vector3(0.07, tall, 0.08), Vector3(x, DECK + tall * 0.5, 0.42))
	_box("char", Vector3(0.50, 0.42, 0.03), Vector3(-0.65, 1.12, 0.435))  # a window with its flap propped
	_box("weave", Vector3(0.54, 0.44, 0.03), Vector3(-0.65, 1.38, 0.58), Vector3(-1.05, 0, 0))
	for y: float in [0.45, 1.05]:
		_box("timber_dark", Vector3(2.74, 0.045, 0.06), Vector3(0, y, -1.31))
	for x: float in [-1.90, 1.90]:
		_cane(Vector3(x, 0.0, 1.38), Vector3(x, 1.55, 1.38), 0.026)
	_part = "Roof"
	const RIDGE := 2.55
	if turned:  # ridge along Z, over the porch
		for side: float in [-1.0, 1.0]:
			_thatch(roof, Vector3(side * 0.03, RIDGE, -0.02), Vector3(side * 1.78, TOP - 0.18, -0.02), 3.05, 2)
		_box("thatch_dark", Vector3(0.40, 0.09, 3.10), Vector3(0, RIDGE + 0.09, -0.02))
		for i in 3:
			_box("weave", Vector3(2.5 * (1.0 - (i + 0.5) / 3.1), 0.27, 0.04), Vector3(0, TOP + 0.11 + i * 0.26, 0.44))
	else:
		_thatch(roof, Vector3(0, RIDGE, -0.42), Vector3(0, TOP - 0.16, -1.68), 3.35, 2)
		_thatch(roof, Vector3(0, RIDGE, -0.46), Vector3(0, 1.48, 1.36), 3.35, 3)
		_box("thatch_dark", Vector3(3.40, 0.09, 0.40), Vector3(0, RIDGE + 0.09, -0.44))
		for x: float in [-1.35, 1.35]:
			for i in 3:
				_box("weave", Vector3(0.04, 0.27, 1.75 * (1.0 - (i + 0.5) / 3.1)), Vector3(x, TOP + 0.11 + i * 0.26, -0.44))
	_part = "Things"
	for i in 3:  # mooring rope on a post
		_ring("rope", Vector3(1.90, 0.34 + i * 0.045, 1.38), Vector3.UP, 0.036, 0.018, 9)


## A small trap lying on deck.
func _fish_basket(at: Vector3) -> void:
	for i in 9:
		var a := TAU * i / 9.0
		_pole("pole", at + Vector3(-0.32, 0.12 + cos(a) * 0.03, sin(a) * 0.03), at + Vector3(0.30, 0.13 + cos(a) * 0.12, sin(a) * 0.12), 0.006, -1.0, 4)
	for t: float in [0.35, 0.7, 1.0]:
		_ring("rope", at + Vector3(-0.32 + 0.62 * t, 0.13, 0), Vector3.RIGHT, 0.03 + 0.09 * t, 0.008, 12)


## Floating cage for live fish, 2 x 2 m. Parts: Frame, Net, Fish.
func _fish_cage() -> void:
	_part = "Frame"
	for side: float in [-1.0, 1.0]:
		for k in 2:
			_pole("pole", Vector3(-1.05, -0.12, side * (0.92 + k * 0.15)), Vector3(1.05, -0.12, side * (0.92 + k * 0.15)), 0.075, -1.0, 7)
			_pole("pole", Vector3(side * (0.92 + k * 0.15), -0.03, -1.05), Vector3(side * (0.92 + k * 0.15), -0.03, 1.05), 0.070, -1.0, 7)
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.98, 0.98]:
			_cane(Vector3(x, -0.4, z), Vector3(x, 0.55, z), 0.024)
			_lash(Vector3(x, -0.02, z), Vector3.UP, 0.05)
	_box("timber", Vector3(0.24, 0.04, 2.0), Vector3(0.55, 0.06, 0))  # the plank for feeding them
	_part = "Net"
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var at := -0.88 + i * 0.22
			_pole("net", Vector3(at, -0.05, side * 0.90), Vector3(at + 0.10, 0.36 - 0.05 * absf(sin(i * 1.3)), side * 0.96), 0.005, -1.0, 3)
			_pole("net", Vector3(side * 0.90, -0.05, at), Vector3(side * 0.96, 0.36 - 0.05 * absf(sin(i * 1.7)), at + 0.10), 0.005, -1.0, 3)
		for y: float in [0.12, 0.33]:
			_pole("net", Vector3(-0.96, y, side * 0.95), Vector3(0.96, y, side * 0.95), 0.006, -1.0, 3)
			_pole("net", Vector3(side * 0.95, y, -0.96), Vector3(side * 0.95, y, 0.96), 0.006, -1.0, 3)
	_part = "Fish"
	for spot: Array in [[-0.45, -0.35, 0.4], [-0.10, 0.30, 2.2], [0.15, -0.15, 1.2], [-0.55, 0.45, -0.7], [0.05, 0.65, 0.1]]:
		_fish(Vector3(spot[0], -0.165, spot[1]), 0.30, spot[2])


## Cast net hung up to dry, 2.2 m wide. Parts: Frame, Net.
func _net_rack() -> void:
	_part = "Frame"
	for x: float in [-1.05, 1.05]:
		_cane(Vector3(x, 0, -0.05), Vector3(x, 1.85, 0), 0.030)
	_cane(Vector3(-1.18, 1.78, 0), Vector3(1.18, 1.78, 0), 0.026)
	_part = "Net"
	var spot := func(u: float, v: float) -> Vector3:  # the hanging sheet: sags at the top, gathers below
		return Vector3((u - 0.5) * lerpf(2.0, 1.5, v), 1.76 - 0.10 * sin(u * PI * 3.0) * (1.0 - v) - v * (1.25 - 0.15 * cos(u * 9.0)), 0.05 + 0.16 * sin(u * 8.0) * v)
	for i in 15:
		for j in 6:
			_pole("net", spot.call(i / 14.0, j / 6.0), spot.call(clampf((i + (1 if j % 2 == 0 else 0)) / 14.0, 0.0, 1.0), (j + 1) / 6.0), 0.006, -1.0, 3)
			if i < 14:
				_pole("net", spot.call((i + 1) / 14.0, j / 6.0), spot.call((i + (0 if j % 2 == 0 else 1)) / 14.0, (j + 1) / 6.0), 0.006, -1.0, 3)
	for i in 8:  # lead weights along the hem
		var at: Vector3 = spot.call((i + 0.5) / 8.0, 1.0)
		_pole("glaze", at, at + Vector3(0, -0.06, 0), 0.016, -1.0, 5)
	_basket(Vector3(0.70, 0, 0.35), 0.20)


## Four ducks on the water. Part: Ducks.
func _ducks() -> void:
	_part = "Ducks"
	for duck: Array in [[0.0, 0.0, 0.3], [0.55, 0.35, 0.5], [-0.45, 0.50, 0.1], [0.15, 0.95, 0.4]]:
		var turn := Basis(Vector3.UP, duck[2])
		var at := Vector3(duck[0], -0.13, duck[1])
		var body := SphereMesh.new()
		body.radius = 0.5
		body.height = 1.0
		body.radial_segments = 9
		body.rings = 5
		var mat := "duck" if duck[0] != 0.0 else "duck_dark"
		_put(mat, body, Transform3D(turn.scaled_local(Vector3(0.18, 0.15, 0.32)), at), Vector3.BACK, Vector3.RIGHT)
		_put(mat, body, Transform3D(turn.scaled_local(Vector3(0.09, 0.09, 0.11)), at + turn * Vector3(0, 0.17, 0.15)), Vector3.BACK, Vector3.RIGHT)
		_pole(mat, at + turn * Vector3(0, 0.03, 0.11), at + turn * Vector3(0, 0.15, 0.14), 0.032, 0.028, 6)
		_pole("custard", at + turn * Vector3(0, 0.165, 0.19), at + turn * Vector3(0, 0.155, 0.26), 0.018, 0.012, 5)
		_pole(mat, at + turn * Vector3(0, 0.03, -0.13), at + turn * Vector3(0, 0.08, -0.21), 0.035, 0.008, 5)


# ---------------------------------------------------------------- the market (later Khmer tradition, see docs/art/props.md)

## Low counter of planks under a krama awning, 2.2 x 1.4 m, front on +Z. Leaves _part at "Food".
func _stall(cloth: String) -> void:
	_part = "Frame"
	for x: float in [-1.02, 1.02]:
		_cane(Vector3(x, 0, 0.60), Vector3(x, 1.95, 0.62), 0.036)
		_cane(Vector3(x, 0, -0.60), Vector3(x, 2.25, -0.60), 0.036)
		_cane(Vector3(x, 2.22, -0.66), Vector3(x, 1.92, 0.76), 0.026)
		_pole("timber_dark", Vector3(x * 0.92, 0, 0.36), Vector3(x * 0.92, 0.60, 0.36), 0.045)
		_pole("timber_dark", Vector3(x * 0.92, 0, -0.30), Vector3(x * 0.92, 0.60, -0.30), 0.045)
	for z: float in [-0.62, 0.70]:
		_cane(Vector3(-1.14, 2.23 if z < 0.0 else 1.95, z), Vector3(1.14, 2.23 if z < 0.0 else 1.95, z), 0.030)
	for i in 4:
		_box("timber", Vector3(2.0, 0.045, 0.215), Vector3(0, 0.62, -0.31 + i * 0.225))
	_box("timber", Vector3(0.62, 0.05, 0.26), Vector3(-0.35, 0.24, 1.02))  # a stool for whoever eats
	for x: float in [-0.58, -0.12]:
		_box("timber_dark", Vector3(0.05, 0.22, 0.22), Vector3(x, 0.11, 1.02))
	_part = "Awning"
	var rows := []
	for i in 9:
		var t := i / 8.0
		var row := PackedVector3Array()
		for j in 9:
			var u := j / 8.0
			var sag := sin(u * PI) * 0.10 + sin(t * PI) * 0.05
			row.append(Vector3(lerpf(-1.12, 1.12, u), lerpf(2.27, 1.99, t) - sag, lerpf(-0.64, 0.78, t)))
		rows.append(row)
	var hem := PackedVector3Array()  # the front edge hangs down
	for j in 9:
		hem.append(rows[8][j] + Vector3(0, -0.20 - 0.03 * (j % 2), 0.02))
	rows.append(hem)
	_skin(cloth, rows, false, Vector2(0.30, 0.47))
	_part = "Food"


## Rice noodles (num banh chok): coils on trays, green fish gravy, herbs, bowls.
func _noodle_stall() -> void:
	_stall("krama_indigo")
	_tray(Vector3(-0.62, 0.645, 0.05), 0.30)
	for i in 7:  # coils of noodle
		var a := TAU * i / 6.0
		var at := Vector3(-0.62, 0.70, 0.05) + (Vector3(cos(a), 0, sin(a)) * 0.17 if i < 6 else Vector3(0, 0.02, 0))
		_ring("noodle", at, Vector3.UP, 0.045, 0.026, 10)
		_ring("noodle", at + Vector3(0, 0.03, 0), Vector3.UP, 0.028, 0.022, 8)
	_turned("terracotta", Vector3(0.08, 0.645, 0.0), [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.20, 0.09), Vector2(0.20, 0.17), Vector2(0.17, 0.21), Vector2(0.18, 0.23), Vector2(0.155, 0.23), Vector2(0.15, 0.19)], 16)
	_turned("gravy", Vector3(0.08, 0.83, 0.0), [Vector2(0.158, 0), Vector2(0.0, 0.004)], 16)
	_pole("timber", Vector3(0.12, 0.80, 0.02), Vector3(0.36, 1.02, 0.10), 0.011, -1.0, 5)
	_basket(Vector3(0.64, 0.645, -0.12), 0.17)
	_heap("herb", Vector3(0.64, 0.80, -0.12), 0.13, 9)
	_basket(Vector3(0.72, 0.645, 0.24), 0.12)
	_heap("leaf", Vector3(0.72, 0.755, 0.24), 0.09, 8)
	for i in 4:
		_bowl(Vector3(0.36, 0.645 + i * 0.030, 0.28))
	_bowl(Vector3(-0.18, 0.645, 0.30))
	_heap("noodle", Vector3(-0.18, 0.685, 0.30), 0.045, 5)
	_jar(Vector3(0.80, 0, 0.98), 0.44)


## Fresh fish on leaves, dried fish on a line, jars of prahok.
func _fish_stall() -> void:
	_stall("krama_red")
	for tray: Array in [[-0.58, 5], [0.10, 4]]:
		_box("leaf", Vector3(0.58, 0.012, 0.56), Vector3(tray[0], 0.652, 0.03))
		for i: int in tray[1]:
			_fish(Vector3(tray[0], 0.695, -0.17 + i * 0.105), 0.42 - 0.04 * (i % 2), 0.10 * (i % 3 - 1))
	for i in 3:
		_turned("glaze", Vector3(0.62 + 0.20 * (i % 2), 0.645, -0.22 + i * 0.21), [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.10, 0.10), Vector2(0.085, 0.17), Vector2(0.092, 0.19), Vector2(0.072, 0.19), Vector2(0.07, 0.15)], 12)
		_turned("prahok", Vector3(0.62 + 0.20 * (i % 2), 0.812, -0.22 + i * 0.21), [Vector2(0.076, 0), Vector2(0.0, 0.012)], 12)
	_pole("rope", Vector3(-1.0, 1.55, -0.58), Vector3(1.0, 1.55, -0.58), 0.006, -1.0, 4)
	for i in 8:
		_fish(Vector3(-0.80 + i * 0.23, 1.40, -0.57), 0.28, 0.0, true)
	_basket(Vector3(0.62, 0, 1.0), 0.24)
	for i in 4:
		_fish(Vector3(0.56 + 0.05 * i, 0.27 + 0.015 * i, 0.93 + 0.05 * i), 0.34, 0.6 * i)


## Sticky rice in banana leaf (num ansom), fish amok in leaf cups, palm sugar.
func _sweets_stall() -> void:
	_stall("krama_indigo")
	for layer in 3:
		for i in 5 - layer:
			var at := Vector3(-0.64, 0.70 + layer * 0.082, -0.20 + i * 0.102 + layer * 0.051)
			_pole("leaf", at + Vector3(-0.17, 0, 0), at + Vector3(0.17, 0, 0), 0.050, -1.0, 9)
			for x: float in [-0.11, 0.0, 0.11]:
				_pole("rope", at + Vector3(x - 0.006, 0, 0), at + Vector3(x + 0.006, 0, 0), 0.053, -1.0, 9)
	_tray(Vector3(0.02, 0.645, 0.06), 0.28)
	for i in 7:
		var a := TAU * i / 6.0
		var at := Vector3(0.02, 0.665, 0.06) + (Vector3(cos(a), 0, sin(a)) * 0.175 if i < 6 else Vector3.ZERO)
		_turned("leaf", at, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.068, 0.055), Vector2(0.060, 0.050)], 4)  # four folded corners
		_turned("custard", at + Vector3(0, 0.042, 0), [Vector2(0.060, 0), Vector2(0.03, 0.018), Vector2(0.0, 0.020)], 8)
	for stack in 4:
		for i in 5 - stack % 2:
			_pole("palm_sugar", Vector3(0.52 + 0.14 * (stack % 2), 0.648 + i * 0.026, -0.12 + 0.15 * (stack / 2)), Vector3(0.52 + 0.14 * (stack % 2), 0.670 + i * 0.026, -0.12 + 0.15 * (stack / 2)), 0.060, -1.0, 12)
	_box("leaf", Vector3(0.36, 0.010, 0.18), Vector3(0.60, 0.650, 0.30))
	for i in 3:
		_pole("noodle", Vector3(0.48 + i * 0.12, 0.658, 0.30), Vector3(0.48 + i * 0.12, 0.690, 0.30), 0.045, 0.036, 9)
	_jar(Vector3(0.80, 0, 0.98), 0.40, "terracotta")


## Krama scarves over a rail. Parts: Frame, Cloth.
func _krama_rack() -> void:
	_part = "Frame"
	for x: float in [-0.88, 0.88]:
		for z: float in [-0.30, 0.30]:
			_cane(Vector3(x, 0, z), Vector3(x, 1.72, -z * 0.12), 0.026)
		_lash(Vector3(x, 1.55, 0), Vector3.UP, 0.045)
	_cane(Vector3(-0.98, 1.60, 0), Vector3(0.98, 1.60, 0), 0.026)
	_part = "Cloth"
	for i in 5:
		var x := -0.66 + i * 0.33
		var drop := 0.72 + 0.10 * (i % 3)
		var rows := []
		for r in 9:  # from the front hem over the rail to the back hem
			var t := r / 8.0 * 2.0 - 1.0
			var row := PackedVector3Array()
			for c in 5:
				var u := c / 4.0 - 0.5
				var fold := 0.018 * sin(u * 14.0 + i) * absf(t)
				row.append(Vector3(x + u * 0.27, 1.632 - pow(absf(t), 1.0) * drop, -signf(t) * (0.030 + 0.035 * absf(t)) + fold if r != 4 else 0.0))
			rows.append(row)
		_skin("krama_red" if i % 2 == 0 else "krama_indigo", rows, false, Vector2(0.42, 0.14))


## Khleng ek, the kite with a humming bow, flying about 6 m up on its string. Parts: Kite, String.
func _kite() -> void:
	_part = "Kite"
	const C := Vector3(0, 6.0, -2.6)
	var tilt := Basis(Vector3.RIGHT, -0.55)
	# Upper wing a wide crescent, lower wing a smaller one, joined by the body: (material, height, half width, depth, horns).
	for wing: Array in [["paper", 0.22, 0.95, 0.34, 0.26], ["paper_ochre", -0.30, 0.48, 0.24, 0.12]]:
		var rows := []
		for i in 17:
			var t := i / 16.0 * 2.0 - 1.0
			var middle: float = wing[1] + wing[4] * t * t
			var deep: float = wing[3] * (1.0 - t * t) + 0.02
			rows.append(PackedVector3Array([C + tilt * Vector3(t * wing[2], middle + deep * 0.5, 0), C + tilt * Vector3(t * wing[2], middle - deep * 0.5, 0)]))
		_skin(wing[0], rows)
	_skin("paper", [
		PackedVector3Array([C + tilt * Vector3(-0.13, 0.14, 0.004), C + tilt * Vector3(-0.10, -0.62, 0.004)]),
		PackedVector3Array([C + tilt * Vector3(0.13, 0.14, 0.004), C + tilt * Vector3(0.10, -0.62, 0.004)])])
	for i in 3:  # tails
		var rows := []
		for r in 12:
			var y := -0.55 - r * 0.13
			var sway := sin(r * 0.8 + i) * 0.06
			rows.append(PackedVector3Array([C + tilt * Vector3((i - 1) * 0.17 + sway - 0.03, y, 0), C + tilt * Vector3((i - 1) * 0.17 + sway + 0.03, y, 0)]))
		_skin("paper_ochre" if i == 1 else "paper", rows)
	_pole("pole", C + tilt * Vector3(0, 0.62, -0.01), C + tilt * Vector3(0, -0.60, -0.01), 0.012, -1.0, 5)
	var last := C + tilt * Vector3(-0.42, 0.52, 0.02)
	for i in range(1, 9):  # the humming bow across the top
		var t := i / 8.0 * 2.0 - 1.0
		var next := C + tilt * Vector3(t * 0.42, 0.52 + 0.16 * (1.0 - t * t), 0.02)
		_pole("pole", last, next, 0.010, -1.0, 5)
		last = next
	_pole("rope", C + tilt * Vector3(-0.42, 0.52, 0.02), last, 0.004, -1.0, 4)
	_part = "String"
	var from := Vector3(0, 0.35, 0)
	for i in range(1, 9):
		var t := i / 8.0
		var to := Vector3(0, 0.35, 0).lerp(C, t) + Vector3(0, -0.30 * sin(t * PI), 0)
		_pole("rope", from, to, 0.005, -1.0, 4)
		from = to
	_pole("timber_dark", Vector3.ZERO, Vector3(0, 0.42, 0), 0.028)  # tied to a peg


## A board hung from a post, 1.1 x 0.36 m, face on +Z. The Khmer text is a Label3D, so it stays editable.
func _sign() -> void:
	_part = "Frame"
	_pole("timber_dark", Vector3(-0.72, 0, 0), Vector3(-0.72, 2.45, 0), 0.055, 0.045)
	_pole("timber_dark", Vector3(-0.86, 2.30, 0), Vector3(0.66, 2.30, 0), 0.036)
	_pole("timber_dark", Vector3(-0.72, 1.95, 0), Vector3(-0.38, 2.29, 0), 0.026)
	for x: float in [-0.42, 0.50]:
		_pole("rope", Vector3(x, 2.30, 0), Vector3(x, 2.10, 0), 0.010, -1.0, 5)
	_part = "Board"
	_box("timber", Vector3(1.10, 0.36, 0.045), Vector3(0.04, 1.93, 0))
	for y: float in [1.76, 2.10]:
		_box("timber_dark", Vector3(1.14, 0.035, 0.06), Vector3(0.04, y, 0))


# ---------------------------------------------------------------- shared small things

func _tray(at: Vector3, r: float) -> void:
	_turned("weave", at, [Vector2(0, 0), Vector2(r, 0), Vector2(r * 1.06, 0.035), Vector2(r, 0.035), Vector2(r * 0.95, 0.012), Vector2(0, 0.012)], 16)


func _bowl(at: Vector3) -> void:
	_turned("terracotta", at, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.066, 0.045), Vector2(0.060, 0.045), Vector2(0.028, 0.010), Vector2(0, 0.010)], 9)


## A loose pile of small lumps.
func _heap(mat: String, at: Vector3, r: float, count: int) -> void:
	for i in count:
		var a := i * 2.4
		var out := r * sqrt(float(i) / count)
		var ball := SphereMesh.new()
		ball.radius = r * 0.42
		ball.height = r * 0.55
		ball.radial_segments = 6
		ball.rings = 3
		_put(mat, ball, Transform3D(Basis.from_euler(Vector3(0.4 * sin(a), a, 0.3)), at + Vector3(cos(a) * out, r * 0.30 * (1.0 - out / r), sin(a) * out)), Vector3.RIGHT, Vector3.BACK)


## A fish lying along X, or hanging head down to dry.
func _fish(at: Vector3, long: float, yaw := 0.0, hanging := false) -> void:
	var turn := Basis(Vector3.UP, yaw) if not hanging else Basis(Vector3.BACK, PI * 0.5)
	var body := SphereMesh.new()
	body.radius = 0.5
	body.height = 1.0
	body.radial_segments = 8
	body.rings = 5
	var mat := "prahok" if hanging else "fish"
	var size := Vector3(long * 0.82, long * 0.26, long * 0.15) if hanging else Vector3(long * 0.82, long * 0.15, long * 0.24)
	_put(mat, body, Transform3D(turn.scaled_local(size), at), Vector3.RIGHT, Vector3.UP)
	var tail := PrismMesh.new()
	tail.size = Vector3(long * 0.22, long * 0.20, 0.012)
	var flat := Basis(Vector3.RIGHT, PI * 0.5) if not hanging else Basis.IDENTITY
	_put(mat, tail, Transform3D(turn * flat * Basis(Vector3.BACK, -PI * 0.5), at + turn * Vector3(long * 0.46, 0, 0)), Vector3.RIGHT, Vector3.UP)


func _jar(at: Vector3, tall: float, mat := "glaze") -> void:
	var profile: Array[Vector2] = []
	for p: Array in [[0.0, 0.0], [0.17, 0.0], [0.19, 0.03], [0.27, 0.30], [0.335, 0.55], [0.34, 0.66], [0.29, 0.79], [0.17, 0.87], [0.145, 0.92],
		[0.19, 0.985], [0.19, 1.0], [0.15, 1.0], [0.12, 0.93], [0.11, 0.86], [0.0, 0.84]]:
		profile.append(Vector2(p[0], p[1]) * tall)
	_turned(mat, at, profile, 14)


func _basket(at: Vector3, r: float) -> void:
	_turned("weave", at, [Vector2(0.0, 0.0), Vector2(r * 0.72, 0.0), Vector2(r * 0.95, r * 0.7), Vector2(r, r * 1.25), Vector2(r * 0.92, r * 1.25), Vector2(r * 0.80, r * 0.45), Vector2(0.0, r * 0.40)], 12)
	_ring("rope", at + Vector3(0, r * 1.25, 0), Vector3.UP, r * 0.96, 0.014, 14)


func _save(prop: String, text := "") -> void:
	var root := Node3D.new()
	root.name = prop.to_pascal_case()
	var triangles := 0
	for part: String in _parts:
		var mesh := ArrayMesh.new()
		for mat: String in _parts[part]:
			var st: SurfaceTool = _parts[part][mat]
			st.index()
			st.generate_tangents()
			st.set_material(_materials[mat])
			st.commit(mesh, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			triangles += mesh.surface_get_array_index_len(mesh.get_surface_count() - 1) / 3
		_add_part(root, part, mesh)
	if prop == "relief_bay":
		var plate := BoxMesh.new()
		plate.size = Vector3(1.8, 1.8, 0.10)
		_add_part(root, "Plate", plate)
		root.get_node("Plate").position = Vector3(0, 1.57, 0.03)
		AssetLoader.set_relief(root, "rough")
	if text != "":
		var label := Label3D.new()
		label.name = "Text"
		label.text = text
		label.font = load("res://scenes/props/materials/sign_font.tres")
		label.font_size = 96
		label.outline_size = 0
		label.pixel_size = 0.0021
		label.modulate = Color(0.93, 0.85, 0.66)
		label.shaded = true
		label.double_sided = false
		label.position = Vector3(0.04, 1.93, 0.026)
		root.add_child(label)
		label.owner = root
	if AFLOAT.has(prop):
		_set_afloat(root, AFLOAT[prop])
	var scene := PackedScene.new()
	scene.pack(root)
	var error := ResourceSaver.save(scene, "%s/%s.tscn" % [OUT, prop])
	print("%s: %d parts, %d triangles, saved %s" % [prop, root.get_child_count(), triangles, error_string(error)])
	root.free()


## Hangs the parts under a node "Float" that rises, falls and tilts a little, for ever.
func _set_afloat(root: Node3D, seconds: float) -> void:
	var float_node := Node3D.new()
	float_node.name = "Float"
	for part in root.get_children():
		part.owner = null
		part.reparent(float_node, false)
	root.add_child(float_node)
	float_node.owner = root
	for part in float_node.get_children():
		part.owner = root
	var bob := Animation.new()
	bob.length = seconds
	bob.loop_mode = Animation.LOOP_LINEAR
	for track: Array in [["Float:position:y", 0.022, 0.0], ["Float:rotation:z", 0.007, 0.8], ["Float:rotation:x", 0.005, 2.1]]:
		var id := bob.add_track(Animation.TYPE_VALUE)
		bob.track_set_path(id, track[0])
		bob.track_set_interpolation_type(id, Animation.INTERPOLATION_CUBIC)
		for i in 9:
			bob.track_insert_key(id, seconds * i / 8.0, track[1] * sin(TAU * i / 8.0 + track[2]))
	var library := AnimationLibrary.new()
	library.add_animation("bob", bob)
	var player := AnimationPlayer.new()
	player.name = "Bob"
	player.add_animation_library("", library)
	player.autoplay = "bob"
	root.add_child(player)
	player.owner = root


func _add_part(root: Node3D, part: String, mesh: Mesh) -> void:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh
	root.add_child(node)
	node.owner = root
