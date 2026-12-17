"""Generates seamless 512x512 realistic PBR texture sets (albedo, tangent-space normal, roughness)
for Before the Fire's Angkor environment, plus alpha-cutout botanical sugar-palm & banana fronds.

Run:
    python tools/generate_pbr_textures.py
Then import into Godot once:
    Godot_v4.8-stable_win64_console.exe --headless --path . --import
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent / "art" / "textures"
SIZE = 512


def tileable_fbm(size: int, base_freq: int, octaves: int, seed: int) -> np.ndarray:
    """Periodic (perfectly tileable) multi-octave value noise in [0, 1]."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        freq = base_freq * (2 ** o)
        grid = rng.random((freq, freq), dtype=np.float32)
        ys = np.linspace(0, freq, size, endpoint=False)
        xs = np.linspace(0, freq, size, endpoint=False)
        y0 = np.floor(ys).astype(np.int32) % freq
        x0 = np.floor(xs).astype(np.int32) % freq
        y1 = (y0 + 1) % freq
        x1 = (x0 + 1) % freq
        fy = (ys - np.floor(ys)).astype(np.float32)
        fx = (xs - np.floor(xs)).astype(np.float32)
        fy = fy * fy * (3.0 - 2.0 * fy)
        fx = fx * fx * (3.0 - 2.0 * fx)
        top = grid[y0[:, None], x0[None, :]] * (1 - fx[None, :]) + grid[y0[:, None], x1[None, :]] * fx[None, :]
        bot = grid[y1[:, None], x0[None, :]] * (1 - fx[None, :]) + grid[y1[:, None], x1[None, :]] * fx[None, :]
        layer = top * (1 - fy[:, None]) + bot * fy[:, None]
        acc += layer * amp
        norm += amp
        amp *= 0.5
    return acc / norm


