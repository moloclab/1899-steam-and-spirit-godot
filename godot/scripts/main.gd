extends Control
## Collega i componenti del gioco: input, selezione e ciclo di aggiornamento.
## Le regole degli enigmi restano nelle stanze; movimento, UI e salvataggi sono indipendenti.
const Character = preload("res://scripts/world/character.gd")
const State = preload("res://scripts/game_state.gd")
const UI = preload("res://scripts/game_ui.gd")
const Items = preload("res://scripts/data/item_catalog.gd")
const Texts = preload("res://scripts/data/dictionary_catalog.gd")
const Rooms = preload("res://scripts/world/room_manager.gd")
const Interactions = preload("res://scripts/actions/interaction_controller.gd")
const Sequences = preload("res://scripts/actions/sequence_runner.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const Combinations = preload("res://scripts/actions/combination_controller.gd")
const Saves = preload("res://scripts/save_store.gd")
const Achievements = preload("res://scripts/achievement_store.gd")
const WorldCatalog = preload("res://scripts/data/world_catalog.gd")
const CURSOR_NORMAL = preload("res://assets/graphics/ui/cursors/cursor_normal_x2.png")
const CURSOR_MAGNIFIER = preload("res://assets/graphics/ui/cursors/cursor_magnifier_x2.png")
## Il profilo resta separato da GameState; ricominciare non cancella i traguardi acquisiti.
var achievements = Achievements.new()
## La schermata iniziale può consegnare uno stato già validato prima di _ready().
var state: State
var texts: Texts
var rooms = Rooms.new()
var interactions = Interactions.new()
var sequences = Sequences.new()
var ui: UI
var music := AudioStreamPlayer.new()
var combinations: Combinations
var _music_track := ""
var _pending_menu := false
@export var starting_episode := WorldCatalog.DEFAULT_EPISODE
var _active_episode := ""
## Selezioni temporanee: non appartengono al salvataggio e vengono scartate al cambio partita.
var selected_item := "":
	set(value):
		if selected_item == value:
			return
		selected_item = value
		if is_instance_valid(ui):
			ui.highlight_inventory(selected_item)
var menu_hotspot: Hotspot
var _menu_inventory_item := ""

## Prepara i componenti e collega le intenzioni della UI ai servizi del gioco.
func _ready() -> void:
	var profile_error: Error = achievements.load_profile()
	if profile_error not in [OK, ERR_FILE_NOT_FOUND]:
		push_warning("Profilo achievement non leggibile: " + error_string(profile_error))
	var is_new_game := state == null
	if is_new_game:
		state = State.new(starting_episode)
	texts = Texts.new(state.episode_id)
	texts.language = state.language
	texts.language_changed.connect(func(): state.language = texts.language)
	get_viewport().size_changed.connect(_update_cursors)
	_update_cursors()
	ui = UI.new()
	ui.texts = texts
	add_child(ui)
	ui.save_requested.connect(_save)
	ui.load_requested.connect(_load)
	# Un solo player mantiene il brano tra stanze dello stesso episodio.
	add_child(music)
	# La pausa conserva la posizione del brano quando si riabilita la musica.
	ui.music_toggled.connect(func(enabled: bool): music.stream_paused = not enabled or state.music_silent)
	ui.new_game_requested.connect(_new_game)
	ui.world_input.connect(_world_input)
	ui.action_chosen.connect(_choose_action)
	ui.inventory_pressed.connect(_inventory_click)
	ui.item_examined.connect(func(item: String): _say(_item_description(item)))
	ui.menu_toggled.connect(_menu_toggled)
	sequences.line_requested.connect(func(key: String, speaker: String): _say(_text(key), speaker))
	# Anche l'avanzamento automatico chiude la battuta della riga precedente.
	sequences.row_started.connect(func(): ui.speech_label.hide())
	sequences.state_changed.connect(_after_effect)
	sequences.finished.connect(_sequence_finished)
	sequences.screen_requested.connect(_show_screen)
	ui.presentation_confirmed.connect(_confirm_screen)
	ui.hotspots_requested.connect(_show_hotspots)
	_load_room(not is_new_game, not is_new_game)
	if is_new_game:
		_show_intro()

## Mostra entrambi i cursori al doppio dei PNG e mantienili in scala con la UI.
func _update_cursors() -> void:
	var cursor_scale := get_viewport().get_stretch_transform().get_scale() * 2.0
	var normal_cursor := _scale_cursor(CURSOR_NORMAL, cursor_scale)
	var magnifier_cursor := _scale_cursor(CURSOR_MAGNIFIER, cursor_scale)
	Input.set_custom_mouse_cursor(normal_cursor, Input.CURSOR_ARROW, Vector2.ZERO)
	Input.set_custom_mouse_cursor(normal_cursor, Input.CURSOR_POINTING_HAND, Vector2.ZERO)
	Input.set_custom_mouse_cursor(magnifier_cursor, Input.CURSOR_CROSS, Vector2.ZERO)

## Mantiene netti i pixel quando la dimensione della finestra cambia.
func _scale_cursor(texture: Texture2D, cursor_scale: Vector2) -> Texture2D:
	var cursor_size := Vector2i((texture.get_size() * cursor_scale).round()).max(Vector2i.ONE)
	if cursor_size == Vector2i(texture.get_size()):
		return texture
	var cursor_image := texture.get_image()
	cursor_image.resize(cursor_size.x, cursor_size.y, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(cursor_image)

## I cursori appartengono a Input: rilasciarli alla chiusura evita texture trattenute oltre il renderer.
func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_update_cursors)
	# Rilascia il decoder del sottofondo prima della chiusura del server audio.
	music.stop()
	music.stream = null
	for cursor in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_CROSS]:
		Input.set_custom_mouse_cursor(null, cursor)

