extends "res://scripts/world/room.gd"
## Lessico condiviso dell'episodio. I numeri corrispondono a speech[] dell'edizione originale.
const AREAS := ["", "cabin", "corridor", "barracks", "bathroom", "study", "lower_deck", "laboratory", "kitchen", "bridge", "finale"]
const Collectible = preload("res://scripts/hotspots/collectible.gd")
const AX := "ep01_corridor_ax"
const SMOKE := "ep01_corridor_cigarette"
const MATCHES := "ep01_barracks_match_box"
const DOC := "ep01_bridge_mission_doc"
const HAT := "ep01_study_kelvin_hat"
const BOOTS := "ep01_barracks_boots"
const SUIT := "ep01_barracks_suit"
const HELMET := "ep01_corridor_helmet"

## I valori negativi identificano le battute letterali presenti solo negli script.
func line(n: int, who := "player") -> Step:
	var key := "ep01.extra.%d" % -n if n <= 0 else "ep01.%s.s%d" % [AREAS[n / 100], n]
	return say(who, key)

## Le battute intermedie attendono un clic. L'ultima resta visibile a controllo restituito.
func dialogue(lines: Array) -> Array[Row]:
	var rows: Array[Row] = []
	for value in lines:
		var action: Step = line(value) if value is int else value
		rows.append(row([action]))
	if not rows.is_empty():
		rows.back().wait_for_confirmation = false
	return rows

## Ogni effetto viene applicato dal runner, insieme alla battuta corrispondente.
func mark(field: String, value: Variant = true) -> Step:
	return change_data(definition.room_id, field, value)

func flag(state: State, field: String, scope := "") -> bool:
	return state.get_data(definition.room_id if scope.is_empty() else scope, field) == true

## Per scale e condotti la quota è quella del bordo superiore dello sprite originale.
func climb(x: float, y: float) -> Row:
	return row([sprite_to("player", "climb"), move_to("player", Vector2(x - 27, y), absf(100 - y) * 0.06 / 4.0)], false)

## Azioni comuni con appoggio al centro dell'oggetto e pose specifiche per le raccolte.
func approach_x(state: State, hotspot: Hotspot, actor, examining: bool, item: String) -> float:
	if not examining and (hotspot is Collectible or hotspot.interaction_kind == "exit" or hotspot.hotspot_id in centered_targets(item)):
		return actor.approach_position(hotspot, true)
	return super.approach_x(state, hotspot, actor, examining, item)

func centered_targets(_item: String) -> Array:
	return []

func interact(state: State, id: String, item := "") -> Array[Row]:
	var target := find_hotspot(id)
	if target == null:
		return []
	if target is Collectible and item.is_empty():
		var pose: String = {"boots":"down", "suit":"up", "cabinetKeyDown":"down", "mirror":"back", "bitume":"up"}.get(id, "")
		if not pose.is_empty():
			var before: Array[Row] = []
			var effects: Array[Step] = [sprite_to("player", pose)]
			return target.interact_with_pickup(state, item, before, effects)
	if id == "stair" and item.is_empty():
		var rows := super.interact(state, id, item)
		rows.push_front(climb(target.position.x + target.hit_size.x / 2, -60))
		return rows
	return super.interact(state, id, item)
