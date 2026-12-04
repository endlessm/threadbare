# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
extends "res://tools/scene_test.gd"
## PlayerDetectBarrels: which barrel is highlighted for the nearest projectile.
##
## Run it with tools/run-tests.py, or play it in the editor (Run Current Scene).
##
## Each case under Cases has a Player, a frozen Projectile and some barrels. Its metadata says:
## [br]- expected_highlight: the barrel that should be highlighted, or an empty path for none.
## [br]- repel: also repel the projectile for real, and check that it fills that barrel.
## [br]Barrels with the locked metadata are locked when the case starts.
## [br][br]
## RangeAndDefeat has extra steps: the projectile moves to the OutOfRange marker and back, and
## then the player is defeated.


func run() -> void:
	set_abilities([Enums.PlayerAbilities.ABILITY_A, Enums.PlayerAbilities.ABILITY_A_MODIFIER_3])
	var first_player := %Cases.get_child(0).get_node("Player") as Player
	check("line is top level", first_player.player_detect_barrels.line.top_level)
	await run_cases(%Cases, _run_case)


func _run_case(case: Node2D) -> void:
	var player := case.get_node("Player") as Player
	var projectile := case.get_node("Projectile") as Projectile
	for barrel in _get_barrels(case):
		if barrel.get_meta("locked", false):
			barrel.is_locked = true
	var expected_path: NodePath = case.get_meta("expected_highlight", NodePath())
	var expected: FillingBarrel = null
	if not expected_path.is_empty():
		expected = case.get_node(expected_path) as FillingBarrel

	await _check_highlight("highlight", case, player, expected)

	if case.get_meta("repel", false):
		await look()
		var detect := player.player_detect_barrels
		projectile.freeze = false
		projectile.got_repelled(detect.global_position.direction_to(projectile.global_position))
		await wait_physics_frames(240)
		check("real repel fills it", expected._amount == 1)

	if case.name == "RangeAndDefeat":
		await look()
		var in_range := projectile.position
		projectile.position = (case.get_node("OutOfRange") as Node2D).position
		await _check_highlight("out of range", case, player, null)
		await look()
		projectile.position = in_range
		await _check_highlight("in range again", case, player, expected)
		await look()
		player.mode = Player.Mode.DEFEATED
		await _check_highlight("defeated", case, player, null)


func _check_highlight(
	description: String,
	case: Node2D,
	player: Player,
	expected: FillingBarrel,
) -> void:
	await wait_physics_frames(8)
	var highlighted := _get_barrels(case).filter(
		func(barrel: FillingBarrel) -> bool:
			return barrel.highlighted,
	)
	var glowing := _get_barrels(case).filter(
		func(barrel: FillingBarrel) -> bool:
			return barrel.barrel_glow.visible,
	)
	var passed := highlighted.size() == (1 if expected else 0) and glowing == highlighted
	if expected and passed:
		passed = highlighted[0] == expected
	var line := player.player_detect_barrels.line
	var aiming_color := player.player_detect_barrels.aiming_line_color
	var is_aiming_color := Color(line.color, 1.0).is_equal_approx(Color(aiming_color, 1.0))
	# The path relative to the case, so it reads the same in every case.
	var path: Array[Vector2] = []
	for point in line.points:
		path.append((point - case.global_position).round())
	var details := (
		"highlighted %s, glowing %s, line opacity %.2f, aiming color %s, line path %s"
		% [_get_names(highlighted), _get_names(glowing), line.color.a, is_aiming_color, path]
	)
	check(description, passed, details)


func _get_names(nodes: Array) -> Array[String]:
	var names: Array[String] = []
	for node: Node in nodes:
		names.append(node.name)
	return names


func _get_barrels(case: Node) -> Array[FillingBarrel]:
	var barrels: Array[FillingBarrel] = []
	for child in case.get_children():
		if child is FillingBarrel:
			barrels.append(child)
	return barrels
