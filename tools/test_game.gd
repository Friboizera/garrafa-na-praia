extends SceneTree

# Run with Godot --headless --path . --script tools/test_game.gd
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 8.0
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	if game.cell_buttons.size() != 9 or game.wind_fronds.is_empty():
		push_error("Expected nine cells and animated palm fronds")
		quit(1)
		return
	game._select_water_type(1)
	if game.selected_water_type != 1 or not game.water_cards[1].button_pressed or game.water_cards[0].button_pressed:
		push_error("Expected the sparkling bottle card to be selected")
		quit(1)
		return
	game._select_water_type(0)
	game.first_player_number = 0
	game._start_game()
	game.outcome_bag.clear()
	game.outcome_bag.append(false)
	game._on_cell_pressed(0)
	await create_timer(2.8).timeout
	if game.board[0] != null:
		push_error("A failed throw must leave its cell free")
		quit(1)
		return
	for cell in [0, 3, 1, 4, 2]:
		game.outcome_bag.clear()
		game.outcome_bag.append(true)
		game._on_cell_pressed(cell)
		await create_timer(2.8).timeout
	if not game.game_over or game.get_tree().get_nodes_in_group("match_effects").is_empty():
		push_error("Expected a victory and red strike")
		quit(1)
		return
	game._new_game(false)
	game.first_player_number = 0
	game._start_game()
	var draw_moves := [0, 1, 2, 4, 3, 5, 7, 6]
	for turn in range(draw_moves.size()):
		game.outcome_bag.clear()
		game.outcome_bag.append(true)
		game._on_cell_pressed(draw_moves[turn])
		await create_timer(2.8).timeout
		if turn < 7 and game.game_over:
			push_error("Draw was declared while a winning line remained possible")
			quit(1)
			return
	if not game.game_over or game.board[8] != null or not game._is_forced_draw():
		push_error("Expected an early draw with one empty cell")
		quit(1)
		return
	print("PASS: bottle selection, throws, victory and early draw")
	quit()
