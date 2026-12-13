extends SceneTree
## Partita completa attraverso il coordinatore, senza aggiungere oggetti o modificare progressi.
const Main = preload("res://scenes/main.tscn")
const Saves = preload("res://scripts/save_store.gd")
const SAVE := "user://ep01_walkthrough_test.json"
var game: Control
var failures := 0
var checks := 0
var last_target := ""
var cabin_feet_y := 0.0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [%s, %s] %s" % [game.state.room,last_target,message])

## Salta solo le attese del runner. L'alzata iniziale viene riprodotta dal motore.
func finish() -> void:
	for i in range(100):
		if not game.sequences.busy or game.ui.presentation_visible(): return
		if game.sequences.waiting_for_confirmation:
			game.sequences.advance_dialogue()
		else:
			game._process(20)
	check(false,"Sequenza bloccata")

func act(id: String, item := "") -> void:
	last_target = id
	var target = game.rooms.find_hotspot(id)
	check(target != null,"Bersaglio accessibile")
	if target == null: return
	# Cammina sul pavimento per far scorrere la stanza prima di selezionare l'oggetto.
	var panel: Control = game.ui.world_panel
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var point: Vector2 = target.to_global(target.hit_size / 2)
	for step in range(8):
		if panel.get_global_rect().has_point(point): break
		click.position = Vector2(12 if point.x < 0 else panel.size.x - 12, panel.size.y - 3)
		game._world_input(click)
		game._process(20)
		point = target.to_global(target.hit_size / 2)
	check(panel.get_global_rect().has_point(point),"Bersaglio inquadrato")
	check(game._at_point(point) == target,"Centro selezionabile")
	if item != "":
		check(game.state.has_item(item),"Possesso di " + item)
		game._select_item(item)
	click.position = panel.get_global_transform().affine_inverse() * point
	game._world_input(click)
	if item == "": game._choose_action(false)
	game._process(20)
	if item == "ep01_kitchen_suit_waterproof" and id == "Cook": return
	finish()

func combine(a: String, b: String) -> void:
	check(game.state.has_item(a) and game.state.has_item(b),"Ingredienti presenti")
	game._select_item(a)
	game._select_item(b)
	finish()

## Una copia su slot di test verifica varianti, inventario e dati degli enigmi.
func restore() -> void:
	var before: Dictionary = Saves.snapshot(game.state)
	check(Saves.save_game(game.state,SAVE) == OK,"Salvataggio")
	check(Saves.load_game(game.state,SAVE) == OK,"Ripristino")
	game._load_room(true)
	var after: Dictionary = Saves.snapshot(game.state)
	for field in before:
		if field in ["player_x","player_y"]:
			# Il JSON arrotonda le ultime cifre delle coordinate in virgola mobile.
			check(is_equal_approx(before[field],after[field]),"Posizione ripristinata")
		else:
			check(before[field] == after[field],"Progressi conservati " + field)

