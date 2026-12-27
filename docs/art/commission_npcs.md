# Brief 2: NPC archetypes

Read the [shared rules](commission_README.md) first. Every villager, worker, servant and guard is built from a few bodies with swappable hair, cloth and accessories. Earth colours only, so the heroes stay readable.

## Bodies

| File | Body | Used for |
|---|---|---|
| `npc_man.glb` | Adult man, 1.70 m | Labourers, boatmen, carvers, guards, clerks, traders |
| `npc_woman.glb` | Adult woman, 1.60 m, breast cloth or shawl | Farmers, market sellers, servants |
| `npc_elder_man.glb` | Old man, 1.62 m, slight stoop | Elders, healer's patients, old merchants |
| `npc_elder_woman.glb` | Old woman, 1.52 m, slight stoop, shawl | Elders, healer |
| `npc_child.glb` | Child of about nine, 1.25 m, **always with an upper wrap** | Children at the landing and in the camp |

Heights are proposals. **For each:** 2,500 to 4,500 triangles, 1024 x 1024 textures, the hero skeleton (the child may need its own proportions).

Cloth must be pale and neutral in the texture, because the game tints it. The current tints are in `data/characters.json`.

## Swappable parts

- **Hair:** topknot, short, old man's thin knot, woman's low knot, child's tuft.
- **Lower cloth:** short and hitched for work, knee length, ankle length.
- **Upper cloth:** breast cloth, shawl, shoulder cloth, child's wrap.
- **Krama:** the checked scarf, worn round the neck, on the head or as a sash. Brick red and white, or indigo and white; never crimson.
- **Accessories already used in the game:** headband, coiled rope band **[CHECK]**, arm cloth, shoulder cloth, apron, gold ornament, cane, spear, basket.

## Archetypes

| Archetype | Body and dress | Props | Reference |
|---|---|---|---|
| Rice farmer | Man or woman; hitched cloth, sun-worn | Carrying pole, two jars | Zhou Daguan for the cloth; the rest invented |
| Fisher, boatman | Man; hitched cloth, headband | Paddle, basket trap | Boats and fishing, south-west corner pavilion, Angkor Wat |
| Market seller | Woman; breast cloth, knee-length skirt | Basket, mat | Market scenes of the Bayon; present-day markets |
| Canal and gate crew | Man; hitched cloth, muddy shins | Rope, pole | Invented |
| Stone worker | Man; hitched cloth, dust | Mallet, chisel, rope | Invented; quarrying and stone transport are well studied, dress is not |
| Kitchen and house servant | Man or woman; plain cloth, apron | Tray, bowls, ladle | Invented |
| Clerk | Man; ankle-length pale cloth | Stylus, blank palm leaves | Palm-leaf records are accepted, dress invented |
| Khmer guard | Man; knee-length cloth, headband | Spear, shield | Marching army, south gallery, Angkor Wat |
| Virendra's guard | As above, **with crimson** | Spear | Same; the colour is the game's own |
| Cham guard | Man; dark green cloth | Spear | Cham soldiers of the Bayon. Sketch first **[CHECK]** |
| Temple dancer | Young woman; rehearsal wrap, fully covered | None | Apsaras of Angkor Wat, simplified |
| Village monk | Adult man; muted saffron robe over one shoulder, shaved head | Alms bowl, palm-leaf fan | Present-day Khmer pagodas. Calm and dignified |
| Brahmin priest | Older man; plain white cloth | None | Hindu court confirmed in general; dress **[CHECK]** |
| Camp survivor | Any body, with soot and torn hems | Bundle, bandage | Follows from the story |

## Named supporting characters

Same bodies with their own face and hair: 4,000 to 7,000 triangles, 1024 x 1024 textures. Order them act by act.

| Act | Characters | What must be recognisable |
|---|---|---|
| 1 | Mae Srey, Ta Som, Steward Heng, Sambath, Pheap, Dara | Mae Srey: Chenda's colours, strong arms. Ta Som: very old, stick, indigo faded near white. Heng: neat and cold, crimson border. Sambath: rope over one shoulder. Pheap: cracked hands. Dara: hunched, ink-stained |
| 2 | Lady Kanha, Minister Sankara, Jayasena, Leakena, Neary, Steward Ouk | Kanha: straight back, thin cane, one piece of gold. Sankara: plain for his rank. Jayasena: Cham dress, easy smile. Leakena: bangles too fine for her. Neary: soot on her cheek |
| 3 | Master Thon, Mok, Vichet, Overseer Prak | Thon: scarred hands, a cloth too clean for him. Mok: big and cheerful, later on a crutch. Vichet: nine, thin, wrapped. Prak: tally stick |
| 4, 5 | Captain Khim, Indra, Old Lim | Khim: tired, grey temples. Indra: about 17, cloth bound round one arm, covered chest, no headgear. Lim: Chinese merchant's robe **[CHECK]** |

Full descriptions are in the vault note "Supporting Character Prompts". Where it disagrees with the shared rules, the shared rules win.

## Clips

One shared set on the man's rig, retargeted to the others. Names must match exactly, because the game asks for them.

- **Everyone:** `Idle`, `Walk`, `Talk_Loop`, `Idle_Sit`, `Idle_Watch`, `Idle_Inspect`
- **Carrying:** `Walk_Carry`, `Walk_Tray`, `Walk_Formal`
- **Work:** `Work_Pound`, `Work_Sweep`, `Work_Fish`, `Work_Wash`, `Work_Mend`, `Work_Pole`, `Work_Stir`, `Work_Chisel`, `Work_Haul`, `Work_Repair`, `Work_Tend`, `Work_Weed`
- **Children:** `Idle_Play`

All loop. **[DECIDE]** The first order needs only the first line plus `Walk_Carry`.

## To settle

- **[DECIDE] Code before models.** The game can load one finished model per named character, but it cannot yet tint a shared body or attach hair, cloth and accessories to it. That is a small job in `figure.gd`. Do it, and test it with one body, before ordering all five.

- **[DECIDE] Leakena's colour.** The game shows her in purple; her written description says muted green. Green fits the palette.
- **[DECIDE] Steward Heng.** The game dresses him fully in crimson; the design note gives him a plain cloth with a crimson border.