def height_to_normal(height: np.ndarray, strength: float = 3.5) -> np.ndarray:
    """Periodic tangent-space normal map (OpenGL +Y up) from a height field in [0, 1]."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / length) * 0.5 + 0.5, (ny / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def save_pbr(name: str, albedo: np.ndarray, height: np.ndarray, rough: np.ndarray, normal_strength: float = 4.0) -> None:
    out = ROOT / name
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), "RGB").save(out / "albedo.png")
    Image.fromarray(height_to_normal(height, normal_strength), "RGB").save(out / "normal.png")
    Image.fromarray(np.clip(rough * 255.0, 0, 255).astype(np.uint8), "L").save(out / "roughness.png")


def voronoi_cracks(size: int, points: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    """Tileable Voronoi distance-to-edge map for realistic dry cracked mud polygons."""
    rng = np.random.default_rng(seed)
    pts = rng.random((points, 2)).astype(np.float32)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)
    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)
    cell_id = np.zeros((size, size), dtype=np.float32)
    for idx, (px, py) in enumerate(pts):
        dx = np.abs(xx - px)
        dx = np.minimum(dx, 1.0 - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, 1.0 - dy)
        dist = np.sqrt(dx * dx + dy * dy)
        better1 = dist < d1
        d2 = np.where(better1, d1, np.minimum(d2, dist))
        d1 = np.where(better1, dist, d1)
        cell_id = np.where(better1, (idx % 17) / 17.0, cell_id)
    edge = np.clip((d2 - d1) * 26.0, 0.0, 1.0)
    return edge, cell_id


def make_ground_earth() -> None:
    macro = tileable_fbm(SIZE, 4, 4, 101)
    detail = tileable_fbm(SIZE, 16, 4, 102)
    pebbles = tileable_fbm(SIZE, 48, 2, 103)
    grass_mask = np.clip((macro - 0.56) * 4.2, 0.0, 1.0) * (detail > 0.48)

    base = np.array([0.67, 0.56, 0.39], dtype=np.float32)
    dark_soil = np.array([0.48, 0.39, 0.27], dtype=np.float32)
    dry_grass = np.array([0.46, 0.49, 0.26], dtype=np.float32)

    albedo = base * (0.85 + 0.30 * detail[:, :, None])
    albedo = albedo * (1.0 - 0.35 * (1.0 - macro[:, :, None])) + dark_soil * (0.35 * (1.0 - macro[:, :, None]))
    albedo = albedo * (1.0 - grass_mask[:, :, None] * 0.55) + dry_grass * (grass_mask[:, :, None] * 0.55)
    albedo += (pebbles[:, :, None] - 0.5) * 0.12

    height = macro * 0.45 + detail * 0.35 + pebbles * 0.20
    rough = np.clip(0.86 + (detail - 0.5) * 0.16, 0.72, 0.98)
    save_pbr("ground_earth", albedo, height, rough, normal_strength=4.5)


def make_paddy_cracked() -> None:
    edge, cell_var = voronoi_cracks(SIZE, 54, 201)
    grain = tileable_fbm(SIZE, 16, 4, 202)
    # Deep fissures where edge < 0.28, slightly curled mud plates inside.
    crack_depth = np.clip((edge - 0.10) / 0.26, 0.0, 1.0)
    plate = np.power(crack_depth, 0.55) * (0.85 + 0.15 * grain)

    # Neutral light clay base so Godot's field_material.albedo_color tints cleanly between green paddy & dry clay!
    plate_col = np.array([0.94, 0.91, 0.85], dtype=np.float32) * (0.90 + 0.14 * cell_var[:, :, None] + 0.12 * (grain[:, :, None] - 0.5))
    crack_col = np.array([0.34, 0.28, 0.22], dtype=np.float32)
    albedo = crack_col * (1.0 - crack_depth[:, :, None]) + plate_col * crack_depth[:, :, None]

    height = plate * 0.85 + grain * 0.15
    rough = np.clip(0.92 - (1.0 - crack_depth) * 0.10, 0.75, 0.98)
    save_pbr("paddy_cracked", albedo, height, rough, normal_strength=7.5)


def make_canal_bed() -> None:
    ripples = tileable_fbm(SIZE, 8, 4, 301)
    silt = tileable_fbm(SIZE, 24, 3, 302)
    edge, _ = voronoi_cracks(SIZE, 28, 303)
    mud = np.array([0.40, 0.32, 0.22], dtype=np.float32)
    wet = np.array([0.24, 0.19, 0.13], dtype=np.float32)
    albedo = wet * (1.0 - ripples[:, :, None]) + mud * ripples[:, :, None]
    albedo *= 0.82 + 0.22 * np.clip(edge, 0.0, 1.0)[:, :, None] + 0.10 * (silt[:, :, None] - 0.5)
    height = ripples * 0.6 + silt * 0.25 + np.clip(edge, 0.0, 1.0) * 0.15
    rough = np.clip(0.45 + ripples * 0.38, 0.32, 0.88)  # glistening damp puddles in low spots
    save_pbr("canal_bed", albedo, height, rough, normal_strength=5.0)


def make_stone_masonry(name: str, base_rgb: list[float], seam_rgb: list[float], rows: int, cols: int, seed: int, pitted: bool = False) -> None:
    noise = tileable_fbm(SIZE, 12, 4, seed)
    fine = tileable_fbm(SIZE, 36, 3, seed + 1)
    rng = np.random.default_rng(seed + 2)
    block_tone = rng.uniform(0.86, 1.12, size=(rows, cols)).astype(np.float32)

    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / float(SIZE)
    ry = (yy * rows).astype(np.int32) % rows
    fy = (yy * rows) % 1.0
    stagger = (ry % 2) * 0.5
    cx = (np.floor(xx * cols + stagger).astype(np.int32)) % cols
    fx = (xx * cols + stagger) % 1.0

    # Slightly organic mortar seam jitter.
    jy = fy + (noise - 0.5) * 0.04
    jx = fx + (noise - 0.5) * 0.03
    seam_y = np.minimum(jy, 1.0 - jy)
    seam_x = np.minimum(jx, 1.0 - jx)
    seam = np.minimum(np.clip(seam_y * 22.0, 0.0, 1.0), np.clip(seam_x * 30.0, 0.0, 1.0))

    tone = block_tone[ry, cx]
    base = np.array(base_rgb, dtype=np.float32)
    seam_c = np.array(seam_rgb, dtype=np.float32)
    albedo = base * tone[:, :, None] * (0.86 + 0.26 * noise[:, :, None] + 0.14 * (fine[:, :, None] - 0.5))
    if pitted:
        pits = np.clip((fine - 0.62) * 3.5, 0.0, 1.0)
        albedo *= (1.0 - pits[:, :, None] * 0.32)
        height = seam * (0.72 + 0.18 * noise - 0.25 * pits)
    else:
        # Subtle moss/weathering tint in crevices.
        moss = np.clip((noise - 0.64) * 3.0, 0.0, 1.0) * 0.25
        albedo = albedo * (1.0 - moss[:, :, None]) + np.array([0.32, 0.37, 0.22], dtype=np.float32) * moss[:, :, None]
        height = seam * (0.75 + 0.25 * noise)
    albedo = seam_c * (1.0 - seam[:, :, None]) + albedo * seam[:, :, None]
    rough = np.clip(0.84 + (1.0 - seam) * 0.12 + (fine - 0.5) * 0.12, 0.72, 0.98)
    save_pbr(name, albedo, height, rough, normal_strength=6.2)


def make_thatch(name: str, base_rgb: list[float], seed: int) -> None:
    # Anisotropic vertical straw fibers + horizontal overlapping thatch courses.
    rng = np.random.default_rng(seed)
    stripes = rng.random((1, SIZE), dtype=np.float32)
    stripes = np.repeat(stripes, SIZE, axis=0)
    fine = tileable_fbm(SIZE, 28, 3, seed + 1)
    # Stretch noise vertically for straw strands.
    strand_img = Image.fromarray((fine * 255).astype(np.uint8), "L").resize((SIZE, SIZE // 6), Image.BILINEAR).resize((SIZE, SIZE), Image.BILINEAR)
    strands = np.asarray(strand_img, dtype=np.float32) / 255.0

    yy = np.linspace(0, 8.0, SIZE, endpoint=False)[:, None]
    course = (yy % 1.0)
    overlap = np.clip(course * 7.0, 0.0, 1.0)

    comb = strands * 0.55 + stripes * 0.25 + fine * 0.20
    base = np.array(base_rgb, dtype=np.float32)
    albedo = base * (0.62 + 0.62 * comb[:, :, None]) * (0.76 + 0.24 * overlap[:, :, None])
    height = comb * 0.65 + overlap * 0.35
    rough = np.clip(0.90 + (comb - 0.5) * 0.10, 0.82, 0.98)
    save_pbr(name, albedo, height, rough, normal_strength=6.8)


def make_timber(name: str, base_rgb: list[float], seed: int) -> None:
    fine = tileable_fbm(SIZE, 16, 4, seed)
    # Stretch horizontally for plank wood grain.
    grain_img = Image.fromarray((fine * 255).astype(np.uint8), "L").resize((SIZE // 6, SIZE), Image.BILINEAR).resize((SIZE, SIZE), Image.BILINEAR)
    grain = np.asarray(grain_img, dtype=np.float32) / 255.0
    yy = np.linspace(0, 6.0, SIZE, endpoint=False)[:, None]
    plank_seam = np.minimum(yy % 1.0, 1.0 - (yy % 1.0))
    seam = np.clip(plank_seam * 34.0, 0.0, 1.0)
    plank_id = (np.floor(yy).astype(np.int32) % 6)
    plank_shift = np.array([0.92, 1.04, 0.96, 1.08, 0.90, 1.02], dtype=np.float32)[plank_id]

    base = np.array(base_rgb, dtype=np.float32)
    albedo = base * plank_shift[:, :, None] * (0.76 + 0.44 * grain[:, :, None]) * (0.55 + 0.45 * seam[:, :, None])
    height = seam * (0.65 + 0.35 * grain)
    rough = np.clip(0.80 + (1.0 - grain) * 0.16, 0.68, 0.96)
    save_pbr(name, albedo, height, rough, normal_strength=5.2)


def make_bamboo_weave() -> None:
    fine = tileable_fbm(SIZE, 20, 3, 501)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / float(SIZE)
    cells = 14.0
    ix = np.floor(xx * cells).astype(np.int32)
    iy = np.floor(yy * cells).astype(np.int32)
    fx = (xx * cells) % 1.0
    fy = (yy * cells) % 1.0
    horiz = ((ix + iy) % 2) == 0
    ridge_h = np.sin(fy * np.pi) * (0.75 + 0.25 * np.sin(fx * np.pi))
    ridge_v = np.sin(fx * np.pi) * (0.75 + 0.25 * np.sin(fy * np.pi))
    weave = np.where(horiz, ridge_h, ridge_v)

    base = np.array([0.62, 0.50, 0.31], dtype=np.float32)
    albedo = base * (0.62 + 0.52 * weave[:, :, None] + 0.14 * (fine[:, :, None] - 0.5))
    height = weave * 0.8 + fine * 0.2
    rough = np.clip(0.86 + (1.0 - weave) * 0.10, 0.76, 0.96)
    save_pbr("bamboo", albedo, height, rough, normal_strength=6.5)


def make_yellow_tile() -> None:
    noise = tileable_fbm(SIZE, 14, 3, 601)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / float(SIZE)
    rows, cols = 10.0, 12.0
    ry = np.floor(yy * rows).astype(np.int32)
    fy = (yy * rows) % 1.0
    fx = (xx * cols + (ry % 2) * 0.5) % 1.0
    scallop = np.sin(fx * np.pi) * 0.55 + (1.0 - fy) * 0.45
    edge = np.clip(np.minimum(fy, 1.0 - fy) * 18.0, 0.0, 1.0) * np.clip(np.minimum(fx, 1.0 - fx) * 18.0, 0.0, 1.0)

    base = np.array([0.78, 0.60, 0.22], dtype=np.float32)
    albedo = base * (0.75 + 0.35 * scallop[:, :, None] + 0.15 * (noise[:, :, None] - 0.5)) * (0.65 + 0.35 * edge[:, :, None])
    height = scallop * 0.75 + edge * 0.25
    rough = np.clip(0.48 + (1.0 - scallop) * 0.25, 0.36, 0.78)  # glazed ceramic tile sheen
    save_pbr("yellow_tile", albedo, height, rough, normal_strength=5.5)


def make_palm_frond() -> None:
    """Alpha-cutout realistic Cambodian sugar-palm fan frond texture."""
    out = ROOT / "palm_frond"
    out.mkdir(parents=True, exist_ok=True)
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx, cy = SIZE // 2, SIZE - 42
    # Central woody petiole stem.
    draw.polygon([(cx - 10, SIZE), (cx + 10, SIZE), (cx + 6, cy - 25), (cx - 6, cy - 25)], fill=(104, 88, 56, 255))

    # 21 slender radiating notched leaflets forming an authentic Borassus fan palm frond.
    rng = np.random.default_rng(701)
    for i in range(21):
        t = (i / 20.0) * 2.0 - 1.0  # -1..+1
        ang = -np.pi * 0.5 + t * 1.28
        length = (SIZE * 0.80) * (1.0 - 0.26 * (t * t)) * rng.uniform(0.92, 1.04)
        base_r = 18.0
        bx = cx + np.cos(ang) * base_r
        by = cy + np.sin(ang) * base_r
        tx = cx + np.cos(ang) * length
        ty = cy + np.sin(ang) * length
        nx = -np.sin(ang)
        ny = np.cos(ang)
        mid_x = cx + np.cos(ang) * (length * 0.58)
        mid_y = cy + np.sin(ang) * (length * 0.58)
        w_mid = 16.0 * (1.0 - 0.18 * abs(t))
        g_shift = int(rng.integers(-14, 16))
        col = (max(0, 62 + g_shift), max(0, 108 + g_shift), max(0, 40 + g_shift // 2), 255)
        poly = [
            (bx - nx * 5, by - ny * 5),
            (mid_x - nx * w_mid, mid_y - ny * w_mid),
            (tx, ty),
            (mid_x + nx * w_mid, mid_y + ny * w_mid),
            (bx + nx * 5, by + ny * 5),
        ]
        draw.polygon(poly, fill=col)
        # Lighter sunlit central midrib vein along each leaflet.
        draw.line([(bx, by), (tx, ty)], fill=(96, 138, 58, 255), width=2)

    img = img.filter(ImageFilter.SMOOTH)
    img.save(out / "albedo.png")


def make_banana_leaf() -> None:
    """Alpha-cutout broad split tropical banana leaf."""
    out = ROOT / "banana_leaf"
    out.mkdir(parents=True, exist_ok=True)
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = SIZE // 2
    # Main broad paddle silhouette with natural tropical wind-splits.
    pts_l = []
    pts_r = []
    for k in range(32):
        t = k / 31.0
        y = int((1.0 - t) * (SIZE - 24) + 12)
        width = np.sin(t * np.pi) * (SIZE * 0.34) * (0.78 + 0.25 * t)
        if k in (10, 18, 23):
            width *= 0.42  # natural split tear
        pts_l.append((cx - width, y))
        pts_r.append((cx + width, y))
    draw.polygon(pts_l + list(reversed(pts_r)), fill=(72, 122, 44, 255))
    # Parallel lateral leaf veins & bright central midrib.
    for k in range(4, 29):
        t = k / 31.0
        y = int((1.0 - t) * (SIZE - 24) + 12)
        w = int(np.sin(t * np.pi) * (SIZE * 0.30))
        draw.line([(cx, y), (cx - w, y - 18)], fill=(92, 144, 54, 255), width=2)
        draw.line([(cx, y), (cx + w, y - 18)], fill=(92, 144, 54, 255), width=2)
    draw.line([(cx, SIZE), (cx, 18)], fill=(122, 162, 68, 255), width=7)
    img.save(out / "albedo.png")


def make_grass_tuft() -> None:
    """Alpha-cutout realistic dry-season Cambodian grass & weed tuft cluster for canal banks & bunds."""
    out = ROOT / "grass_tuft"
    out.mkdir(parents=True, exist_ok=True)
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = np.random.default_rng(801)
    for _ in range(38):
        bx = int(rng.uniform(SIZE * 0.14, SIZE * 0.86))
        by = SIZE - 4
        h = rng.uniform(SIZE * 0.35, SIZE * 0.86)
        lean = rng.uniform(-SIZE * 0.24, SIZE * 0.24)
        w = rng.uniform(7.0, 15.0)
        tx = bx + lean
        ty = by - h
        mx = bx + lean * 0.45
        my = by - h * 0.55
        # Mix lush olive-green and sun-warmed ochre-green grass blades.
        is_dry = rng.random() < 0.35
        if is_dry:
            col = (int(rng.integers(126, 158)), int(rng.integers(124, 150)), int(rng.integers(58, 82)), 255)
        else:
            col = (int(rng.integers(66, 98)), int(rng.integers(106, 144)), int(rng.integers(38, 62)), 255)
        draw.polygon([(bx - w * 0.5, by), (mx - w * 0.35, my), (tx, ty), (mx + w * 0.35, my), (bx + w * 0.5, by)], fill=col)
    img.save(out / "albedo.png")


def make_cloth_weave() -> None:
    """Neutral light hand-loomed Khmer cotton weave (tinted cleanly by character cloth_material.albedo_color)
    with natural vertical drape folds, subtle dust speckles, and fabric weave normal map."""
    fine = tileable_fbm(SIZE, 44, 3, 901)
    folds = tileable_fbm(SIZE, 6, 3, 902)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / float(SIZE)
    warp = np.sin(xx * 180.0 * np.pi) * 0.5 + 0.5
    weft = np.sin(yy * 180.0 * np.pi) * 0.5 + 0.5
    weave = warp * 0.5 + weft * 0.5
    # Vertical draped pleats + bottom hem dust gradient (dusty lower hem matches concept_rith.png).
    pleats = np.sin(xx * 14.0 * np.pi + folds * 1.6) * 0.5 + 0.5
    hem_dust = np.clip((yy - 0.65) * 2.5, 0.0, 1.0) * fine * 0.35
    # Keep high brightness near 1.0 so multiplying by albedo_color preserves exact Character Design hues!
    val = np.clip(0.84 + 0.16 * pleats + 0.08 * (weave - 0.5) + 0.06 * (fine - 0.5), 0.68, 1.0)
    albedo = np.stack([val, val * (1.0 - hem_dust * 0.05), val * (1.0 - hem_dust * 0.12)], axis=-1)
    albedo = albedo * (1.0 - hem_dust[:, :, None]) + np.array([0.86, 0.80, 0.68], dtype=np.float32) * hem_dust[:, :, None]
    height = pleats * 0.65 + weave * 0.25 + fine * 0.10
    rough = np.clip(0.84 + (1.0 - weave) * 0.12, 0.74, 0.96)
    save_pbr("cloth_weave", albedo, height, rough, normal_strength=4.8)


def make_virendra_silk() -> None:
    """Neutral-bright silk brocade with sparse Angkor gold diamond motifs for Lord Virendra's household."""
    fine = tileable_fbm(SIZE, 24, 3, 911)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / float(SIZE)
    pleats = np.sin(xx * 14.0 * np.pi) * 0.5 + 0.5
    # Sparse gold diamond pattern (senior rank below king's dense pattern, per Zhou Daguan).
    gx = (xx * 8.0) % 1.0 - 0.5
    gy = (yy * 8.0) % 1.0 - 0.5
    diamond = (np.abs(gx) + np.abs(gy)) < 0.11
    border = (yy > 0.86) & (yy < 0.95) & (((np.floor(xx * 32.0).astype(np.int32)) % 2) == 0)
    gold_mask = (diamond | border).astype(np.float32)

    base = np.array([0.48, 0.12, 0.15], dtype=np.float32) * (0.80 + 0.34 * pleats[:, :, None] + 0.08 * (fine[:, :, None] - 0.5))
    gold = np.array([0.85, 0.68, 0.24], dtype=np.float32)
    albedo = base * (1.0 - gold_mask[:, :, None]) + gold * gold_mask[:, :, None]
    height = pleats * 0.65 + gold_mask * 0.25 + fine * 0.10
    rough = np.clip(0.58 - gold_mask * 0.26, 0.28, 0.72)
    save_pbr("virendra_silk", albedo, height, rough, normal_strength=4.5)


