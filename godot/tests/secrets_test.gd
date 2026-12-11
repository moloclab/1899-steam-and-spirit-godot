extends SceneTree
## Prova raccolta narrativa, contatore e persistenza usando esclusivamente file di test.
const Main = preload("res://scenes/main.tscn")
const State = preload("res://scripts/game_state.gd")
const Saves = preload("res://scripts/save_store.gd")
const Profile = preload("res://scripts/achievement_store.gd")
const Step = preload("res://scripts/actions/action_step.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const TEST_SAVE := "user://secrets_test_save.json"
const TEST_PROFILE := "user://secrets_test_profile.json"
var game: Control
var checks := 0
var failures := 0

## Il viewport deve essere pronto prima della creazione della UI reale.
func _initialize() -> void:
	root.size = root.content_scale_size
	_run.call_deferred()

## Riporta gli errori con un codice di uscita adatto ai controlli automatici.
func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

## Completa cammini, animazioni e battute senza attese reali.
func finish_sequence() -> void:
	for index in range(30):
		if not game.sequences.busy:
			return
		if game.sequences.waiting_for_confirmation:
			game.sequences.advance_dialogue()
		else:
			game._process(10.0)
	check(false, "La sequenza si conclude")

## Scrive payload controllati per verificare il caricamento e i file corrotti.
func write_save(data: Dictionary) -> void:
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

## Le catture sono facoltative: richiedono il renderer reale e -- --capture-secrets.
func capture(name: String) -> void:
	if "--capture-secrets" not in OS.get_cmdline_user_args():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	var marker := FileAccess.open("res://test-output/.gdignore", FileAccess.WRITE)
	marker.close()
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://test-output/" + name + ".png") == OK, "Cattura " + name)

## Una grafica di prova dimostra che la UI usa l'icona dell'episodio anche a conteggio invariato.
func test_indicator_graphics() -> void:
	var episode = State.WorldCatalog.get_episode("ep01")
	var original_icon: Texture2D = episode.secret_icon
	var image := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	var alternative := ImageTexture.create_from_image(image)
	episode.secret_icon = alternative
	game._refresh()
	check(game.ui.secret_icon.texture.get_size() == alternative.get_size()
		and game.ui.secret_icon.texture != alternative and game.ui.secret_counter.text == "0/3",
		"La grafica configurata dall'episodio sostituisce il penny anche a zero scoperte")
	game.ui.refresh_secrets("fixture_episode", 1, 3, alternative)
	check(game.ui.secret_icon.texture == alternative and game.ui.secret_counter.text == "1/3",
		"Un altro episodio può mostrare un oggetto diverso a colori")
	game.ui.refresh_secrets("fixture_episode", 1, 3, null)
	check(not game.ui.secret_indicator.visible, "Nessuna icona predefinita quando l'episodio non configura una grafica")
	episode.secret_icon = original_icon
	game._refresh()
	check(game.ui.secret_indicator.visible and game.ui.secret_counter.text == "0/3"
		and game.ui.secret_icon.texture.get_size() == original_icon.get_size(), "Ritorno alla grafica di EP01 e al conteggio della partita")

## Usa le interazioni della cabina; gli altri due ritrovamenti sono soltanto fixture del test.
func _run() -> void:
	for path in [TEST_SAVE, TEST_PROFILE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game = Main.instantiate()
	game.achievements = Profile.new(TEST_PROFILE)
	root.add_child(game)
	game.set_process(false)
	# L'alzata iniziale è un'animazione reale: lascia avanzare anche il renderer del motore.
	while game.sequences.busy:
		game.sequences.advance_dialogue()
		await process_frame
		game._process(1.0 / 60.0)
	check(game.ui.secret_counter.text == "0/3" and game.ui.secret_icon.texture != State.WorldCatalog.get_episode("ep01").secret_icon, "Moneta iniziale scura a 0/3")
	await capture("pennies-0")
	test_indicator_graphics()
	check(game.ui.secret_indicator.tooltip_text.is_empty() and game.ui.secret_indicator.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Indicatore senza hover e senza azioni richieste")
	var initial_inventory: Array = game.state.inventory.duplicate()
	game._start_actions(game.rooms.current_room.interact(game.state, "como"))
	finish_sequence()
	check(game.state.secret_count("ep01") == 0, "Le mani libere non aprono il comò chiuso")
	game._start_actions(game.rooms.current_room.interact(game.state, "como", "ep01_cabin_key"))
	finish_sequence()
	check(game.state.secret_count("ep01") == 0, "Una chiave non posseduta non assegna il penny")
	game.state.add_item("ep01_cabin_key")
	game.state.set_status("ep01_cabin", "sink", "key_retrieved")
	var rows = game.rooms.current_room.interact(game.state, "como", "ep01_cabin_key")
	check(game.state.secret_count("ep01") == 0 and game.state.get_status("ep01_cabin", "como") == "closed",
		"Preparare la sequenza non anticipa apertura o raccolta")
	game._start_actions(rows)
	finish_sequence()
	check(game.state.secret_count("ep01") == 1 and game.ui.secret_counter.text == "1/3", "Apertura con chiave assegna il primo penny")
	check(game.ui.secret_icon.texture == State.WorldCatalog.get_episode("ep01").secret_icon and is_instance_valid(game.ui._secret_tween), "Moneta colorata e animata al ritrovamento")
	await capture("pennies-1")
	check(game.state.has_item("ep01_cabin_key"), "Aprire prima il comò conserva la chiave per la porta")
	game.state.remove_item("ep01_cabin_key")
	check(game.state.inventory == initial_inventory, "Il penny non aggiunge oggetti utilizzabili")
	game._start_actions(game.rooms.current_room.interact(game.state, "como_opened"))
	finish_sequence()
	check(game.state.secret_count("ep01") == 1, "Interagire di nuovo non duplica il ritrovamento")
	check(not game.state.collect_secret("ep01", "penny_1") and not game.state.collect_secret("ep01", "unknown"), "Duplicati e ID sconosciuti rifiutati")
	check(Saves.save_game(game.state, TEST_SAVE) == OK, "Salvataggio con un penny")
	var restored := State.new()
	check(Saves.load_game(restored, TEST_SAVE) == OK and restored.has_secret("ep01", "penny_1"), "Ripristino del singolo ritrovamento")
	# Una scoperta non valida invalida anche gli altri effetti della riga.
	var invalid_rows: Array[Row] = [Row.of([
		Step.change_status("ep01_cabin", "door", "unlocked"), Step.collect_secret("ep01", "unknown")])]
	game._start_actions(invalid_rows)
	check(game.state.get_status("ep01_cabin", "door") == "locked", "Riga non valida senza effetti parziali")
	var baseline := Saves.snapshot(restored)
	for invalid in [{"ep01": ["penny_1", "penny_1"]}, {"ep01": ["unknown"]}, {"unknown": []}, {"ep01": "penny_1"}, []]:
		var payload := baseline.duplicate(true)
		payload.secrets = invalid
		write_save(payload)
		check(Saves.load_game(restored, TEST_SAVE) == ERR_FILE_CORRUPT and Saves.snapshot(restored) == baseline,
			"Scoperte corrotte rifiutate senza mutazioni: " + str(invalid))
	# Conserva una partita valida precedente al completamento per il successivo ripristino.
	write_save(baseline)
	# Le due interazioni future vengono simulate soltanto qui, senza inserirle nelle stanze.
	var remaining: Array[Row] = [Row.of([Step.collect_secret("ep01", "penny_2"), Step.collect_secret("ep01", "penny_3")])]
	game._start_actions(remaining)
	check(game.ui.secret_counter.text == "3/3" and "ep01" in game.achievements.unlocked, "Tre penny sbloccano un solo achievement")
	check(game.ui.achievement_notice.visible and game.ui.achievement_notice.text.contains("Spiccioli di bordo"), "Notifica italiana senza blocco del gioco")
	await capture("pennies-3")
	root.size = Vector2i(960, 540)
	await capture("pennies-3-small")
	root.size = root.content_scale_size
	game.texts.language = "en"
	check(game.ui.achievement_notice.text.contains("Small change aboard"), "Notifica aggiornata al cambio lingua")
	var profile := Profile.new(TEST_PROFILE)
	check(profile.load_profile() == OK and profile.unlocked == ["ep01"], "Sblocco conservato su file separato")
	check(profile.unlock("ep01") == OK and profile.unlocked.size() == 1, "Sblocco ripetuto senza duplicati")
	game._new_game()
	game.sequences.cancel()
	check(game.ui.secret_counter.text == "0/3" and "ep01" in game.achievements.unlocked
		and not game.ui.achievement_notice.visible, "Nuova partita azzera il contatore e conserva l'achievement senza ripetere lo sblocco")
	check(Saves.load_game(game.state, TEST_SAVE) == OK and "ep01" in game.achievements.unlocked, "Caricare una partita precedente al completamento conserva l'achievement")
	# Un profilo corrotto non viene sovrascritto tentando un nuovo sblocco.
	var corrupt := FileAccess.open(TEST_PROFILE, FileAccess.WRITE)
	corrupt.store_string("corrotto")
	corrupt.close()
	check(profile.unlock("ep01") == ERR_FILE_CORRUPT and profile.unlocked == ["ep01"], "Profilo corrotto preservato senza perdere sblocchi in memoria")
	game.queue_free()
	await process_frame
	for path in [TEST_SAVE, TEST_PROFILE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await create_timer(0.15).timeout
	print("Segreti: %d verifiche, %d errori" % [checks, failures])
	quit(0 if failures == 0 else 1)
