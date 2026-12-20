extends SceneTree

# Run without --headless to capture the rendered game preview.
func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	if "--menu" in OS.get_cmdline_user_args():
		for frame in range(12):
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://assets/meshy/references/menu_preview.png")
		print("Saved menu preview")
		quit()
		return
	game.first_player_number = 0
	game._start_game()
	var beach_view := "--beach" in OS.get_cmdline_user_args()
	if beach_view:
		game.camera_pivot.rotation.y = PI + 0.16
		game.camera_view_is_ocean = false
		game.camera_switch_button.text = "VISTA DA PRAIA  ↻"
	for cell in [0, 1, 4, 6, 8]:
		var bottle: Node3D = game._make_bottle(0 if cell in [0, 4, 8] else 1)
		game.add_child(bottle)
		bottle.position = Vector3((float(cell % 3) - 1.0) * 1.55, 0.65, (float(int(cell / 3)) - 1.0) * 1.55)
	for frame in range(12):
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var destination := "res://assets/meshy/references/paisagem_praia.png" if beach_view else "res://assets/meshy/references/paisagem_mar.png"
	image.save_png(destination)
	print("Saved ", destination)
	quit()