def make_skin_tone() -> None:
    """Warm realistic dark-brown Khmer skin texture with subtle organic pore/sun-tan variation."""
    macro = tileable_fbm(SIZE, 6, 4, 921)
    pores = tileable_fbm(SIZE, 48, 3, 922)
    base = np.array([0.52, 0.35, 0.23], dtype=np.float32)
    warm = np.array([0.60, 0.41, 0.27], dtype=np.float32)
    albedo = base * (1.0 - macro[:, :, None] * 0.45) + warm * (macro[:, :, None] * 0.45)
    albedo += (pores[:, :, None] - 0.5) * 0.04
    height = macro * 0.5 + pores * 0.5
    rough = np.clip(0.56 + (pores - 0.5) * 0.12, 0.46, 0.72)
    save_pbr("skin_tone", albedo, height, rough, normal_strength=1.4)


def make_character_face(name: str, stubble: bool = False, aged: bool = False, female: bool = False) -> None:
    """Painted realistic Khmer head wrap texture (front face centered at U=0.5, hair in back/top)
    so heads read as real human faces rather than blank spheres."""
    out = ROOT / name
    out.mkdir(parents=True, exist_ok=True)
    img = Image.new("RGB", (SIZE, SIZE), (138, 93, 61))
    draw = ImageDraw.Draw(img)

    # Subtle skin shading gradient (warmer cheeks/forehead, softer jaw shadow).
    arr = np.asarray(img, dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / float(SIZE)
    grain = tileable_fbm(SIZE, 24, 3, 930 + (1 if stubble else 0))
    arr *= (0.94 + 0.12 * grain[:, :, None])
    # Hair cap across top and back of head (U near 0 or 1, and V < 0.30).
    hair_col = np.array([0.76, 0.74, 0.71], dtype=np.float32) if aged else np.array([0.10, 0.09, 0.08], dtype=np.float32)
    front_dist = np.abs(xx - 0.5)
    hair_mask = ((yy < 0.28) | ((front_dist > 0.24) & (yy < 0.72))).astype(np.float32)
    # Soften hairline slightly.
    arr = arr * (1.0 - hair_mask[:, :, None]) + hair_col * hair_mask[:, :, None]
    img = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)

    cx = SIZE // 2
    brow_col = (150, 146, 140) if aged else (26, 20, 16)
    eye_y = int(SIZE * 0.47)
    # Eyebrows.
    draw.line([(cx - 46, eye_y - 16), (cx - 14, eye_y - 18)], fill=brow_col, width=5 if not female else 3)
    draw.line([(cx + 14, eye_y - 18), (cx + 46, eye_y - 16)], fill=brow_col, width=5 if not female else 3)
    # Eyes (almond sclera + dark brown irises + soft eyelid line).
    for sx in (-1, 1):
        ex = cx + sx * 29
        draw.ellipse([(ex - 13, eye_y - 6), (ex + 13, eye_y + 6)], fill=(218, 208, 194))
        draw.ellipse([(ex - 6, eye_y - 5), (ex + 6, eye_y + 5)], fill=(28, 20, 15))
        draw.arc([(ex - 14, eye_y - 8), (ex + 14, eye_y + 6)], 190, 350, fill=(38, 26, 19), width=3)
    # Nose bridge highlight & nostrils shadow.
    draw.line([(cx, eye_y + 2), (cx, eye_y + 34)], fill=(156, 108, 72), width=6)
    draw.ellipse([(cx - 10, eye_y + 31), (cx - 3, eye_y + 37)], fill=(86, 54, 34))
    draw.ellipse([(cx + 3, eye_y + 31), (cx + 10, eye_y + 37)], fill=(86, 54, 34))
    # Lips.
    lip_y = eye_y + 56
    lip_col = (124, 68, 54) if female else (108, 66, 48)
    draw.line([(cx - 19, lip_y), (cx + 19, lip_y)], fill=(72, 42, 30), width=3)
    draw.ellipse([(cx - 17, lip_y - 6), (cx + 17, lip_y + 8)], outline=lip_col, width=3)
    if stubble:
        # Light realistic jaw/chin stubble matching concept_rith.png.
        rng = np.random.default_rng(944)
        for _ in range(280):
            sx = int(rng.normal(cx, 26))
            sy = int(rng.uniform(lip_y + 8, lip_y + 44))
            if abs(sx - cx) < 42:
                draw.point((sx, sy), fill=(54, 38, 28))
        draw.line([(cx - 17, lip_y - 10), (cx + 17, lip_y - 10)], fill=(54, 38, 28), width=3)

    img = img.filter(ImageFilter.SMOOTH)
    img.save(out / "albedo.png")


def main() -> None:
    make_ground_earth()
    make_paddy_cracked()
    make_canal_bed()
    make_stone_masonry("sandstone", [0.64, 0.57, 0.45], [0.28, 0.24, 0.19], rows=6, cols=4, seed=401, pitted=False)
    make_stone_masonry("laterite", [0.50, 0.35, 0.25], [0.22, 0.15, 0.11], rows=6, cols=4, seed=405, pitted=True)
    make_thatch("thatch", [0.72, 0.59, 0.36], seed=501)
    make_thatch("thatch_dark", [0.58, 0.47, 0.29], seed=507)
    make_timber("timber", [0.44, 0.31, 0.19], seed=511)
    make_timber("timber_dark", [0.30, 0.21, 0.13], seed=515)
    make_bamboo_weave()
    make_yellow_tile()
    make_palm_frond()
    make_banana_leaf()
    make_grass_tuft()
    make_cloth_weave()
    make_virendra_silk()
    make_skin_tone()
    make_character_face("face_rith", stubble=True)
    make_character_face("face_ta_som", aged=True)
    make_character_face("face_male")
    make_character_face("face_female", female=True)
    print(f"Generated 21 realistic PBR texture sets in {ROOT}")


if __name__ == "__main__":
    main()
