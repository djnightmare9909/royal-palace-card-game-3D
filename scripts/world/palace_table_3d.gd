class_name PalaceTable3D
extends Node3D

signal card_clicked(card_data: CardData, double_clicked: bool)
signal card_hovered(card_data: CardData)
signal discard_pile_clicked()

const TABLE_Y := 0.82
const TABLE_RADIUS := 1.56
const FELT_RADIUS := 1.36

const DRAW_PILE_POS := Vector3(-0.34, TABLE_Y + 0.008, -0.04)
const DISCARD_PILE_POS := Vector3(0.0, TABLE_Y + 0.008, -0.04)
const BURN_PILE_POS := Vector3(0.42, TABLE_Y + 0.008, -0.06)

enum CameraPreset { ROYAL_SEAT, TABLE_OVERVIEW, CANDLE_CLOSEUP }

var camera_preset: int = CameraPreset.ROYAL_SEAT
var menu_orbit_active: bool = true
var card_back_style: String = "red"
var speed_multiplier: float = 1.0

var camera: Camera3D
var _camera_pivot: Node3D
var _cards_root: Node3D
var _props_root: Node3D
var _chairs_root: Node3D
var _candle_lights: Array[OmniLight3D] = []
var _candle_base_energies: Array[float] = []
var _discard_ring_mat: StandardMaterial3D
var _discard_collider: StaticBody3D
var _burn_particles: GPUParticles3D
var _reset_particles: GPUParticles3D
var _victory_particles: GPUParticles3D
var _seat_rings: Array[MeshInstance3D] = []
var _seat_ring_mats: Array[StandardMaterial3D] = []

var _card_nodes: Dictionary = {} # card_id (int) -> Card3D
var _hovered_card: Card3D = null
var _last_clicked_card_id: int = -1
var _last_click_time_ms: int = 0

var _orbit_angle: float = 0.0
var _flicker_t: float = 0.0
var _discard_urgent_pulse: bool = false
var _active_seat_index: int = -1
var _current_player_count: int = 4

var _cam_target_pos: Vector3 = Vector3(0.0, 2.24, 2.08)
var _cam_target_look: Vector3 = Vector3(0.0, 0.86, 0.16)


func _ready() -> void:
	_cards_root = Node3D.new()
	_cards_root.name = "CardsRoot"
	add_child(_cards_root)

	_props_root = Node3D.new()
	_props_root.name = "PropsRoot"
	add_child(_props_root)

	_chairs_root = Node3D.new()
	_chairs_root.name = "ChairsRoot"
	add_child(_chairs_root)

	_build_environment_and_lighting()
	_build_palace_hall_and_table()
	_load_open_source_3d_props()
	_build_particles()
	_build_camera()
	_rebuild_chairs(4)
	_build_showcase_menu_cards()


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _build_environment_and_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	var hdri := _load_tex("res://assets/hdri/ballroom_2k.hdr")
	if hdri != null:
		sky_mat.panorama = hdri
	sky_mat.energy_multiplier = 0.58
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.65
	env.ssao_enabled = true
	env.ssao_radius = 0.32
	env.ssao_intensity = 1.0

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Warm overhead chandelier key spotlight casting crisp soft shadows onto the felt
	var key_light := SpotLight3D.new()
	key_light.position = Vector3(0.0, 3.65, 0.25)
	key_light.rotation_degrees = Vector3(-86.0, 0.0, 0.0)
	key_light.light_color = Color(1.0, 0.94, 0.84)
	key_light.light_energy = 2.45
	key_light.spot_range = 8.5
	key_light.spot_angle = 56.0
	key_light.spot_attenuation = 0.85
	key_light.shadow_enabled = true
	key_light.shadow_bias = 0.02
	key_light.shadow_blur = 1.8
	add_child(key_light)

	# Soft warm fill from player's side so hand cards are crisp without specular glare
	var hand_fill := OmniLight3D.new()
	hand_fill.position = Vector3(0.0, 1.95, 1.95)
	hand_fill.light_color = Color(1.0, 0.97, 0.92)
	hand_fill.light_energy = 0.48
	hand_fill.omni_range = 4.2
	add_child(hand_fill)

	# Cool palace window rim light for sculptural depth on brass and walnut
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-42.0, 145.0, 0.0)
	rim.light_color = Color(0.84, 0.90, 1.0)
	rim.light_energy = 0.28
	rim.shadow_enabled = false
	add_child(rim)


