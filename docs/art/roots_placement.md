# Old channels and roots: suggested placements

For the `vignettes` list of each people file. They need the `place_prop` line in `build_vignette` (`angkor_props.gd`). Vignettes have no collision: block the wall and trunk tiles in the map if the player should not walk through them.

`old_channel` and `old_channel_broken` are 3 x 3 m and run north to south; repeat them every 3 tiles. `root_arch` spans one, with 2.1 m clear. `root_spill` and `root_tree` pour towards +Z (south); turn them with `yaw`.

`data/maps/river_district_people.json` (prologue, west edge, draining into the river). Move the palm at (1.5, 15) in `river_district.gd`, `_decorate()`, first:

```json
{"kind": "old_channel", "tile": [2, 15], "acts": [0]},
{"kind": "old_channel_broken", "tile": [2, 18], "acts": [0]},
{"kind": "old_channel", "tile": [2, 21], "acts": [0]},
{"kind": "old_channel_broken", "tile": [2, 24], "yaw": 3.1416, "acts": [0]},
{"kind": "root_tree", "tile": [3, 15], "offset": [0.6, 0], "yaw": -1.5708, "acts": [0]},
{"kind": "root_arch", "tile": [2, 21], "acts": [0]},
{"kind": "root_spill", "tile": [3, 24], "offset": [0.4, 0], "yaw": -1.5708, "acts": [0]}
```

`data/maps/canal_district_people.json` (Acts 1 and 4, beside the hidden "Old channel" at (10, 8); only a hint, because the player must not find it early):

```json
{"kind": "root_spill", "tile": [11, 6], "acts": [1, 4]}
```

`data/maps/survivors_camp_people.json` (Act 5, either side of the old channel gate):

```json
{"kind": "root_tree", "tile": [15, 26], "acts": [5]},
{"kind": "root_spill", "tile": [25, 27], "yaw": 3.1416, "acts": [5]},
{"kind": "root_arch", "tile": [20, 27], "offset": [0.5, 0], "acts": [5]}
```