## Nuova partita e caricamento eliminano ogni richiesta legata ai nodi della stanza precedente.
func _new_game() -> void:
	sequences.cancel()
	_pending_menu = false
	state = State.new(starting_episode)
	selected_item = ""
	ui.help_panel.hide()
	_load_room(false, false)
	_show_intro()

## Introduzione e musica provengono dalla definizione dell'episodio corrente.
func _show_intro() -> void:
	var episode = WorldCatalog.get_episode(state.episode_id)
	if episode == null:
		return
	# La stanza raggruppa battute e pose nelle righe della propria introduzione.
	var rows = rooms.current_room.introduction(episode.intro_keys)
	rows.append_array(rooms.current_room.on_enter(state, state.entry_id, false))
	if not rows.is_empty():
		_start_actions(rows)

## I cambi stanza nello stesso episodio conservano posizione del brano e preferenza musicale.
func _sync_episode() -> void:
	if _active_episode == state.episode_id:
		return
	var episode = WorldCatalog.get_episode(state.episode_id)
	if episode == null or not texts.load_episode(state.episode_id):
		return
	music.stop()
	# Il decoder usato dal player non modifica la risorsa condivisa della configurazione.
	music.stream = episode.music.duplicate() if episode.music != null else null
	if music.stream != null:
		music.play()
	music.stream_paused = not ui.music_button.button_pressed or state.music_silent
	_active_episode = state.episode_id
	_music_track = ""
	if is_instance_valid(combinations):
		remove_child(combinations)
		combinations.queue_free()
	var episode_combo: PackedScene = load(episode.combo_scene_path) if not episode.combo_scene_path.is_empty() else null
	combinations = episode_combo.instantiate() if episode_combo != null else Combinations.new()
	add_child(combinations)

## Il gestore delle stanze mantiene tutto il codice di creazione e posizionamento del personaggio.
func _load_room(restoring: bool = false, run_entry: bool = true) -> void:
	texts.language = state.language
	ui.speech_label.hide()
	_close_action_menu()
	interactions.cancel(rooms)
	if not rooms.load_room(state, ui.world_panel):
		push_error("Impossibile caricare la stanza: " + state.room)
		return
	_sync_episode()
	_refresh()
	rooms.pause_animations(ui.help_panel.visible)
	if run_entry:
		_run_entry(restoring)

