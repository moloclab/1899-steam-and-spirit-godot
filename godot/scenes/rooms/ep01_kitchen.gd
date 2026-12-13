extends "res://scenes/rooms/ep01_room.gd"
const PAGE := "ep01_bridge_book_page"
const BITUMEN := "ep01_study_bitume"

## I pesi si ottengono una volta sola. La ricetta resta sostituita anche dopo la cottura.
func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	$tubeFinal.visible = flag(state,"broken")
	$tubeBoots.visible = not $tubeFinal.visible and state.has_item(BOOTS) and flag(state,"searching","ep01_laboratory")
	$tube.visible = not $tubeBoots.visible and not $tubeFinal.visible
	$recipeFake.visible = flag(state,"recipe")
	$recipe.visible = not $recipeFake.visible
	$potFinal.visible = flag(state,"finished")
	$pot.visible = not $potFinal.visible

func centered_targets(item: String) -> Array:
	return ["draw","forniture","stove","pot","recipeFake","recipe","tubeBoots"] if item not in [MATCHES,DOC,BOOTS] else ["stove"]

## Lo chef accetta entrambi gli ingredienti in qualsiasi ordine dopo lo scambio.
func _insert(state: State, item: String) -> Array[Row]:
	var rows: Array[Row] = [row([face_to("chef",false),line(836,"chef")])]
	if flag(state,"recipe"):
		rows.append(row([line(837)]))
		for n in range(838,841): rows.append(row([line(n,"chef")]))
		rows.append(row([sprite_to("player","back"), leave_obj(item), mark("suit" if item == SUIT else "bitumen"),line(841)]))
	rows.append(row([sprite_to("chef","default")],false))
	return rows

func interact(state: State, id: String, item := "") -> Array[Row]:
	if find_hotspot(id) == null or (item != "" and not state.has_item(item)): return []
	match id:
		"chef":
			if item == "": return dialogue([823,line(824,id),825,line(826,id)])
			if item == SMOKE: return dialogue([line(704,id)])
			if item == AX: return dialogue([208])
		"draw","forniture","stove":
			if item == "": return [row([sprite_to("player","back" if id == "forniture" else "down"),line(818 if id == "stove" else 106)],false)]
			if item == AX and id == "forniture": return dialogue([214])
			if item == MATCHES and id == "stove": return dialogue([819])
		"eggs":
			if item == AX: return dialogue([807])
		"tubeBoots":
			if item == BOOTS: return dialogue([810])
			if item == AX:
				return [row([sprite_to("player","up"),line(827)]),row([add_obj("ep01_kitchen_weights"),mark("broken"),line(829)],false)]
		"recipe","recipeFake":
			if item == "": return [row([sprite_to("player","up"), line(813,"chef")],false)]
			if id == "recipe":
				if item == MATCHES: return dialogue([814])
				if item == DOC: return dialogue([815])
				if item == PAGE:
					if not flag(state,"searching","ep01_laboratory"): return dialogue([835])
					return [row([face_to("player",true),line(830)]),row([sprite_to("chef","turn"),line(831,"chef")]),
						row([sprite_to("player","up"),line(832),leave_obj(PAGE),mark("recipe")]),
						row([sprite_to("chef","default"),face_to("player",true),line(833,"chef")]),row([line(834)],false)]
		"pot":
			if item in [BITUMEN,SUIT]: return _insert(state,item)
			if item == "":
				if flag(state,"suit") and flag(state,"bitumen"):
					return [row([sprite_to("player","back"),add_obj("ep01_kitchen_suit_waterproof"),mark("finished"),line(843)],false)]
				return [row([sprite_to("player","back"),line(844)],false)]
	return super.interact(state,id,item)
