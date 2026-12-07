extends RefCounted
## Conserva soltanto l'intenzione del giocatore durante l'avvicinamento, senza modificare enigmi.
const Row = preload("res://scripts/actions/action_row.gd")
var _pending: Dictionary = {}

## Il bersaglio viene identificato per ID nella stanza corrente, mai conservato come nodo differito.
func request(hotspot: Hotspot, item_id: String, examining: bool, rooms, state = null) -> void:
	_pending = {"target": hotspot.hotspot_id, "item": item_id, "examining": examining}
	rooms.actor.stop_walking()
	if rooms.current_room.can_walk(state):
		rooms.actor.target_x = rooms.walk_x(state, rooms.current_room.approach_x(state, hotspot, rooms.actor, examining, item_id))

## Cancella la richiesta e ferma il movimento senza alterare inventario e progressi.
func cancel(rooms) -> void:
	_pending.clear()
	if is_instance_valid(rooms.actor):
		rooms.actor.stop_walking()

## La validità e il possesso dell'oggetto vengono rivalutati dopo l'avvicinamento.
func take_ready_actions(state, rooms) -> Array[Row]:
	if _pending.is_empty() or not rooms.actor.has_arrived():
		return []
	# Consuma l’intenzione una sola volta, prima che una sequenza possa causare un cambio stanza.
	var request_data := _pending.duplicate()
	_pending.clear()
	# All'arrivo guarda il centro dell'oggetto, anche se il cammino lo ha portato oltre il suo bordo.
	var hotspot: Hotspot = rooms.find_hotspot(request_data.target)
	if hotspot != null:
		var target_center: Vector2 = rooms.actor.to_local(hotspot.to_global(hotspot.hit_size / 2.0))
		if not is_equal_approx(target_center.x, rooms.actor.half_width):
			rooms.actor.flip_h = target_center.x < rooms.actor.half_width
	# La stanza verifica il bersaglio e decide le regole narrative dopo l'avvicinamento.
	if request_data.examining:
		return rooms.current_room.examine(state, request_data.target)
	return rooms.current_room.interact(state, request_data.target, request_data.item)
