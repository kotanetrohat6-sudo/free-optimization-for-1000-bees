extends SceneTree

const Meadow := preload("res://demo/meadow.gd")
const Scene := preload("res://demo/meadow.tscn")
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func press(demo: Meadow, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	demo._unhandled_input(event)


func run() -> void:
	var demo: Meadow = Scene.instantiate()
	root.add_child(demo)
	demo.set_physics_process(false)
	check(demo.positions.size() == 1000 and demo.pool.reservation_count() == 240, "initial load")
	demo.toggle_flower(5)
	check(demo.pool.occupancy(5) == 0 and demo.pool.reservation_count() == 238, "close")
	demo.toggle_flower(5)
	demo.dispatch()
	check(demo.pool.occupancy(5) == 2, "reopen")
	press(demo, KEY_SPACE)
	demo._physics_process(1.0)
	check(demo.tick == 0, "paused")
	press(demo, KEY_SPACE)
	for i in 300:
		demo._physics_process(1.0 / 60)
	check(demo.delivered > 0, "completed trips")
	var owners := 0
	for i in demo.targets.size():
		if demo.targets[i] >= 0:
			owners += 1
		check(maxi(-1, demo.targets[i]) == demo.pool.assignment(i), "assignment")
	check(owners == demo.pool.reservation_count() and owners <= 240, "capacity")
	print("After 300 ticks: %d deliveries, %d reservations" % [demo.delivered, owners])
	press(demo, KEY_1)
	check(demo.positions.size() == 100 and demo.pool.reservation_count() == 100, "small")
	press(demo, KEY_2)
	check(demo.positions.size() == 300 and demo.pool.reservation_count() == 240, "medium")
	press(demo, KEY_3)
	check(demo.positions.size() == 1000 and demo.pool.reservation_count() == 240, "large")
	press(demo, KEY_R)
	check(demo.delivered == 0 and demo.tick == 0, "reset")
	print("Demo: %d failures" % failed)
	quit(int(failed != 0))
