# Commission briefs: shared rules

*Before the Fire* is a story game in 3D (Godot 4.8), set in the Khmer capital in the last weeks before the Cham attack of 1177. It is **inspired by** Khmer history and mixes places and customs from different centuries on purpose (decided 2026-12-27). These rules apply to all four briefs:

1. [Hero characters](commission_heroes.md)
2. [NPC archetypes](commission_npcs.md)
3. [Props](commission_props.md)
4. [Endings](commission_endings.md)

**[DECIDE]** marks something the developer must settle before a quote. **[CHECK]** marks a historical detail without a confirmed source.

## Look

- Painterly, stylized-realistic 3D: realistic bodies 7 to 8 heads tall, hand-painted PBR textures, warm and worn materials. Not low-poly, not glossy.
- Characters must read from a high three-quarter camera by silhouette and one main colour.
- Matte cotton and skin. Metal only for jewellery and temple gold. No glow, no neon.
- Colours per act are in `data/visual_palette.json`, six surface colours at most.

## Rules that are never broken

- **Everyone under 18 wears an upper wrap or breast cloth, in every sketch, model and painting.** This covers Chenda (15), Bopha (17), Indra (about 17), Neary (about 16), Sreypov, Vichet (9) and all children. No part of a minor's design is revealing.
- Adult women wear a breast cloth or shawl. Adult men are bare above the waist, as in the reliefs.
- **Deep crimson `#7A1E26` belongs to Lord Virendra's household only.** No other person, banner or prop uses it.
- The Cham are told apart by dress, never by caricature.
- No conical hats, no frangipani (use jasmine **[CHECK]**), no Thai dress, crowns or roofs. Cambodian pagoda roofs are fine on a pagoda.
- **Traditional Khmer things from any century are welcome:** Bayon-style face towers, roots over stone as at Ta Prohm, a village pagoda, krama scarves, market food, kites, star lanterns, roneat and chapei.
- **No machines and nothing from the modern city:** no tuk-tuks, cyclos, electric light, concrete, or Independence Monument.
- **Not the walled city of Angkor Thom.** Its walls rise in the ending, so they must not stand earlier. One face tower or shrine is fine.
- Monks in muted saffron `#B5752E` belong to the village pagoda, Brahmin priests in white to the court. Both are treated with respect: never comic, never romantic.
- Buddha images only in a shrine or pagoda, at a respectful height: never as loot, litter or decoration.
- Commoners' houses are timber, thatch and bamboo. Stone is for temples, terraces and embankments.
- No invented Khmer writing. Where writing is needed, leave the surface blank and ask.

## References to work from

Use the first four sources for the court, the temples and the carvings. The last row covers what is later than the story.

| Source | Use it for | Where to look |
|---|---|---|
| **Angkor Wat** reliefs (about 1113 to 1150) | Court dress, crowns, soldiers, elephants, boats | South gallery: the king's procession and marching army. East gallery: the Churning of the Ocean of Milk ([overview](https://www.phnompenhpost.com/national/bas-reliefs-angkor-wats-wondrous-wallpaper)). South-west corner pavilion: boats, fish and birds ([Roberts](https://thesiamsociety.org/wp-content/uploads/2020/04/NHBSS_050_2h_Roberts_FishScenesSymbo.pdf)) |
| **Baphuon** (11th century) | Small wall reliefs, figure style | [University of Utah photographs](https://collections.lib.utah.edu/ark:/87278/s6t18f7v) |
| **Banteay Srei** (about 967) | Carved ornament, variety of dress | [Study of dress in its carvings](https://pea.lib.pte.hu/handle/pea/18395). Its red sandstone is not used in the game |
| **National Museum of Cambodia** | Bronze and gold surfaces, jewellery | Reclining Vishnu from the West Mebon, inv. Ga 5387 ([Getty](https://www.getty.edu/publications/bronze-guidelines/visual-atlas/348/)) |
| **Later Khmer tradition**: the Bayon, Ta Prohm, village pagodas, present-day markets and festivals | Daily life, face towers, monks, food, kites, musical instruments | Photographs of Cambodia, not Thailand. Say on the sheet which century a detail comes from |

Also useful: Sappho Marchal, *Khmer Costumes and Ornaments of the Devatas of Angkor Wat*, for crowns, belts and jewellery.

**Take care here.** The Cham lotus-shaped headgear and the coiled-rope armour are known to this project only from the Bayon, carved a few decades after 1177. They may be used, but send a sketch first: this is a real people, shown as the enemy, and the dress must be right **[CHECK]**.

The written source for everyday dress and houses is Zhou Daguan, who visited in 1296 and 1297, over a century later. Treat him as a guide, not proof.

## The AI images

The images in `art/concepts/` and `art/ai/reference/` were made with AI. Use them for mood, light and material only, not as historical evidence and not to trace. Known errors:

- Conical hats in `place_canal_rice_fields`, `place_river_district`, `place_river_district_after_fire` and `place_angkor_wat_worksite`.
- Crimson banners in `place_palace_banquet` and `place_river_embankment`.
- Modern clothes and gear in `place_old_channels` and `place_reeds_at_dusk`.
- Where a `_v2` file exists, use it and ignore the first version.

## How work is delivered

- **Models:** glTF 2.0 binary (`.glb`), 1 unit = 1 metre, feet or base at y = 0, facing +Z, transforms applied.
- **Textures:** albedo, normal (OpenGL, +Y up), roughness, and metallic where there is metal. PNG.
- **Sources:** the `.blend` (or equivalent) and layered painting files.
- **Names:** lower case with underscores, exactly as listed in each brief.
- **Steps, each approved before the next:** silhouette sketch, coloured sheet, grey model, textured model, rig and clips.
- **References:** each sheet lists what it was based on and what was invented.

A model is accepted when it loads through `data/models.json` in place of the stand-in, looks right on Low, Medium and High, and the project's tests pass.

## To settle before asking for quotes

- **[DECIDE] Camera.** First and third person were chosen on 2026-12-19, but the triangle counts here were set for the high camera. Close views need better hands, faces and backs, which changes the price.
- **[DECIDE]** Budget, deadlines, number of revision rounds, usage rights, credit, and whether the artist may use AI tools.
- **[DECIDE] First order.** The plan is to start small: Rith, one NPC body and the stilt-house set. Judge those in the game before ordering more.