## Sincronizza anche gli oggetti nascosti, necessari quando si ripristina un salvataggio precedente.
func _refresh(animate_secrets: bool = false) -> void:
	# La stanza aggiorna prima i comportamenti comuni e poi le proprie varianti narrative e grafiche.
	rooms.current_room.sync_from_state(state)
	_sync_music()
	if not state.has_item(selected_item):
		selected_item = ""
	ui.refresh_inventory(state.inventory)
	var episode = WorldCatalog.get_episode(state.episode_id)
	ui.refresh_secrets(state.episode_id, state.secret_count(state.episode_id),
		State.Secrets.total(state.episode_id), episode.secret_icon, animate_secrets)
	_sync_achievements()
	# I pulsanti ricreati devono ricevere anche una selezione rimasta identica.
	ui.highlight_inventory(selected_item)
	ui.lock_interactions(sequences.busy)

## Gli effetti possono chiedere una transizione modificando lo stato, senza conoscere il gestore scene.
func _after_effect() -> void:
	if rooms.current_room.definition.room_id != state.room:
		_load_room()
	else:
		# Solo gli effetti delle sequenze rappresentano ritrovamenti nuovi da animare.
		_refresh(true)

## Recupera anche uno sblocco da un salvataggio completo; gli sblocchi precedenti non vengono ripetuti.
func _sync_achievements() -> void:
	for episode in state.secrets:
		if state.secret_count(episode) != State.Secrets.total(episode) or episode in achievements.unlocked:
			continue
		var error: Error = achievements.unlock(episode)
		if error == OK:
			ui.show_achievement(State.Secrets.EPISODES[episode].title_key)
		else:
			push_warning("Salvataggio achievement non riuscito: " + error_string(error))

## Ogni sequenza blocca la UI prima dell'avvio; il segnale finale la riabilita anche per azioni immediate.
func _start_actions(actions: Array[Row]) -> void:
	# La cancellazione può riabilitare la UI tramite finished: deve precedere il blocco della nuova sequenza.
	sequences.cancel()
	ui.lock_interactions(true)
	sequences.start(actions, state, rooms)

## Unica lista di hotspot della stanza corrente, con supporto per contenitori annidati.
func _hotspots(visible_only: bool = true) -> Array[Node2D]:
	return rooms.current_room.hotspots(visible_only)

## Separa la scelta di un'azione dal suo avvicinamento e dalla successiva esecuzione.
func _request(hotspot: Hotspot, examine: bool) -> void:
	rooms.current_room.clear_hotspots()
	if sequences.busy:
		return
	_close_action_menu()
	# L'avvicinamento raggiunge il bordo; gli altri movimenti appartengono alle azioni della stanza.
	interactions.request(hotspot, selected_item, examine, rooms, state)

## I testi dell'inventario provengono dalla stessa definizione usata per nomi, icone e validazione.
func _item_description(item: String) -> String:
	return _text(Items.ITEMS[item].description_key)

## I componenti di gioco lavorano con chiavi, mentre il catalogo sceglie la traduzione corrente.
func _text(key: String) -> String:
	return texts.text(key)

## Ogni nuova battuta appare sopra chi parla e resta ferma fino alla prossima interazione.
func _say(value: String, speaker: String = "common.speaker.churchill") -> void:
	ui.say(speaker, value)
	# Una sequenza può emettere la battuta nello stesso frame dell'arrivo: aggiorna prima lo scorrimento.
	rooms.position_world(ui.world_panel.size.x)
	_position_speech(speaker)

## Personaggi e oggetti espongono un punto sopra la propria sagoma nelle coordinate locali.
func _position_speech(speaker: String) -> void:
	var target := rooms.speech_target(speaker)
	var anchor := Vector2.ZERO
	if target is Hotspot:
		anchor.x = target.hit_size.x / 2.0
	elif target is SceneSubject:
		anchor = target.speech_anchor
	elif target is Character:
		anchor.x = target.half_width
	ui.position_speech(target, anchor)

