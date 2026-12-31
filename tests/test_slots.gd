extends SceneTree

const Slots := preload("res://addons/swarm_slots/swarm_slots.gd")

var checked := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		if failed <= 8:
			push_error(label)


func _initialize() -> void:
	var pool := Slots.new()
	check(pool.nearest(Vector2.ZERO) == -1, "empty")
	check(not pool.add_target(-1, Vector2.ZERO), "negative ID")
	check(not pool.add_target(1, Vector2.ZERO, 0), "zero capacity")
	check(not pool.add_target(1, Vector2.INF), "invalid point")
	check(pool.add_target(7, Vector2.LEFT, 2, -2), "first target")
	check(not pool.add_target(7, Vector2.ZERO), "duplicate ID")
	check(pool.add_target(1, Vector2.RIGHT, 1, -2), "second target")
	check(pool.reserve(-1, Vector2.ZERO) == -1, "invalid agent")
	check(pool.nearest(Vector2.ZERO, 1) == -1, "strict boundary")
	check(pool.nearest(Vector2.ZERO, NAN) == -1, "invalid radius")
	check(pool.nearest(Vector2.ZERO, -1) == -1, "negative radius")
	check(pool.reserve(10, Vector2.ZERO) == 7, "registration order")
	check(pool.reserve(10, Vector2.RIGHT) == 7 and pool.occupancy(7) == 1, "idempotent")
	check(pool.reserve(11, Vector2.ZERO) == 7, "last slot")
	check(pool.reserve(12, Vector2.ZERO) == 1, "overflow")
	check(pool.reserve(13, Vector2.ZERO) == -1, "all full")
	check(not pool.remove_target(7), "busy")
	check(pool.set_enabled(7, false) and pool.assignment(11) == 7, "drain")
	check(pool.release(10) and not pool.release(10), "release once")
	check(pool.nearest(Vector2.ZERO) == -1, "disabled")
	check(pool.release(12) and pool.set_enabled(7, true), "reopen")
	check(pool.nearest(Vector2.ZERO) == 7, "stable order after release")
	check(pool.update_target(1, Vector2(30, 0), 5), "edit")
	check(pool.nearest(Vector2.ZERO) == 1, "priority")
	check(pool.nearest(Vector2.ZERO, 2) == 7, "priority within radius")
	check(pool.release(11) and pool.remove_target(7), "remove")
	check(pool.nearest(Vector2.LEFT, 2) == -1, "removed from warm cache")
	pool.clear()
	check(pool.reservation_count() == 0 and pool.nearest(Vector2.ZERO) == -1, "reset")
	randomized(pool)
	pool.free()
	print("Swarm Slots: %d checks, %d failures" % [checked, failed])
	quit(int(failed != 0))


func randomized(pool: Slots) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var points: Array[Vector2] = []
	var active: Array[bool] = []
	var owners: Dictionary[int, int] = {}
	var used := PackedInt32Array()
	for i in 120:
		points.append(Vector2(rng.randi_range(-40, 40), rng.randi_range(-40, 40)))
		active.append(true)
		used.append(0)
		pool.add_target(i, points[i], 2, i % 3)
	for step in 10000:
		var agent := rng.randi_range(0, 999)
		if step % 7 == 0:
			var id := rng.randi_range(0, 119)
			active[id] = not active[id]
			pool.set_enabled(id, active[id])
		if owners.has(agent):
			used[owners[agent]] -= 1
			owners.erase(agent)
			check(pool.release(agent), "release at step %d" % step)
		else:
			var origin := Vector2(rng.randi_range(-50, 50), rng.randi_range(-50, 50))
			var radius := 20.0 if step % 2 == 0 else INF
			var best := -1
			var best_d := INF
			for i in points.size():
				if not active[i] or used[i] >= 2:
					continue
				var d := origin.distance_squared_to(points[i])
				if d >= radius * radius:
					continue
				if best < 0 or i % 3 > best % 3 or (i % 3 == best % 3 and d < best_d):
					best = i
					best_d = d
			if best >= 0:
				used[best] += 1
				owners[agent] = best
			check(pool.reserve(agent, origin, radius) == best, "reference at step %d" % step)
		check(pool.reservation_count() == owners.size(), "total at step %d" % step)
	for i in points.size():
		check(pool.occupancy(i) == used[i], "occupancy %d" % i)
