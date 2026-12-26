class_name Card3D
extends Node3D

enum HighlightMode { NONE, PLAYABLE, SELECTED, HINTED, DIMMED }

const CARD_WIDTH := 0.168
const CARD_HEIGHT := 0.242
const CARD_THICKNESS := 0.0042

static var _texture_cache: Dictionary = {}
static var _shared_body_mesh: BoxMesh = null
static var _shared_face_mesh: QuadMesh = null
static var _shared_glow_mesh: BoxMesh = null
static var _shared_body_mat: StandardMaterial3D = null
static var _back_materials: Dictionary = {}

var card_data: CardData = null
var back_style: String = "red" # "red" or "blue"
var is_face_up_visual: bool = false
var is_interactive: bool = false
var is_hovered: bool = false
var highlight_mode: int = HighlightMode.NONE

var base_transform: Transform3D = Transform3D.IDENTITY
var hover_lift_local_y: float = 0.0
var hover_offset_vec: Vector3 = Vector3.ZERO

var _visual_root: Node3D
var _front_mesh: MeshInstance3D
var _back_mesh: MeshInstance3D
var _glow_mesh: MeshInstance3D
var _front_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _collider_body: StaticBody3D
var _tween: Tween = null
var _pulse_time: float = 0.0


static func _ensure_shared_meshes() -> void:
	if _shared_body_mesh != null:
		return
	_shared_body_mesh = BoxMesh.new()
	_shared_body_mesh.size = Vector3(CARD_WIDTH, CARD_THICKNESS, CARD_HEIGHT)

	_shared_face_mesh = QuadMesh.new()
	_shared_face_mesh.size = Vector2(CARD_WIDTH * 0.985, CARD_HEIGHT * 0.985)

	_shared_glow_mesh = BoxMesh.new()
	_shared_glow_mesh.size = Vector3(CARD_WIDTH + 0.016, CARD_THICKNESS * 0.65, CARD_HEIGHT + 0.016)

	_shared_body_mat = StandardMaterial3D.new()
	_shared_body_mat.albedo_color = Color(0.95, 0.92, 0.85)
	_shared_body_mat.roughness = 0.55


static func _get_cached_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_texture_cache[path] = tex
	return tex


static func _get_back_material(style: String) -> StandardMaterial3D:
	if _back_materials.has(style):
		return _back_materials[style]
	var mat := StandardMaterial3D.new()
	var path := "res://assets/cards/backs/bonus_card_back_red_1.png" if style == "red" else "res://assets/cards/backs/bonus_card_back_blue_1.png"
	mat.albedo_texture = _get_cached_texture(path)
	mat.albedo_color = Color(0.86, 0.85, 0.83)
	mat.roughness = 0.82
	mat.metallic = 0.0
	mat.metallic_specular = 0.10
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_back_materials[style] = mat
	return mat


func setup(p_card_data: CardData, p_back_style: String = "red") -> void:
	card_data = p_card_data
	back_style = p_back_style
	name = "Card3D_%d_%s" % [card_data.id, card_data.get_rank_label()]
	_ensure_shared_meshes()
	_build_visuals()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	# Card paper stock core
	var body := MeshInstance3D.new()
	body.mesh = _shared_body_mesh
	body.material_override = _shared_body_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_visual_root.add_child(body)

	# Front face (+Y normal, faces up when rotation.x == 0)
	_front_mesh = MeshInstance3D.new()
	_front_mesh.mesh = _shared_face_mesh
	_front_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_front_mesh.position = Vector3(0.0, CARD_THICKNESS * 0.5 + 0.0005, 0.0)
	_front_mat = StandardMaterial3D.new()
	_front_mat.albedo_texture = _get_cached_texture(card_data.get_texture_path())
	_front_mat.albedo_color = Color(0.84, 0.83, 0.80)
	_front_mat.roughness = 0.86
	_front_mat.metallic = 0.0
	_front_mat.metallic_specular = 0.08
	_front_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_front_mesh.material_override = _front_mat
	_front_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_front_mesh)

	# Back face (-Y normal)
	_back_mesh = MeshInstance3D.new()
	_back_mesh.mesh = _shared_face_mesh
	_back_mesh.rotation_degrees = Vector3(90.0, 0.0, 180.0)
	_back_mesh.position = Vector3(0.0, -CARD_THICKNESS * 0.5 - 0.0005, 0.0)
	_back_mesh.material_override = _get_back_material(back_style)
	_back_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_back_mesh)

	# Selection / Playable aura frame
	_glow_mesh = MeshInstance3D.new()
	_glow_mesh.mesh = _shared_glow_mesh
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(1.0, 0.85, 0.25, 0.85)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.82, 0.22)
	_glow_mat.emission_energy_multiplier = 1.6
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.roughness = 0.2
	_glow_mesh.material_override = _glow_mat
	_glow_mesh.visible = false
	_glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_glow_mesh)

	# Collision shape for mouse raycasting
	_collider_body = StaticBody3D.new()
	_collider_body.set_meta("card_3d", self)
	_collider_body.collision_layer = 2
	_collider_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(CARD_WIDTH * 1.02, 0.026, CARD_HEIGHT * 1.02)
	shape.shape = box_shape
	_collider_body.add_child(shape)
	_visual_root.add_child(_collider_body)