## Le richieste di avvicinamento libere vengono annullate; le sequenze mantengono il proprio percorso.
func _menu_toggled(open: bool) -> void:
	_close_action_menu()
	if not sequences.busy:
		interactions.cancel(rooms)
	rooms.pause_animations(open)

## Nasconde il pannello e rimuove i riferimenti al suo bersaglio.
## Il controllo di validità consente di chiamarla anche prima che il pannello sia stato costruito.
func _close_action_menu() -> void:
	if is_instance_valid(ui.action_menu):
		ui.action_menu.hide()
	menu_hotspot = null
	_menu_inventory_item = ""

## Apre le due scelte su un oggetto della stanza, senza ancora eseguire alcuna azione.
## Il tipo esportato dell'hotspot sceglie la grafica mano, bocca oppure uscita.
func _open_hotspot_menu(hotspot: Node2D) -> void:
	_close_action_menu()
	interactions.cancel(rooms)

	menu_hotspot = hotspot
	var kind: String = hotspot.interaction_kind
	var center: Vector2 = hotspot.to_global(hotspot.hit_size / 2)
	# Stanza ingrandita e corridoio scorrevole usano trasformazioni diverse dalla UI:
	# passiamo prima al canvas globale, poi alle coordinate locali del genitore del pannello.
	ui.action_menu.open(get_global_transform().affine_inverse() * center, kind)

## Combina al clic su un altro slot oppure apre il pannello al centro dello slot.
func _inventory_click(item: String, button: Button) -> void:
	rooms.current_room.clear_hotspots()
	if ui.help_panel.visible or ui.presentation_visible() or sequences.busy or not state.has_item(item):
		return
	_close_action_menu()
	interactions.cancel(rooms)
	if not selected_item.is_empty() and selected_item != item:
		_select_item(item)
		return
	_menu_inventory_item = item
	var center := button.get_global_rect().get_center()
	# Nell'inventario l'icona combina distingue la selezione dalla mano usata nella stanza.
	ui.action_menu.open(ui.get_global_transform().affine_inverse() * center, "combine", true)

## Riceve la scelta dal pannello: true indica la lente, false l'interazione.
## Nell'inventario combina seleziona l'oggetto; nella stanza la mano richiede avvicinamento.
func _choose_action(examine: bool) -> void:
	ui.speech_label.hide()
	# Copia il bersaglio prima di chiudere il menu; il clic sulla scelta non passa alla stanza.
	var hotspot := menu_hotspot
	var item := _menu_inventory_item
	_close_action_menu()
	if not item.is_empty() and state.has_item(item):
		if examine:
			_say(_item_description(item))
		else:
			_select_item(item)
	elif is_instance_valid(hotspot) and hotspot.visible:
		_request(hotspot, examine)

## Gestisce solo i clic ricevuti dall'area della stanza.
## Il sinistro apre le scelte o usa un oggetto selezionato; il destro resta una scorciatoia facoltativa.
func _world_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		rooms.current_room.clear_hotspots()
	if ui.help_panel.visible or ui.presentation_visible() or sequences.busy:
		return
	if event is InputEventMouseButton and event.pressed:
		ui.speech_label.hide()
		if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return
		# gui_input fornisce una posizione locale al contenitore, mentre gli hotspot ricevono punti globali.
		var point: Vector2 = ui.world_panel.get_global_transform() * event.position
		var hotspot := _at_point(point)
		if hotspot != null:
			if event.button_index == MOUSE_BUTTON_RIGHT or not selected_item.is_empty():
				# Come in EP01, un oggetto già selezionato si usa direttamente sul bersaglio.
				_close_action_menu()
				_request(hotspot, event.button_index == MOUSE_BUTTON_RIGHT)
			else:
				_open_hotspot_menu(hotspot)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		else:
			# Sul pavimento si abbandona l'azione precedente e si sceglie una nuova destinazione.
			_close_action_menu()
			selected_item = ""
			interactions.cancel(rooms)
			if rooms.current_room.can_walk(state):
				rooms.actor.target_x = rooms.walk_x(state, rooms.current_room.to_local(point).x)