## Con -- --capture salva i fotogrammi reali dello stesso percorso di gioco.
func capture(label: String) -> void:
	# Confronta la quota visibile con la cabina anche senza catture o renderer.
	if game.state.room != "ep01_finale":
		var actor = game.rooms.actor
		var feet_y: float = actor.to_global(Vector2(0, actor.height)).y
		if game.state.room == "ep01_cabin": cabin_feet_y = feet_y
		var wall: Sprite2D = game.rooms.current_room.get_node("Background")
		check(is_equal_approx(feet_y, cabin_feet_y), "Piedi allineati alla cabina")
		check(is_zero_approx(wall.global_position.y), "Parete allineata al pannello")
	if "--capture" not in OS.get_cmdline_user_args(): return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://test-output/play_"+label+".png") == OK,"Cattura")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	game = Main.instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	if "--english" in OS.get_cmdline_user_args():
		game.state.language = "en"
		game.texts.language = "en"
	await process_frame
	while game.sequences.waiting_for_confirmation: game.sequences.advance_dialogue()
	await create_timer(1.0).timeout
	finish()
	var validate := func(cancelled: bool): check(not cancelled,"Sequenza valida")
	game.sequences.finished.connect(validate)
	game.sequences.line_requested.connect(func(key: String,_speaker: String): check(game.texts.entries.has(key),"Testo " + key))
	await capture("01")
	act("bottle")
	act("feather")
	act("map")
	act("sink","ep01_cabin_bottle")
	combine("ep01_cabin_magnet","ep01_cabin_feather")
	act("sink","ep01_cabin_magnet_feather")
	act("door","ep01_cabin_key")
	act("smoker")
	await capture("02")
	act("door_camerata")
	act("Harris")
	act("door")
	act("smoker")
	act("smoker")
	act("door_camerata")
	act("Harris","ep01_corridor_cigarette")
	check(not game.state.has_item("ep01_corridor_cigarette"),"Perdita senza specchio")
	act("door")
	act("smoker")
	act("door_camerata")
	act("suit")
	act("sleeper1","ep01_cabin_magnet_feather")
	act("cabinetKeyDown")
	act("cabinet2","ep01_barracks_cabinet_key_down")
	act("cabinet1","ep01_barracks_cabinet_key_down")
	act("boots")
	act("vent")
	await capture("04")
	act("mirror")
	act("door")
	act("kelvinHat")
	for i in range(10): act("DXcontrol")
	restore()
	for i in range(4): act("DWcontrol")
	await capture("05")
	act("bitume")
	act("door_bath")
	act("vent")
	act("castello2","ep01_bathroom_mirror")
	act("Harris","ep01_corridor_cigarette")
	await capture("03")
	act("door")
	act("axe","ep01_barracks_match_box")
	act("wireVNormal","ep01_corridor_ax")
	check(game.rooms.find_hotspot("wireVNormal") != null,"Filo ancora integro")
	act("stair")
	act("kelvin")
	act("book")
	await capture("09")
	# Esercita entrambe le direzioni dello sguardo senza cambiare lo stato di gioco.
	act("cup","ep01_study_kelvin_hat")
	check(game.state.has_item("ep01_study_kelvin_hat"),"Tentativo visto da Kelvin")
	for i in range(100):
		if game.rooms.current_room.get_node("kelvin/Visual").animation == &"right": break
		game.rooms.current_room._turn()
	act("cup","ep01_study_kelvin_hat")
	act("book")
	act("manhole")
	act("manhole")
	await capture("06")
	act("door_mission")
	act("Cook","ep01_bridge_mission_doc")
	for n in [2,3,1]: act("controlCapsule%d" % n)
	restore()
	for n in [5,3,4]: act("controlCapsule%d" % n)
	check(game.state.get_data("ep01_laboratory","water2") == 23,"Capsula corretta")
	act("Cook")
	await capture("07")
	act("door_corridoioDown")
	act("stair")
	act("lampBlink")
	act("wireVNormal","ep01_corridor_ax")
	restore()
	act("lampOff")
	act("manhole")
	act("door_kitchen")
	act("tubeBoots","ep01_corridor_ax")
	combine("ep01_barracks_boots","ep01_kitchen_weights")
	act("pot","ep01_barracks_suit")
	check(game.state.has_item("ep01_barracks_suit"),"Ricetta ancora originale")
	act("recipe","ep01_bridge_book_page")
	act("pot","ep01_study_bitume")
	restore()
	act("pot","ep01_barracks_suit")
	act("pot")
	await capture("08")
	act("door_kitchen")
	act("door_mission")
	act("Cook","ep01_kitchen_heavy_boots")
	act("Cook","ep01_corridor_helmet")
	act("Cook","ep01_kitchen_suit_waterproof")
	# Avanza fino al primo dialogo subacqueo, prima della schermata conclusiva.
	for i in range(25):
		if game.state.room == "ep01_finale" and game.sequences.waiting_for_confirmation: break
		if game.sequences.waiting_for_confirmation: game.sequences.advance_dialogue()
		else: game._process(20)
	await capture("10_dive")
	finish()
	check(game.state.room == "ep01_finale" and game.state.inventory.is_empty(),"Immersione")
	check(game.ui.presentation_visible() and game._pending_menu,"Schermata finale con ritorno al menu")
	await capture("11")
	# La conferma finale termina volontariamente la sequenza e carica il menu.
	game.sequences.finished.disconnect(validate)
	game._confirm_screen()
	await process_frame
	await process_frame
	if current_scene == null or current_scene.scene_file_path != "res://scenes/start_screen.tscn":
		failures += 1
		printerr("FAIL: ritorno al menu")
	elif current_scene != null:
		current_scene.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	# Consente al mixer di rilasciare le risorse musicali prima della chiusura.
	await create_timer(0.25).timeout
	print("Episodio 1: %d verifiche, %d errori" % [checks,failures])
	quit(1 if failures else 0)
