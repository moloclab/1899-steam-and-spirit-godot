extends "res://scenes/rooms/ep01_room.gd"
## Lo specchio viene raccolto una volta sola e può essere installato nella camerata.
func centered_targets(_item: String) -> Array:
	return ["sink"]

func interact(state: State, id: String, item := "") -> Array[Row]:
	if id == "sink" and item == "":
		return [row([sprite_to("player", "back"), line(108)], false)]
	return super.interact(state, id, item)
