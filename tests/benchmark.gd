extends SceneTree
## Time identical assignment waves. Compare every result outside the timed section.
const Slots := preload("res://addons/swarm_slots/swarm_slots.gd")
const SAMPLES := 21
const WARMUP := 3

var sites: Array[Vector2] = []
var agents: Array[Vector2] = []
var expected := PackedInt32Array()
var actual := PackedInt32Array()


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 120:
		sites.append(Vector2(rng.randf(), rng.randf()) * 1000)
	for i in 1000:
		agents.append(Vector2(rng.randf(), rng.randf()) * 1000)
	for n: int in [100, 300, 1000]:
		if not compare(n):
			quit(1)
			return
	quit(0)


func compare(n: int) -> bool:
	expected.resize(n)
	actual.resize(n)
	var linear: Array[int] = []
	var cached: Array[int] = []
	for sample in SAMPLES + WARMUP:
		var pool := Slots.new()
		var used := PackedInt32Array()
		used.resize(sites.size())
		for i in sites.size():
			pool.add_target(i, sites[i], 2)
		var a: int
		var b: int
		if sample % 2 == 0:
			a = scan(n, used)
			b = allocate(n, pool)
		else:
			b = allocate(n, pool)
			a = scan(n, used)
		var count := pool.reservation_count()
		pool.free()
		if actual != expected or count != mini(n, sites.size() * 2):
			push_error("Mismatch for %d agents" % n)
			return false
		if sample >= WARMUP:
			linear.append(a)
			cached.append(b)
	linear.sort()
	cached.sort()
	print("%d agents | full scan %.3f ms | Swarm Slots %.3f ms | assignments match" % [
		n, linear[SAMPLES >> 1] / 1000.0, cached[SAMPLES >> 1] / 1000.0])
	return true


func scan(n: int, used: PackedInt32Array) -> int:
	var start := Time.get_ticks_usec()
	for i in n:
		var origin := agents[i]
		var best := -1
		var distance := INF
		for j in sites.size():
			if used[j] >= 2:
				continue
			var d := origin.distance_squared_to(sites[j])
			if d < distance:
				distance = d
				best = j
		if best != -1:
			used[best] += 1
		expected[i] = best
	return Time.get_ticks_usec() - start


func allocate(n: int, pool: Slots) -> int:
	var start := Time.get_ticks_usec()
	for i in n:
		actual[i] = pool.reserve(i, agents[i])
	return Time.get_ticks_usec() - start
