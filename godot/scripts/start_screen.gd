extends Control
## Gestisce il menu iniziale e presenta l'episodio prima di creare una nuova partita.
const Game = preload("res://scripts/main.gd")
const GameScene = preload("res://scenes/main.tscn")
const State = preload("res://scripts/game_state.gd")
const Saves = preload("res://scripts/save_store.gd")

@onready var _menu: CenterContainer = %Menu
@onready var _new_button: Button = %NewGame
@onready var _load_button: Button = %LoadGame
@onready var _message: Label = %Message
# Il contenitore dissolve insieme il titolo e la località, ciascuno con il proprio font.
@onready var _intro: CenterContainer = %EpisodeIntro

func _ready() -> void:
	get_viewport().size_changed.connect(_update_cursor)
	_update_cursor()
	_new_button.pressed.connect(_new_game)
	_load_button.pressed.connect(_load_game)
	_load_button.disabled = not FileAccess.file_exists(Saves.SAVE_PATH)
	_new_button.grab_focus()

## Usa il cursore del gioco anche sui pulsanti e lo mantiene nella stessa scala della UI.
func _update_cursor() -> void:
	var texture: Texture2D = Game.CURSOR_NORMAL
	var cursor_scale := get_viewport().get_stretch_transform().get_scale() * 2.0
	var cursor_size := Vector2i((texture.get_size() * cursor_scale).round()).max(Vector2i.ONE)
	if cursor_size != Vector2i(texture.get_size()):
		var cursor_image := texture.get_image()
		cursor_image.resize(cursor_size.x, cursor_size.y, Image.INTERPOLATE_NEAREST)
		texture = ImageTexture.create_from_image(cursor_image)
	for cursor in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(texture, cursor, Vector2.ZERO)

## Rilascia i cursori del menu prima che la scena di gioco registri i propri.
func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_update_cursor)
	for cursor in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(null, cursor)

## Conferma il pulsante selezionato con A, assente dall'azione predefinita ui_accept.
func _unhandled_input(event: InputEvent) -> void:
	if not _menu.visible or not event is InputEventJoypadButton:
		return
	if event.button_index != JOY_BUTTON_A or not event.pressed:
		return
	var button := get_viewport().gui_get_focus_owner() as Button
	if button != null and not button.disabled:
		get_viewport().set_input_as_handled()
		button.pressed.emit()

## Nasconde il menu e mantiene la mappa statica dietro la dissolvenza dei titoli dell'episodio.
func _new_game() -> void:
	if not _menu.visible:
		return
	_menu.hide()
	_intro.modulate.a = 0.0
	_intro.show()
	var fade := create_tween()
	fade.tween_property(_intro, "modulate:a", 1.0, 1.0)
	fade.tween_interval(2.0)
	fade.tween_property(_intro, "modulate:a", 0.0, 1.0)
	fade.tween_callback(_open_game)

## Consegna al gioco soltanto uno stato validato dal servizio dei salvataggi.
func _load_game() -> void:
	if not _menu.visible or _load_button.disabled:
		return
	var saved_state := State.new()
	match Saves.load_game(saved_state):
		OK:
			_open_game(saved_state)
		ERR_FILE_NOT_FOUND:
			_load_button.disabled = true
			_new_button.grab_focus()
			_message.text = "Non c'è una partita salvata."
		_:
			_message.text = "Salvataggio non leggibile."

## Prepara la scena prima che entri nell'albero, così la cabina non viene aperta durante il caricamento.
func _open_game(saved_state: State = null) -> void:
	var game := GameScene.instantiate() as Game
	game.state = saved_state
	get_tree().change_scene_to_node(game)
