extends "res://scenes/rooms/ep01_room.gd"
## Il secondo serbatoio deve contenere esattamente 23 delle 27 unità disponibili.
const GEAR := {"ep01_kitchen_heavy_boots":"boots", "ep01_kitchen_suit_waterproof":"suit", HELMET:"helmet"}
const REQUESTS := {"helmet":729, "suit":730, "boots":731}

func _full(state: State) -> bool:
	return state.get_data(definition.room_id, "water2") == 23

## L'offset della superficie riproduce lo sfondo scorrevole delle cinque capsule.
func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	for i in range(1,6):
		var water := get_node("capsule%dWater" % i)
		var level: int = state.get_data(definition.room_id, "water%d" % i)
		water.get_node("Mask/Visual").position.y = (27 - level) * 4

func approach_x(state: State, target: Hotspot, actor, examining: bool, item: String) -> float:
	if not examining:
		if target == $pumper or (target == $Cook and item in ["", DOC]): return 202
		if target.hotspot_id.begins_with("controlCapsule"): return actor.approach_position(target,true)
	return super.approach_x(state, target, actor, examining, item)

## Per una divisione dispari il secondo ramo riceve l'unità residua.
func _pump(state: State, index: int) -> Array[Row]:
	if _full(state): return dialogue([713])
	var levels: Array[int] = []
	for i in range(1,6):
		levels.append(state.get_data(definition.room_id, "water%d" % i))
	var amount := levels[index]
	levels[index] = 0
	var destinations: Array = [[4],[2,4],[0,3],[1],[2,3]][index]
	if destinations.size() == 2:
		levels[destinations[0]] += amount >> 1
		amount -= amount >> 1
	levels[destinations.back()] += amount
	var effects: Array[Step] = [sprite_to("player","back"), line([707,709,710,711,712][index])]
	for i in range(5):
		effects.append(mark("water%d" % (i + 1), levels[i]))
	if levels[1] == 23: return [row(effects), row([line(714)],false)]
	return [row(effects,false)]

## Dopo il documento Cook richiede la capsula e solo i pezzi ancora mancanti.
func _talk(state: State) -> Array[Row]:
	var rows: Array[Row] = [row([face_to("player",true), line(715)])]
	if not flag(state,"delivered"):
		rows.append_array([row([line(716,"Cook")]),row([line(717)]),row([line(718,"Cook")])])
		if state.has_item(DOC):
			rows.append_array([row([line(722)]),row([line(723,"Cook")]),row([line(724,"Cook"),leave_obj(DOC),mark("delivered")],false)])
		else:
			rows.append_array(dialogue([719,line(720,"Cook"),line(721,"Cook")]))
		return rows
	if not _full(state):
		rows.append_array(dialogue([line(725,"Cook"),line(726,"Cook")]))
		return rows
	rows.append(row([line(727,"Cook")]))
	if not flag(state,"searching"):
		for n in range(739,747):
			var steps: Array[Step] = [line(n,"player" if n in [741,743,745] else "Cook")]
			if n == 746: steps.append(mark("searching"))
			rows.append(row(steps))
	else:
		rows.append(row([line(728,"Cook")]))
	for part in REQUESTS:
		if not flag(state,part): rows.append(row([line(REQUESTS[part],"Cook")]))
	rows.append(row([line(732,"Cook")],false))
	return rows

## L'ultima consegna avvia l'immersione indipendentemente dall'ordine dei pezzi.
func _deliver(state: State, item: String) -> Array[Row]:
	if not flag(state,"delivered") or not _full(state): return dialogue([line(735,"Cook")])
	var rows: Array[Row] = [row([line(734,"Cook"), leave_obj(item), mark(GEAR[item])])]
	for part in REQUESTS:
		if part != GEAR[item] and not flag(state,part):
			rows[0].wait_for_confirmation = false
			return rows
	var delay := Step.new()
	delay.kind = Step.Kind.WAIT
	delay.seconds = 1
	rows.append_array([row([line(736,"Cook")]),row([line(737,"Cook")]),row([delay],false),
		row([Step.player_mode("diver")],false),row([change_room("ep01_finale","from_laboratory")],false)])
	return rows

func interact(state: State, id: String, item := "") -> Array[Row]:
	if item != "" and not state.has_item(item): return []
	if id.begins_with("controlCapsule") and item == "": return _pump(state,int(id.right(1))-1)
	if id == "pumper" and item == "": return [row([face_to("player",true),line(733,"Cook")],false)]
	if id == "Cook":
		if item in ["", DOC]: return _talk(state)
		if item in GEAR: return _deliver(state,item)
		if item == AX: return dialogue([208])
		if item in [BOOTS,SUIT,SMOKE]: return dialogue([line({BOOTS:702,SUIT:703,SMOKE:704}[item],"Cook")])
	return super.interact(state,id,item)
