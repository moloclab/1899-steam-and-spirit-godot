extends SceneTree
## Verifica le capacità comuni con contenuti tecnici isolati, senza registrare nuove stanze giocabili.
const Main = preload("res://scenes/main.tscn")
const State = preload("res://scripts/game_state.gd")
const Saves = preload("res://scripts/save_store.gd")
const World = preload("res://scripts/data/world_catalog.gd")
const Definitions = preload("res://scripts/data/scene_definitions.gd")
const Progress = preload("res://scripts/data/progress_schema.gd")
const Step = preload("res://scripts/actions/action_step.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const Recipe = preload("res://scripts/data/combination_definition.gd")
const Sequence = preload("res://scripts/actions/action_sequence.gd")
const Texts = preload("res://scripts/data/dictionary_catalog.gd")
const TEST_SAVE := "user://legacy_capabilities_test.json"
const SCHEMA := {"test": {
	"water": {"type": "int", "default": 8, "min": 0, "max": 27},
	"eye": {"type": "float", "default": 1.5, "min": -10.0, "max": 10.0},
	"ready": {"type": "bool", "default": false},
	"order": {"type": "string", "default": "", "max_length": 4},
	"choice": {"type": "string", "default": "first", "enum": ["first", "second"]},
	"visits": {"type": "int", "default": 0, "min": 0, "max": 100},
	"crossings": {"type": "int", "default": 0, "min": 0, "max": 1}
}}
var game: Control
var checks := 0
var failures := 0

## Il viewport deve essere pronto prima della creazione della UI.
func _initialize() -> void:
	_run.call_deferred()

## Ogni caso espone un messaggio e contribuisce al codice di uscita.
func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

## I file del test sono distinti dal salvataggio del giocatore.
func write_save(data: Dictionary) -> void:
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

## I passi vengono eseguiti dallo stesso coordinatore delle interazioni reali.
func start(rows: Array[Row]) -> void:
	game._start_actions(rows)

## Dati tipizzati, limiti e default vengono verificati anche attraverso il servizio dei salvataggi.
func test_data() -> void:
	var state := State.new("ep01", SCHEMA)
	check(state.get_data("test", "water") == 8 and state.get_data("test", "ready") == false, "Default tipizzati")
	check(state.get_data("missing", "field") == null, "Campo sconosciuto senza valore inventato")
	check(state.set_data("test", "water", 23.0) and state.get_data("test", "water") is int, "Intero JSON normalizzato")
	for value in [-1, 28, 1.5, true, "23", INF, NAN, null]:
		check(not state.set_data("test", "water", value) and state.get_data("test", "water") == 23, "Quantità non valida rifiutata: " + str(value))
	check(state.set_data("test", "eye", 3) and state.get_data("test", "eye") is float, "Float dichiarato normalizzato anche da un intero")
	check(state.set_data("test", "eye", -2.25) and not state.set_data("test", "eye", INF), "Coordinata numerica finita")
	check(state.set_data("test", "ready", true) and not state.set_data("test", "ready", 1), "Booleano distinto dal numero")
	check(state.set_data("test", "order", "2143") and not state.set_data("test", "order", "21431"), "Sequenza testuale limitata")
	check(state.set_data("test", "choice", "second") and not state.set_data("test", "choice", "third"), "Stringa enumerata")
	var other := State.new("ep01", SCHEMA)
	check(other.get_data("test", "water") == 8, "Dati indipendenti fra partite")
	state.player_y = 150.0
	state.player_mode = "fixture_mode"
	state.music_track = "fixture_music"
	state.music_silent = true
	state.language = "en"
	check(Saves.save_game(state, TEST_SAVE) == OK and Saves.load_game(other, TEST_SAVE) == OK, "Salvataggio con dati, modalità, musica e quota")
	var valid := Saves.snapshot(other)
	check(valid == Saves.snapshot(state), "Ripristino completo delle estensioni")
	for field in ["puzzle_data", "player_mode", "player_y", "music_track", "music_silent", "language"]:
		var invalid := valid.duplicate(true)
		invalid[field] = null
		write_save(invalid)
		check(Saves.load_game(other, TEST_SAVE) == ERR_FILE_CORRUPT and Saves.snapshot(other) == valid, "Caricamento atomico: " + field)
	for bad_data in [{"test": {"water": 30}}, {"test": {"unknown": 0}}, {"unknown": {}}, {"test": {"ready": 1}}]:
		var invalid := valid.duplicate(true)
		invalid.puzzle_data = bad_data
		write_save(invalid)
		check(Saves.load_game(other, TEST_SAVE) == ERR_FILE_CORRUPT and Saves.snapshot(other) == valid, "Dati non dichiarati o fuori limite rifiutati")
	var old := valid.duplicate(true)
	for field in ["puzzle_data", "player_mode", "player_y", "music_track", "music_silent", "language"]:
		old.erase(field)
	write_save(old)
	check(Saves.load_game(other, TEST_SAVE) == OK and other.get_data("test", "water") == 8 and other.player_mode == "normal" and other.music_track == "" and not other.music_silent and other.language == "it", "Compatibilità con i salvataggi v4 già presenti")
	check(other.player_y == World.get_room(other.room).floor_y, "Vecchi salvataggi ripristinano la quota della stanza")

## Eventi di ingresso, ripristino e continuazione condividono la stessa sequenza.
func test_entries() -> void:
	game.state.enter_room("ep01_fixture", "upper")
	game._load_room()
	check(game.state.get_data("test", "visits") == 1 and not game.sequences.busy, "Evento d'ingresso applicato una sola volta")
	check(game.rooms.actor.position.y + game.rooms.actor.height == 150.0, "Ingresso con quota dedicata")
	check(game.rooms.actor.flip_h, "L'ingresso upper applica il verso sinistro configurato")
	check(game.rooms.current_room.entries_seen == [{"entry": "upper", "restoring": false}], "Contesto dell'ingresso nominato")
	# Un orientamento cambiato nella stanza deve prevalere sull'ingresso quando si carica la partita.
	start([Row.of([Step.face_to("player", false)])])
	game._process(0.0)
	Saves.save_game(game.state, TEST_SAVE)
	Saves.load_game(game.state, TEST_SAVE)
	game._load_room(true)
	check(not game.rooms.actor.flip_h, "Il caricamento ripristina il verso salvato dopo un cambio di orientamento")
	check(game.state.get_data("test", "visits") == 1 and game.rooms.current_room.entries_seen[0].restoring, "Ripristino senza ripetere l'evento narrativo")
	game.state.enter_room("ep01_corridor", "from_cabin")
	game._load_room()
	start([Row.of([Step.change_room("ep01_fixture", "default")]), Row.of([Step.change_data("test", "ready", true)], Callable(), false)])
	check(game.state.get_data("test", "visits") == 2 and game.state.get_data("test", "ready") and not game.sequences.busy, "Ingresso inserito dopo la transizione e prima della continuazione")

## Gli spostamenti di oggetti e personaggi sono indipendenti e sincronizzati con le attese.
func test_scenic() -> void:
	var prop: Node2D = game.rooms.subject("prop")
	check(prop != null and game.rooms.find_hotspot("prop") == null, "Soggetto scenico indipendente dagli hotspot")
	start([Row.of([Step.visibility("prop", false), Step.say("player", "common.nothing_interesting")])])
	check(not prop.visible, "Soggetto nascosto")
	start([Row.of([Step.visibility("prop", true), Step.face_to("prop", true), Step.say("prop", "common.nothing_interesting")])])
	check(prop.visible and prop.get_node("Visual").flip_h and game.ui.speech_label.visible, "Mostra, orienta e parla dalla scenografia")
	var actor_origin: Vector2 = game.rooms.actor.position
	start([Row.of([Step.move_to("player", actor_origin + Vector2(30, -20), 1.0), Step.animate("player", "back"), Step.move_to("prop", Vector2(130, 100), 0.5)])])
	game._process(0.25)
	check(prop.position == Vector2(80, 80) and game.rooms.actor.position == actor_origin + Vector2(7.5, -5), "Spostamenti simultanei su due assi con durate indipendenti")
	check(game.rooms.actor.current_x == game.rooms.actor.position.x + game.rooms.actor.half_width, "MOVE mantiene le coordinate logiche del protagonista")
	game.ui._toggle_help()
	var before: Vector2 = prop.position
	game._process(5)
	check(prop.position == before and game.sequences.busy, "Pausa durante gli spostamenti scenici")
	game.ui._toggle_help()
	game._process(0.75)
	check(not game.sequences.busy and game.rooms.actor.position == actor_origin + Vector2(30, -20), "Conclusione dopo l'ultimo soggetto")
	start([Row.of([Step.fade_to("prop", 0.0, 0.5), Step.move_to("prop", Vector2(140, 100), 0.5)])])
	game._process(0.25)
	check(is_equal_approx(prop.modulate.a, 0.5), "Dissolvenza e spostamento simultanei")
	game.sequences.cancel()
	var cancelled: Vector2 = prop.position
	game._process(10)
	check(prop.position == cancelled and is_equal_approx(prop.modulate.a, 0.5), "Annullamento interrompe interpolazioni e righe future")
	start([Row.of([Step.animate("prop", "once", true), Step.animate("timeline", "tilt", true)])])
	await create_timer(0.2).timeout
	game._process(0.01)
	check(not game.sequences.busy and is_equal_approx(game.rooms.subject("timeline").rotation, 0.2), "SpriteFrames e AnimationPlayer sulla scenografia")
	start([Row.of([Step.change_data("test", "water", 9), Step.animate("prop", "loop", true)])])
	check(not game.sequences.busy and game.state.get_data("test", "water") == 8, "Animazione ciclica bloccante rifiutata prima degli effetti")
	start([Row.of([Step.move_to("prop", Vector2(NAN, 1), 1), Step.change_data("test", "water", 9)])])
	check(not game.sequences.busy and game.state.get_data("test", "water") == 8, "Coordinate invalide rifiutate prima degli effetti")
	start([Row.of([Step.change_data("test", "water", 28), Step.visibility("prop", false)])])
	check(prop.visible and game.state.get_data("test", "water") == 8, "Dato fuori limite invalida l'intera riga")

## Timer, tween e particelle sono nativi della scena e rispettano la stessa pausa del motore.
func test_environment() -> void:
	var room = game.rooms.current_room
	start([Row.of([Step.emit_particles("prop", true)], Callable(), false)])
	check(room.get_node("Prop/Particles").emitting, "Avvio delle particelle della scena")
	await create_timer(0.15).timeout
	check(room.pulses > 0 and room.tween_pulses > 0, "Timer e tween ambientali attivi")
	game.ui._toggle_help()
	var pulses: int = room.pulses
	var tweens: int = room.tween_pulses
	await create_timer(0.15).timeout
	check(room.pulses == pulses and room.tween_pulses == tweens and room.get_node("Prop/Particles").speed_scale == 0, "Menu sospende timer, tween e particelle")
	game.ui._toggle_help()
	await create_timer(0.15).timeout
	check(room.pulses > pulses and room.tween_pulses > tweens and room.get_node("Prop/Particles").speed_scale == 1, "Ripresa degli eventi ambientali")
	start([Row.of([Step.emit_particles("prop", false), Step.camera(450), Step.shake(3, 0.2)], Callable(), false)])
	game.rooms.position_world(300)
	var cinematic: float = room.position.x
	start([Row.of([Step.camera(0, true)], Callable(), false)])
	game.rooms.position_world(300)
	check(room.position.x != cinematic and not room.get_node("Prop/Particles").emitting, "Camera esplicita, ritorno al seguito e arresto dell'emettitore")
	game.rooms.tick(0.3)
	check(game.rooms._shake_offset == Vector2.ZERO, "Scuotimento termina senza lasciare offset")

## Vincoli e punti di avvicinamento vengono rivalutati dalla stanza.
func test_movement() -> void:
	var room = game.rooms.current_room
	check(game.rooms.walk_x(game.state, -10) == 40 and game.rooms.walk_x(game.state, 500) == 250, "Limiti percorribili dinamici")
	game._request(game.rooms.find_hotspot("remote"), true)
	check(game.rooms.actor.target_x == 160, "Avvicinamento dedicato a un bersaglio remoto")
	game._process(10)
	# La descrizione generica viene estratta casualmente fra le alternative del dizionario.
	check(game.ui.speech_label.text in game.texts.entries["common.nothing_interesting"].it.split("|"), "Esame eseguito dal punto raggiungibile")
	room.movement_allowed = false
	var origin: float = game.rooms.actor.current_x
	game._request(game.rooms.find_hotspot("remote"), false)
	game._process(1)
	check(game.rooms.actor.current_x == origin and game.ui.speech_label.text == game._text("common.cannot_use"), "Interazione possibile con movimento bloccato")
	room.movement_allowed = true
	game.rooms.actor.place(170, game.state.player_y)
	game.rooms.actor.target_x = 200
	game._process(0.2)
	check(game.state.get_data("test", "crossings") == 1, "Attraversamento avvia un evento della stanza")
	game.rooms.actor.place(100, game.state.player_y)
	game.rooms.actor.target_x = 200
	game._process(0.1)
	check(is_equal_approx(game.rooms.actor.current_x, 100 + game.rooms.actor.speed * 0.1), "Velocità configurata del movimento libero")
	game._show_hotspots()
	check(room.get_node("Remote").has_node("HotspotHint"), "Indizi sui soli hotspot selezionabili")
	room.clear_hotspots()
	check(not room.get_node("Remote").has_node("HotspotHint"), "Pulizia degli indizi senza effetti sulla stanza")

## Una modalità registrata cambia la scena conservando posizione, quota e direzione.
func test_modes_music() -> void:
	game.rooms.actor.flip_h = true
	var center: float = game.rooms.actor.current_x
	var feet: float = game.rooms.actor.position.y + game.rooms.actor.height
	start([Row.of([Step.player_mode("fixture_mode")], Callable(), false)])
	check(game.state.player_mode == "fixture_mode" and game.rooms.actor.height == 80 and game.rooms.actor.current_x == center and game.rooms.actor.position.y + 80 == feet and game.rooms.actor.flip_h, "Cambio modalità con ingombri diversi")
	game.state.player_x = center
	game.state.player_y = feet
	Saves.save_game(game.state, TEST_SAVE)
	game._load_room(true)
	check(game.rooms.actor.height == 80 and game.rooms.actor.position.y + 80 == feet, "Modalità e quota conservate al caricamento della scena")
	start([Row.of([Step.player_mode("normal")], Callable(), false)])
	start([Row.of([Step.player_mode("unknown")], Callable(), false)])
	check(game.state.player_mode == "normal" and not game.sequences.busy, "Modalità sconosciuta rifiutata")
	var default_stream: AudioStream = game.music.stream
	game.ui.music_button.button_pressed = true
	game.ui.music_toggled.emit(true)
	start([Row.of([Step.music("fixture_music", false)], Callable(), false)])
	check(game.music.stream_paused, "Cambio brano in silenzio narrativo con preferenza utente attiva")
	var selected: AudioStream = game.music.stream
	check(game.state.music_track == "fixture_music" and selected != default_stream, "Cambio musica nello stesso episodio")
	game.ui.music_button.button_pressed = true
	game.ui.music_toggled.emit(true)
	start([Row.of([Step.music("fixture_music", false)], Callable(), false)])
	check(game.music.stream == selected and game.music.stream_paused, "Arresto narrativo conserva il brano e la preferenza utente")
	start([Row.of([Step.music("fixture_music")], Callable(), false)])
	check(game.music.stream == selected and not game.music.stream_paused, "Ripresa senza ricreare il decoder")
	start([Row.of([Step.music("")], Callable(), false)])
	check(game.state.music_track == "", "Ripristino della musica predefinita")

## Le ricette preparano effetti differiti, risposte multiple e condizioni legate alla partita.
func test_combinations() -> void:
	game.state.add_item("ep01_cabin_feather")
	game.state.add_item("ep01_cabin_magnet")
	var first := "ep01_cabin_feather"
	var second := "ep01_cabin_magnet"
	var rows: Array[Row] = game.combinations.actions(game.state, first, second)
	check(game.state.has_item(first) and game.state.has_item(second), "Pianificare una combinazione non consuma gli ingredienti")
	start(rows)
	check(game.state.has_item("ep01_cabin_magnet_feather") and not game.state.has_item(first) and not game.state.has_item(second), "La ricetta semplice usa lo stesso runner delle interazioni")
	var recipe := Recipe.new()
	recipe.ingredients.assign(["ep01_cabin_magnet_feather", "ep01_cabin_key"])
	recipe.consumed.assign(["ep01_cabin_key"])
	recipe.results.assign(["ep01_cabin_bottle"])
	var narrative := Sequence.new()
	narrative.rows.assign([Row.of([Step.face_to("player", true), Step.say("player", "common.nothing_interesting")]), Row.of([Step.say("prop", "common.cannot_use")])])
	recipe.sequence = narrative
	game.state.add_item("ep01_cabin_key")
	rows = recipe.prepare(game.state)
	game.state.remove_item("ep01_cabin_key")
	start(rows)
	check(not game.state.has_item("ep01_cabin_bottle") and not game.sequences.busy, "Ingredienti rivalutati all'esecuzione")
	game.state.add_item("ep01_cabin_key")
	start(recipe.prepare(game.state))
	check(game.state.has_item("ep01_cabin_bottle") and game.sequences.waiting_for_confirmation and game.rooms.actor.flip_h, "Consumi, risultato e prima battuta della combinazione narrativa")
	game.sequences.advance_dialogue()
	check(game.ui._speaker_key == "common.speaker.interphone", "Seconda battuta con interlocutore scenico")
	game.sequences.advance_dialogue()
	check(not game.sequences.busy and not game.ui.save_buttons[0].disabled, "Fine della combinazione e sblocco dei salvataggi")

## Le schermate narrative richiedono una conferma esplicita, senza far passare clic al mondo.
func test_screens_texts() -> void:
	start([Row.of([Step.screen("common.ui.help_title", "common.nothing_interesting")]), Row.of([Step.change_data("test", "water", 12)], Callable(), false)])
	check(game.ui.presentation_visible() and game.sequences.waiting_for_confirmation and game.ui.save_buttons[0].disabled, "Presentazione blocca interazioni e salvataggio")
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	game._input(event)
	check(game.state.get_data("test", "water") == 8, "Clic sul mondo non conferma la presentazione")
	game._confirm_screen()
	check(not game.ui.presentation_visible() and game.state.get_data("test", "water") == 12, "Conferma prosegue la sequenza")
	start([Row.of([Step.screen("common.ui.help_title", "common.nothing_interesting")])])
	game.sequences.cancel()
	check(not game.ui.presentation_visible(), "Annullamento chiude anche la schermata")
	var texts := Texts.new()
	var answers := {}
	seed(12345)
	for index in range(40):
		var value := texts.text("common.cannot_combine")
		answers[value] = true
		check(value in texts.entries["common.cannot_combine"].it.split("|"), "Risposta scelta fra alternative ammesse")
	check(answers.size() > 1, "Alternative testuali effettivamente casuali")

## Registra solo durante il test le fixture necessarie e le elimina prima dell'uscita.
func _run() -> void:
	var catalog: Dictionary = World.ROOMS
	var definition = Definitions.property("res://tests/fixtures/legacy_room.tscn", "definition")
	World._rooms["ep01_fixture"] = definition
	World.PLAYER_MODES["fixture_mode"] = "res://tests/fixtures/player_mode.tscn"
	var episode = World.get_episode("ep01")
	episode.music_tracks["fixture_music"] = episode.music
	test_data()
	game = Main.instantiate()
	game.state = State.new("ep01", SCHEMA)
	root.add_child(game)
	game.set_process(false)
	await process_frame
	test_entries()
	await test_scenic()
	await test_environment()
	test_movement()
	test_modes_music()
	test_combinations()
	test_screens_texts()
	# La schermata finale ritorna davvero al menu tramite la stessa conferma della UI.
	start([Row.of([Step.screen("common.ui.help_title", "common.nothing_interesting", null, true)])])
	game._confirm_screen()
	await scene_changed
	check(current_scene != null and current_scene.get_script() == load("res://scripts/start_screen.gd"), "Schermata finale con ritorno al menu")
	if current_scene != null:
		current_scene.queue_free()
	game.queue_free()
	await process_frame
	World._rooms.erase("ep01_fixture")
	World.PLAYER_MODES.erase("fixture_mode")
	episode.music_tracks.erase("fixture_music")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	await create_timer(0.15).timeout
	print("Capacità legacy: %d verifiche, %d errori" % [checks, failures])
	quit(0 if failures == 0 else 1)
