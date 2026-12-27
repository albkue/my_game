# River pagoda: suggested placements

For `data/maps/river_district_people.json` (prologue). The `vignettes` need the `place_prop` line in `build_vignette` (`angkor_props.gd`).

The hall stands at x 5-13, y 19-25 with its stairs to the east. It is 3 tiles further south than in the first sketch: any closer to the houses, its roof hides the people at (12, 15) from the high camera.

`vignettes`:

```json
{"kind": "pagoda_hall", "tile": [8, 21], "offset": [0.5, 0.5], "acts": [0]},
{"kind": "stupa", "tile": [18, 24], "acts": [0]},
{"kind": "rest_hall", "tile": [17, 20], "offset": [0.5, 0], "acts": [0]},
{"kind": "boat_landing", "tile": [10, 25], "offset": [0, 0.5], "acts": [0]},
{"kind": "offerings", "tile": [14, 23], "offset": [0, 0.7], "yaw": 1.5708, "acts": [0]},
{"kind": "temple_banner", "tile": [7, 26], "acts": [0]},
{"kind": "temple_banner", "tile": [20, 22], "acts": [0]},
{"kind": "channel_outlet", "tile": [2, 26], "acts": [0]},
{"kind": "canoe", "tile": [12, 28], "yaw": 0.2, "acts": [0]}
```

`bystanders` (a monk, and a villager sweeping):

```json
{"look": "Monk", "tile": [16, 22], "turn": -0.6, "acts": [0]},
{"look": "Servant", "tile": [15, 26], "role": "courtyard_servant", "acts": [0]}
```

The monk needs a look in `data/characters.json`:

```json
"Monk": {"cloth": "#B5752E", "top": "#B5752E", "hair": "#6B4A32", "hair_style": "short", "accent": "#C98F45", "accessories": ["shoulder_cloth"]}
```

## Map tiles

- Block x 5-12, y 19-24 (hall), x 17-19, y 23-25 (stupa). Until then the player can walk through them.
- To walk on the jetty, turn (10, 27), (10, 28) and (10, 29) into `=` tiles, and add the "planks over water" change from [floating_village_placement.md](floating_village_placement.md). The new river rows there already include the jetty.
- In `river_district.gd`, `_decorate()`, move the palm at (1.5, 15) to (22.5, 25.5), not to (13.5, 26).
- If the market set is used too, put its kite at (24, 15).
