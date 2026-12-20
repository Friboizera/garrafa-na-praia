extends Node3D

const CELL_SPACING := 1.55
const WIN_LINES := [
	[0, 1, 2], [3, 4, 5], [6, 7, 8],
	[0, 3, 6], [1, 4, 7], [2, 5, 8],
	[0, 4, 8], [2, 4, 6]
]

var board: Array = []
var current_player := 0
var player_type_by_number: Array[int] = [0, 1]
var first_player_number := -1
var game_started := false
var busy := false
var game_over := false
var turn_label: Label
var status_label: Label
var score_labels: Array[Label] = []
var cell_buttons: Array[Button] = []
var bottle_materials: Array[StandardMaterial3D] = []
var victory_panel: PanelContainer
var victory_label: Label
var end_overlay: ColorRect
var end_title: Label
var end_detail: Label
var rng := RandomNumberGenerator.new()
var outcome_bag: Array[bool] = []
var camera_pivot: Node3D
var camera_ref: Camera3D
var camera_switch_button: Button
var camera_tween: Tween
var camera_view_is_ocean := true
var camera_dragging := false
var camera_moving := false
var wind_clock := 0.0
var wind_fronds: Array[Node3D] = []
var wind_rest_rotations: Array[Vector3] = []
var board_ui: Control
var start_overlay: ColorRect
var selected_water_type := 0
var water_cards: Array[Button] = []
var first_player_label: Label
var start_game_button: Button

func _ready() -> void:
	rng.randomize()
	_build_world()
	_build_ui()
	_open_start_menu()

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://scripts/atmosphere_sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d5dce0")
	env.ambient_light_energy = 0.32
	world_env.environment = env
	add_child(world_env)
	var hills := preload("res://scripts/coastal_hills.gd").new()
	hills.name = "Serras ao fundo da praia"
	add_child(hills)
	var clouds := preload("res://scripts/coastal_clouds.gd").new()
	clouds.name = "Nuvens costeiras"
	add_child(clouds)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_color = Color("f7e5c5")
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	add_child(sun)

	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraOrbitPivot"
	add_child(camera_pivot)
	camera_ref = Camera3D.new()
	camera_ref.position = Vector3(0, 4.35, 7.7)
	camera_ref.current = true
	camera_ref.fov = 48
	camera_pivot.add_child(camera_ref)
	# Frame the landscape beyond the board so each 180-degree preset feels panoramic.
	camera_ref.look_at(Vector3(0.0, 1.0, -4.0), Vector3.UP)
	camera_pivot.rotation.y = 0.16
	var beach_scene := load("res://assets/models/beach_environment.glb") as PackedScene
	if beach_scene != null:
		var beach_instance := beach_scene.instantiate()
		# Turn the exported shoreline toward the ocean camera.
		beach_instance.rotation.y = PI
		add_child(beach_instance)
		_add_coastal_props()
		_add_sand_grid()
		_apply_ocean_shader(beach_instance)
		return

	var sand := MeshInstance3D.new()
	var sand_mesh := PlaneMesh.new()
	sand_mesh.size = Vector2(30, 30)
	sand.mesh = sand_mesh
	sand.position.y = -0.05
	var sand_noise := FastNoiseLite.new()
	sand_noise.seed = rng.randi()
	sand_noise.frequency = 0.12
	sand_noise.fractal_octaves = 4
	var sand_texture := NoiseTexture2D.new()
	sand_texture.width = 256
	sand_texture.height = 256
	sand_texture.seamless = true
	sand_texture.noise = sand_noise
	var sand_ramp := Gradient.new()
	sand_ramp.set_color(0, Color("c89550"))
	sand_ramp.set_color(1, Color("f3d492"))
	sand_texture.color_ramp = sand_ramp
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_texture = sand_texture
	sand_mat.uv1_scale = Vector3(5, 1, 5)
	sand_mat.roughness = 1.0
	sand.material_override = sand_mat
	add_child(sand)
	_add_box("Mar", Vector3(0, -0.01, -8.8), Vector3(30, 0.12, 7.5), Color("42bfd0"), false)
	_add_wave_foam(-4.75, 0.20, 0.34, 0.0, Color("f4fff1"))
	_add_wave_foam(-5.55, 0.15, 0.16, 1.7, Color("a1e9df"))
	_add_palm(Vector3(5.7, 0.0, -1.1), 3.8)
	_add_palm(Vector3(-5.8, 0.0, 1.5), 3.1)

	var board_backing := _add_box("Area de jogo", Vector3(0, -0.005, 0), Vector3(5.25, 0.025, 5.25), Color("eac77f"), false)
	board_backing.transparency = 0.14
	for i in range(1, 3):
		var offset := -2.35 + float(i) * 1.567
		_add_box("Linha vertical", Vector3(offset, 0.035, 0), Vector3(0.075, 0.05, 4.85), Color("9a653e"), false)
		_add_box("Linha horizontal", Vector3(0, 0.035, offset), Vector3(4.85, 0.05, 0.075), Color("9a653e"), false)

	# Tiny shells around the play area add a tropical frame without obscuring cells.
	for i in range(18):
		var shell := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.11
		mesh.height = 0.06
		shell.mesh = mesh
		var shell_x := rng.randf_range(-5.5, 5.5)
		var shell_z := rng.randf_range(-5.2, 5.2)
		while absf(shell_x) < 3.2 and absf(shell_z) < 3.2:
			shell_x = rng.randf_range(-5.5, 5.5)
			shell_z = rng.randf_range(-5.2, 5.2)
		shell.position = Vector3(shell_x, 0.04, shell_z)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [Color("f7e6c9"), Color("f1a58b"), Color("fff2d8")][i % 3]
		mat.roughness = 0.86
		shell.material_override = mat
		add_child(shell)

func _add_palm(base: Vector3, height: float) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.09
	trunk_mesh.bottom_radius = 0.23
	trunk_mesh.height = height
	trunk_mesh.radial_segments = 12
	trunk.mesh = trunk_mesh
	trunk.position = base + Vector3(-0.18, height * 0.5, 0)
	trunk.rotation.z = 0.10
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("805332")
	bark.roughness = 1.0
	trunk.material_override = bark
	add_child(trunk)
	var crown := base + Vector3(-0.36, height, 0)
	for i in range(9):
		var angle := TAU * float(i) / 9.0
		var direction := Vector3(cos(angle), 0, sin(angle))
		var leaf := MeshInstance3D.new()
		var leaf_mesh := SphereMesh.new()
		leaf_mesh.radius = 1.0
		leaf_mesh.height = 0.36
		leaf.mesh = leaf_mesh
		leaf.scale = Vector3(0.23, 0.16, 1.35)
		leaf.position = crown + direction * 0.82 + Vector3(0, -0.16, 0)
		leaf.rotation = Vector3(-0.42, angle, 0)
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color("3f8c52") if i % 2 == 0 else Color("65a84f")
		leaf_mat.roughness = 0.88
		leaf.material_override = leaf_mat
		add_child(leaf)

