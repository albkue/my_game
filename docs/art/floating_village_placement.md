# Floating village: suggested placements

Three changes to the river map (prologue). The `vignettes` need the `place_prop` line in `build_vignette` (`angkor_props.gd`).

## 1. A wider river

In `data/maps/river_district.txt`, replace the four river rows (y 27-30, the last four rows above the bottom wall) with these fourteen. Nothing above them moves. They also open the pagoda jetty at x 10.

```
#~~~~~~~~~=~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~=~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~=~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~==================~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~=~~~~~=~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~=~~~~~=~~~~~=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
#~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#
```

## 2. Planks over water

In `river_district.gd`, `_ready()`, replace

```gdscript
			if ch != "~":
				_add_ground(rect, ground_material)
```

with

```gdscript
			if ch == "=" and y >= 27:  # planks over the river, not over earth
				_add_water(rect, river_water)[1].queue_free()
			elif ch != "~":
				_add_ground(rect, ground_material)
```

Without it, the walkways stand on strips of earth.

## 3. The village

`data/maps/river_district_people.json`, `vignettes`. The front row faces south and the back row north, so every porch meets the planks. The back row stands 2 tiles off the main walkway: any closer, its roofs hide the player:

```json
{"kind": "raft_house_a", "tile": [15, 32], "offset": [0.5, 0], "acts": [0]},
{"kind": "raft_house_b", "tile": [21, 32], "offset": [0.5, 0], "acts": [0]},
{"kind": "raft_house_c", "tile": [27, 32], "offset": [0.5, 0], "acts": [0]},
{"kind": "raft_house_c", "tile": [17, 38], "offset": [0.5, 0], "yaw": 3.1416, "acts": [0]},
{"kind": "raft_house_a", "tile": [23, 38], "offset": [0.5, 0], "yaw": 3.1416, "acts": [0]},
{"kind": "raft_house_b", "tile": [29, 38], "offset": [0.5, 0], "yaw": 3.1416, "acts": [0]},
{"kind": "fish_cage", "tile": [33, 37], "acts": [0]},
{"kind": "net_rack", "tile": [27, 26], "acts": [0]},
{"kind": "ducks", "tile": [19, 29], "acts": [0]},
{"kind": "canoe", "tile": [13, 34], "yaw": 1.45, "acts": [0]},
{"kind": "canoe", "tile": [27, 29], "yaw": 0.15, "acts": [0]},
{"kind": "canoe", "tile": [33, 32], "yaw": 1.8, "acts": [0]}
```

`bystanders`:

```json
{"look": "Boatman", "tile": [17, 34], "role": "fisher", "acts": [0]},
{"look": "Mok's wife", "tile": [28, 34], "role": "homemaker", "acts": [0]},
{"look": "Yay Mom", "tile": [22, 34], "turn": 3.1, "acts": [0]}
```

The rafts stand on water tiles, so the player stays on the walkways. The houses belong to Act 0 only; the empty walkways stay in the later acts.
