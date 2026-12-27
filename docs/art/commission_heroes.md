# Brief 1: hero characters

Read the [shared rules](commission_README.md) first. Five characters, one shared humanoid skeleton.

| Character | File | Height | Main colour | Shape from above |
|---|---|---|---|---|
| Rith, 24, water engineer | `rith.glb` | 1.72 m | Faded indigo `#3E4A6B` | A thin vertical line: the rod is taller than he is |
| Kosal, 19, stone carver | `kosal.glb` | 1.70 m | Rust ochre `#A2452B` | A triangle: wide shoulders, narrow hips |
| Bopha, 17, temple dancer | `bopha.glb` | 1.62 m | Rose `#C98A86` and cream `#E9DFC8` at home; green `#2F4A33` and gold `#C9A13B` at court | Very upright; tall crown at court |
| Chenda, 15, fish seller's daughter | `chenda.glb` | 1.52 m | Blue-green `#5E7F7A` and brown `#6B4A32` | Small, off balance, about to run |
| Lord Virendra, fifties | `virendra.glb` | 1.74 m | Crimson `#7A1E26` and gold `#C9A13B` | Round and still; never hurries |

**For each:** 6,000 to 12,000 triangles, one 2048 x 2048 texture set, a coloured sheet (front, side, back, face), and two face expressions for portraits.

## The characters

### Rith
Tall, thin, slightly stooped; tired, thoughtful eyes; short stubble; simple topknot; bare feet. Knee-length wrapped cloth of worn indigo, an undyed cloth over one shoulder used as a bag. Dried mud on the shins, ink on the fingers, a knotted counting cord at the waist.

- **Separate items:** measuring rod, shoulder bag.
- **Changes:** clean but worn in Act 1, soaked and muddy in Act 4, the indigo faded almost to grey in the epilogue.
- **Invented:** the cord, the ink, the rod's marks **[CHECK]**.

### Kosal
Broad shoulders, strong forearms, wide grin; messy topknot and headband. Short rust-red cloth hitched above the knee, cloth wraps on the wrists, pale sandstone dust on skin and hair.

- **Separate items:** mallet, chisel, tool roll.
- **Changes:** same clothes throughout. After he finds the crack, he stands smaller: a second idle.
- **Invented:** the headband.

### Bopha
Slender and very upright, with a trained posture. Two expressions matter: her polished smile and her real one. She is 17, so both outfits cover the chest fully.

- **At home:** rose cloth wrapped round the chest, ankle-length cream skirt, simple knot, one anklet with small bells.
- **At court:** fitted green and gold bodice, ankle-length pleated skirt, gold crown with three spires, armbands, bangles, earrings, belled anklets, jasmine. She is a *temple dancer*, not an "apsara"; the carved apsaras only inspire her dress.
- **Separate items:** crown, one ankle bell, gold hair ornament. The crown must come off.
- **Reference:** apsaras and devatas of Angkor Wat ([example](https://ncpedia.org/node/17422)). Check the crown's height against them **[CHECK]**.
- **Cost note:** two outfits on one body. Quote the court outfit separately.

### Chenda
Small, wiry, sunburned, scraped knees. A cheeky grin early on; hard and watchful later. Blue-green cloth wrapped round the chest, knee-length brown skirt hitched up for running, muddy bare feet.

- **Separate items:** fish basket, carved wooden bird on a cord, her mother's knife in a wooden sheath, Bopha's gold hair ornament, a cloth strip for the forearm.
- **Act 5:** the same clothes, torn and black with ash. Make one model: dirt comes from masks, and only the torn hem is a second mesh. She stays fully covered.

### Lord Virendra
Heavy, soft, relaxed. A gentle, constant smile that never reaches his eyes. Bare chest, ankle-length crimson silk with a **sparse** gold pattern (a dense one is for the king), sash, heavy armbands and bracelets, long earrings, greying topknot with a small gold band.

- **Separate item:** the seal ring, readable in close-up. The same seal marks a sale order in the story, so agree its shape first. No writing on it.
- **Changes:** none. He stays spotless among the ruins, and that is a clue.
- **Invented:** the stretched earlobes **[CHECK]**.

## Technical

- **Skeleton:** one rig for all five, mapped to Godot's `SkeletonProfileHumanoid`, with attachment points `hand_r`, `hand_l`, `spine_back` and `hip_l`.
- **Separate items are separate files** (`rith_rod.glb`, `bopha_crown.glb` and so on). The game scales a character by the height of the whole model, so a rod or crown built into the body would shrink it.
- **Dirt masks:** one extra texture per character, with mud in red, soot in green and wetness in blue. The game raises these through the acts.
- **Clips the game looks for by name:** `Idle` and `Walk`, looping, walking on the spot.
- **Wanted per character:** a second idle; `Run` for Rith and Chenda; `Work_Chisel` for Kosal; a short dance loop for Bopha. **[DECIDE]** which are in the first order.
- **Materials:** cotton roughness 0.80 to 0.92, skin 0.55 to 0.65, gold 0.28 to 0.38 with metallic 0.85.

## Order

Rith first and alone. The other four follow once he works in the game. Chenda second (she carries the prologue and Act 5), then Bopha, Kosal, Virendra.
