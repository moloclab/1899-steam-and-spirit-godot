extends "res://scenes/rooms/ep01_room.gd"
## I quattro comandi spostano l'occhio sulla mappa con un passo di quattro pixel.
const DELTAS := {"UPcontrol":Vector2i.UP, "DWcontrol":Vector2i.DOWN, "DXcontrol":Vector2i.RIGHT, "SXcontrol":Vector2i.LEFT}

func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	$eyeMap.position = Vector2(state.get_data(definition.room_id, "x"), state.get_data(definition.room_id, "y"))
	$bitume.visible = flag(state, "open") and $bitume.item_id not in state.collected
	if flag(state, "open"):
		$safe/Visual.texture = preload("res://assets/graphics/ep01_study/r5_safe_open.png")

func centered_targets(_item: String) -> Array:
	return ["safe", "door_corridoio", "DXcontrol", "SXcontrol"]

## La combinazione corretta blocca definitivamente il geoscopio.
func _move_eye(state: State, id: String) -> Array[Row]:
	if flag(state, "open"): return dialogue([529])
	var pos := Vector2i($eyeMap.position) + Vector2i(DELTAS[id]) * 4
	pos = pos.clamp(Vector2i(508,44), Vector2i(676,120))
	var rows: Array[Row] = [row([sprite_to("player", "back"), mark("x",pos.x), mark("y",pos.y)], false)]
	if pos == Vector2i(588,80):
		rows.append_array([row([line(-4, "safe")]), row([face_to("player", true), line(527)]), row([mark("open"), line(528)], false)])
	return rows

func interact(state: State, id: String, item := "") -> Array[Row]:
	if item == MATCHES and id in ["booksUp", "booksDown"]: return dialogue([508])
	if item == "":
		if id in DELTAS: return _move_eye(state, id)
		if id == "safe" and not flag(state, "open"): return [row([sprite_to("player", "up"), line(503)], false)]
		if id == "door_corridoio": return [row([sprite_to("player", "back"), line(209)], false)]
	return super.interact(state, id, item)