## Cerca un oggetto cliccabile a partire da un punto in coordinate globali del canvas.
## In caso di sovrapposizione viene provato prima l'ultimo hotspot nell'ordine dei figli.
func _at_point(point: Vector2) -> Node2D:
	return _find_at_point(point, _hotspots())

## Riusa la lista del frame anche per individuare il bersaglio del mouse.
func _find_at_point(point: Vector2, hotspots: Array[Node2D]) -> Node2D:
	# Visita a ritroso senza invertire o copiare la lista condivisa dal chiamante.
	for index in range(hotspots.size() - 1, -1, -1):
		var hotspot := hotspots[index]
		if hotspot.contains(point):
			return hotspot
	return null

## La mano cambia la selezione; il clic su un altro oggetto tenta la combinazione.
## La combinazione è delegata a GameState; qui si aggiornano soltanto selezione e interfaccia.
func _select_item(item: String) -> void:
	if selected_item == item:
		selected_item = ""
	elif selected_item.is_empty():
		selected_item = item
	else:
		_start_actions(combinations.actions(state, selected_item, item))
		selected_item = ""
	_refresh()

## Annulla pannello, oggetto selezionato e azione in attesa, fermando il personaggio sul posto.
func _cancel() -> void:
	_close_action_menu()
	selected_item = ""
	interactions.cancel(rooms)

	_refresh()

## Gestisce i clic durante i dialoghi e ignora tastiera e controller.
func _input(event: InputEvent) -> void:
	# Impedisce anche ai controlli UI di reagire a Invio, Spazio, Tab e frecce.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		return
	if ui.presentation_visible():
		return
	# Il movimento del puntatore non cancella le battute; un clic nell'ambiente o nell'inventario le chiude.
	if not ui.help_panel.visible and event is InputEventMouseButton and event.pressed:
		if ui.world_panel.get_global_rect().has_point(event.position) or ui.inventory_scroll.get_global_rect().has_point(event.position) or (ui.action_menu.visible and ui.action_menu.get_global_rect().has_point(event.position)):
			ui.speech_label.hide()
	# Musica e aiuti restano utilizzabili anche durante le battute e le sequenze.
	if sequences.busy and not ui.help_panel.visible and event is InputEventMouseButton and event.pressed and not ui.music_button.get_global_rect().has_point(event.position) and not ui.help_button.get_global_rect().has_point(event.position):
		# Nasconde la battuta precedente prima di avanzare: la nuova resta visibile.
		ui.speech_label.hide()
		if event.button_index == MOUSE_BUTTON_LEFT:
			sequences.advance_dialogue()
		get_viewport().set_input_as_handled()
		return

## Il cursore mostra la lente quando il puntatore si trova sopra un hotspot.
func _update_cursor_shape() -> void:
	var hotspots := _hotspots()
	var mouse_target: Node2D = null
	if not ui.help_panel.visible and ui.world_panel.get_global_rect().has_point(get_global_mouse_position()):
		mouse_target = _find_at_point(get_global_mouse_position(), hotspots)
	ui.world_panel.mouse_default_cursor_shape = Control.CURSOR_CROSS if mouse_target != null else Control.CURSOR_ARROW

