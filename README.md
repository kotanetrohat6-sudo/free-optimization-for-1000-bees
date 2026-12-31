# Swarm Slots for Godot 4

Assign many agents to a limited number of places. A flower can host two bees, a dock can take three ships, and a workstation can accept one worker. Once a target fills up, later requests skip it.

Pure GDScript. Tested with Godot 4.8 stable and the Compatibility renderer on Windows. The add-on has no autoload, external assets or native dependencies.

![A thousand agents competing for 240 places in the meadow demo](docs/meadow.png)

## Run the meadow

Import the root `project.godot` in Godot 4.8 and press F5. Keys **1**, **2** and **3** select 100, 300 and 1,000 bees. Click a flower to close or reopen its two slots. Press **Space** to pause or **R** to restart.

Gold bees have a reservation. Mint bees are returning to the hive. Other bees circle the hive while waiting. The two dots under each flower show occupancy. The demo rotates through waiting agents every six physics ticks. When you close a flower, the demo cancels its existing reservations explicitly.

## Install in another project

Copy only `addons/swarm_slots` into your project's `addons` folder. Enable **Swarm Slots** in **Project Settings → Plugins** to add a **SwarmSlots** node from the editor. Alternatively, instantiate the script directly as below. The editor registration is optional at runtime.

```gdscript
extends Node

const Slots := preload("res://addons/swarm_slots/swarm_slots.gd")
var pool := Slots.new()

func _ready() -> void:
    add_child(pool)
    pool.add_target(10, Vector2(30, 0), 1)
    pool.add_target(20, Vector2(90, 0), 2)
    print(pool.reserve(101, Vector2.ZERO)) # 10
    print(pool.reserve(102, Vector2.ZERO)) # 20
    pool.release(101)
    print(pool.nearest(Vector2.ZERO))      # 10
```

## Choosing a target

Use nonnegative integer IDs in separate agent and target namespaces. Supply all positions in the same 2D coordinate space. Call the pool synchronously on the main thread.

| Method | Behavior |
| --- | --- |
| `add_target(id, point, capacity = 1, priority = 0)` | Rejects duplicate or negative IDs, nonfinite positions and capacities below one. |
| `nearest(point, radius = INF)` | Returns a free target ID or −1 without reserving it. Only distances strictly below the radius qualify. |
| `reserve(agent, point, radius = INF)` | Claims one place or returns −1. A repeated request returns the current assignment even if the agent has moved. |
| `assignment(agent)` | Returns a reserved target ID or −1. |
| `release(agent)` | Frees that agent's place. Returns false if already free. |
| `set_enabled(id, enabled)` | Stops or resumes new reservations. Existing assignments survive. |
| `update_target(id, point, priority)` | Changes position and priority for future searches. |
| `remove_target(id)` | Refuses removal while occupied. Disable it first to let current jobs finish. |
| `occupancy(id)` | Returns the number of reservations or −1 for an unknown target. |
| `reservation_count()` | Returns the total number of reservations. |
| `clear()` | Removes all targets and assignments. |

Higher priority wins, then shorter distance, then earlier registration. Release a place when an agent finishes, dies or changes jobs. Keep motion, paths, cooldowns and agent lifetimes in the calling game. See [the demo](demo/meadow.gd) for a complete loop.

## Performance and limits

The pool stores available positions and priorities in packed arrays. A full target leaves the list immediately. Reopening targets or changing their data marks the list for one rebuild on the next search. Apply edits together before processing a wave of requests.

A search scans the available targets. A full pool can reject an unassigned agent in constant time. Rebuilding the list costs a pass over all targets. This approach works best when many agents compete for scarce slots. Small groups, frequent edits between queries, or a mostly empty field can favor a simple scan.

One Windows headless run on Godot 4.8 stable, seed 42. Each wave starts with 120 empty targets of capacity two and equal priority. Median milliseconds per wave over 21 measured samples after three warm-ups, with alternating order.

| Requests | Full scan | Swarm Slots |
| ---: | ---: | ---: |
| 100 | 1.385 ms | 1.372 ms |
| 300 | 3.341 ms | 2.641 ms |
| 1,000 | 7.726 ms | 3.341 ms |

The baseline checks every target and tracks occupancy. The add-on also records ownership and builds its first candidate list inside the timed interval. Setup, movement and rendering are excluded. Both paths must agree on every assignment. Timings vary between runs. This measures a burst of reservations, not game FPS.

## Reproduce the checks

Run these commands from the project root using your Godot executable.

```sh
godot --headless --import
godot --headless --script res://tests/test_slots.gd
godot --headless --script res://tests/test_demo.gd
godot --headless --script res://tests/benchmark.gd
```

The tests cover capacity, ties, priority, invalid input, release, disabling, reopening, seeded randomized comparisons and a 1,000-agent delivery cycle. When reporting a mismatch, include Godot version, platform and a short sequence of calls that reproduces it.
