# Brief 3: props

Read the [shared rules](commission_README.md) first. The game already has a simple stand-in for each prop below, in `scenes/props/`. Open them for size and layout, not for style. What is known and unknown about each is in [props.md](props.md).

## First order

| # | Prop | File | Size | Keep these parts separate | Triangles |
|---|---|---|---|---|---|
| 1 | Stilt house | `stilt_house.glb` | 4 x 3 m plot, 4.1 m to the top of the ridge, door on +X; eaves and ladder may overhang | Posts, Floor, Walls, Roof, Ladder, Under | 6,000 |
| 2 | Water jars, three | `water_jars.glb` | 0.62, 0.46 and 0.36 m high | Jars, Dipper | 2,500 |
| 3 | Canoe | `canoe.glb` | 3.4 m long; keel 0.10 m below y = 0, inside floor at y = 0 | Hull, Fittings | 2,000 |
| 4 | Ox cart | `ox_cart.glb` | 3.3 m long, wheels 1.3 m across, shafts towards +Z | Wheels, Bed, Shafts, Load | 5,000 |
| 5 | Fish trap | `fish_trap.glb` | 0.95 m long | Trap | 2,500 |
| 6 | Oil lamp | `oil_lamp.glb` | 0.40 m high | Stand, Flame | 1,000 |

## Second order

| # | Prop | File | Size | Keep these parts separate | Triangles |
|---|---|---|---|---|---|
| 7 | Relief wall bay | `relief_bay.glb` | 2.4 m wide, 3.0 m high, face on +Z | Wall, Plate (1.8 x 1.8 m) | 3,000 |
| 8 | Scaffold | `scaffold.glb` | 2.4 x 1.2 m, 3.5 m high, decks at 1.3 and 2.6 m | Frame, Decks, Ladder | 5,000 |
| 9 | Camp lean-to | `lean_to.glb` | 3 x 2 m, open to +Z | Frame, Roof, Bed | 3,000 |
| 10 | Capstan | `capstan.glb` | Bars 2.9 m across, 1.2 m high | Frame, Drum, Rope | 4,000 |

Triangle counts are upper limits proposed for the high camera. Use one 1024 x 1024 texture set per prop, and share materials where possible. The part names matter: the game hides or turns parts by name.

**Do not start the capstan** until the historian answers. No evidence was found that the Khmer used one.

## Third order: the market

Stand-ins are in `scenes/props/`. These come from later and present-day Khmer tradition.

| # | Prop | File | Size | Keep these parts separate | Triangles |
|---|---|---|---|---|---|
| 11 | Noodle stall (num banh chok) | `noodle_stall.glb` | 2.2 x 1.4 m, front on +Z | Frame, Awning, Food | 6,000 |
| 12 | Fish stall (fresh fish and prahok) | `fish_stall.glb` | 2.2 x 1.4 m, front on +Z | Frame, Awning, Food | 6,000 |
| 13 | Sweets stall (num ansom, amok, palm sugar) | `sweets_stall.glb` | 2.2 x 1.4 m, front on +Z | Frame, Awning, Food | 6,000 |
| 14 | Krama rack | `krama_rack.glb` | 1.9 m wide, 1.7 m high | Frame, Cloth | 2,000 |
| 15 | Kite (khleng ek) | `kite.glb` | 1.6 m across, flying about 6 m up | Kite, String | 1,500 |
| 16 | Hanging sign | `sign.glb` | 1.1 x 0.36 m board | Frame, Board | 500 |

Leave the sign board blank: the game writes the Khmer text itself.

## Notes for the artist

- **Stilt house:** no stone under the posts. The roof is thatch with one straight ridge. It must also work side by side in a row of six.
- **Damage:** also price a burnt set for the house: two charred posts and two pieces of collapsed thatch.
- **Jars:** brown-glazed stoneware of the 11th and 12th centuries ([example, NGV](https://www.ngv.vic.gov.au/explore/collection/work/53353)). Show one unglazed.
- **Ox cart:** the only relief found is later than 1177, so take the two large spoked wheels as the one fixed point and send a sketch.
- **Oil lamp:** no source was found. Look at bronzes in the National Museum of Cambodia and send a sketch **[CHECK]**.

## The six relief plates

Kosal carves a panel in six sections, choosing each time between the king's glory and ordinary people. Each plate is 1.8 x 1.8 m, delivered as a sculpted model for baking plus albedo, normal and roughness at 1024 x 1024. Paint them **pale and neutral**: the game tints the stone.

| Plate | Theme | Subject | Based on |
|---|---|---|---|
| `relief_king` | Glory | The king on his elephant under parasols | King's procession, south gallery, Angkor Wat |
| `relief_army` | Glory | Two ranks of marching soldiers | The same gallery |
| `relief_gods` | Glory | Gods and demons pulling the serpent | Churning of the Ocean of Milk, east gallery |
| `relief_workers` | People | Porters, a carver, men hauling a block | Invented for the story |
| `relief_boatmen` | People | Paddlers, water, fish and birds | South-west corner pavilion |
| `relief_dancers` | People | Three dancers under arches | Apsaras of Angkor Wat |
| `relief_rough` | None | Uncarved stone with chisel marks | Unfinished work |

Work in the shallow, crowded style of Angkor Wat, but do not copy any real panel. No inscriptions. The People plates should be as fine as the Glory plates: that is the point of Kosal's choice.

## Later

The full environment list is about 122 pieces, in the vault note "Kit and Prop List". Do not quote for it yet.