func _build_palace_hall_and_table() -> void:
	# 1. Herringbone Parquet Ballroom Floor (Poly Haven CC0 PBR)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(36.0, 36.0)
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = _load_tex("res://assets/textures/herringbone_parquet/herringbone_parquet_Diffuse.jpg")
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = _load_tex("res://assets/textures/herringbone_parquet/herringbone_parquet_nor_gl.jpg")
	floor_mat.normal_scale = 0.8
	floor_mat.roughness_texture = _load_tex("res://assets/textures/herringbone_parquet/herringbone_parquet_Rough.jpg")
	floor_mat.roughness = 0.58
	floor_mat.uv1_scale = Vector3(16.0, 16.0, 1.0)
	floor_mesh.material_override = floor_mat
	add_child(floor_mesh)

	# Royal crimson & gold woven circular rug under the table
	var rug := MeshInstance3D.new()
	var rug_cyl := CylinderMesh.new()
	rug_cyl.top_radius = 2.85
	rug_cyl.bottom_radius = 2.88
	rug_cyl.height = 0.012
	rug_cyl.radial_segments = 48
	rug.mesh = rug_cyl
	rug.position = Vector3(0.0, 0.006, 0.0)
	var rug_mat := StandardMaterial3D.new()
	rug_mat.albedo_texture = _load_tex("res://assets/textures/velour_velvet/velour_velvet_Diffuse.jpg")
	rug_mat.albedo_color = Color(0.42, 0.07, 0.11)
	rug_mat.normal_enabled = true
	rug_mat.normal_texture = _load_tex("res://assets/textures/velour_velvet/velour_velvet_nor_gl.jpg")
	rug_mat.roughness = 0.92
	rug_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)
	rug.material_override = rug_mat
	add_child(rug)

	# Gold border ring on the rug
	var rug_trim := MeshInstance3D.new()
	var rug_torus := TorusMesh.new()
	rug_torus.inner_radius = 2.66
	rug_torus.outer_radius = 2.74
	rug_torus.rings = 48
	rug_torus.ring_segments = 12
	rug_trim.mesh = rug_torus
	rug_trim.scale = Vector3(1.0, 0.18, 1.0)
	rug_trim.position = Vector3(0.0, 0.012, 0.0)
	rug_trim.material_override = _make_gold_material(0.28)
	add_child(rug_trim)

	# 2. Shared Walnut PBR Material (Poly Haven CC0)
	var walnut_mat := StandardMaterial3D.new()
	walnut_mat.albedo_texture = _load_tex("res://assets/textures/american_walnut_veneer/american_walnut_veneer_Diffuse.jpg")
	walnut_mat.albedo_color = Color(0.65, 0.48, 0.36)
	walnut_mat.normal_enabled = true
	walnut_mat.normal_texture = _load_tex("res://assets/textures/american_walnut_veneer/american_walnut_veneer_nor_gl.jpg")
	walnut_mat.normal_scale = 0.65
	walnut_mat.roughness_texture = _load_tex("res://assets/textures/american_walnut_veneer/american_walnut_veneer_Rough.jpg")
	walnut_mat.roughness = 0.34
	walnut_mat.clearcoat_enabled = true
	walnut_mat.clearcoat = 0.45
	walnut_mat.clearcoat_roughness = 0.22
	walnut_mat.uv1_scale = Vector3(3.0, 3.0, 1.0)

	var gold_mat := _make_gold_material(0.24)

	# Pedestal base & carved column
	var ped_base := MeshInstance3D.new()
	var pb_cyl := CylinderMesh.new()
	pb_cyl.top_radius = 0.56
	pb_cyl.bottom_radius = 0.72
	pb_cyl.height = 0.12
	pb_cyl.radial_segments = 8
	ped_base.mesh = pb_cyl
	ped_base.position = Vector3(0.0, 0.06, 0.0)
	ped_base.material_override = walnut_mat
	add_child(ped_base)

	var ped_col := MeshInstance3D.new()
	var pc_cyl := CylinderMesh.new()
	pc_cyl.top_radius = 0.34
	pc_cyl.bottom_radius = 0.44
	pc_cyl.height = 0.66
	pc_cyl.radial_segments = 16
	ped_col.mesh = pc_cyl
	ped_col.position = Vector3(0.0, 0.42, 0.0)
	ped_col.material_override = walnut_mat
	add_child(ped_col)

	# Table under-apron (positioned safely below felt to guarantee zero z-fighting!)
	var apron := MeshInstance3D.new()
	var ap_cyl := CylinderMesh.new()
	ap_cyl.top_radius = TABLE_RADIUS
	ap_cyl.bottom_radius = TABLE_RADIUS - 0.08
	ap_cyl.height = 0.12
	ap_cyl.radial_segments = 8
	apron.mesh = ap_cyl
	apron.position = Vector3(0.0, TABLE_Y - 0.085, 0.0)
	apron.rotation_degrees = Vector3(0.0, 22.5, 0.0)
	apron.material_override = walnut_mat
	add_child(apron)

	# Lush Royal Casino Emerald Velvet Surface (Poly Haven velour_velvet normal + roughness PBR)
	var felt := MeshInstance3D.new()
	var felt_cyl := CylinderMesh.new()
	felt_cyl.top_radius = FELT_RADIUS
	felt_cyl.bottom_radius = FELT_RADIUS
	felt_cyl.height = 0.024
	felt_cyl.radial_segments = 8
	felt.mesh = felt_cyl
	felt.position = Vector3(0.0, TABLE_Y - 0.012, 0.0)
	felt.rotation_degrees = Vector3(0.0, 22.5, 0.0)
	var felt_mat := StandardMaterial3D.new()
	felt_mat.albedo_color = Color(0.055, 0.34, 0.20) # Rich emerald royal casino baize
	felt_mat.normal_enabled = true
	felt_mat.normal_texture = _load_tex("res://assets/textures/velour_velvet/velour_velvet_nor_gl.jpg")
	felt_mat.normal_scale = 0.65
	felt_mat.roughness_texture = _load_tex("res://assets/textures/velour_velvet/velour_velvet_Rough.jpg")
	felt_mat.roughness = 0.92
	felt_mat.metallic_specular = 0.08
	felt_mat.uv1_scale = Vector3(5.0, 5.0, 1.0)
	felt.material_override = felt_mat
	add_child(felt)

	# Sculpted Octagonal Raised Walnut Rim (8 segments around perimeter)
	for i in range(8):
		var angle := (float(i) / 8.0) * TAU
		var side_len := 2.0 * TABLE_RADIUS * tan(PI / 8.0) + 0.04
		var mid_r := (FELT_RADIUS + TABLE_RADIUS) * 0.5 - 0.025
		var rail := MeshInstance3D.new()
		var rail_box := BoxMesh.new()
		rail_box.size = Vector3(side_len, 0.068, 0.21)
		rail.mesh = rail_box
		rail.position = Vector3(sin(angle) * mid_r, TABLE_Y + 0.016, cos(angle) * mid_r)
		rail.rotation.y = angle
		rail.material_override = walnut_mat
		add_child(rail)

		# Antique gold inner inlay trim strip along every side
		var trim := MeshInstance3D.new()
		var trim_box := BoxMesh.new()
		trim_box.size = Vector3(side_len * 0.86, 0.018, 0.018)
		trim.mesh = trim_box
		var trim_r := FELT_RADIUS - 0.05
		trim.position = Vector3(sin(angle) * trim_r, TABLE_Y + 0.008, cos(angle) * trim_r)
		trim.rotation.y = angle
		trim.material_override = gold_mat
		add_child(trim)

	# Gold inlaid center decorative ring
	var center_ring := MeshInstance3D.new()
	var cr_torus := TorusMesh.new()
	cr_torus.inner_radius = 0.54
	cr_torus.outer_radius = 0.562
	cr_torus.rings = 64
	cr_torus.ring_segments = 12
	center_ring.mesh = cr_torus
	center_ring.scale = Vector3(1.0, 0.22, 1.0)
	center_ring.position = Vector3(0.0, TABLE_Y + 0.002, -0.04)
	center_ring.material_override = gold_mat
	add_child(center_ring)

	# Active Discard Pile glowing ring + clickable collider (for picking up pile when stuck!)
	var discard_ring := MeshInstance3D.new()
	var dr_torus := TorusMesh.new()
	dr_torus.inner_radius = 0.145
	dr_torus.outer_radius = 0.165
	dr_torus.rings = 40
	dr_torus.ring_segments = 10
	discard_ring.mesh = dr_torus
	discard_ring.scale = Vector3(1.0, 0.25, 1.0)
	discard_ring.position = Vector3(DISCARD_PILE_POS.x, TABLE_Y + 0.004, DISCARD_PILE_POS.z)
	_discard_ring_mat = _make_gold_material(0.22)
	_discard_ring_mat.emission_enabled = true
	_discard_ring_mat.emission = Color(0.88, 0.72, 0.24)
	_discard_ring_mat.emission_energy_multiplier = 0.4
	discard_ring.material_override = _discard_ring_mat
	add_child(discard_ring)

	_discard_collider = StaticBody3D.new()
	_discard_collider.set_meta("is_discard_pile", true)
	_discard_collider.collision_layer = 2
	_discard_collider.collision_mask = 0
	_discard_collider.position = Vector3(DISCARD_PILE_POS.x, TABLE_Y + 0.05, DISCARD_PILE_POS.z)
	var dc_shape := CollisionShape3D.new()
	var dc_box := BoxShape3D.new()
	dc_box.size = Vector3(0.26, 0.16, 0.32)
	dc_shape.shape = dc_box
	_discard_collider.add_child(dc_shape)
	add_child(_discard_collider)

	# Draw pile & Burn pile subtle recessed gold frame markers + inlaid felt labels
	_add_zone_frame(DRAW_PILE_POS, Color(0.85, 0.72, 0.34), 0.35)
	_add_zone_frame(BURN_PILE_POS, Color(0.82, 0.38, 0.16), 0.28)
	_add_felt_label("DRAW PILE", DRAW_PILE_POS + Vector3(0.0, 0.0, 0.185), Color(0.92, 0.82, 0.48, 0.85))
	_add_felt_label("DISCARD", DISCARD_PILE_POS + Vector3(0.0, 0.0, 0.195), Color(0.98, 0.88, 0.45, 0.92))
	_add_felt_label("BURNED", BURN_PILE_POS + Vector3(0.0, 0.0, 0.185), Color(0.95, 0.58, 0.34, 0.82))
	_add_felt_label("YOUR PALACE", Vector3(0.0, TABLE_Y, 0.54), Color(0.92, 0.82, 0.48, 0.75))