func _add_wave_foam(base_z: float, amplitude: float, width: float, phase: float, color: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(121):
		var x := -15.0 + float(i) * 0.25
		var z := base_z + sin(x * 0.34 + phase) * amplitude + sin(x * 0.77 + phase * 0.6) * amplitude * 0.24
		surface.add_vertex(Vector3(x, 0.075, z - width * 0.5))
		surface.add_vertex(Vector3(x, 0.075, z + width * 0.5))
	var foam := MeshInstance3D.new()
	foam.mesh = surface.commit()
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = color
	foam_mat.roughness = 0.9
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.material_override = foam_mat
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color, shadows: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	node.material_override = mat
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var header := PanelContainer.new()
	header.position = Vector2(24, 20)
	header.size = Vector2(350, 82)
	_style_panel(header, Color(1.0, 0.95, 0.84, 0.91))
	root.add_child(header)
	var head_v := VBoxContainer.new()
	head_v.add_theme_constant_override("separation", 1)
	header.add_child(head_v)
	var title := Label.new()
	title.text = "GARRAFA NA PRAIA"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("07505a"))
	head_v.add_child(title)
	turn_label = Label.new()
	turn_label.add_theme_font_size_override("font_size", 17)
	turn_label.add_theme_color_override("font_color", Color("168575"))
	head_v.add_child(turn_label)

	var info := PanelContainer.new()
	info.position = Vector2(392, 20)
	info.size = Vector2(420, 82)
	_style_panel(info, Color(0.97, 0.99, 0.94, 0.88))
	root.add_child(info)
	var info_v := VBoxContainer.new()
	info.add_child(info_v)
	status_label = Label.new()
	status_label.text = "Escolha uma casa e torça pela garrafa!"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(380, 34)
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color("07505a"))
	info_v.add_child(status_label)
	var odds := Label.new()
	odds.text = "Sorte equilibrada: 10 sucessos e 10 quedas a cada 20 jogadas"
	odds.add_theme_font_size_override("font_size", 13)
	odds.add_theme_color_override("font_color", Color("168575"))

	info_v.add_child(odds)

	var legend := PanelContainer.new()
	legend.position = Vector2(24, 116)
	legend.size = Vector2(310, 144)
	_style_panel(legend, Color(0.04, 0.25, 0.29, 0.82))
	root.add_child(legend)
	var legend_v := VBoxContainer.new()
	legend.add_child(legend_v)
	for pair in [["🩷", "Água sem gás"], ["🟠", "Água com gás"]]:
		var score := Label.new()
		score.add_theme_font_size_override("font_size", 17)
		score.add_theme_color_override("font_color", Color("fff4dd"))
		legend_v.add_child(score)
		score_labels.append(score)
	var rule := Label.new()
	rule.text = "Só garrafas em pé contam para alinhar três."
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.add_theme_font_size_override("font_size", 13)
	rule.add_theme_color_override("font_color", Color("bfeee2"))
	legend_v.add_child(rule)

	board_ui = Control.new()
	board_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_ui.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(board_ui)
	for index in range(9):
		var button := Button.new()
		button.custom_minimum_size = Vector2(8, 8)
		button.size = Vector2(120, 120)
		button.focus_mode = Control.FOCUS_NONE
		button.text = ""
		button.modulate = Color(1, 1, 1, 0.03)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_on_cell_pressed.bind(index))
		board_ui.add_child(button)
		cell_buttons.append(button)

	var new_button := Button.new()
	new_button.text = "NOVA PARTIDA"
	new_button.anchor_left = 1.0
	new_button.anchor_right = 1.0
	new_button.offset_left = -226
	new_button.offset_right = -24
	new_button.offset_top = 84
	new_button.offset_bottom = 132
	new_button.add_theme_font_size_override("font_size", 15)
	new_button.add_theme_color_override("font_color", Color("073a3d"))
	new_button.add_theme_stylebox_override("normal", _style_box(Color("ffcf70"), 16))
	new_button.add_theme_stylebox_override("hover", _style_box(Color("ffe2a2"), 16))
	new_button.pressed.connect(_open_start_menu)
	root.add_child(new_button)

	camera_switch_button = Button.new()
	camera_switch_button.anchor_left = 1.0
	camera_switch_button.anchor_right = 1.0
	camera_switch_button.offset_left = -226
	camera_switch_button.offset_right = -24
	camera_switch_button.offset_top = 20
	camera_switch_button.offset_bottom = 70
	camera_switch_button.text = "VISTA DO MAR  ↻"
	camera_switch_button.tooltip_text = "Clique para trocar entre mar e praia. Segure o botão direito e arraste para orbitar em 360°."
	camera_switch_button.add_theme_font_size_override("font_size", 16)
	camera_switch_button.add_theme_color_override("font_color", Color("073a3d"))
	camera_switch_button.add_theme_stylebox_override("normal", _style_box(Color("77d5c1"), 16))
	camera_switch_button.add_theme_stylebox_override("hover", _style_box(Color("a0e9d5"), 16))
	camera_switch_button.pressed.connect(_toggle_camera_view)
	root.add_child(camera_switch_button)

	victory_panel = PanelContainer.new()
	victory_panel.anchor_left = 0.5
	victory_panel.anchor_right = 0.5
	victory_panel.offset_left = -260
	victory_panel.offset_right = 260
	victory_panel.offset_top = 116
	victory_panel.offset_bottom = 196
	victory_panel.visible = false
	var victory_style := _style_box(Color(0.04, 0.25, 0.29, 0.95), 18)
	victory_style.border_color = Color("ffcf70")
	victory_style.set_border_width_all(2)
	victory_panel.add_theme_stylebox_override("panel", victory_style)
	root.add_child(victory_panel)
	victory_label = Label.new()
	victory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	victory_label.add_theme_font_size_override("font_size", 23)
	victory_label.add_theme_color_override("font_color", Color("fff4d7"))
	victory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	victory_panel.add_child(victory_label)

	start_overlay = ColorRect.new()
	start_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_overlay.color = Color(0.015, 0.10, 0.12, 0.40)
	start_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(start_overlay)
	var start_panel := PanelContainer.new()
	start_panel.anchor_left = 0.5
	start_panel.anchor_top = 0.5
	start_panel.anchor_right = 0.5
	start_panel.anchor_bottom = 0.5
	start_panel.offset_left = -410
	start_panel.offset_top = -280
	start_panel.offset_right = 410
	start_panel.offset_bottom = 280
	var start_style := _style_box(Color(0.98, 0.94, 0.82, 0.97), 24)
	start_style.border_color = Color("f4bb63")
	start_style.set_border_width_all(3)
	start_panel.add_theme_stylebox_override("panel", start_style)
	start_overlay.add_child(start_panel)
	var start_content := HBoxContainer.new()
	start_content.add_theme_constant_override("separation", 26)
	start_panel.add_child(start_content)
	var intro_column := VBoxContainer.new()
	intro_column.custom_minimum_size = Vector2(280, 0)
	intro_column.add_theme_constant_override("separation", 10)
	start_content.add_child(intro_column)
	var season_tag := Label.new()
	season_tag.text = "☀ DESAFIO DE VERÃO"
	season_tag.add_theme_font_size_override("font_size", 14)
	season_tag.add_theme_color_override("font_color", Color("168575"))
	intro_column.add_child(season_tag)
	var menu_title := Label.new()
	menu_title.text = "GARRAFA\nNA PRAIA"
	menu_title.add_theme_font_size_override("font_size", 42)
	menu_title.add_theme_color_override("font_color", Color("07505a"))
	intro_column.add_child(menu_title)
	var menu_subtitle := Label.new()
	menu_subtitle.text = "Uma partida de sorte, mira e boas risadas à beira-mar."
	menu_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_subtitle.add_theme_font_size_override("font_size", 17)
	menu_subtitle.add_theme_color_override("font_color", Color("28666a"))
	intro_column.add_child(menu_subtitle)
	var intro_divider := HSeparator.new()
	intro_column.add_child(intro_divider)
	var how_to_label := Label.new()
	how_to_label.text = "COMO JOGAR"
	how_to_label.add_theme_font_size_override("font_size", 14)
	how_to_label.add_theme_color_override("font_color", Color("168575"))
	intro_column.add_child(how_to_label)
	for step_text in ["01  Escolha uma casa livre.", "02  A garrafa pode ficar em pé ou cair.", "03  Alinhe três garrafas em pé para vencer."]:
		var step_label := Label.new()
		step_label.text = step_text
		step_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		step_label.add_theme_font_size_override("font_size", 14)
		step_label.add_theme_color_override("font_color", Color("31575a"))
		intro_column.add_child(step_label)
	var setup_column := VBoxContainer.new()
	setup_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_column.add_theme_constant_override("separation", 10)
	start_content.add_child(setup_column)
	var setup_heading := Label.new()
	setup_heading.text = "PREPARE A PARTIDA"
	setup_heading.add_theme_font_size_override("font_size", 19)
	setup_heading.add_theme_color_override("font_color", Color("07505a"))
	setup_column.add_child(setup_heading)
	var setup_hint := Label.new()
	setup_hint.text = "Cada garrafa tem chance de sucesso ou queda."
	setup_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	setup_hint.add_theme_font_size_override("font_size", 14)
	setup_hint.add_theme_color_override("font_color", Color("28666a"))
	setup_column.add_child(setup_hint)
	var assignment_label := Label.new()
	assignment_label.text = "Jogador 1 vai jogar com:"
	assignment_label.add_theme_font_size_override("font_size", 16)
	assignment_label.add_theme_color_override("font_color", Color("07505a"))
	setup_column.add_child(assignment_label)
	var card_row := HBoxContainer.new()
	card_row.add_theme_constant_override("separation", 10)
	setup_column.add_child(card_row)
	_add_water_card(card_row, 0, "res://assets/ui/bottles/bottle_still.png", "Água sem gás")
	_add_water_card(card_row, 1, "res://assets/ui/bottles/bottle_sparkling.png", "Água com gás")
	_select_water_type(0)
	var draw_button := Button.new()
	draw_button.text = "SORTEAR QUEM COMEÇA"
	draw_button.custom_minimum_size = Vector2(0, 48)
	draw_button.add_theme_font_size_override("font_size", 17)
	draw_button.add_theme_color_override("font_color", Color("073a3d"))
	draw_button.add_theme_stylebox_override("normal", _style_box(Color("77d5c1"), 14))
	draw_button.add_theme_stylebox_override("hover", _style_box(Color("a0e9d5"), 14))
	draw_button.pressed.connect(_randomize_first_player)
	setup_column.add_child(draw_button)
	first_player_label = Label.new()
	first_player_label.text = "Toque no botão para sortear."
	first_player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	first_player_label.add_theme_font_size_override("font_size", 16)
	first_player_label.add_theme_color_override("font_color", Color("07505a"))
	setup_column.add_child(first_player_label)
	start_game_button = Button.new()
	start_game_button.text = "COMEÇAR PARTIDA"
	start_game_button.custom_minimum_size = Vector2(0, 50)
	start_game_button.add_theme_font_size_override("font_size", 18)
	start_game_button.add_theme_color_override("font_color", Color("073a3d"))
	start_game_button.add_theme_stylebox_override("normal", _style_box(Color("ffcf70"), 14))
	start_game_button.add_theme_stylebox_override("hover", _style_box(Color("ffe2a2"), 14))
	start_game_button.pressed.connect(_start_game)
	setup_column.add_child(start_game_button)
	end_overlay = ColorRect.new()
	end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_overlay.color = Color(0.015, 0.10, 0.12, 0.48)
	end_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	end_overlay.visible = false
	root.add_child(end_overlay)
	var end_panel := PanelContainer.new()
	end_panel.anchor_left = 0.5
	end_panel.anchor_top = 0.5
	end_panel.anchor_right = 0.5
	end_panel.anchor_bottom = 0.5
	end_panel.offset_left = -280
	end_panel.offset_top = -155
	end_panel.offset_right = 280
	end_panel.offset_bottom = 155
	var result_style := _style_box(Color(0.98, 0.94, 0.82, 0.98), 24)
	result_style.border_color = Color("f4bb63")
	result_style.set_border_width_all(3)
	end_panel.add_theme_stylebox_override("panel", result_style)
	end_overlay.add_child(end_panel)
	var result_content := VBoxContainer.new()
	result_content.add_theme_constant_override("separation", 14)
	end_panel.add_child(result_content)
	var result_tag := Label.new()
	result_tag.text = "FIM DE PARTIDA · VERÃO NA PRAIA"
	result_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_tag.add_theme_font_size_override("font_size", 14)
	result_tag.add_theme_color_override("font_color", Color("168575"))
	result_content.add_child(result_tag)
	end_title = Label.new()
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title.add_theme_font_size_override("font_size", 30)
	end_title.add_theme_color_override("font_color", Color("07505a"))
	result_content.add_child(end_title)
	end_detail = Label.new()
	end_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_detail.add_theme_font_size_override("font_size", 17)
	end_detail.add_theme_color_override("font_color", Color("28666a"))
	result_content.add_child(end_detail)
	var rematch_button := Button.new()
	rematch_button.text = "JOGAR DE NOVO"
	rematch_button.custom_minimum_size = Vector2(0, 48)
	rematch_button.add_theme_font_size_override("font_size", 17)
	rematch_button.add_theme_color_override("font_color", Color("073a3d"))
	rematch_button.add_theme_stylebox_override("normal", _style_box(Color("ffcf70"), 14))
	rematch_button.add_theme_stylebox_override("hover", _style_box(Color("ffe2a2"), 14))
	rematch_button.pressed.connect(_open_start_menu)
	result_content.add_child(rematch_button)
	_layout_board_buttons()
	get_viewport().size_changed.connect(_layout_board_buttons)

