extends Node
## Capacity-limited targets for 2D agents. All calls are synchronous on the main thread.
## IDs are nonnegative. A result of -1 means no assignment.

class Target:
	var id: int
	var point: Vector2
	var capacity: int
	var priority: int
	var used := 0
	var enabled := true

	func available() -> bool:
		return enabled and used < capacity


var _targets: Dictionary[int, Target] = {}
var _owners: Dictionary[int, Target] = {}
var _open: Array[Target] = []
var _points := PackedVector2Array()
var _ranks := PackedInt64Array()
var _dirty := false
var _ranked := false


func add_target(id: int, point: Vector2, capacity: int = 1, priority: int = 0) -> bool:
	if id < 0 or _targets.has(id) or capacity < 1 or not point.is_finite():
		return false
	var target := Target.new()
	target.id = id
	target.point = point
	target.capacity = capacity
	target.priority = priority
	_targets[id] = target
	_dirty = true
	return true


## Existing reservations remain valid. Disable a target before draining it.
func set_enabled(id: int, enabled: bool) -> bool:
	var target: Target = _targets.get(id)
	if target == null:
		return false
	if target.enabled != enabled:
		target.enabled = enabled
		_dirty = true
	return true


func update_target(id: int, point: Vector2, priority: int) -> bool:
	var target: Target = _targets.get(id)
	if target == null or not point.is_finite():
		return false
	target.point = point
	target.priority = priority
	_dirty = true
	return true


func remove_target(id: int) -> bool:
	var target: Target = _targets.get(id)
	if target == null or target.used > 0:
		return false
	_targets.erase(id)
	_open.erase(target)
	_dirty = true
	return true


func _refresh() -> void:
	# Several releases or edits before the next query cost one rebuild.
	_open.clear()
	_points.clear()
	_ranks.clear()
	_ranked = false
	for id: int in _targets:
		var target := _targets[id]
		if target.available():
			_open.append(target)
			_points.append(target.point)
			_ranks.append(target.priority)
			_ranked = _ranked or target.priority != _ranks[0]
	_dirty = false


## Prefer higher priority, then shorter distance, then earlier registration.
## The radius is exclusive. This query does not reserve anything.
func nearest(point: Vector2, radius: float = INF) -> int:
	if not point.is_finite() or not (radius > 0.0):
		return -1
	if _dirty:
		_refresh()
	var limit := radius * radius
	var best := -1
	var rank := 0
	var distance := limit
	var points := _points
	if not _ranked:
		for i in points.size():
			var d := point.distance_squared_to(points[i])
			if d < distance:
				best = i
				distance = d
		return _open[best].id if best >= 0 else -1
	var ranks := _ranks
	for i in points.size():
		var d := point.distance_squared_to(points[i])
		if d >= limit:
			continue
		var priority := ranks[i]
		if best < 0 or priority > rank or (priority == rank and d < distance):
			best = i
			rank = priority
			distance = d
	return _open[best].id if best >= 0 else -1


## Repeated requests return the existing reservation until release().
func reserve(agent: int, point: Vector2, radius: float = INF) -> int:
	if agent < 0:
		return -1
	if _owners.has(agent):
		return _owners[agent].id
	if not _dirty and _open.is_empty():
		return -1
	var id := nearest(point, radius)
	if id != -1:
		var target := _targets[id]
		_owners[agent] = target
		target.used += 1
		if target.used == target.capacity:
			var index := _open.find(target)
			_open.remove_at(index)
			_points.remove_at(index)
			_ranks.remove_at(index)
	return id


func release(agent: int) -> bool:
	var target: Target = _owners.get(agent)
	if target == null:
		return false
	if target.enabled and target.used == target.capacity:
		_dirty = true
	target.used -= 1
	_owners.erase(agent)
	return true


func assignment(agent: int) -> int:
	return _owners[agent].id if _owners.has(agent) else -1


func occupancy(id: int) -> int:
	return _targets[id].used if _targets.has(id) else -1


func reservation_count() -> int:
	return _owners.size()


func clear() -> void:
	_targets.clear()
	_owners.clear()
	_open.clear()
	_points.clear()
	_ranks.clear()
	_ranked = false
	_dirty = false
