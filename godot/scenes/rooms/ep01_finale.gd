extends "res://scenes/rooms/ep01_room.gd"
## Il fondale scorre indipendentemente dalla sequenza della capsula.
func _ready() -> void:
	super._ready()
	var current := create_tween().set_loops()
	current.tween_property($water, "position:y", -484.0, 36.0)
	current.tween_property($water, "position:y", 0.0, 0.0)

func can_walk(_state: State) -> bool:
	return false

func _pause(seconds: float) -> Step:
	var delay := Step.new()
	delay.kind = Step.Kind.WAIT
	delay.seconds = seconds
	return delay

## Il palombaro parte sopra lo schermo. L'ultima conferma riporta al menu.
func on_enter(state: State, _entry: String, _restoring: bool) -> Array[Row]:
	var initial: Array[Step] = [move_to("player",Vector2(288,-60)), Step.camera(320)]
	for item in state.inventory: initial.append(leave_obj(item))
	var rows: Array[Row] = [row(initial,false),
		row([move_to("capsule",Vector2(296,-4),2)],false),
		row([move_to("capsule",Vector2(296,12),2)],false),
		row([sprite_to("player","swim"),move_to("player",Vector2(288,80),9)],false),
		row([sprite_to("player","swim2"),move_to("player",Vector2(288,112),3)],false),
		row([move_to("capsule",Vector2(296,-128),6),move_to("leviathan",Vector2(0,-56),6)],false)]
	for n in range(1000,1005): rows.append(row([line(n)]))
	rows.append(row([_pause(3)],false))
	rows.append(row([Step.music("main"),_pause(2)],false))
	rows.append(row([Step.screen("","",preload("res://assets/graphics/ep01_finale/screen_end_ep.png"),true)]))
	return rows
