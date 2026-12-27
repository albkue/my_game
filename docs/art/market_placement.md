# Market set: suggested placements

For the `vignettes` list of each people file. They need the `place_prop` line in `build_vignette` (`angkor_props.gd`). Vignettes have no collision, so the player can walk through a stall until the tiles are blocked in the map.

`data/maps/canal_district_people.json` (Act 1, north of the market hall):

```json
{"kind": "noodle_stall", "tile": [11, 11], "acts": [1]},
{"kind": "fish_stall", "tile": [14, 11], "acts": [1]},
{"kind": "sweets_stall", "tile": [17, 11], "acts": [1]},
{"kind": "krama_rack", "tile": [11, 8], "yaw": 0.2, "acts": [1]},
{"kind": "sign_market", "tile": [9, 13], "acts": [1]},
{"kind": "kite", "tile": [19, 8], "acts": [1]}
```

`data/maps/river_district_people.json` (prologue, above the landing):

```json
{"kind": "noodle_stall", "tile": [27, 17], "acts": [0]},
{"kind": "fish_stall", "tile": [30, 17], "acts": [0]},
{"kind": "sweets_stall", "tile": [33, 17], "acts": [0]},
{"kind": "krama_rack", "tile": [36, 17], "yaw": -0.2, "acts": [0]},
{"kind": "sign_fish", "tile": [38, 19], "acts": [0]},
{"kind": "kite", "tile": [24, 15], "acts": [0]}
```

Also registered: `sign_noodles`, `sign_krama`, `sign_sweets`, `sign_entrance`.
