extends Node2D
## A single physics tick drives every agent. Drawing never changes assignments.
const Slots := preload("res://addons/swarm_slots/swarm_slots.gd")
const HOME := Vector2(560, 336)
const SITES := 120
const GOLD := Color("ffce59")
const MINT := Color("7fe2bc")
const WHITE := Color("f5f6df")
const SOFT := Color("98bcb4")

@onready var pool: Slots = $SwarmSlots
var rng := RandomNumberGenerator.new()
var flowers: Array[Vector2] = []
var opened: Array[bool] = []
var positions := PackedVector2Array()
var orbits := PackedVector2Array()
var targets := PackedInt32Array()
var timers := PackedFloat32Array()
var elapsed := 0.0
var cursor := 0
var delivered := 0
var capacity := 0
var paused := false
var tick := 0
var swarm := Node2D.new()


func _ready() -> void:
	add_child(swarm)
	swarm.draw.connect(draw_swarm)
	restart(1000)


func restart(count: int) -> void:
	pool.clear()
	rng.seed = 42
	flowers.clear()
	opened.clear()
	elapsed = 0.0
	delivered = 0
	cursor = 0
	tick = 0
	capacity = SITES * 2
	for i in SITES:
		var col := i % 10
		var x := 50 + col * 74 + (352 if col >= 5 else 0)
		var y := 126 + floori(i / 10.0) * 38
		var p := Vector2(x, y) + Vector2(rng.randf_range(-18, 18), rng.randf_range(-9, 9))
		flowers.append(p)
		opened.append(true)
		pool.add_target(i, p, 2)
	positions.resize(count)
	orbits.resize(count)
	targets.resize(count)
	timers.resize(count)
	for i in count:
		orbits[i] = Vector2(rng.randf_range(0, TAU), sqrt(rng.randf()) * 164.0 + 34.0)
		positions[i] = idle_goal(i)
		targets[i] = -1
		timers[i] = 0.0
	dispatch()
	redraw_scene()


func idle_goal(i: int) -> Vector2:
	var orbit := orbits[i]
	var angle := orbit.x + elapsed * (0.25 + float(i % 11) * 0.035)
	return HOME + Vector2(cos(angle), sin(angle) * 1.05) * (orbit.y + sin(3 * angle) * 7)


func dispatch() -> void:
	# Round-robin access keeps the first agents from taking all reopened slots.
	var count := positions.size()
	for offset in count:
		var i := (cursor + offset) % count
		if targets[i] != -1:
			continue
		var id := pool.reserve(i, positions[i])
		if id == -1:
			cursor = i
			break
		targets[i] = id
		timers[i] = rng.randf_range(0.55, 1.6)


func _physics_process(delta: float) -> void:
	if paused:
		return
	elapsed += delta
	tick += 1
	for i in positions.size():
		var id := targets[i]
		var point := positions[i]
		if id >= 0:
			var goal := flowers[id] + Vector2.from_angle(i * 2.4) * 10
			point = point.move_toward(goal, 150.0 * delta)
			if point == goal:
				timers[i] -= delta
				if timers[i] <= 0.0:
					pool.release(i)
					targets[i] = -2
		elif id == -2:
			point = point.move_toward(HOME, 175.0 * delta)
			if point == HOME:
				delivered += 1
				targets[i] = -1
		else:
			point = point.move_toward(idle_goal(i), 145.0 * delta)
		positions[i] = point
	if tick % 6 == 0:
		dispatch()
	redraw_scene()


func toggle_flower(i: int) -> void:
	opened[i] = not opened[i]
	pool.set_enabled(i, opened[i])
	capacity += 2 if opened[i] else -2
	if not opened[i]:
		for agent in targets.size():
			if targets[agent] == i:
				pool.release(agent)
				targets[agent] = -1
	redraw_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: restart(100)
			KEY_2: restart(300)
			KEY_3: restart(1000)
			KEY_SPACE:
				paused = not paused
				redraw_scene()
			KEY_R: restart(positions.size())
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in flowers.size():
			if get_local_mouse_position().distance_squared_to(flowers[i]) < 17.0 * 17.0:
				toggle_flower(i)
				break


func redraw_scene() -> void:
	queue_redraw()
	swarm.queue_redraw()


func label(at: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func stat(x: int, title: String, value: String, color: Color) -> void:
	label(Vector2(x, 32), title, 13, SOFT)
	label(Vector2(x, 66), value, 25, color)


func draw_hive() -> void:
	swarm.draw_circle(HOME, 39, Color("102522"))
	for i in 6:
		var center := HOME + Vector2.from_angle(i * PI / 3) * 19.0
		var hex := PackedVector2Array()
		for j in 7:
			hex.append(center + Vector2.from_angle((j + 0.5) * PI / 3) * 10.0)
		swarm.draw_polyline(hex, GOLD, 2.0, true)
	swarm.draw_circle(HOME, 7, GOLD)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1120, 640), Color("0d1e20"))
	draw_rect(Rect2(0, 90, 1120, 490), Color("13332f"))
	for i in 4:
		draw_arc(HOME, 70 + 45 * i, 0, TAU, 96, Color("21423b"), 1.0, true)
	for i in flowers.size():
		var point := flowers[i]
		if not opened[i]:
			draw_circle(point, 8, SOFT, false, 1.0, true)
			draw_line(point - Vector2(5, 5), point + Vector2(5, 5), SOFT, 1.0)
			continue
		var petals := Color("90c8ed") if i % 3 == 0 else Color("ebae98") if i % 3 == 1 else Color("d8d2ff")
		for petal in 5:
			draw_circle(point + Vector2.from_angle(petal * TAU / 5 + i) * 5, 3.6, petals)
		draw_circle(point, 3, GOLD)
		for j in 2:
			draw_circle(point + Vector2(j * 7 - 3.5, 13), 2, MINT if j < pool.occupancy(i) else Color("40645a"))
	label(Vector2(30, 39), "Swarm Slots", 27, WHITE)
	label(Vector2(32, 66), "GODOT 4    /    MEADOW DEMO", 13, MINT)
	stat(353, "BEES", str(positions.size()), WHITE)
	stat(505, "RESERVED  /  CAPACITY", "%d / %d" % [pool.reservation_count(), capacity], GOLD)
	stat(755, "DELIVERIES", str(delivered), MINT)
	stat(936, "SIMULATION", "Paused" if paused else "Live", WHITE)
	label(Vector2(30, 616), "1   100 bees      2   300      3   1,000", 15, WHITE)
	label(Vector2(370, 616), "Click a flower to toggle its two slots", 15, MINT)
	label(Vector2(813, 616), "Space   Pause       R   Restart", 15, WHITE)


func draw_swarm() -> void:
	for i in positions.size():
		var p := positions[i]
		var color := GOLD if targets[i] >= 0 else MINT if targets[i] == -2 else Color("ceac67")
		swarm.draw_rect(Rect2(p - Vector2(3, 1.5), Vector2(6, 3)), color)
		swarm.draw_rect(Rect2(p - Vector2(0.5, 1.5), Vector2(1.3, 3)), Color("36291a"))
		swarm.draw_rect(Rect2(p - Vector2(1, 3.5), Vector2(2.5, 2)), Color("e6f4eaad"))
	draw_hive()
