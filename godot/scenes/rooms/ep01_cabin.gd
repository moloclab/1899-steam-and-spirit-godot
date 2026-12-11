extends "res://scripts/world/room.gd"
## Azioni e varianti della cabina; disposizione e risposte statiche sono nella scena.
const Collectible = preload("res://scripts/hotspots/collectible.gd")

## Churchill resta seduto durante le battute iniziali e si rialza alla chiusura.
func introduction(keys: Array[String]) -> Array[Row]:
	if keys.is_empty():
		return []
	var rows: Array[Row] = [row([sprite_to("player", "sit"), say("player", keys[0])])]
	for key in keys.slice(1):
		rows.append(row([say("player", key)]))
	# Completa l'alzata prima di restituire il controllo e la posa ferma al giocatore.
	rows.append(row([sprite_to("player", "standing_up", true)]))
	rows.append(row([sprite_to("player", "idle")]))
	return rows

## Prepara le descrizioni della cabina in base al progresso degli enigmi.
func examine(state: State, hotspot_id: String) -> Array[Row]:
	var hotspot := find_hotspot(hotspot_id)
	if hotspot == null:
		return []

	# In key_revealed la chiave è visibile nello scarico, ma non ancora raggiungibile.
	if hotspot_id == "sink" and state.get_status("ep01_cabin", "sink") == "key_revealed":
		return [row([say("player", "ep01.cabin.sink.key_unreachable")], false)]

	# Azione standard
	return super.examine(state, hotspot_id)

