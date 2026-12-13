extends "res://scenes/rooms/ep01_room.gd"
## Il timer esiste solo sul ponte e viene sospeso dal menu insieme alla stanza.
var glance: Timer

func _ready() -> void:
	super._ready()
	glance = Timer.new()
	glance.wait_time = 4
	add_child(glance)
	glance.timeout.connect(_turn)

func _turn() -> void:
	$kelvin/Visual.play("right" if randi_range(0,2) == 0 else "left")

func sync_from_state(state: State) -> void:
	super.sync_from_state(state)
	$hideHat.visible = flag(state,"talked") and HAT in state.collected and not state.has_item(HAT)
	$cup.visible = flag(state,"talked") and not $hideHat.visible
	if flag(state,"distracted"):
		glance.stop()
		$kelvin.position = Vector2(368,92)
		$kelvin.hit_size = Vector2(36,96)
		$kelvin/Visual.play("stand")
	elif $hideHat.visible:
		glance.stop()
	elif $cup.visible and glance.is_stopped():
		$kelvin/Visual.play("left")
		glance.start()

func approach_x(state: State, target: Hotspot, actor, examining: bool, item: String) -> float:
	if not examining and ((target == $cup and item == HAT) or (target == $kelvin and item == "")): return 254
	return super.approach_x(state,target,actor,examining,item)

func examine(state: State, id: String) -> Array[Row]:
	if id == "kelvin" and flag(state,"warned") and not flag(state,"distracted"): return dialogue([960])
	return super.examine(state,id)

## Il documento passa a Churchill a metà conversazione, una sola volta.
func _kelvin(state: State) -> Array[Row]:
	if flag(state,"distracted"): return dialogue([955])
	if flag(state,"talked"):
		return [row([face_to("player",false),line(-7)]),row([line(952,"kelvin")]),row([line(953,"kelvin")]),row([line(954,"kelvin")],false)]
	var rows: Array[Row] = []
	for n in range(934,952):
		if n == 943: continue
		var steps: Array[Step] = [line(n,"player" if n in [934,936,942,946] else "kelvin")]
		if n == 934: steps.append(face_to("player",false))
		if n == 942: steps.append(add_obj(DOC))
		rows.append(row(steps))
	rows.append(row([line(-6),mark("talked")],false))
	return rows

## La direzione dello sguardo viene letta all'arrivo. Il cappello blocca il ciclo.
func _hide_cup() -> Array[Row]:
	if $kelvin/Visual.animation != &"right": return [row([face_to("player",false),line(971)],false)]
	var rows: Array[Row] = [row([face_to("player",false),show_obj("hideHat",true),leave_obj(HAT),line(972)])]
	for n in range(973,990):
		var steps: Array[Step] = [line(n,"interphone" if n >= 979 and n % 2 else "kelvin")]
		if n == 973: steps.append(sprite_to("kelvin","left"))
		if n == 978: steps.append(mark("distracted"))
		rows.append(row(steps))
	rows.append(row([line(989,"kelvin")]))
	rows.append(row([line(990)],false))
	return rows

func _book(state: State) -> Array[Row]:
	if flag(state,"page"): return dialogue([970])
	if not flag(state,"distracted"):
		if $kelvin/Visual.animation == &"right": return dialogue([956])
		return [row([line(957,"kelvin")]),row([line(958)]),row([line(959,"kelvin"),mark("warned")],false)]
	var rows: Array[Row] = [row([sprite_to("player","back"),line(961)])]
	for n in range(962,968): rows.append(row([line(n)]))
	rows.append(row([line(968),add_obj("ep01_bridge_book_page"),mark("page")],false))
	return rows

func interact(state: State, id: String, item := "") -> Array[Row]:
	if find_hotspot(id) == null or (item != "" and not state.has_item(item)): return []
	if item == AX:
		if id == "guard": return dialogue([927,928,929])
		if id in ["mac2","levers"]: return dialogue([214])
		if id in ["captain","operator1","operator2"]: return dialogue([208])
		if id == "kelvin": return dialogue([912])
	if item == SMOKE and id in ["captain","guard"]: return dialogue([line(916 if id == "guard" else 704,id)])
	if id == "book" and item == MATCHES: return dialogue([508])
	if item == HAT:
		if id == "cup": return _hide_cup()
		if id == "kelvin": return dialogue([913])
	if item == "":
		match id:
			"book": return _book(state)
			"kelvin": return _kelvin(state)
			"guard": return dialogue([922,line(923,id),924,line(925,id),926])
			"levers": return dialogue([line(920,"captain")])
			"captain":
				return [row([line(930)]),row([line(-5,id)]),row([sprite_to("player","back"),line(931)]),
					row([line(932,id)]),row([sprite_to("player","idle"),line(933)],false)]
	return super.interact(state,id,item)