func _add_felt_label(txt: String, pos: Vector3, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.pixel_size = 0.0020
	lbl.font_size = 24
	lbl.outline_size = 4
	lbl.outline_modulate = Color(0.02, 0.06, 0.04, 0.7)
	lbl.modulate = col
	lbl.position = Vector3(pos.x, TABLE_Y + 0.005, pos.z)
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lbl.shaded = false
	if ResourceLoader.exists("res://assets/fonts/Cinzel.ttf"):
		lbl.font = load("res://assets/fonts/Cinzel.ttf")
	add_child(lbl)


func _add_zone_frame(pos: Vector3, color: Color, glow: float) -> void:
	var frame := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(Card3D.CARD_WIDTH + 0.025, 0.004, Card3D.CARD_HEIGHT + 0.025)
	frame.mesh = box
	frame.position = Vector3(pos.x, TABLE_Y + 0.002, pos.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r * 0.25, color.g * 0.25, color.b * 0.25, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = glow
	frame.material_override = mat
	add_child(frame)


func _make_gold_material(rough: float = 0.26) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.70, 0.28)
	mat.metallic = 0.90
	mat.roughness = rough
	return mat


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows_recursive(c)


func _load_open_source_3d_props() -> void:
	# 1. Poly Haven Chandelier_03 hanging majestically overhead (no shadow blotch onto cards!)
	var chan_path := "res://assets/models/Chandelier_03/Chandelier_03_1k.gltf"
	if ResourceLoader.exists(chan_path):
		var chan_scene: PackedScene = load(chan_path)
		if chan_scene != null:
			var chan := chan_scene.instantiate()
			chan.position = Vector3(0.0, 3.60, -0.10)
			chan.scale = Vector3(1.10, 1.10, 1.10)
			_disable_shadows_recursive(chan)
			_props_root.add_child(chan)

	# 2. Poly Haven Brass Candleholders seated cleanly on the back-left & back-right walnut rail facets
	var candle_path := "res://assets/models/brass_candleholders/brass_candleholders_1k.gltf"
	var candle_configs := [
		{"pos": Vector3(-1.05, TABLE_Y + 0.05, -0.96), "rot_y": 45.0},
		{"pos": Vector3(1.05, TABLE_Y + 0.05, -0.96), "rot_y": -45.0},
	]
	if ResourceLoader.exists(candle_path):
		var candle_scene: PackedScene = load(candle_path)
		if candle_scene != null:
			for cfg in candle_configs:
				var holder := candle_scene.instantiate()
				holder.position = cfg["pos"]
				holder.rotation_degrees.y = cfg["rot_y"]
				holder.scale = Vector3(0.36, 0.36, 0.36)
				_props_root.add_child(holder)

				var light := OmniLight3D.new()
				light.position = cfg["pos"] + Vector3(0.0, 0.24, 0.0)
				light.light_color = Color(1.0, 0.72, 0.34)
				light.light_energy = 0.65
				light.omni_range = 2.4
				_props_root.add_child(light)
				_candle_lights.append(light)
				_candle_base_energies.append(0.65)

	# 3. Poly Haven Brass Goblets seated cleanly on front-left & front-right walnut rail facets
	var goblet_path := "res://assets/models/brass_goblets/brass_goblets_1k.gltf"
	if ResourceLoader.exists(goblet_path):
		var goblet_scene: PackedScene = load(goblet_path)
		if goblet_scene != null:
			var g1 := goblet_scene.instantiate()
			g1.position = Vector3(1.16, TABLE_Y + 0.05, 0.68)
			g1.rotation_degrees.y = -45.0
			g1.scale = Vector3(0.34, 0.34, 0.34)
			_props_root.add_child(g1)

			var g2 := goblet_scene.instantiate()
			g2.position = Vector3(-1.16, TABLE_Y + 0.05, 0.68)
			g2.rotation_degrees.y = 45.0
			g2.scale = Vector3(0.34, 0.34, 0.34)
			_props_root.add_child(g2)


func _rebuild_chairs(p_count: int) -> void:
	for child in _chairs_root.get_children():
		child.queue_free()
	_seat_rings.clear()
	_seat_ring_mats.clear()
	_current_player_count = p_count

	var chair_path := "res://assets/models/GreenChair_01/GreenChair_01_1k.gltf"
	var chair_scene: PackedScene = load(chair_path) if ResourceLoader.exists(chair_path) else null

	for i in range(p_count):
		var angle := _get_seat_angle(i, p_count)
		# Glowing gold seat indicator arc on the table edge
		var indicator := MeshInstance3D.new()
		var ind_box := BoxMesh.new()
		ind_box.size = Vector3(0.56, 0.008, 0.022)
		indicator.mesh = ind_box
		var r_ind := FELT_RADIUS - 0.12
		indicator.position = Vector3(sin(angle) * r_ind, TABLE_Y + 0.006, cos(angle) * r_ind)
		indicator.rotation.y = angle
		var ind_mat := StandardMaterial3D.new()
		ind_mat.albedo_color = Color(0.65, 0.56, 0.25)
		ind_mat.emission_enabled = true
		ind_mat.emission = Color(0.95, 0.80, 0.26)
		ind_mat.emission_energy_multiplier = 0.0
		indicator.material_override = ind_mat
		_chairs_root.add_child(indicator)
		_seat_rings.append(indicator)
		_seat_ring_mats.append(ind_mat)

		# Place royal armchair behind each opponent seat (not blocking the human camera at seat 0!)
		if i > 0 and chair_scene != null:
			var chair := chair_scene.instantiate()
			var r_chair := TABLE_RADIUS + 0.62
			chair.position = Vector3(sin(angle) * r_chair, 0.0, cos(angle) * r_chair)
			chair.rotation.y = angle + PI
			chair.scale = Vector3(1.05, 1.05, 1.05)
			_chairs_root.add_child(chair)


func _build_particles() -> void:
	# 1. Fiery Gold Burn Burst (10 / 4-of-a-Kind)
	_burn_particles = _create_burst_particles(Color(1.0, 0.56, 0.16), Color(1.0, 0.88, 0.28), 42, 0.95)
	_burn_particles.position = DISCARD_PILE_POS + Vector3(0.0, 0.08, 0.0)
	add_child(_burn_particles)

	# 2. Sapphire Royal Reset Burst (2)
	_reset_particles = _create_burst_particles(Color(0.24, 0.78, 1.0), Color(0.85, 0.96, 1.0), 34, 0.85)
	_reset_particles.position = DISCARD_PILE_POS + Vector3(0.0, 0.08, 0.0)
	add_child(_reset_particles)

	# 3. Royal Victory Confetti Fountain
	_victory_particles = _create_burst_particles(Color(1.0, 0.84, 0.24), Color(0.98, 0.34, 0.36), 90, 2.2)
	_victory_particles.position = Vector3(0.0, TABLE_Y + 0.45, 0.0)
	_victory_particles.one_shot = false
	_victory_particles.emitting = false
	add_child(_victory_particles)


func _create_burst_particles(col_a: Color, col_b: Color, amount: int, lifetime: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.88
	p.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 65.0
	pm.initial_velocity_min = 0.85
	pm.initial_velocity_max = 1.95
	pm.gravity = Vector3(0.0, -2.2, 0.0)
	pm.scale_min = 0.018
	pm.scale_max = 0.042
	pm.color = col_a

	var grad := Gradient.new()
	grad.set_color(0, col_b)
	grad.set_color(1, Color(col_a.r, col_a.g, col_a.b, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	pm.color_ramp = grad_tex
	p.process_material = pm

	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color.WHITE
	smat.emission_enabled = true
	smat.emission = col_b
	smat.emission_energy_multiplier = 2.6
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = smat
	p.draw_pass_1 = sphere
	return p


func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	add_child(_camera_pivot)
	camera = Camera3D.new()
	camera.fov = 44.0
	camera.near = 0.05
	camera.far = 60.0
	_camera_pivot.add_child(camera)
	_apply_camera_preset_targets()
	camera.position = _cam_target_pos
	camera.look_at(_cam_target_look, Vector3.UP)


func set_camera_preset(preset: int) -> void:
	camera_preset = preset
	_apply_camera_preset_targets()


func cycle_camera_preset() -> int:
	camera_preset = (camera_preset + 1) % 3
	_apply_camera_preset_targets()
	return camera_preset


func get_camera_preset_name() -> String:
	match camera_preset:
		CameraPreset.ROYAL_SEAT: return "Royal Seat"
		CameraPreset.TABLE_OVERVIEW: return "Overview"
		CameraPreset.CANDLE_CLOSEUP: return "Close-Up"
		_: return "Royal Seat"


func _apply_camera_preset_targets() -> void:
	match camera_preset:
		CameraPreset.ROYAL_SEAT:
			_cam_target_pos = Vector3(0.0, 2.38, 2.40)
			_cam_target_look = Vector3(0.0, 0.84, 0.22)
		CameraPreset.TABLE_OVERVIEW:
			_cam_target_pos = Vector3(0.0, 3.25, 1.48)
			_cam_target_look = Vector3(0.0, 0.82, 0.06)
		CameraPreset.CANDLE_CLOSEUP:
			_cam_target_pos = Vector3(0.0, 1.88, 2.18)
			_cam_target_look = Vector3(0.0, 0.86, 0.34)


func _build_showcase_menu_cards() -> void:
	# Decorative neat royal fan on the table while on the title screen
	clear_all_cards()
	var sample_ranks := [14, 13, 12, 10, 2]
	var sample_suits := ["spades", "hearts", "diamonds", "clubs", "hearts"]
	for i in range(sample_ranks.size()):
		var cd := CardData.new(9000 + i, sample_ranks[i], sample_suits[i], 0)
		var c3d := _spawn_card(cd)
		var fan_offset := (float(i) - 2.0) * 0.14
		var rot_y := -(float(i) - 2.0) * 0.14
		var pos := Vector3(fan_offset, TABLE_Y + 0.012 + i * 0.003, 0.02 + absf(fan_offset) * 0.12)
		c3d.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, rot_y, 0.0)), pos)


func clear_all_cards() -> void:
	for child in _cards_root.get_children():
		child.queue_free()
	_card_nodes.clear()
	_hovered_card = null
	_victory_particles.emitting = false


func set_card_back_style(style: String) -> void:
	card_back_style = style
	for c3d in _card_nodes.values():
		if is_instance_valid(c3d):
			c3d.set_back_style(style)


func trigger_burn_effect() -> void:
	_burn_particles.restart()
	_burn_particles.emitting = true


func trigger_reset_effect() -> void:
	_reset_particles.restart()
	_reset_particles.emitting = true


func trigger_victory_effect(human_won: bool) -> void:
	if human_won:
		_victory_particles.emitting = true


func set_active_seat(seat_index: int) -> void:
	_active_seat_index = seat_index


func set_discard_pickup_urgent(urgent: bool) -> void:
	_discard_urgent_pulse = urgent


func prepare_match_table(p_count: int, shoe_cards: Array[CardData]) -> void:
	menu_orbit_active = false
	clear_all_cards()
	_rebuild_chairs(p_count)

	# Spawn every card stacked neatly in the Draw Pile!
	for i in range(shoe_cards.size()):
		var cd: CardData = shoe_cards[i]
		var c3d := _spawn_card(cd)
		c3d.global_transform = _get_draw_pile_transform(i)


func _spawn_card(cd: CardData) -> Card3D:
	var c3d := Card3D.new()
	c3d.setup(cd, card_back_style)
	_cards_root.add_child(c3d)
	_card_nodes[cd.id] = c3d
	return c3d


func get_card_3d(cd: CardData) -> Card3D:
	if cd == null or not _card_nodes.has(cd.id):
		return null
	return _card_nodes[cd.id]


## Seat angle in radians: seat 0 = 0.0 (South, +Z toward player camera), clockwise around table
func _get_seat_angle(seat_index: int, total_players: int) -> float:
	if seat_index == 0:
		return 0.0
	var opponents := total_players - 1
	if opponents == 1:
		return PI # Directly across (North)
	# Spread opponents gracefully along the northern semicircle from -112 deg to +112 deg around North (PI)
	var span := deg_to_rad(210.0) if opponents >= 4 else deg_to_rad(170.0)
	var frac := float(seat_index - 1) / float(opponents - 1)
	return PI - span * 0.5 + frac * span


func _get_draw_pile_transform(stack_idx: int) -> Transform3D:
	var y := DRAW_PILE_POS.y + minf(float(stack_idx) * 0.0014, 0.14)
	var card_basis := Basis.from_euler(Vector3(0.0, 0.04, PI)) # Face down!
	return Transform3D(card_basis, Vector3(DRAW_PILE_POS.x, y, DRAW_PILE_POS.z))


func _get_discard_pile_transform(stack_idx: int, seed_id: int) -> Transform3D:
	var y := DISCARD_PILE_POS.y + minf(float(stack_idx) * 0.0022, 0.12)
	var jitter_rot := sin(float(seed_id) * 1.73) * 0.16
	var jitter_x := cos(float(seed_id) * 2.11) * 0.012
	var jitter_z := sin(float(seed_id) * 3.07) * 0.012
	var card_basis := Basis.from_euler(Vector3(0.0, jitter_rot, 0.0)) # Face up!
	return Transform3D(card_basis, Vector3(DISCARD_PILE_POS.x + jitter_x, y, DISCARD_PILE_POS.z + jitter_z))


func _get_burn_pile_transform(stack_idx: int) -> Transform3D:
	var y := BURN_PILE_POS.y + minf(float(stack_idx) * 0.0014, 0.12)
	var card_basis := Basis.from_euler(Vector3(0.0, -0.18, PI)) # Face down out of game!
	return Transform3D(card_basis, Vector3(BURN_PILE_POS.x, y, BURN_PILE_POS.z))


func _get_table_slot_transform(seat_index: int, total_players: int, slot: int, is_face_up: bool) -> Transform3D:
	var angle := _get_seat_angle(seat_index, total_players)
	var radial_dir := Vector3(sin(angle), 0.0, cos(angle))
	var right_dir := Vector3(cos(angle), 0.0, -sin(angle))

	var dist := 0.72 if seat_index == 0 else 0.90
	var slot_spacing := 0.215 if seat_index == 0 else 0.195
	var lateral := (float(slot) - 1.0) * slot_spacing
	var pos := radial_dir * dist + right_dir * lateral
	pos.y = TABLE_Y + (0.018 if is_face_up else 0.008)
	if is_face_up:
		# Offset face-up slightly inward so the face-down card edge peeks clearly underneath!
		pos -= radial_dir * 0.020

	var euler := Vector3(0.0, angle, 0.0 if is_face_up else PI)
	var sc := Vector3(1.02, 1.02, 1.02) if seat_index == 0 else Vector3(0.88, 0.88, 0.88)
	return Transform3D(Basis.from_euler(euler).scaled(sc), pos)


## Ergonomic 3D fan for the human player's hand right in front of the camera!
func _get_human_hand_transform(card_idx: int, hand_size: int) -> Transform3D:
	var t := 0.0
	if hand_size > 1:
		t = (float(card_idx) / float(hand_size - 1)) * 2.0 - 1.0 # -1 .. +1

	var max_span := minf(1.24, 0.20 * maxf(1.0, float(hand_size - 1)))
	var x := t * (max_span * 0.5)
	var arc_z := (t * t) * 0.075
	# Place cleanly above bottom HUD bar & clearly below your 3 Palace table slots!
	var pos := Vector3(x, TABLE_Y + 0.30 - (t * t) * 0.018 + float(card_idx) * 0.0025, 1.23 + arc_z)
	var rot_x := deg_to_rad(46.0)
	var rot_y := -t * deg_to_rad(12.0)
	var rot_z := -t * deg_to_rad(6.0)
	var card_scale := 0.88 if hand_size <= 8 else (0.80 if hand_size <= 14 else 0.72)
	return Transform3D(Basis.from_euler(Vector3(rot_x, rot_y, rot_z)).scaled(Vector3.ONE * card_scale), pos)


## Opponent's fanned face-down hand held neatly behind their 3 Palace table slots
func _get_bot_hand_transform(seat_index: int, total_players: int, card_idx: int, hand_size: int) -> Transform3D:
	var angle := _get_seat_angle(seat_index, total_players)
	var radial_dir := Vector3(sin(angle), 0.0, cos(angle))
	var right_dir := Vector3(cos(angle), 0.0, -sin(angle))

	var t := 0.0
	if hand_size > 1:
		t = (float(card_idx) / float(hand_size - 1)) * 2.0 - 1.0
	var max_span := minf(0.62, 0.095 * maxf(1.0, float(hand_size - 1)))
	var pos := radial_dir * 1.24 + right_dir * (t * max_span * 0.5)
	pos.y = TABLE_Y + 0.16 + float(card_idx) * 0.0015

	# Stand cards upright facing the bot (so human sees the ornate card backs!)
	var card_basis := Basis.from_euler(Vector3(0.0, angle, 0.0))
	card_basis = card_basis * Basis.from_euler(Vector3(deg_to_rad(-68.0), 0.0, PI - t * 0.16))
	return Transform3D(card_basis.scaled(Vector3.ONE * 0.78), pos)


func sync_all_card_layouts(
	players: Array[PlayerState],
	draw_pile: Array[CardData],
	discard_pile: Array[CardData],
	burn_pile: Array[CardData],
	duration: float = 0.34
) -> void:
	var adj_dur := duration / maxf(0.5, speed_multiplier)

	# 1. Draw Pile
	for i in range(draw_pile.size()):
		var c3d := get_card_3d(draw_pile[i])
		if c3d != null:
			c3d.is_face_up_visual = false
			c3d.is_interactive = false
			c3d.hover_lift_local_y = 0.0
			c3d.set_highlight(Card3D.HighlightMode.NONE)
			c3d.animate_to(_get_draw_pile_transform(i), adj_dur, 0.05)

	# 2. Discard Pile
	for i in range(discard_pile.size()):
		var cd := discard_pile[i]
		var c3d := get_card_3d(cd)
		if c3d != null:
			c3d.is_face_up_visual = true
			c3d.is_interactive = false
			c3d.hover_lift_local_y = 0.0
			c3d.set_highlight(Card3D.HighlightMode.NONE)
			var arc := 0.22 if i >= discard_pile.size() - 4 else 0.05
			c3d.animate_to(_get_discard_pile_transform(i, cd.id), adj_dur, arc)

	# 3. Burn Pile
	for i in range(burn_pile.size()):
		var c3d := get_card_3d(burn_pile[i])
		if c3d != null:
			c3d.is_face_up_visual = false
			c3d.is_interactive = false
			c3d.hover_lift_local_y = 0.0
			c3d.set_highlight(Card3D.HighlightMode.NONE)
			c3d.animate_to(_get_burn_pile_transform(i), adj_dur * 1.15, 0.16)

	# 4. Every Player's Face-Down, Face-Up, and Hand cards
	var p_count := players.size()
	for p in players:
		for slot in range(3):
			var fd: Variant = p.face_down[slot]
			if fd is CardData:
				var c3d := get_card_3d(fd)
				if c3d != null:
					c3d.is_face_up_visual = false
					c3d.hover_lift_local_y = 0.0
					c3d.animate_to(_get_table_slot_transform(p.index, p_count, slot, false), adj_dur, 0.14)

			var fu: Variant = p.face_up[slot]
			if fu is CardData:
				var c3d := get_card_3d(fu)
				if c3d != null:
					c3d.is_face_up_visual = true
					c3d.hover_lift_local_y = 0.0
					c3d.animate_to(_get_table_slot_transform(p.index, p_count, slot, true), adj_dur, 0.18)

		for h_idx in range(p.hand.size()):
			var hc: CardData = p.hand[h_idx]
			var c3d := get_card_3d(hc)
			if c3d != null:
				if p.is_human:
					c3d.is_face_up_visual = true
					c3d.hover_lift_local_y = 1.0
					c3d.animate_to(_get_human_hand_transform(h_idx, p.hand.size()), adj_dur, 0.15)
				else:
					c3d.is_face_up_visual = false
					c3d.is_interactive = false
					c3d.hover_lift_local_y = 0.0
					c3d.set_highlight(Card3D.HighlightMode.NONE)
					c3d.animate_to(_get_bot_hand_transform(p.index, p_count, h_idx, p.hand.size()), adj_dur, 0.12)


## Dramatic mid-air reveal for a blind face-down card flip!
func animate_blind_reveal(card: CardData) -> void:
	var c3d := get_card_3d(card)
	if c3d == null:
		return
	var reveal_pos := DISCARD_PILE_POS + Vector3(0.0, 0.24, 0.16)
	var reveal_xform := Transform3D(Basis.from_euler(Vector3(deg_to_rad(32.0), 0.0, 0.0)).scaled(Vector3.ONE * 1.18), reveal_pos)
	c3d.is_interactive = false
	c3d.set_highlight(Card3D.HighlightMode.SELECTED)
	c3d.animate_to(reveal_xform, 0.32 / maxf(0.5, speed_multiplier), 0.18)


## Applies idiot-proof visual highlights to all human cards based on current game state
func update_human_highlights(
	human: PlayerState,
	phase: int,
	is_human_turn: bool,
	discard_pile: Array[CardData],
	setup_selected: Array[CardData],
	turn_selected: Array[CardData],
	hinted_cards: Array[CardData]
) -> void:
	# Reset all human cards first
	for c in human.hand:
		var n := get_card_3d(c)
		if n != null:
			n.is_interactive = false
			n.set_highlight(Card3D.HighlightMode.NONE)
	for c in human.get_face_up_cards():
		var n := get_card_3d(c)
		if n != null:
			n.is_interactive = false
			n.set_highlight(Card3D.HighlightMode.NONE)
	for c in human.get_face_down_cards():
		var n := get_card_3d(c)
		if n != null:
			n.is_interactive = false
			n.set_highlight(Card3D.HighlightMode.NONE)

	if phase == PalaceGameController.Phase.SETUP_PALACE:
		for c in human.hand:
			var n := get_card_3d(c)
			if n != null:
				n.is_interactive = true
				if setup_selected.has(c):
					n.set_highlight(Card3D.HighlightMode.SELECTED)
				else:
					n.set_highlight(Card3D.HighlightMode.PLAYABLE)
		return

	if phase == PalaceGameController.Phase.TURN_ACTIVE and is_human_turn:
		var zone := PalaceRules.get_active_zone(human)
		var playable := PalaceRules.get_playable_cards(human, discard_pile)

		if zone == "hand":
			for c in human.hand:
				var n := get_card_3d(c)
				if n == null:
					continue
				n.is_interactive = true
				if turn_selected.has(c):
					n.set_highlight(Card3D.HighlightMode.SELECTED)
				elif hinted_cards.has(c):
					n.set_highlight(Card3D.HighlightMode.HINTED)
				elif playable.has(c):
					n.set_highlight(Card3D.HighlightMode.PLAYABLE)
				else:
					n.set_highlight(Card3D.HighlightMode.DIMMED)
		elif zone == "face_up":
			for c in human.get_face_up_cards():
				var n := get_card_3d(c)
				if n == null:
					continue
				n.is_interactive = true
				if turn_selected.has(c):
					n.set_highlight(Card3D.HighlightMode.SELECTED)
				elif hinted_cards.has(c):
					n.set_highlight(Card3D.HighlightMode.HINTED)
				elif playable.has(c):
					n.set_highlight(Card3D.HighlightMode.PLAYABLE)
				else:
					n.set_highlight(Card3D.HighlightMode.DIMMED)
		elif zone == "face_down":
			for c in human.get_face_down_cards():
				var n := get_card_3d(c)
				if n == null:
					continue
				n.is_interactive = true
				if hinted_cards.has(c):
					n.set_highlight(Card3D.HighlightMode.HINTED)
				else:
					n.set_highlight(Card3D.HighlightMode.PLAYABLE)


func _process(delta: float) -> void:
	# 1. Warm candlelight flicker
	_flicker_t += delta
	for i in range(_candle_lights.size()):
		var wave := sin(_flicker_t * 6.5 + i * 2.1) * 0.08 + sin(_flicker_t * 14.3 + i * 1.3) * 0.05
		_candle_lights[i].light_energy = _candle_base_energies[i] + wave

	# 2. Active seat gold glow
	for i in range(_seat_ring_mats.size()):
		var target_e := 2.0 + sin(_flicker_t * 4.0) * 0.5 if (i == _active_seat_index and not menu_orbit_active) else 0.0
		_seat_ring_mats[i].emission_energy_multiplier = lerpf(_seat_ring_mats[i].emission_energy_multiplier, target_e, clampf(delta * 8.0, 0.0, 1.0))

	# 3. Discard ring glow (urgent pulsing amber when human must pick up!)
	if _discard_ring_mat != null:
		if _discard_urgent_pulse:
			_discard_ring_mat.emission = Color(1.0, 0.44, 0.16)
			_discard_ring_mat.emission_energy_multiplier = 2.0 + sin(_flicker_t * 6.5) * 1.1
		else:
			_discard_ring_mat.emission = Color(0.88, 0.72, 0.24)
			_discard_ring_mat.emission_energy_multiplier = 0.45

	# 4. Smooth camera movement / gentle title orbit
	if menu_orbit_active:
		_orbit_angle += delta * 0.18
		var orbit_pos := Vector3(sin(_orbit_angle) * 2.55, 2.05, cos(_orbit_angle) * 2.55)
		camera.position = camera.position.lerp(orbit_pos, clampf(delta * 3.0, 0.0, 1.0))
		camera.look_at(Vector3(0.0, 0.90, 0.0), Vector3.UP)
	else:
		camera.position = camera.position.lerp(_cam_target_pos, clampf(delta * 5.0, 0.0, 1.0))
		camera.look_at(_cam_target_look, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if menu_orbit_active or camera == null:
		return

	if event is InputEventMouseMotion:
		_update_hover(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_mouse_click(event.position)


func _raycast_at(screen_pos: Vector2) -> Dictionary:
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 25.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 2)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_hover(screen_pos: Vector2) -> void:
	var hit := _raycast_at(screen_pos)
	var new_hover: Card3D = null
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		if col != null and col.has_meta("card_3d"):
			var candidate: Card3D = col.get_meta("card_3d")
			if candidate.is_interactive:
				new_hover = candidate

	if new_hover != _hovered_card:
		if _hovered_card != null and is_instance_valid(_hovered_card):
			_hovered_card.set_hovered(false)
		_hovered_card = new_hover
		if _hovered_card != null:
			_hovered_card.set_hovered(true)
			card_hovered.emit(_hovered_card.card_data)
		else:
			card_hovered.emit(null)


func _handle_mouse_click(screen_pos: Vector2) -> void:
	var hit := _raycast_at(screen_pos)
	if hit.is_empty():
		return
	var col: Object = hit.get("collider")
	if col == null:
		return

	if col.has_meta("card_3d"):
		var c3d: Card3D = col.get_meta("card_3d")
		if c3d.is_interactive and c3d.card_data != null:
			var now_ms := Time.get_ticks_msec()
			var is_double := (c3d.card_data.id == _last_clicked_card_id and (now_ms - _last_click_time_ms) < 420)
			_last_clicked_card_id = c3d.card_data.id
			_last_click_time_ms = now_ms
			card_clicked.emit(c3d.card_data, is_double)
			return

	if col.has_meta("is_discard_pile"):
		discard_pile_clicked.emit()