func set_back_style(style: String) -> void:
	back_style = style
	if _back_mesh != null:
		_back_mesh.material_override = _get_back_material(style)


func set_highlight(mode: int) -> void:
	highlight_mode = mode
	if _glow_mesh == null or _front_mat == null:
		return

	match mode:
		HighlightMode.NONE:
			_glow_mesh.visible = false
			_front_mat.albedo_color = Color(0.84, 0.83, 0.80)
			_front_mat.emission_enabled = false
		HighlightMode.PLAYABLE:
			_glow_mesh.visible = true
			if card_data != null and card_data.is_burn_card():
				_glow_mat.albedo_color = Color(1.0, 0.48, 0.14, 0.88)
				_glow_mat.emission = Color(1.0, 0.44, 0.10)
			elif card_data != null and card_data.is_reset_card():
				_glow_mat.albedo_color = Color(0.24, 0.74, 1.0, 0.88)
				_glow_mat.emission = Color(0.20, 0.70, 1.0)
			else:
				_glow_mat.albedo_color = Color(0.24, 0.86, 0.48, 0.82)
				_glow_mat.emission = Color(0.20, 0.82, 0.44)
			_glow_mat.emission_energy_multiplier = 1.05
			_front_mat.albedo_color = Color(0.87, 0.86, 0.83)
			_front_mat.emission_enabled = false
		HighlightMode.SELECTED:
			_glow_mesh.visible = true
			_glow_mat.albedo_color = Color(1.0, 0.82, 0.18, 0.96)
			_glow_mat.emission = Color(1.0, 0.80, 0.16)
			_glow_mat.emission_energy_multiplier = 1.75
			_front_mat.albedo_color = Color(0.90, 0.89, 0.86)
			_front_mat.emission_enabled = false
		HighlightMode.HINTED:
			_glow_mesh.visible = true
			_glow_mat.albedo_color = Color(0.24, 0.94, 0.90, 0.98)
			_glow_mat.emission = Color(0.20, 0.92, 0.88)
			_glow_mat.emission_energy_multiplier = 1.95
			_front_mat.albedo_color = Color(0.90, 0.89, 0.86)
			_front_mat.emission_enabled = false
		HighlightMode.DIMMED:
			_glow_mesh.visible = false
			_front_mat.albedo_color = Color(0.45, 0.46, 0.48)
			_front_mat.emission_enabled = false


func set_hovered(hovered: bool) -> void:
	is_hovered = hovered


func _process(delta: float) -> void:
	if _visual_root == null:
		return

	# Smooth hover / selection visual elevation without fighting flight tweens
	var target_offset := Vector3.ZERO
	var target_scale := Vector3.ONE
	if highlight_mode == HighlightMode.SELECTED:
		target_offset = Vector3(0.0, 0.018, -0.045) if hover_lift_local_y > 0.0 else Vector3(0.0, 0.025, 0.0)
		target_scale = Vector3(1.07, 1.07, 1.07)
	elif is_hovered and is_interactive:
		target_offset = Vector3(0.0, 0.014, -0.030) if hover_lift_local_y > 0.0 else Vector3(0.0, 0.018, 0.0)
		target_scale = Vector3(1.055, 1.055, 1.055)

	_visual_root.position = _visual_root.position.lerp(target_offset, clampf(delta * 16.0, 0.0, 1.0))
	_visual_root.scale = _visual_root.scale.lerp(target_scale, clampf(delta * 16.0, 0.0, 1.0))

	# Gentle pulse on highlighted cards
	if _glow_mesh != null and _glow_mesh.visible:
		_pulse_time += delta * 4.2
		var base_energy := 1.75 if highlight_mode == HighlightMode.SELECTED else (1.95 if highlight_mode == HighlightMode.HINTED else 1.05)
		_glow_mat.emission_energy_multiplier = base_energy + sin(_pulse_time) * 0.25


## Smoothly arcs this 3D card to target Transform3D
func animate_to(target_xform: Transform3D, duration: float = 0.34, arc_height: float = 0.18, delay: float = 0.0) -> void:
	base_transform = target_xform
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var start_pos := global_position
	var end_pos := target_xform.origin
	var start_quat := global_transform.basis.get_rotation_quaternion()
	var end_quat := target_xform.basis.get_rotation_quaternion()
	var start_scale := scale
	var end_scale := target_xform.basis.get_scale()

	if duration <= 0.01:
		global_transform = target_xform
		return

	_tween = create_tween()
	if delay > 0.0:
		_tween.tween_interval(delay)

	_tween.tween_method(func(t: float) -> void:
		var eased := 1.0 - pow(1.0 - t, 3.0) # Cubic ease-out
		var pos := start_pos.lerp(end_pos, eased)
		pos.y += sin(t * PI) * arc_height
		var q := start_quat.slerp(end_quat, eased)
		var sc := start_scale.lerp(end_scale, eased)
		global_transform = Transform3D(Basis(q).scaled(sc), pos)
	, 0.0, 1.0, duration)
