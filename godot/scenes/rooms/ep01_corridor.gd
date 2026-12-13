extends "res://scenes/rooms/ep01_room.gd"
## La lampada resta accesa fino al taglio del filo, anche dopo averne intuito l'uso.
func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	$axBoxOpen.visible = flag(state, "case_open")
	$axBoxClose.visible = not $axBoxOpen.visible
	$wireVBroken.visible = flag(state, "cut")
	$wireVNormal.visible = not $wireVBroken.visible
	$lampBlink.visible = $wireVNormal.visible
	$lampNude.visible = flag(state, "helmet_taken")
	$lampOff.visible = $wireVBroken.visible and not $lampNude.visible

func centered_targets(item: String) -> Array:
	return ["axe", "door_kelvin", "wireVNormal", "lampOff", "lampBlink"] if item != AX else ["wireVNormal"]

func examine(state: State, id: String) -> Array[Row]:
	if id == "lampBlink" and $lampBlink.visible and flag(state, "searching", "ep01_laboratory"):
		return dialogue([215])
	return super.examine(state, id)

## Il marinaio può sostituire la sigaretta persa al tavolo, fino alla vittoria.
func _smoker(state: State) -> Array[Row]:
	if flag(state, "won", "ep01_barracks"):
		return dialogue([221, line(222, "smoker")])
	if not flag(state, "talked", "ep01_barracks"):
		return dialogue([226, line(227, "smoker"), 228, line(229, "smoker")])
	if state.has_item(SMOKE):
		return dialogue([221, line(223, "smoker")])
	return [row([line(221)]), row([line(224, "smoker")]), row([add_obj(SMOKE)], false)]

func interact(state: State, id: String, item := "") -> Array[Row]:
	if find_hotspot(id) == null or (item != "" and not state.has_item(item)):
		return []
	var searching := flag(state, "searching", "ep01_laboratory")
	match id:
		"smoker":
			if item == "": return _smoker(state)
			if item == AX: return dialogue([208])
		"door_kelvin", "axe":
			if item == "":
				return [row([sprite_to("player", "back"), line(209 if id == "door_kelvin" else 202)], false)]
			if id == "axe" and item == SMOKE: return dialogue([203])
			if id == "axe" and item == MATCHES:
				return [row([sprite_to("player", "back"), line(231)]), row([mark("case_open"), line(232)]),
					row([line(233)]), row([add_obj(AX)], false)]
		"axBoxOpen":
			if item == MATCHES: return dialogue([205])
		"wireVNormal":
			if item == AX:
				if not searching: return dialogue([214])
				return [row([sprite_to("player", "back"), line(235)]), row([line(236)]), row([mark("cut"), line(237)], false)]
		"lampBlink":
			if item == AX: return dialogue([216 if searching else 214])
			if searching and item == "": return [row([sprite_to("player", "up"), line(230)], false)]
		"lampOff", "lampNude":
			if item == AX: return dialogue([214])
			if id == "lampOff" and item == "":
				return [row([line(218)]), row([sprite_to("player", "up"), add_obj(HELMET), mark("helmet_taken")], false)]
	return super.interact(state, id, item)
