extends Resource
class_name ActionStep
## Un passo di sequenza esplicito, configurabile nell'Inspector e privo di codice testuale da eseguire.
const Progress = preload("res://scripts/data/progress_schema.gd")
## I valori esistenti restano stabili per le risorse già serializzate.
enum Kind {
	SAY = 0, WALK = 1, ANIMATE = 2, WAIT = 3, CHANGE_ROOM = 5,
	HIDE = 6, LEAVE = 7, ADD = 8, CHANGE_STATUS = 9,
	MOVE = 10, FACE = 11, SHOW = 12, CHANGE_DATA = 13, PLAYER_MODE = 14,
	MUSIC = 15, CAMERA = 16, SHAKE = 17, EMIT = 18, SCREEN = 19, FADE = 20,
	COLLECT_SECRET = 21
}
@export var kind: Kind = Kind.SAY
## Soggetto: character_id di un personaggio oppure hotspot_id di un oggetto.
@export var subject_id := "player"
@export var text_key := ""
## LEAVE e ADD: oggetto da rimuovere o aggiungere all'inventario durante l'esecuzione.
@export var item_id := ""
## COLLECT_SECRET: episodio e scoperta opzionale, separati dagli oggetti utilizzabili.
@export var secret_episode := ""
@export var secret_id := ""

## Solo ANIMATE: attende la fine dell'animazione prima di accettare il clic successivo.
@export var wait_for_completion := true
## WALK: raggiunge l'oggetto indicato; se vuoto usa target_x.
@export var target_hotspot_id := ""
## WALK verso un hotspot: false si ferma al bordo, true allinea i centri orizzontali.
@export var center_on_hotspot := false
@export var target_x := 0.0
@export var animation_name := ""
@export var seconds := 0.0
@export var destination_room := ""
@export var destination_entry := "default"
## CHANGE_STATUS: identifica l'oggetto e lo stato nominato da applicare.
var progress_scope := ""
var progress_object_id := ""
var progress_object_status := ""

## Parametri espliciti delle operazioni sceniche; MOVE usa coordinate locali al genitore del soggetto.
@export_range(0.0, 1.0) var opacity := 1.0
@export var destination := Vector2.ZERO
@export var facing_left := false
@export var enabled := true
@export var data_scope := ""
@export var data_key := ""
@export var data_value: Variant
@export var mode_id := ""
@export var music_id := ""
@export var camera_follow_player := true
@export var shake_force := 0.0
@export var screen_title_key := ""
@export var screen_body_key := ""
@export var screen_texture: Texture2D
@export var return_to_menu := false


## Cammino bloccante del soggetto esplicito verso il bordo o il centro di un hotspot della stanza.
static func walk_to(subject: String, hotspot_id: String, center: bool = false) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.WALK
	step.subject_id = subject
	step.target_hotspot_id = hotspot_id
	step.center_on_hotspot = center
	return step

## Battuta con soggetto esplicito; SAY e ANIMATE nella stessa riga uniscono voce e posa.
static func say(subject: String, key: String) -> ActionStep:
	var step := ActionStep.new()
	step.text_key = key
	step.subject_id = subject
	return step

## Il soggetto della posa va esplicitato; le animazioni finite possono bloccare la riga.
static func animate(subject: String, animation: String, wait: bool = false) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.ANIMATE
	step.subject_id = subject
	step.animation_name = animation
	step.wait_for_completion = wait
	return step

## Accoda la rimozione dall'inventario senza richiedere lo stato allo script della stanza.
static func leave_obj(item: String) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.LEAVE
	step.item_id = item
	return step

## Accoda l'aggiunta all'inventario; il catalogo e i duplicati vengono gestiti dallo stato.
static func add_obj(item: String) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.ADD
	step.item_id = item
	return step

## Accoda il passaggio a una stanza e al suo ingresso nominato, senza ripetere battute.
static func change_room(room_id: String, entry_id: String = "default") -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.CHANGE_ROOM
	step.destination_room = room_id
	step.destination_entry = entry_id
	return step

## Accoda lo stato di un oggetto senza modificare subito la partita.
static func change_status(scope: String, object_id: String, object_status: String) -> ActionStep:
	if not Progress.accepts(scope, object_id, object_status):
		push_error("Stato oggetto sconosciuto: %s.%s → %s" % [scope, object_id, object_status])
		return null
	var step := ActionStep.new()
	step.kind = Kind.CHANGE_STATUS
	step.progress_scope = scope
	step.progress_object_id = object_id
	step.progress_object_status = object_status
	return step

## Prepara il ritrovamento senza anticipare gli effetti durante la costruzione della sequenza.
static func collect_secret(episode: String, id: String) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.COLLECT_SECRET
	step.secret_episode = episode
	step.secret_id = id
	return step

## Uno spostamento scenico interpola posizione e attende la durata, senza applicare limiti di cammino.
static func move_to(subject: String, position: Vector2, duration: float = 0.0) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.MOVE
	step.subject_id = subject
	step.destination = position
	step.seconds = duration
	return step

## L'orientamento si applica al personaggio o allo sprite Visual di un soggetto scenico.
static func face_to(subject: String, left: bool) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.FACE
	step.subject_id = subject
	step.facing_left = left
	return step

## La visibilità runtime non sostituisce gli stati persistenti ricostruiti dalla stanza.
static func visibility(subject: String, visible_now: bool) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.SHOW
	step.subject_id = subject
	step.enabled = visible_now
	return step

## La validazione usa lo schema della partita quando la riga viene eseguita.
static func change_data(scope: String, key: String, value: Variant) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.CHANGE_DATA
	step.data_scope = scope
	step.data_key = key
	step.data_value = value
	return step

## Sceglie una scena Character registrata, mantenendo posizione e identificativo player.
static func player_mode(mode: String) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.PLAYER_MODE
	step.mode_id = mode
	return step

## Il brano è un ID dell'episodio; vuoto ripristina quello predefinito.
static func music(track: String, playing: bool = true) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.MUSIC
	step.music_id = track
	step.enabled = playing
	return step

## La camera può inquadrare una X della stanza o tornare a seguire il giocatore.
static func camera(x: float, follow_player: bool = false) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.CAMERA
	step.target_x = x
	step.camera_follow_player = follow_player
	return step

## Lo scuotimento conserva centratura e scorrimento della stanza e si arresta in pausa.
static func shake(force: float, duration: float) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.SHAKE
	step.shake_force = force
	step.seconds = duration
	return step

## Avvia o ferma un emettitore configurato nella scena, senza creare un motore di particelle parallelo.
static func emit_particles(subject: String, emitting: bool) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.EMIT
	step.subject_id = subject
	step.enabled = emitting
	return step

## Presentazioni, crediti e finali condividono il pannello della UI e la conferma della sequenza.
static func screen(title_key: String, body_key: String, texture: Texture2D = null, to_menu: bool = false) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.SCREEN
	step.screen_title_key = title_key
	step.screen_body_key = body_key
	step.screen_texture = texture
	step.return_to_menu = to_menu
	return step

## Interpola l'opacità della scenografia senza cambiare la visibilità o lo stato persistente.
static func fade_to(subject: String, alpha: float, duration: float) -> ActionStep:
	var step := ActionStep.new()
	step.kind = Kind.FADE
	step.subject_id = subject
	step.opacity = alpha
	step.seconds = duration
	return step
