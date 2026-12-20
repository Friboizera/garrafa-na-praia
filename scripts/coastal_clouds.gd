extends Node3D

const CLOUD_SHADER := preload("res://scripts/cloud_bank.gdshader")
var cloud_banks: Array[MeshInstance3D] = []
var home_positions: Array[Vector3] = []
var elapsed := 0.0

func _ready() -> void:
	# Position, width, height and opacity of distant cloud banks.
	var banks := [
		[Vector3(-43, 7.0, -83), 30.0, 5.5, 0.72],
		[Vector3(-9, 5.5, -96), 24.0, 4.2, 0.66],
		[Vector3(24, 8.5, -88), 34.0, 6.5, 0.78],
		[Vector3(59, 6.0, -106), 26.0, 4.4, 0.65],
		[Vector3(-40, 16.0, 112), 34.0, 6.0, 0.65],
		[Vector3(9, 18.0, 120), 42.0, 7.0, 0.70],
		[Vector3(60, 15.0, 105), 27.0, 5.0, 0.65]
	]
	for index in range(banks.size()):
		var bank: Array = banks[index]
		var cloud := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(bank[1], bank[2])
		cloud.mesh = quad
		cloud.position = bank[0]
		cloud.rotation.y = atan2(-cloud.position.x, -cloud.position.z)
		var material := ShaderMaterial.new()
		material.shader = CLOUD_SHADER
		material.set_shader_parameter("seed", float(index) * 3.7)
		material.set_shader_parameter("opacity", bank[3])
		cloud.material_override = material
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cloud)
		cloud_banks.append(cloud)
		home_positions.append(cloud.position)

func _process(delta: float) -> void:
	elapsed += delta
	for index in range(cloud_banks.size()):
		cloud_banks[index].position.x = home_positions[index].x + sin(elapsed * 0.025 + index) * 2.0