## Sceglie l'interazione narrativa; tutti gli effetti restano differiti fino all'esecuzione.
func interact(state: State, hotspot_id: String, inventory_item_id_selected: String = "") -> Array[Row]:
	var hotspot := find_hotspot(hotspot_id)
	if hotspot == null:
		return []
	match hotspot_id:
		"sink":
			# Il versamento richiede il Bourbon nell'inventario e lo stato key_hidden.
			if inventory_item_id_selected == "ep01_cabin_bottle" and state.has_item(inventory_item_id_selected) and state.get_status("ep01_cabin", "sink") == "key_hidden":
				# Raggiunge il centro del lavandino, parla, consuma il Bourbon e rivela la chiave nello scarico.
				return [
					row([walk_to("player", "sink", true)]),
					row([sprite_to("player", "back"), say("player", "ep01.cabin.sink.pour_bourbon")]),
					row([
						leave_obj("ep01_cabin_bottle"),
						say("player", "ep01.cabin.sink.surprise")
					]),
					row([
						change_status("ep01_cabin", "sink", "key_revealed"),
						say("player", "ep01.cabin.sink.key_found")
					], false)
				]

			# Il recupero richiede l'attrezzo completo nell'inventario e la chiave nello scarico.
			if inventory_item_id_selected == "ep01_cabin_magnet_feather" and state.has_item(inventory_item_id_selected) and state.get_status("ep01_cabin", "sink") == "key_revealed":
				# Churchill recupera la chiave di spalle, al centro del lavandino.
				return [
					row([walk_to("player", "sink", true)]),
					row([
						sprite_to("player", "back"),
						add_obj("ep01_cabin_key"),
						change_status("ep01_cabin", "sink", "key_retrieved"),
						say("player", "ep01.cabin.sink.key_pickup")
					], false)
				]

			# A mani libere descrive la chiave nello scarico oppure usa la risposta della scena.
			if inventory_item_id_selected.is_empty():
				var response := hotspot.interaction_response
				if state.get_status("ep01_cabin", "sink") == "key_revealed":
					response = "ep01.cabin.sink.key_unreachable"
				return [
					row([walk_to("player", "sink", true)]),
					row([sprite_to("player", "back"), say("player", response)], false)
				]

			# La penna semplice non riesce a recuperare la chiave e non viene consumata.
			if inventory_item_id_selected == "ep01_cabin_feather" and state.has_item(inventory_item_id_selected) and state.get_status("ep01_cabin", "sink") == "key_revealed":
				return [
					row([walk_to("player", "sink", true)]),
					row([sprite_to("player", "back"), say("player", "ep01.cabin.sink.feather_failed")]),
					]

			return [row([say("player", "common.cannot_use")], false)]
		"door":
			# Lo sblocco richiede la chiave nell'inventario e il recupero completato.
			if inventory_item_id_selected == "ep01_cabin_key" and state.has_item(inventory_item_id_selected) and state.get_status("ep01_cabin", "sink") == "key_retrieved":
				# La chiave resta disponibile finche non e stato aperto anche il comodino.
				var unlock_actions: Array[Step] = [
					change_status("ep01_cabin", "door", "unlocked"),
					sprite_to("player", "back"),
					say("player", "ep01.cabin.door.exit")
				]
				if state.get_status("ep01_cabin", "como") == "opened":
					unlock_actions.append(leave_obj("ep01_cabin_key"))
				# «Finalmente...» resta nella cabina; soltanto il clic seguente attraversa la porta.
				return [
					# La chiave si usa al centro della porta, come le altre combinazioni riuscite.
					row([walk_to("player", "door", true)]),
					row(unlock_actions),
					# Il passaggio usa la destinazione della porta senza ripetere la battuta nella nuova stanza.
					row([change_room($door.destination_room, $door.destination_entry)])
				]

			# Gli altri usi di oggetti non aprono la porta.
			if not inventory_item_id_selected.is_empty():
				return [row([say("player", "common.cannot_use")], false)]

			# Dopo lo sblocco il passaggio usa la destinazione configurata nell'hotspot.
			if state.get_status("ep01_cabin", "door") == "unlocked":
				return super.interact(state, hotspot_id)

			# Prima dello sblocco la risposta segue il progresso dell'enigma.
			match state.get_status("ep01_cabin", "sink"):
				"key_revealed": return [row([say("player", "ep01.cabin.door.key_needed")], false)]
				"key_retrieved": return [row([say("player", "ep01.cabin.door.ready_to_leave")], false)]

			return [row([say("player", "ep01.cabin.door.locked")], false)]
		"map":
			# Alla raccolta standard della calamita si aggiungono centraggio e posa.
			var map_with_magnet := hotspot as Collectible
			if map_with_magnet != null:
				var before_pickup: Array[Row] = [row([walk_to("player", hotspot_id, true)])]
				var during_pickup: Array[Step] = [sprite_to("player", "up")]
				return map_with_magnet.interact_with_pickup(state, inventory_item_id_selected, before_pickup, during_pickup)

		"como", "como_opened":
			var using_key := inventory_item_id_selected == "ep01_cabin_key" and state.has_item(inventory_item_id_selected)
			# La stessa chiave apre il comodino e viene consumata solo se la porta e gia sbloccata.
			if hotspot_id == "como" and using_key:
				var open_actions: Array[Step] = [
					change_status("ep01_cabin", "como", "opened"),
					collect_secret("ep01", "penny_1"),
					sprite_to("player", "down"),
					say("player", "ep01.cabin.nightstand.penny_found")
				]
				if state.get_status("ep01_cabin", "door") == "unlocked":
					open_actions.append(leave_obj("ep01_cabin_key"))
				return [row([walk_to("player", hotspot_id, true)]), row(open_actions, false)]

			# Sul comodino già aperto la chiave ottiene la stessa risposta delle mani libere.
			if inventory_item_id_selected.is_empty() or (hotspot_id == "como_opened" and using_key):
				return [
					row([walk_to("player", hotspot_id, true)]),
					row([sprite_to("player", "down"), say("player", hotspot.interaction_response)], false)
				]
		"oblo1", "oblo2":
			if inventory_item_id_selected.is_empty():
				return [
					row([walk_to("player", hotspot_id, true)]),
					row([sprite_to("player", "back"), say("player", hotspot.interaction_response)], false)
				]
		"bottle":
			# La raccolta standard aggiunge cammino e posa solo quando il Bourbon è raccoglibile.
			var bottle := hotspot as Collectible
			if bottle != null:
				var before_pickup: Array[Row] = [row([walk_to("player", hotspot_id, true)])]
				var during_pickup: Array[Step] = [sprite_to("player", "down")]
				return bottle.interact_with_pickup(state, inventory_item_id_selected, before_pickup, during_pickup)
		"interphone":
			if inventory_item_id_selected.is_empty():
				# Le quattro battute conservano ordine e interlocutori a ogni conversazione.
				return [
					row([say("player", "ep01.cabin.interphone.greeting")]),
					row([say("interphone", "ep01.cabin.interphone.summons")]),
					row([say("interphone", "ep01.cabin.interphone.urgency")]),
					row([say("player", "ep01.cabin.interphone.reply")])
				]

	# Letto, raccolta della penna e usi generici restano configurati nella scena.
	return super.interact(state, hotspot_id, inventory_item_id_selected)

## Ricostruisce gli oggetti della cabina dal progresso, anche al rientro o dopo il caricamento.
func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	# La versione con calamita segue la raccolta standard; quella senza diventa selezionabile.
	$map_without_magnet.visible = "ep01_cabin_magnet" in state.collected
	# Il progresso rende selezionabile una sola delle due varianti del comodino.
	var nightstand_opened: bool = state.get_status("ep01_cabin", "como") == "opened"
	$como.visible = not nightstand_opened
	$como_opened.visible = nightstand_opened
	# La penna segue la raccolta standard; il calamaio separato compare solo dopo il prelievo.
	$calamaio.visible = "ep01_cabin_feather" in state.collected
