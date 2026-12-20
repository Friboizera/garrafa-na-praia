extends Node3D

# Two overlapping ranges beyond the inland sand, with atmospheric color
# baked into the vertices so they remain visible in the compatibility renderer.
func _ready() -> void:
	_build_range(76.0, 155.0, 16.0, 41, Color("526f79"), Color("77939a"))
	_build_range(37.0, 88.0, 7.5, 17, Color("3c655c"), Color("668376"))

func _build_range(near_z: float, far_z: float, height: float, seed_value: int, low: Color, high: Color) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var foliage := FastNoiseLite.new()
	foliage.seed = seed_value + 100
	foliage.frequency = 0.19
	foliage.fractal_octaves = 3
	var ridges := FastNoiseLite.new()
	ridges.seed = seed_value + 30
	ridges.frequency = 0.055
	ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridges.fractal_octaves = 4
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := 220
	var rows := 32
	var points: Array[Vector3] = []
	var colors: Array[Color] = []
	for row in range(rows + 1):
		var t := float(row) / float(rows)
		var z := lerpf(near_z, far_z, t)
		var envelope := pow(maxf(sin(PI * t), 0.0), 1.15)
		for col in range(columns + 1):
			var x := lerpf(-250.0, 250.0, float(col) / float(columns))
			var broad := 0.72 + 0.20 * sin(x * 0.057 + seed_value) + 0.10 * cos(x * 0.11)
			var detail := noise.get_noise_2d(x, z)
			var ridge := ridges.get_noise_2d(x, z)
			var elevation := maxf(0.0, envelope * height * (broad * 0.85 + detail * 0.23 + (ridge + 1.0) * 0.13))
			points.append(Vector3(x, elevation - 0.18, z))
			var tint := clampf(0.40 + detail * 0.35 + elevation / height * 0.25 + foliage.get_noise_2d(x, z) * 0.23, 0.0, 1.0)
			var color := low.lerp(high, tint)
			if seed_value == 17:
				color = Color("a18a5e").lerp(color, smoothstep(0.05, 1.8, elevation))
			colors.append(color)
	for row in range(rows):
		for col in range(columns):
			var a := row * (columns + 1) + col
			var b := a + 1
			var c := a + columns + 1
			var d := c + 1
			for index in [a, c, b, b, c, d]:
				surface.set_color(colors[index])
				surface.add_vertex(points[index])
	surface.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.mesh = surface.commit()
	terrain.name = "Serra distante" if seed_value == 41 else "Serra da costa"
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/serra_terrain.gdshader")
	terrain.material_override = material
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)