## Aggiorna il movimento libero oppure tutte le colonne della riga attiva, mai entrambi.
func _process(delta: float) -> void:
	if rooms.current_room == null:
		return
	if not ui.help_panel.visible:
		rooms.tick(delta)
		if sequences.busy:
			sequences.tick(delta)
		else:
			# Da fermo conserva la posa dell'azione finché riprende a camminare o viene annullata.
			var previous_x: float = rooms.actor.current_x
			if not rooms.current_room.can_walk(state):
				rooms.actor.stop_walking()
			if not rooms.actor.has_arrived():
				rooms.actor.target_x = rooms.walk_x(state, rooms.actor.target_x)
				rooms.actor.advance(delta)
			state.player_x = rooms.actor.current_x
			if not is_equal_approx(previous_x, rooms.actor.current_x):
				var events: Array[Row] = rooms.current_room.on_walk(state, previous_x, rooms.actor.current_x)
				if not events.is_empty():
					interactions.cancel(rooms)
					_start_actions(events)
					return
			state.player_x = rooms.actor.current_x
			var actions: Array[Row] = interactions.take_ready_actions(state, rooms)
			if not actions.is_empty():
				selected_item = ""
				_start_actions(actions)
	state.player_x = rooms.actor.current_x
	state.player_y = rooms.actor.position.y + rooms.actor.height
	state.player_flip_h = rooms.actor.flip_h
	rooms.position_world(ui.world_panel.size.x)
	_update_cursor_shape()

## I salvataggi manuali sono disponibili ai confini delle sequenze, quando lo stato è stabile.
func _save() -> void:
	if sequences.busy:
		return
	_close_action_menu()
	# Conserva anche un orientamento cambiato da un'azione nell'ultimo fotogramma.
	state.player_flip_h = rooms.actor.flip_h
	var error: Error = Saves.save_game(state)
	_say(_text("common.game_saved") if error == OK else _text("common.save_failed") % error_string(error))

## Il servizio valida il salvataggio prima di sostituire la partita corrente.
func _load() -> void:
	if sequences.busy:
		return
	_close_action_menu()
	var error: Error = Saves.load_game(state)
	if error == OK:
		selected_item = ""
		_load_room(true)
		_say(_text("common.game_loaded"))
	elif error == ERR_FILE_NOT_FOUND:
		_say(_text("common.save_not_found"))
	else:
		_say(_text("common.save_unreadable"))

## Il caricamento ricostruisce la scena senza riprodurre le azioni già svolte.
func _run_entry(restoring: bool) -> void:
	var rows: Array[Row] = rooms.current_room.on_enter(state, state.entry_id, restoring)
	if rows.is_empty():
		return
	if sequences.busy:
		sequences.queue_next(rows)
	else:
		_start_actions(rows)

## Cambiare brano nello stesso episodio non ricrea il controller delle combinazioni o i cataloghi.
func _sync_music() -> void:
	music.stream_paused = not ui.music_button.button_pressed or state.music_silent
	if _music_track == state.music_track:
		return
	var episode = WorldCatalog.get_episode(state.episode_id)
	var stream: AudioStream = episode.music if state.music_track.is_empty() else episode.music_tracks.get(state.music_track)
	music.stop()
	music.stream = stream.duplicate() if stream != null else null
	if music.stream != null:
		music.play()
	music.stream_paused = not ui.music_button.button_pressed or state.music_silent
	_music_track = state.music_track

## Il pannello di presentazione usa lo stesso blocco delle sequenze e un pulsante esplicito di conferma.
func _show_screen(title_key: String, body_key: String, texture: Texture2D, to_menu: bool) -> void:
	_pending_menu = to_menu
	ui.show_presentation(title_key, body_key, texture)

## La conferma è l'unico input che può chiudere una presentazione narrativa.
func _confirm_screen() -> void:
	ui.close_presentation()
	if _pending_menu:
		_pending_menu = false
		sequences.cancel()
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
	else:
		sequences.advance_dialogue()

## La chiusura o l'annullamento non devono lasciare pannelli che intercettano il gioco.
func _sequence_finished(_cancelled: bool) -> void:
	ui.close_presentation()
	_pending_menu = false
	ui.lock_interactions(false)

## Gli indizi sono disegnati nella stanza e non cambiano lo stato né cancellano sequenze.
func _show_hotspots() -> void:
	_close_action_menu()
	ui.help_panel.hide()
	_menu_toggled(false)
	rooms.current_room.show_hotspots()