func _add_water_card(row: HBoxContainer, type_id: int, image_path: String, title: String) -> void:
	var card := Button.new()
	card.toggle_mode = true
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(150, 232)
	card.tooltip_text = "Escolher " + title
	card.add_theme_stylebox_override("normal", _style_box(Color("f5e6c8"), 14))
	card.add_theme_stylebox_override("hover", _style_box(Color("fff1d8"), 14))
	var selected_style := _style_box(Color("c4ebe0"), 14)
	selected_style.border_color = Color("168575")
	selected_style.set_border_width_all(3)
	card.add_theme_stylebox_override("pressed", selected_style)
	card.add_theme_stylebox_override("hover_pressed", selected_style)
	row.add_child(card)
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8
	content.offset_right = -8
	content.offset_top = 6
	content.offset_bottom = -6
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	var crop := AtlasTexture.new()
	crop.atlas = load(image_path) as Texture2D
	crop.region = Rect2(300, 125, 425, 785)
	var photo := TextureRect.new()
	photo.texture = crop
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.custom_minimum_size = Vector2(0, 190)
	photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(photo)
	var caption := Label.new()
	caption.text = title
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 15)
	caption.add_theme_color_override("font_color", Color("07505a"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(caption)
	water_cards.append(card)
	card.pressed.connect(_select_water_type.bind(type_id))

func _select_water_type(type_id: int) -> void:
	selected_water_type = type_id
	for index in range(water_cards.size()):
		water_cards[index].set_pressed_no_signal(index == type_id)
	if first_player_number >= 0 and is_instance_valid(first_player_label):
		var first_type := type_id if first_player_number == 0 else 1 - type_id
		first_player_label.text = "Jogador %d começa com %s!" % [first_player_number + 1, _water_name(first_type)]

func _open_start_menu() -> void:
	first_player_number = -1
	first_player_label.text = "Toque no botão para sortear."
	start_game_button.disabled = true
	start_overlay.visible = true
	end_overlay.visible = false
	_new_game(false)

func _randomize_first_player() -> void:
	first_player_number = rng.randi_range(0, 1)
	var type_for_first := selected_water_type if first_player_number == 0 else 1 - selected_water_type
	first_player_label.text = "Jogador %d começa com %s!" % [first_player_number + 1, _water_name(type_for_first)]
	start_game_button.disabled = false

func _start_game() -> void:
	if first_player_number < 0:
		return
	var player_one_type := selected_water_type
	player_type_by_number = [player_one_type, 1 - player_one_type]
	current_player = player_type_by_number[first_player_number]
	game_started = true
	start_overlay.visible = false
	for i in range(cell_buttons.size()):
		cell_buttons[i].disabled = board[i] != null
	status_label.text = "Escolha uma casa e torça pela garrafa!"
	_update_turn_text()

func _process(_delta: float) -> void:
	if is_instance_valid(board_ui) and is_instance_valid(camera_ref):
		_layout_board_buttons()
	wind_clock += _delta
	for index in range(wind_fronds.size()):
		if not is_instance_valid(wind_fronds[index]):
			continue
		var phase := wind_clock * 0.8 + float(index) * 0.61
		wind_fronds[index].rotation = wind_rest_rotations[index] + Vector3(sin(phase) * 0.028, 0.0, sin(phase * 0.73 + 0.8) * 0.048)

func _collect_wind_fronds(node: Node) -> void:
	for child in node.get_children():
		if child is Node3D and child.name.begins_with("WindFrond"):
			wind_fronds.append(child)
			wind_rest_rotations.append(child.rotation)
		_collect_wind_fronds(child)

# Reviewed Meshy models can replace the local models in assets/models/meshy.
func _load_coastal_model(model_name: String, target_size: float, by_height: bool, centered: bool) -> Node3D:
	var replacement := "res://assets/models/meshy/%s.glb" % model_name
	var native := "res://assets/models/coastal/%s.glb" % model_name
	var use_replacement := ResourceLoader.exists(replacement)
	var scene := load(replacement if use_replacement else native) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null
	if not use_replacement:
		return instance
	var bounds: Array[AABB] = []
	_collect_model_bounds(instance, Transform3D.IDENTITY, bounds)
	if bounds.is_empty():
		return instance
	var combined := bounds[0]
	for box in bounds:
		combined = combined.merge(box)
	var dimensions := combined.size
	var extent := dimensions.y if by_height else maxf(dimensions.x, maxf(dimensions.y, dimensions.z))
	if extent < 0.0001:
		return instance
	var factor := target_size / extent
	var center := combined.get_center()
	var fit := Node3D.new()
	fit.scale = Vector3.ONE * factor
	fit.position = Vector3(-center.x, -(center.y if centered else combined.position.y), -center.z) * factor
	fit.add_child(instance)
	return fit

func _collect_model_bounds(node: Node, parent_transform: Transform3D, bounds: Array[AABB]) -> void:
	var current_transform := parent_transform
	if node is Node3D:
		current_transform = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		bounds.append(current_transform * (node as MeshInstance3D).get_aabb())
	for child in node.get_children():
		_collect_model_bounds(child, current_transform, bounds)

func _place_coastal_prop(model_name: String, pos: Vector3, yaw: float, target_size: float, by_height: bool = false) -> void:
	var prop := _load_coastal_model(model_name, target_size, by_height, false)
	if prop == null:
		return
	prop.position = pos + prop.position
	prop.rotation.y = yaw
	if model_name == "palm" and not ResourceLoader.exists("res://assets/models/meshy/palm.glb"):
		prop.scale *= target_size / 3.8
	add_child(prop)
	if model_name == "palm":
		_collect_wind_fronds(prop)

func _add_coastal_props() -> void:
	_place_coastal_prop("palm", Vector3(4.9, 0, -2.6), -0.36, 3.1, true)
	_place_coastal_prop("palm", Vector3(-5.1, 0, 0.8), 2.1, 2.7, true)
	_place_coastal_prop("driftwood", Vector3(-5.1, 0.01, -2.7), 0.3, 1.96)
	_place_coastal_prop("driftwood", Vector3(5.2, 0.01, 2.7), -0.7, 1.96)
	var placements := [
		["shell", -3.6, -2.1, 0.5], ["shell", 3.7, 1.8, 2.0],
		["shell", -4.5, 2.6, 1.2], ["shell", 3.9, -2.8, 2.7],
		["shell", -3.8, 0.8, -0.4], ["starfish", 4.1, -0.5, 0.4],
		["starfish", -4.0, -1.0, 1.4], ["sea_glass", 3.4, 2.7, 0.8],
		["sea_glass", -3.5, 2.4, 1.8], ["sea_glass", 4.4, -2.0, 0.1]
	]
	for item in placements:
		var kind: String = item[0]
		var size: float = 0.55 if kind == "shell" else (0.66 if kind == "starfish" else 0.32)
		_place_coastal_prop(kind, Vector3(item[1], 0.015, item[2]), item[3], size)

func _add_sand_grid() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("96643c")
	material.roughness = 1.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for axis in range(2):
		for side in range(2):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			var offset := -0.7835 if side == 0 else 0.7835
			for step in range(81):
				var along := -2.42 + 4.84 * float(step) / 80.0
				var wiggle := sin(along * 6.1 + side * 1.7) * 0.009
				var width := 0.038 + 0.006 * sin(along * 9.0)
				for sign_value in [-1.0, 1.0]:
					var across: float = offset + wiggle + width * float(sign_value)
					var point := Vector3(across, -0.027, along) if axis == 0 else Vector3(along, -0.027, across)
					surface.add_vertex(point)
			var grid := MeshInstance3D.new()
			grid.mesh = surface.commit()
			grid.material_override = material
			grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(grid)

func _add_palm_canopy(crown: Vector3, count: int) -> void:
	for index in range(count):
		var angle := TAU * float(index) / float(count)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var length := 2.45 + 0.28 * sin(float(index) * 2.31)
		var vertices := PackedVector3Array()
		var indices := PackedInt32Array()
		var steps := 12
		for step in range(steps + 1):
			var t := float(step) / float(steps)
			var center := direction * (length * t) + Vector3(0.0, -0.78 * t * t, 0.0)
			var half_width := 0.035 + 0.28 * sin(PI * t) * (1.0 - t * 0.35)
			vertices.append(center + side * half_width)
			vertices.append(center - side * half_width)
		for step in range(steps):
			var a := step * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 3, a, a + 3, a + 2]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var leaf := MeshInstance3D.new()
		leaf.name = "WindFrondSupplement_%02d" % index
		leaf.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("3f8c46") if index % 2 == 0 else Color("69a84e")
		material.roughness = 0.9
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaf.material_override = material
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pivot := Node3D.new()
		pivot.name = "WindFrondSupplement_%02d" % index
		pivot.position = crown
		pivot.add_child(leaf)
		add_child(pivot)
		wind_fronds.append(pivot)
		wind_rest_rotations.append(pivot.rotation)

func _apply_ocean_shader(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.name.begins_with("OceanSurface"):
			var shader := Shader.new()
			shader.code = """
			shader_type spatial;
			render_mode cull_disabled;
			uniform vec3 deep_water : source_color = vec3(0.008, 0.075, 0.16);
			uniform vec3 sunlit_water : source_color = vec3(0.025, 0.20, 0.31);
			varying vec3 world_pos;

			float water_hash(vec2 p) {
				return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
			}
			float water_noise(vec2 p) {
				vec2 i = floor(p);
				vec2 f = fract(p);
				f = f * f * (3.0 - 2.0 * f);
				return mix(mix(water_hash(i), water_hash(i + vec2(1.0, 0.0)), f.x),
					mix(water_hash(i + vec2(0.0, 1.0)), water_hash(i + vec2(1.0)), f.x), f.y);
			}
			float water_height(vec2 p) {
				p *= vec2(0.62, 1.65);
				p += vec2(TIME * 0.055, TIME * 0.19);
				float warp = water_noise(p * 0.31 + vec2(4.0, 7.0));
				p += vec2(warp * 1.2, warp * 2.0);
				return water_noise(p) * 0.62 + water_noise(p * 2.13 + vec2(8.0, 3.0)) * 0.27
					+ water_noise(p * 4.31 + vec2(2.0, 9.0)) * 0.11;
			}

			void vertex() {
				vec3 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
				float shore_weight = smoothstep(-20.0, -4.0, world_vertex.z);
				float wave_a = world_vertex.x * 0.12 + world_vertex.z * 0.075 - TIME * 0.72;
				float wave_b = world_vertex.x * -0.17 + world_vertex.z * 0.13 - TIME * 0.49;
				float swell = sin(world_vertex.z * 0.48 + world_vertex.x * 0.11 - TIME * 1.1);
				world_vertex.y += sin(wave_a) * 0.07 + sin(wave_b) * 0.04;
				world_vertex.z += swell * 0.48 * shore_weight;
				VERTEX = (inverse(MODEL_MATRIX) * vec4(world_vertex, 1.0)).xyz;
				world_pos = world_vertex;
			}

			void fragment() {
				float x = world_pos.x;
				float z = world_pos.z;
				float fade = 1.0 - smoothstep(20.0, 55.0, length(VERTEX));
				vec2 p = world_pos.xz;
				float h = water_height(p);
				float dx = (water_height(p + vec2(0.07, 0.0)) - h) / 0.07;
				float dz = (water_height(p + vec2(0.0, 0.07)) - h) / 0.07;
				float shoreline = -4.35 + sin(x * 0.38 + TIME * 0.9) * 0.24;
				float shore_distance = abs(z - shoreline);
				float foam = (1.0 - smoothstep(0.04, 0.18 + h * 0.20, shore_distance)) * smoothstep(0.24, 0.63, h);
				ALBEDO = mix(deep_water, sunlit_water, mix(0.44, h * 0.75, fade));
				ALBEDO = mix(ALBEDO, vec3(0.68, 0.86, 0.81), foam * 0.83);
				vec3 wave_normal = normalize(vec3(-dx * 0.22 * fade, 1.0, -dz * 0.22 * fade));
				NORMAL = normalize((VIEW_MATRIX * vec4(wave_normal, 0.0)).xyz);
				ROUGHNESS = 0.30;
				METALLIC = 0.03;
			}
			"""
			var water_material := ShaderMaterial.new()
			water_material.shader = shader
			child.material_override = water_material
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return
		_apply_ocean_shader(child)

func _toggle_camera_view() -> void:
	if busy or camera_moving or not game_started:
		return
	camera_view_is_ocean = not camera_view_is_ocean
	camera_switch_button.text = "VISTA DO MAR  ↻" if camera_view_is_ocean else "VISTA DA PRAIA  ↻"
	camera_moving = true
	var preset_angle := 0.0 if camera_view_is_ocean else PI
	var destination := camera_pivot.rotation.y + wrapf(preset_angle - camera_pivot.rotation.y, -PI, PI)
	camera_tween = create_tween()
	camera_tween.tween_property(camera_pivot, "rotation:y", destination, 1.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	camera_tween.tween_callback(func():
		camera_moving = false
		camera_tween = null
	)

func _input(event: InputEvent) -> void:
	if not game_started or not is_instance_valid(camera_pivot):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			camera_dragging = event.pressed
			if camera_dragging and camera_moving:
				if camera_tween != null and camera_tween.is_running():
					camera_tween.kill()
				camera_moving = false
				camera_tween = null
		return
	if event is InputEventMouseMotion:
		if camera_dragging:
			camera_pivot.rotation.y = wrapf(camera_pivot.rotation.y - event.relative.x * 0.006, -PI, PI)
			camera_view_is_ocean = absf(camera_pivot.rotation.y) < PI * 0.5
			camera_switch_button.text = "VISTA DO MAR  ↻" if camera_view_is_ocean else "VISTA DA PRAIA  ↻"

func _layout_board_buttons() -> void:
	if not is_instance_valid(board_ui) or not is_instance_valid(camera_ref):
		return
	var half_cell := 0.70
	for index in range(cell_buttons.size()):
		var col := index % 3
		var row := int(index / 3)
		var center_x := (float(col) - 1.0) * CELL_SPACING
		var center_z := (float(row) - 1.0) * CELL_SPACING
		var min_pos := Vector2(INF, INF)
		var max_pos := Vector2(-INF, -INF)
		for dx in [-half_cell, half_cell]:
			for dz in [-half_cell, half_cell]:
				var screen := camera_ref.unproject_position(Vector3(center_x + dx, 0.05, center_z + dz))
				min_pos = min_pos.min(screen)
				max_pos = max_pos.max(screen)
		var margin := Vector2(7, 7)
		cell_buttons[index].position = min_pos + margin
		cell_buttons[index].size = (max_pos - min_pos - margin * 2).max(Vector2(8, 8))

func _style_panel(panel: PanelContainer, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(18)
	style.content_margin_left = 17
	style.content_margin_right = 17
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)

func _style_box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _new_game(start_immediately: bool = false) -> void:
	_layout_board_buttons()
	for child in get_children():
		if child.is_in_group("game_bottles") or child.is_in_group("match_effects"):
			child.queue_free()
	board = []
	for i in range(9):
		board.append(null)
		cell_buttons[i].text = ""
		cell_buttons[i].disabled = not start_immediately
		cell_buttons[i].modulate = Color(1, 1, 1, 0.03)
	current_player = player_type_by_number[first_player_number] if first_player_number >= 0 else 0
	busy = false
	game_over = false
	game_started = start_immediately
	victory_panel.visible = false
	victory_panel.scale = Vector2.ONE
	if is_instance_valid(end_overlay):
		end_overlay.visible = false
	status_label.text = "Escolha uma casa e torça pela garrafa!"
	_update_turn_text()

func _on_cell_pressed(index: int) -> void:
	if not game_started or busy or camera_moving or game_over or board[index] != null:
		return
	busy = true
	for button in cell_buttons:
		button.disabled = true
	var bottle := _make_bottle(current_player)
	add_child(bottle)
	bottle.add_to_group("game_bottles")
	var col := index % 3
	var row := int(index / 3)
	var target := Vector3((float(col) - 1.0) * CELL_SPACING, 0.65, (float(row) - 1.0) * CELL_SPACING)
	var outcome_stands := _draw_fair_outcome()
	var move_type := rng.randi_range(0, 3)
	status_label.text = ["Lançamento rápido!", "Giro curto…", "Giro acrobático…", "Segura esse giro longo!" ][move_type]
	var tween := create_tween()
	var spin_offset := rng.randf_range(-0.12, 0.12)
	var spins: float = [0.18, 1.1, 3.2, 6.0][move_type]
	var start_position := Vector3(0, 0.65, 4.6)
	bottle.position = start_position
	var flight_time: float = [0.64, 0.92, 1.28, 1.72][move_type]
	tween.tween_method(_animate_throw.bind(bottle, start_position, target, spins, spin_offset), 0.0, 1.0, flight_time)
	tween.tween_property(bottle, "position:y", 0.77, 0.12).set_trans(Tween.TRANS_BOUNCE)
	var final_yaw := rng.randf_range(-PI, PI)
	if outcome_stands:
		tween.tween_property(bottle, "position:y", 0.65, 0.20).set_trans(Tween.TRANS_BOUNCE)
		tween.parallel().tween_property(bottle, "rotation", Vector3(0, final_yaw, 0), 0.24).set_trans(Tween.TRANS_BACK)
	else:
		var fall_angle := rng.randf_range(PI * 0.40, PI * 0.60)
		tween.tween_property(bottle, "position:y", 0.32, 0.20).set_trans(Tween.TRANS_BOUNCE)
		tween.parallel().tween_property(bottle, "rotation", Vector3(fall_angle, 0, rng.randf_range(-0.18, 0.18)), 0.20).set_trans(Tween.TRANS_BACK)
	await tween.finished
	_spawn_impact(target)
	if not outcome_stands:
		_blink_and_remove_failed_bottle(bottle)
	# A garrafa caída continua visível como parte da cena, mas não ocupa a casa.
	# Uma nova jogada pode ser lançada para a mesma posição.
	board[index] = {"player": current_player, "success": true} if outcome_stands else null
	cell_buttons[index].disabled = outcome_stands
	cell_buttons[index].modulate = Color(1, 1, 1, 0)
	var line := _winning_line(current_player)
	if outcome_stands and not line.is_empty():
		game_over = true
		var winner_name := _water_name(current_player)
		var winner_number := _player_number_for_type(current_player)
		status_label.text = "Vitória! Três garrafas em pé formaram uma linha! 🌴"
		victory_label.text = "PARABÉNS, JOGADOR %d!\n%s venceu a partida!" % [winner_number, winner_name]
		victory_panel.visible = true
		end_title.text = "PARABÉNS, JOGADOR %d!" % winner_number
		end_detail.text = "%s venceu a partida. Uma ótima jogada para fechar o dia!" % winner_name
		end_overlay.visible = true
		victory_panel.pivot_offset = victory_panel.size * 0.5
		victory_panel.scale = Vector2(0.82, 0.82)
		var banner_tween := create_tween()
		banner_tween.tween_property(victory_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_draw_winning_strike(line)
		for cell in line:
			cell_buttons[cell].modulate = Color(1.0, 0.82, 0.38, 0.35)
	elif _is_forced_draw():
		game_over = true
		status_label.text = "Empate confirmado! Nenhuma linha pode ser completada."
		end_title.text = "EMPATE NA PRAIA!"
		end_detail.text = "Nenhum jogador pode alinhar três garrafas. Hora de uma revanche à beira-mar." if not _is_board_full() else "O tabuleiro encheu. Hora de uma revanche à beira-mar."
		end_overlay.visible = true
	else:
		status_label.text = "Ficou em pé! Ponto válido." if outcome_stands else "Caiu! Essa casa continua livre; tente nela de novo quando chegar sua vez."
		current_player = 1 - current_player
		for i in range(9):
			cell_buttons[i].disabled = board[i] != null
	busy = false
	_update_turn_text()

func _draw_winning_strike(line: Array) -> void:
	var first_cell: int = line[0]
	var last_cell: int = line[2]
	var start := Vector3((float(first_cell % 3) - 1.0) * CELL_SPACING, 0.49, (float(int(first_cell / 3)) - 1.0) * CELL_SPACING + 0.31)
	var finish := Vector3((float(last_cell % 3) - 1.0) * CELL_SPACING, 0.49, (float(int(last_cell / 3)) - 1.0) * CELL_SPACING + 0.31)
	var direction := finish - start
	var strike := MeshInstance3D.new()
	strike.name = "WinningRedStrike"
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.085, 0.045, direction.length())
	strike.mesh = stripe_mesh
	strike.position = start
	strike.scale = Vector3(1, 1, 0.001)
	strike.rotation.y = atan2(direction.x, direction.z)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color("ff2438")
	stripe_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stripe_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color("ff172e")
	stripe_mat.emission_energy_multiplier = 0.75
	strike.material_override = stripe_mat
	strike.add_to_group("match_effects")
	add_child(strike)
	var draw_tween := create_tween()
	draw_tween.tween_method(_reveal_winning_strike.bind(strike, start, direction), 0.001, 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _reveal_winning_strike(progress: float, strike: MeshInstance3D, start: Vector3, direction: Vector3) -> void:
	if not is_instance_valid(strike):
		return
	strike.scale.z = progress
	strike.position = start + direction * (progress * 0.5)

func _draw_fair_outcome() -> bool:
	# Uma bolsa embaralhada evita sequências absurdamente desbalanceadas:
	# em cada bloco de 20 lançamentos, exatamente 10 ficam em pé.
	if outcome_bag.is_empty():
		for i in range(10):
			outcome_bag.append(true)
			outcome_bag.append(false)
		outcome_bag.shuffle()
	return outcome_bag.pop_back()

func _animate_throw(progress: float, bottle: Node3D, start_position: Vector3, target: Vector3, spins: float, spin_offset: float) -> void:
	var position := start_position.lerp(target, progress)
	position.y += sin(progress * PI) * 2.8
	bottle.position = position
	# A cambalhota acontece em torno do eixo X, no plano vertical da jogada.
	var phase := TAU * spins * progress
	var wobble := sin(progress * TAU * 3.0) * 0.035
	bottle.rotation = Vector3(spin_offset + phase, wobble, 0)

func _blink_and_remove_failed_bottle(bottle: Node3D) -> void:
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(bottle) or bottle.is_queued_for_deletion():
		return
	# Seis ciclos de meio segundo: pisca durante três segundos e limpa a areia.
	for i in range(6):
		bottle.visible = false
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(bottle) or bottle.is_queued_for_deletion():
			return
		bottle.visible = true
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(bottle) or bottle.is_queued_for_deletion():
			return
	bottle.queue_free()

func _spawn_impact(target: Vector3) -> void:
	var burst := CPUParticles3D.new()
	burst.amount = 22
	burst.lifetime = 0.48
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.direction = Vector3.UP
	burst.spread = 78
	burst.gravity = Vector3(0, -5.5, 0)
	burst.initial_velocity_min = 0.45
	burst.initial_velocity_max = 1.8
	burst.scale_amount_min = 0.035
	burst.scale_amount_max = 0.09
	var grain := SphereMesh.new()
	grain.radius = 1.0
	grain.height = 2.0
	burst.mesh = grain
	var grain_mat := StandardMaterial3D.new()
	grain_mat.albedo_color = Color("f7dfaa")
	grain_mat.roughness = 1.0
	burst.material_override = grain_mat
	burst.position = Vector3(target.x, 0.08, target.z)
	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(0.9).timeout.connect(burst.queue_free)

	var ripple := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.23
	ring.rings = 8
	ring.ring_segments = 32
	ripple.mesh = ring
	ripple.rotation.x = PI * 0.5
	ripple.position = Vector3(target.x, 0.015, target.z)
	var ripple_mat := StandardMaterial3D.new()
	ripple_mat.albedo_color = Color(1.0, 0.88, 0.62, 0.82)
	ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ripple.material_override = ripple_mat
	add_child(ripple)
	var ripple_tween := create_tween()
	ripple_tween.set_parallel(true)
	ripple_tween.tween_property(ripple, "scale", Vector3(2.8, 2.8, 2.8), 0.42)
	ripple_tween.tween_property(ripple_mat, "albedo_color:a", 0.0, 0.42)
	ripple_tween.chain().tween_callback(ripple.queue_free)

	var camera_home := camera_ref.position
	var shake := create_tween()
	shake.tween_property(camera_ref, "position", camera_home + Vector3(0, -0.12, 0), 0.045)
	shake.tween_property(camera_ref, "position", camera_home, 0.13)

func _make_bottle(player: int) -> Node3D:
	var coastal := _load_coastal_model("bottle_still" if player == 0 else "bottle_sparkling", 1.26, true, true)
	if coastal != null:
		var pivot := Node3D.new()
		if not ResourceLoader.exists("res://assets/models/meshy/%s.glb" % ("bottle_still" if player == 0 else "bottle_sparkling")):
			coastal.rotation.y = PI
		pivot.add_child(coastal)
		return pivot
	var model_path := "res://assets/models/bottle_still.glb" if player == 0 else "res://assets/models/bottle_sparkling.glb"
	if ResourceLoader.exists(model_path):
		var bottle_scene := load(model_path) as PackedScene
		if bottle_scene != null:
			var imported_bottle := bottle_scene.instantiate() as Node3D
			if imported_bottle != null:
				return imported_bottle
	var root := Node3D.new()
	# O pivô fica no centro da garrafa: ela gira no próprio eixo e cai com peso.
	var model := Node3D.new()
	model.position.y = -0.60
	root.add_child(model)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.035, 0.105, 0.13, 0.86)
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.roughness = 0.38
	body_mat.metallic = 0.0
	var body := MeshInstance3D.new()
	body.mesh = _make_bottle_shell()
	body.material_override = body_mat
	model.add_child(body)
	var water := MeshInstance3D.new()
	var water_mesh := CylinderMesh.new()
	water_mesh.top_radius = 0.19
	water_mesh.bottom_radius = 0.20
	water_mesh.height = 0.36
	water.mesh = water_mesh
	water.position.y = 0.23
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.004, 0.035, 0.055, 0.95)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.26
	water.material_override = water_mat
	model.add_child(water)
	var neck := MeshInstance3D.new()
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.105
	neck_mesh.bottom_radius = 0.105
	neck_mesh.height = 0.14
	neck.mesh = neck_mesh
	neck.position.y = 1.02
	neck.material_override = body_mat
	model.add_child(neck)
	var label := MeshInstance3D.new()
	var label_mesh := CylinderMesh.new()
	label_mesh.top_radius = 0.278
	label_mesh.bottom_radius = 0.278
	label_mesh.height = 0.29
	label.mesh = label_mesh
	label.position.y = 0.43
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = load("res://assets/label_normal.svg" if player == 0 else "res://assets/label_sparkling.svg")
	lm.roughness = 0.72
	label.material_override = lm
	model.add_child(label)
	for i in range(4):
		var bubble := MeshInstance3D.new()
		var bubble_mesh := SphereMesh.new()
		bubble_mesh.radius = 0.025 if i % 2 == 0 else 0.035
		bubble_mesh.height = bubble_mesh.radius * 2.0
		bubble.mesh = bubble_mesh
		bubble.position = Vector3([-0.11, 0.07, -0.05, 0.13][i], 0.15 + float(i) * 0.075, 0.18)
		var bubble_mat := StandardMaterial3D.new()
		bubble_mat.albedo_color = Color(0.84, 0.98, 1.0, 0.9)
		bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bubble.material_override = bubble_mat
		model.add_child(bubble)
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.13
	cap_mesh.bottom_radius = 0.13
	cap_mesh.height = 0.12
	cap.mesh = cap_mesh
	cap.position.y = 1.15
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color("ad5b14") if player == 0 else Color("167c70")
	cap.material_override = cm
	model.add_child(cap)
	for i in range(12):
		var rib := MeshInstance3D.new()
		var rib_mesh := BoxMesh.new()
		rib_mesh.size = Vector3(0.018, 0.11, 0.018)
		rib.mesh = rib_mesh
		var angle := TAU * float(i) / 12.0
		rib.position = Vector3(cos(angle) * 0.125, 1.15, sin(angle) * 0.125)
		rib.rotation.y = -angle
		rib.material_override = cm
		model.add_child(rib)
	return root

func _make_bottle_shell() -> ArrayMesh:
	var profile := [
		Vector2(0.0, 0.035), Vector2(0.18, 0.035), Vector2(0.25, 0.075),
		Vector2(0.27, 0.14), Vector2(0.27, 0.59), Vector2(0.255, 0.70),
		Vector2(0.22, 0.78), Vector2(0.15, 0.84), Vector2(0.11, 0.89),
		Vector2(0.11, 1.035), Vector2(0.13, 1.055), Vector2(0.13, 1.09), Vector2(0.0, 1.09)
	]
	const segments := 48
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size()):
		for side in range(segments):
			var angle := TAU * float(side) / float(segments)
			var point: Vector2 = profile[row]
			surface.set_uv(Vector2(float(side) / float(segments), point.y))
			surface.add_vertex(Vector3(cos(angle) * point.x, point.y, sin(angle) * point.x))
	for row in range(profile.size() - 1):
		for side in range(segments):
			var next_side := (side + 1) % segments
			var lower := row * segments + side
			var lower_next := row * segments + next_side
			var upper := (row + 1) * segments + side
			var upper_next := (row + 1) * segments + next_side
			surface.add_index(lower)
			surface.add_index(upper)
			surface.add_index(lower_next)
			surface.add_index(lower_next)
			surface.add_index(upper)
			surface.add_index(upper_next)
	surface.generate_normals()
	return surface.commit()

func _winning_line(player: int) -> Array:
	for line in WIN_LINES:
		var wins := true
		for cell in line:
			if board[cell] == null or board[cell]["player"] != player or not board[cell]["success"]:
				wins = false
				break
		if wins:
			return line
	return []

func _is_board_full() -> bool:
	for cell in board:
		if cell == null:
			return false
	return true

func _has_possible_win(player: int) -> bool:
	# Uma linha continua possível enquanto não contiver garrafa do adversário.
	for line in WIN_LINES:
		var possible := true
		for cell in line:
			if board[cell] != null and board[cell]["player"] != player:
				possible = false
				break
		if possible:
			return true
	return false

func _is_forced_draw() -> bool:
	return not _has_possible_win(0) and not _has_possible_win(1)

func _update_turn_text() -> void:
	if game_over:
		turn_label.text = "FIM DE JOGO · toque em Nova Partida para jogar de novo"
	elif not game_started:
		turn_label.text = "Aguardando o sorteio de quem começa"
	else:
		var who := _player_number_for_type(current_player)
		turn_label.text = "Vez: Jogador %d · %s" % [who, _water_name(current_player)]
	if score_labels.size() >= 2:
		for player_number in range(2):
			var type_id := player_type_by_number[player_number]
			var marker := "●" if type_id == 0 else "●"
			var active := "  ← sua vez" if current_player == type_id and not game_over and game_started else ""
			score_labels[player_number].add_theme_color_override("font_color", Color("ffc0d4") if type_id == 0 else Color("ffd18b"))
			score_labels[player_number].text = "%s  Jogador %d · %s%s" % [marker, player_number + 1, _water_name(type_id), active]

func _water_name(type_id: int) -> String:
	return "Água sem gás" if type_id == 0 else "Água com gás"

func _player_number_for_type(type_id: int) -> int:
	return player_type_by_number.find(type_id) + 1
