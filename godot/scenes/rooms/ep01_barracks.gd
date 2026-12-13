extends "res://scenes/rooms/ep01_room.gd"
const KEY := "ep01_barracks_cabinet_key_down"
const MIRROR := "ep01_bathroom_mirror"

## Una chiave raccolta e poi usata rimane assente anche rientrando dal bagno.
func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	$mirrorTrick.visible = flag(state, "mirror")
	$cabinetKey.visible = not flag(state, "dropped")
	$cabinetKeyDown.visible = not $cabinetKey.visible and KEY not in state.collected
	$boots.visible = flag(state, "unlocked") and BOOTS not in state.collected
	if flag(state, "dropped"):
		$sleeper1.position.y = 84
		$sleeper1/Visual.texture = $sleeper2/Visual.texture
	if flag(state, "unlocked"):
		$cabinet1/Visual.texture = preload("res://assets/graphics/ep01_barracks/cabinet1open.png")
		$vent.interaction_kind = "exit"
	if flag(state, "vent"):
		$vent/Visual.texture = preload("res://assets/graphics/ep01_barracks/vent_open.png")

func examine(state: State, id: String) -> Array[Row]:
	if id == "Harris":
		if flag(state, "won"): return dialogue([332])
		if flag(state, "mirror"): return dialogue([343])
		if flag(state, "lost"): return dialogue([336])
	return super.examine(state, id)

## Posizioni imposte dalla regia della partita e dal trucco dello specchio.
func approach_x(state: State, target: Hotspot, actor, examining: bool, item: String) -> float:
	if not examining:
		if target == $Harris and item in ["", SMOKE]: return 394
		if target == $castello2 and item == MIRROR: return 538
		if target == $sleeper1 and item == "ep01_cabin_magnet_feather": return 638
		if target.hotspot_id.begins_with("cabinet"): return actor.approach_position(target, true)
	return super.approach_x(state, target, actor, examining, item)

## Le mani sono consecutive nella scala del poker. Lo specchio decide chi vince.
func _play(state: State) -> Array[Row]:
	var hand := randi_range(8, 14)
	var win := flag(state, "mirror")
	var first := "Harris" if win else "player"
	var second := "player" if win else "Harris"
	var rows: Array[Row] = [
		row([face_to("player", false), line(323, "Harris")]), row([line(324, "Harris")]),
		row([sprite_to("player", "sit"), line(325, "Harris")]),
		row([sprite_to("player", "play"), line(-2)]), row([line(-2, "Harris")]),
		row([line(-2)]), row([line(-2, "Harris")]), row([line(-hand, first)]), row([line(-hand - 1, second)])]
	if win:
		rows.append_array([row([line(326, "Harris")]), row([line(327)]),
			row([line(328, "Harris"), add_obj(MATCHES), mark("won")]), row([line(330)]), row([line(331, "Harris")])])
	else:
		rows.append_array([row([line(333)]), row([line(334)]), row([line(335, "Harris"), leave_obj(SMOKE), mark("lost")])])
	rows.append(row([sprite_to("player", "idle")], false))
	return rows

func interact(state: State, id: String, item := "") -> Array[Row]:
	if find_hotspot(id) == null or (item != "" and not state.has_item(item)): return []
	if item == AX and id in ["sleeper1", "sleeper2", "Harris"]: return dialogue([208])
	match id:
		"Harris":
			if item == MIRROR: return dialogue([318])
			if flag(state, "won") and item in ["", SMOKE]: return dialogue([319])
			if item == SMOKE: return _play(state)
			if item == "":
				return [row([face_to("player", false), line(-1)]), row([line(320, id)]), row([line(321)]), row([line(322, id), mark("talked")], false)]
		"castello2":
			if item == MIRROR:
				if not flag(state, "talked"): return dialogue([344])
				return [row([sprite_to("player", "back"), line(342)]), row([mark("mirror"), leave_obj(MIRROR)], false)]
		"sleeper1":
			if item == "ep01_cabin_magnet_feather" and not flag(state, "dropped"):
				return [row([sprite_to("player", "back"), line(337)]), row([line(338, id)]), row([line(339)]),
					row([line(-3, id), move_to("cabinetKey", Vector2(596,188), 0.3)]), row([mark("dropped"), line(340)], false)]
		"cabinet1", "cabinet2", "cabinet3":
			if item == KEY and id == "cabinet1":
				return [row([sprite_to("player", "back"), leave_obj(KEY), mark("unlocked"), line(346)], false)]
			if item == KEY or (item == "" and (id != "cabinet1" or not flag(state, "unlocked"))):
				return [row([sprite_to("player", "back"), line(345 if item == KEY else 303)], false)]
			if item == "": return [row([say("player","common.missing_response")], false)]
		"vent":
			if item == "" and flag(state, "unlocked"):
				return [row([sprite_to("player","back"), line(341)]), climb(56,4), row([mark("vent")], false),
					row([change_room("ep01_bathroom","from_barracks")], false)]
	return super.interact(state, id, item)
