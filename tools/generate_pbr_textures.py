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


def tileable_fbm(size: int, base_freq: int | tuple[int, int], octaves: int, seed: int) -> np.ndarray:
    """Periodic (perfectly tileable) multi-octave value noise in [0, 1].
    base_freq may be (down, across) for grain that runs one way."""
    fy0, fx0 = (base_freq, base_freq) if isinstance(base_freq, int) else base_freq
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        down, across = fy0 * (2 ** o), fx0 * (2 ** o)
        grid = rng.random((down, across), dtype=np.float32)
        ys = np.linspace(0, down, size, endpoint=False)
        xs = np.linspace(0, across, size, endpoint=False)
        y0 = np.floor(ys).astype(np.int32) % down
        x0 = np.floor(xs).astype(np.int32) % across
        y1 = (y0 + 1) % down
        x1 = (x0 + 1) % across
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
    ny = dy  # image rows run down, +Y in the map points up
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / length) * 0.5 + 0.5, (ny / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def assert_tileable(name: str, image: np.ndarray) -> None:
    """The step across each wrapped edge must be no bigger than the biggest step inside the image."""
    for axis in (0, 1):
        inside = np.abs(np.diff(image, axis=axis)).mean(axis=1 - axis).max()
        wrap = np.abs(np.take(image, 0, axis) - np.take(image, -1, axis)).mean()
        assert wrap <= inside * 1.1 + 1e-3, f"{name}: seam on axis {axis} ({wrap:.4f} > {inside:.4f})"


def save_pbr(name: str, albedo: np.ndarray, height: np.ndarray, rough: np.ndarray, normal_strength: float = 4.0, tiles: bool = True) -> None:
    assert albedo.shape[0] <= 1024, f"{name}: larger than 1K"
    if tiles:
        assert_tileable(name, albedo.mean(axis=-1))
        assert_tileable(name, height)
    out = ROOT / name
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), "RGB").save(out / "albedo.png")
    Image.fromarray(height_to_normal(height, normal_strength), "RGB").save(out / "normal.png")
    Image.fromarray(np.clip(rough * 255.0, 0, 255).astype(np.uint8), "L").save(out / "roughness.png")


def voronoi_cracks(size: int, points: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    """Tileable Voronoi distance-to-edge map for realistic dry cracked mud polygons."""
    rng = np.random.default_rng(seed)
    # Each new point is the best of 12 tries, the one farthest from the others: no slivers, plates of like size.
    pts = rng.random((1, 2))
    while len(pts) < points:
        tries = rng.random((12, 2))
        gap = np.abs(tries[:, None] - pts[None])
        gap = np.minimum(gap, 1.0 - gap)
        pts = np.vstack([pts, tries[np.argmax((gap ** 2).sum(-1).min(1))]])
    pts = pts.astype(np.float32)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)
    # Real cracks wander: bend the grid with tileable noise.
    xx = (xx + (tileable_fbm(size, 8, 4, seed + 11) - 0.5) * 0.045) % 1.0
    yy = (yy + (tileable_fbm(size, 8, 4, seed + 12) - 0.5) * 0.045) % 1.0
    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)
    cell_id = np.zeros((size, size), dtype=np.float32)
    n1 = np.zeros((size, size), dtype=np.int32)
    n2 = np.zeros((size, size), dtype=np.int32)
    for idx, (px, py) in enumerate(pts):
        dx = np.abs(xx - px)
        dx = np.minimum(dx, 1.0 - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, 1.0 - dy)
        dist = np.sqrt(dx * dx + dy * dy)
        better1 = dist < d1
        better2 = ~better1 & (dist < d2)
        n2 = np.where(better1, n1, np.where(better2, idx, n2))
        n1 = np.where(better1, idx, n1)
        d2 = np.where(better1, d1, np.minimum(d2, dist))
        d1 = np.where(better1, dist, d1)
        cell_id = np.where(better1, (idx % 17) / 17.0, cell_id)
    # True distance to the border between the two nearest points. d2 - d1 alone smears wide wedges near corners.
    apart = np.abs(pts[n1] - pts[n2])
    apart = np.sqrt((np.minimum(apart, 1.0 - apart) ** 2).sum(-1))
    edge = np.clip((d2 * d2 - d1 * d1) / (2.0 * apart + 1e-6) * 52.0, 0.0, 1.0)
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


def lerp(a, b, t: np.ndarray) -> np.ndarray:
    """Blend two colours (or images) by a mask."""
    return np.asarray(a, dtype=np.float32) * (1.0 - t[:, :, None]) + np.asarray(b, dtype=np.float32) * t[:, :, None]


def masonry(rows: int, cols: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    """Dry-laid blocks: distance to the nearest joint (in block heights) and a random tone per block.
    Widths vary and every course starts somewhere else, so no regular brick bond shows."""
    rng = np.random.default_rng(seed)
    wander = (tileable_fbm(SIZE, 10, 3, seed + 1) - 0.5) * 0.05
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
    row = np.floor(yy * rows).astype(np.int32)
    fy = yy * rows - row
    joint = np.minimum(fy, 1.0 - fy) + wander
    tone = np.zeros((SIZE, SIZE), dtype=np.float32)
    for r in range(rows):
        starts = np.sort((np.arange(cols) + rng.uniform(-0.2, 0.2, cols) + rng.random()) / cols % 1.0)
        x = xx[0]
        gap = np.abs(x[:, None] - starts[None])
        side = np.minimum(gap, 1.0 - gap).min(axis=1) * rows
        block = np.searchsorted(starts, x, side="right") % cols
        here = row[:, 0] == r
        joint[here] = np.minimum(joint[here], side[None] + wander[here])
        tone[here] = rng.random(cols)[block][None]
    return np.clip(joint, 0.0, 1.0), tone


def make_sandstone(name: str = "sandstone", joints: bool = True) -> None:
    """Grey to yellowish-brown sandstone, the stone of nearly every Angkor monument (Uchida et al.),
    in tight dry joints. Block size and stain strength are uncertain."""
    joint, tone = masonry(6, 4, 401)
    if not joints:  # the face of one block, for loose stones
        joint, tone = np.ones_like(joint), np.full_like(tone, 0.5)
    seam = np.clip(joint * 26.0, 0.0, 1.0)
    grain = tileable_fbm(SIZE, 64, 3, 402)
    broad = tileable_fbm(SIZE, 4, 4, 403)
    beds = tileable_fbm(SIZE, (40, 3), 3, 404)  # faint sedimentary bedding
    drip = np.clip((tileable_fbm(SIZE, (2, 14), 3, 405) - 0.54) * 3.0, 0.0, 1.0)  # rain stains run down
    albedo = lerp([0.56, 0.53, 0.46], [0.68, 0.59, 0.44], np.clip(broad * 0.6 + tone * 0.4, 0.0, 1.0))
    albedo *= (0.84 + 0.12 * tone + 0.14 * beds + 0.16 * grain)[:, :, None]
    albedo = lerp(albedo, [0.33, 0.31, 0.27], drip * 0.38)
    albedo = lerp([0.24, 0.21, 0.17], albedo, seam)
    height = np.clip(joint * 12.0, 0.0, 1.0) * 0.62 + tone * 0.06 + beds * 0.12 + grain * 0.10 + broad * 0.10
    save_pbr(name, albedo, height, np.clip(0.93 - 0.10 * tone - 0.06 * drip + 0.05 * grain, 0.72, 0.98), normal_strength=5.0)


def make_laterite(name: str = "laterite", joints: bool = True) -> None:
    """Laterite, laid beside and under the sandstone at Angkor: red-brown, coarse and full of holes.
    The amount of black staining is uncertain."""
    joint, tone = masonry(6, 4, 411)
    if not joints:
        joint, tone = np.ones_like(joint), np.full_like(tone, 0.5)
    seam = np.clip(joint * 16.0, 0.0, 1.0)
    nodules = tileable_fbm(SIZE, 30, 3, 412)
    broad = tileable_fbm(SIZE, 5, 4, 413)
    holes = np.clip((tileable_fbm(SIZE, 44, 2, 414) - 0.65) * 7.0, 0.0, 1.0)
    albedo = lerp([0.42, 0.28, 0.20], [0.58, 0.41, 0.28], np.clip(nodules * 1.5 - 0.35 + (tone - 0.5) * 0.35, 0.0, 1.0))
    albedo *= (0.80 + 0.30 * broad)[:, :, None]
    albedo = lerp(albedo, [0.19, 0.12, 0.09], holes * 0.80)
    albedo = lerp([0.19, 0.13, 0.10], albedo, seam)
    height = np.clip(joint * 9.0, 0.0, 1.0) * 0.55 + nodules * 0.30 - holes * 0.28 + 0.28
    save_pbr(name, albedo, height, np.clip(0.90 + 0.08 * nodules, 0.80, 0.98), normal_strength=6.0)


def make_thatch(name: str, base_rgb: list[float], seed: int) -> None:
    """Overlapping courses of leaf thatch with ragged ends. Zhou Daguan (1296-97) gives commoners thatched
    houses; which leaf or grass was used in 1177 is uncertain."""
    straw = tileable_fbm(SIZE, (5, 72), 3, seed)
    clumps = tileable_fbm(SIZE, (4, 14), 3, seed + 1)
    broad = tileable_fbm(SIZE, 3, 3, seed + 2)
    ragged = np.zeros((SIZE, SIZE), dtype=np.float32)  # each course has its own ends; one octave down keeps them unfolded
    for i, across in enumerate((7, 38, 90)):
        ragged += tileable_fbm(SIZE, (7, across), 1, seed + 3 + i) * (0.22, 0.20, 0.16)[i]
    yy = np.linspace(0, 7.0, SIZE, endpoint=False)[:, None]
    course = (yy + ragged) % 1.0  # 0 just under the course above, 1 at the ragged lower ends
    shade = np.clip(course * 5.0, 0.0, 1.0)
    base = np.array(base_rgb, dtype=np.float32)
    albedo = lerp(base * np.array([0.80, 0.83, 0.90]), base * 1.08, np.clip(broad * 0.5 + clumps * 0.5, 0.0, 1.0))  # greyer where weathered
    albedo *= ((0.52 + 0.72 * straw) * (0.50 + 0.50 * shade) * (0.90 + 0.14 * course))[:, :, None]
    height = straw * 0.40 + course * 0.45 + clumps * 0.15
    save_pbr(name, albedo, height, np.clip(0.91 + (straw - 0.5) * 0.10, 0.82, 0.98), normal_strength=5.5)


def make_timber(name: str, base_rgb: list[float], seed: int) -> None:
    """Weathered planks: silvered on the raised grain, dark in the splits. Timber houses of 1177 do not
    survive, so plank width and finish are uncertain."""
    rng = np.random.default_rng(seed)
    grain = tileable_fbm(SIZE, (56, 3), 3, seed)
    figure = tileable_fbm(SIZE, (18, 2), 3, seed + 1)
    split = np.clip((tileable_fbm(SIZE, (64, 4), 2, seed + 2) - 0.68) * 7.0, 0.0, 1.0)
    planks = 6
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
    row = np.floor(yy * planks).astype(np.int32)
    fy = yy * planks - row
    tone = rng.permutation(np.linspace(0.90, 1.10, planks))[row]
    butt = np.abs(xx - rng.random(planks)[row])
    joint = np.minimum(np.minimum(fy, 1.0 - fy), np.minimum(butt, 1.0 - butt) * planks)
    seam = np.clip(joint * 30.0, 0.0, 1.0)
    base = np.array(base_rgb, dtype=np.float32)
    silver = base.mean() * np.array([1.30, 1.22, 1.10], dtype=np.float32)
    albedo = lerp(base, silver, np.clip(figure * 1.5 - 0.30, 0.0, 1.0) * 0.75)
    albedo *= (tone * (0.66 + 0.62 * grain) * (1.0 - 0.55 * split) * (0.35 + 0.65 * seam))[:, :, None]
    height = np.clip(joint * 14.0, 0.0, 1.0) * 0.55 + grain * 0.35 - split * 0.25 + 0.25
    save_pbr(name, albedo, height, np.clip(0.82 + 0.14 * (1.0 - grain), 0.72, 0.96), normal_strength=4.5)


def make_packed_earth() -> None:
    """Trodden road and yard earth: smoother and paler than ground_earth, with grit and hairline cracks.
    Colour follows the dry laterite soil of Angkor and is uncertain."""
    broad = tileable_fbm(SIZE, 4, 4, 1001)
    fine = tileable_fbm(SIZE, 32, 4, 1002)
    grit = np.clip((tileable_fbm(SIZE, 88, 2, 1003) - 0.70) * 6.0, 0.0, 1.0)
    edge, _ = voronoi_cracks(SIZE, 22, 1004)
    crack = (1.0 - np.clip(edge * 4.0, 0.0, 1.0)) * np.clip(broad * 3.0 - 1.35, 0.0, 1.0)  # only in places
    albedo = lerp([0.55, 0.45, 0.31], [0.67, 0.57, 0.41], broad) * (0.88 + 0.24 * fine)[:, :, None]
    albedo = lerp(albedo, [0.50, 0.38, 0.28], grit * 0.55)
    albedo = lerp(albedo, [0.38, 0.30, 0.21], crack * 0.45)
    height = 0.35 + broad * 0.25 + fine * 0.18 + grit * 0.20 - crack * 0.18
    save_pbr("packed_earth", albedo, height, np.clip(0.88 + 0.10 * fine, 0.80, 0.98), normal_strength=4.0)


def make_ash() -> None:
    """Pale wood ash with flecks of char. Near-white on purpose: the ground shader tints it with the act's
    colour. Wholly uncertain: nothing records how the burnt city looked."""
    drift = tileable_fbm(SIZE, 5, 4, 1011)
    powder = tileable_fbm(SIZE, 56, 3, 1012)
    burnt = np.clip((tileable_fbm(SIZE, 6, 5, 1014) - 0.50) * 3.0, 0.0, 1.0)
    flecks = np.clip((tileable_fbm(SIZE, 80, 2, 1013) - 0.74 + burnt * 0.10) * 7.0, 0.0, 1.0)  # char gathers where it burnt
    albedo = lerp([0.80, 0.80, 0.80], [1.0, 0.99, 0.97], drift) * (0.90 + 0.14 * powder)[:, :, None]
    albedo = lerp(albedo, [0.36, 0.35, 0.35], np.maximum(flecks * 0.8, burnt * 0.40))
    height = drift * 0.50 + powder * 0.20 + flecks * 0.30
    save_pbr("ash", albedo, height, np.clip(0.94 + 0.05 * powder, 0.90, 0.99), normal_strength=2.6)


def make_moss() -> None:
    """Moss and algae for damp stone and canal edges. Growth on Angkor stone is well recorded today; how
    much there was on temples new in 1177 is uncertain."""
    cushions = tileable_fbm(SIZE, 18, 3, 1021)
    broad = tileable_fbm(SIZE, 5, 4, 1022)
    fuzz = tileable_fbm(SIZE, 72, 3, 1023)
    dome = np.clip((cushions - 0.28) * 2.2, 0.0, 1.0)
    albedo = lerp([0.17, 0.19, 0.11], [0.41, 0.42, 0.23], np.clip(dome * 0.55 + (fuzz - 0.5) * 0.9 + 0.22, 0.0, 1.0))
    albedo = lerp(albedo, [0.42, 0.36, 0.20], np.clip((broad - 0.55) * 3.0, 0.0, 1.0) * 0.55)  # dry patches
    height = dome * 0.55 + fuzz * 0.30 + broad * 0.15
    save_pbr("moss", albedo, height, np.clip(0.90 + 0.08 * fuzz, 0.85, 0.99), normal_strength=5.0)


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


class Relief:
    """A low-relief panel built up as a height field from drawn shapes. Coordinates run 0..1, y down."""
    PX = SIZE * 2  # drawn at twice the size, then halved

    def __init__(self, seed: int) -> None:
        self.h = np.full((self.PX, self.PX), 0.18, dtype=np.float32)
        self.rng = np.random.default_rng(seed)

    def _stamp(self, draw_shape, level: float) -> None:
        img = Image.new("L", (self.PX, self.PX), 0)
        draw_shape(ImageDraw.Draw(img))
        mask = np.asarray(img, dtype=np.float32) / 255.0
        soft = np.asarray(img.filter(ImageFilter.GaussianBlur(self.PX * 0.008)), dtype=np.float32) / 255.0
        body = level * (0.45 + 0.55 * np.clip(soft * 2.0 - 1.0, 0.0, 1.0))  # rounded towards its outline
        self.h = np.where(mask > 0.5, body, self.h)

    def _px(self, points) -> list[tuple[float, float]]:
        return [(x * self.PX, y * self.PX) for x, y in points]

    def line(self, points, width: float, level: float = 0.7) -> None:
        pts, r = self._px(points), width * self.PX * 0.5
        def shape(d):
            d.line(pts, fill=255, width=max(1, int(r * 2)), joint="curve")
            for x, y in pts:
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        self._stamp(shape, level)

    def oval(self, x: float, y: float, rx: float, ry: float, level: float = 0.7) -> None:
        P = self.PX
        self._stamp(lambda d: d.ellipse([(x - rx) * P, (y - ry) * P, (x + rx) * P, (y + ry) * P], fill=255), level)

    def poly(self, points, level: float = 0.7) -> None:
        self._stamp(lambda d: d.polygon(self._px(points), fill=255), level)

    def figure(self, x: float, foot: float, tall: float, face: int, front, back, crown: int = 0, stride: float = 0.10,
               bend: float = 0.0, skirt: bool = False, level: float = 0.75) -> None:
        """A person: `face` 1 looks right, -1 left; `front` and `back` are hand positions in body heights from the
        shoulder; `crown` is the number of spires; `bend` opens the knees as dancers do."""
        t = tall
        hip, neck = foot - t * 0.48, foot - t * 0.82
        for side, dark in ((-1, 0.86), (1, 1.0)):
            knee = (x + side * t * (stride * 0.6 + bend) + face * t * 0.03, foot - t * 0.25)
            ankle = (x + side * t * (stride + bend * 0.35), foot - t * 0.02)
            self.line([(x, hip), knee, ankle], t * 0.075, level * dark)
            self.line([ankle, (ankle[0] + face * t * 0.06, foot - t * 0.01)], t * 0.045, level * dark)
        sx, sy = x + face * t * 0.01, neck + t * 0.05
        for hand, dark in ((back, 0.86), (front, 1.0)):
            hx, hy = sx + face * hand[0] * t, sy + hand[1] * t
            ex, ey = (sx + hx) / 2 + face * t * 0.03, (sy + hy) / 2 + t * 0.06
            self.line([(sx, sy), (ex, ey), (hx, hy)], t * 0.052, level * dark)
        self.poly([(x - t * 0.10, neck + t * 0.03), (x + t * 0.10, neck + t * 0.03), (x + t * 0.065, hip), (x - t * 0.065, hip)], level)
        low = hip + t * (0.40 if skirt else 0.17)
        self.poly([(x - t * 0.075, hip - t * 0.02), (x + t * 0.075, hip - t * 0.02), (x + t * (0.12 + bend * 0.6), low), (x - t * (0.12 + bend * 0.6), low)], level * 1.06)
        self.line([(x - t * 0.07, hip), (x + t * 0.07, hip)], t * 0.03, level * 1.2)  # belt
        self.oval(x + face * t * 0.012, neck - t * 0.075, t * 0.058, t * 0.072, level * 1.05)
        if crown == 0:  # hair knot
            self.oval(x - face * t * 0.03, neck - t * 0.155, t * 0.032, t * 0.03, level)
        for i in range(crown):
            cx = x + (i - (crown - 1) / 2) * t * 0.055
            up = t * (0.17 if i == crown // 2 else 0.12)
            self.poly([(cx - t * 0.03, neck - t * 0.12), (cx + t * 0.03, neck - t * 0.12), (cx, neck - t * 0.12 - up)], level * 1.1)

    def parasol(self, x: float, top: float, bottom: float, r: float, level: float = 0.55) -> None:
        self.line([(x, top), (x, bottom)], 0.008, level)
        self.poly([(x - r, top + r * 0.55), (x + r, top + r * 0.55), (x + r * 0.55, top), (x - r * 0.55, top)], level * 1.1)

    def ground(self, y: float, level: float = 0.5) -> None:
        self.line([(0.04, y), (0.96, y)], 0.014, level)

    def save(self, name: str, rough_from: float = 1.0) -> None:
        for lo, hi in ((0.0, 0.035), (0.965, 1.0)):  # plain raised border
            self.poly([(0, lo), (1, lo), (1, hi), (0, hi)], 0.8)
            self.poly([(lo, 0), (hi, 0), (hi, 1), (lo, 1)], 0.8)
        for i in range(16):  # a row of lotus petals along the foot
            x = 0.035 + (i + 0.5) * 0.93 / 16
            self.poly([(x - 0.026, 0.965), (x - 0.022, 0.935), (x, 0.905), (x + 0.022, 0.935), (x + 0.026, 0.965)], 0.62)
        half = np.asarray(Image.fromarray(self.h).resize((SIZE, SIZE), Image.BOX), dtype=np.float32)
        around = np.asarray(Image.fromarray((half * 255).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)), dtype=np.float32) / 255.0
        cavity = np.clip(0.5 + (half - around) * 2.6, 0.0, 1.0)
        grain = tileable_fbm(SIZE, 64, 3, 1200)
        stain = tileable_fbm(SIZE, (3, 9), 3, 1201)
        shade = (0.50 + 0.50 * cavity) * (0.86 + 0.14 * half) * (0.90 + 0.10 * grain) * (0.86 + 0.16 * stain)
        # Near-white: the game tints it with the stone's colour.
        albedo = np.stack([shade * 1.06, shade * 1.03, shade * 0.98], axis=-1)
        save_pbr(name, albedo, half + grain * 0.012, np.clip(0.92 - 0.10 * half, 0.78, 0.96), normal_strength=11.0, tiles=False)


def make_reliefs() -> None:
    """Kosal's panel, three plates per theme and the uncarved stone. Subjects follow the reliefs of Angkor Wat
    where one is known (docs/art/props.md); no plate copies a real panel and none carries an inscription."""
    # GLORY 1, the king on his elephant: south gallery, the procession of Suryavarman II.
    r = Relief(1)
    for x, top in ((0.24, 0.10), (0.42, 0.06), (0.62, 0.06), (0.80, 0.11)):
        r.parasol(x, top, 0.62, 0.085)
    r.ground(0.885)
    r.oval(0.47, 0.60, 0.25, 0.145, 0.66)
    for x, dark in ((0.32, 0.55), (0.60, 0.55), (0.27, 0.66), (0.66, 0.66)):
        r.line([(x, 0.64), (x + 0.01, 0.86)], 0.085, dark)
    r.oval(0.735, 0.525, 0.105, 0.11, 0.78)
    r.line([(0.80, 0.55), (0.855, 0.66), (0.85, 0.77), (0.89, 0.81)], 0.052, 0.80)
    r.line([(0.79, 0.61), (0.87, 0.645), (0.91, 0.62)], 0.020, 0.95)
    r.oval(0.665, 0.53, 0.055, 0.085, 0.90)
    r.line([(0.225, 0.56), (0.185, 0.70)], 0.018, 0.6)
    r.poly([(0.34, 0.47), (0.60, 0.47), (0.63, 0.61), (0.31, 0.61)], 0.80)
    r.figure(0.46, 0.60, 0.44, 1, (0.26, -0.06), (0.16, 0.20), crown=1, stride=0.12, level=0.95)
    r.line([(0.565, 0.17), (0.60, 0.33)], 0.016, 0.9)
    for x in (0.10, 0.18, 0.93):
        r.figure(x, 0.875, 0.27, 1, (0.18, -0.02), (0.10, 0.18), level=0.6)
    r.save("relief_king")

    # GLORY 2, the marching army: the same gallery.
    r = Relief(2)
    for row, (foot, tall, level) in enumerate(((0.47, 0.36, 0.52), (0.885, 0.42, 0.74))):
        r.ground(foot, 0.45)
        for i in range(6):
            x = 0.12 + i * 0.152 + row * 0.02
            r.line([(x + 0.07, foot - tall * 1.08), (x + 0.02, foot - tall * 0.20)], 0.011, level * 0.8)
            r.poly([(x + 0.058, foot - tall * 1.06), (x + 0.085, foot - tall * 1.06), (x + 0.074, foot - tall * 1.17)], level)
            r.figure(x, foot, tall, 1, (0.17, 0.02), (0.12, 0.16), crown=i % 3 == 0, stride=0.13, level=level)
            r.oval(x + 0.035, foot - tall * 0.60, 0.040, 0.062, level * 1.15)
            r.oval(x + 0.035, foot - tall * 0.60, 0.014, 0.022, level * 1.35)
    r.save("relief_army")

    # GLORY 3, gods and demons churning the Ocean of Milk: east gallery.
    r = Relief(3)
    for i in range(7):
        x = 0.13 + i * 0.124
        r.figure(x, 0.235, 0.17, 1 if i % 2 else -1, (0.24, -0.20), (0.20, -0.16), crown=1, bend=0.10, level=0.5)
    for y in (0.80, 0.835, 0.87):
        r.line([(0.04 + k * 0.023, y + 0.006 * np.sin(k * 1.3 + y * 40)) for k in range(41)], 0.008, 0.36)
    for x, y in ((0.16, 0.82), (0.34, 0.85), (0.68, 0.82), (0.85, 0.855)):
        r.oval(x, y, 0.034, 0.013, 0.55)
        r.poly([(x - 0.03, y), (x - 0.052, y - 0.014), (x - 0.052, y + 0.014)], 0.55)
    r.poly([(0.445, 0.30), (0.555, 0.30), (0.58, 0.80), (0.42, 0.80)], 0.42)
    for i in range(4):
        r.figure(0.10 + i * 0.092, 0.775, 0.36, 1, (0.20, 0.06), (0.17, 0.10), crown=1, stride=0.12, level=0.72)
        r.figure(0.90 - i * 0.092, 0.775, 0.36, -1, (0.20, 0.06), (0.17, 0.10), crown=0, stride=0.12, level=0.72)
    r.line([(0.045, 0.50), (0.20, 0.545), (0.42, 0.555), (0.58, 0.555), (0.80, 0.545), (0.955, 0.50)], 0.030, 0.98)
    r.figure(0.50, 0.755, 0.46, 1, (0.25, -0.12), (-0.27, -0.12), crown=1, bend=0.05, level=0.98)
    r.save("relief_gods")

    # PEOPLE 1, moving and dressing stone. No Angkor Wat relief of this is known to us: invented.
    r = Relief(4)
    r.ground(0.42, 0.42)
    r.poly([(0.60, 0.17), (0.93, 0.17), (0.93, 0.41), (0.60, 0.41)], 0.50)
    r.line([(0.60, 0.29), (0.93, 0.29)], 0.006, 0.25)
    r.figure(0.50, 0.41, 0.31, 1, (0.26, 0.02), (0.18, -0.14), level=0.70)
    r.line([(0.565, 0.175), (0.61, 0.205)], 0.013, 0.9)
    for x in (0.13, 0.30):
        r.line([(x - 0.085, 0.158), (x + 0.085, 0.158)], 0.012, 0.8)
        for sx in (-0.08, 0.08):
            r.line([(x + sx, 0.16), (x + sx, 0.26)], 0.006, 0.6)
            r.oval(x + sx, 0.285, 0.032, 0.026, 0.7)
        r.figure(x, 0.41, 0.31, 1, (0.10, -0.06), (0.05, -0.05), stride=0.12, level=0.68)
    r.ground(0.885, 0.45)
    r.poly([(0.60, 0.60), (0.92, 0.60), (0.92, 0.80), (0.60, 0.80)], 0.82)
    r.line([(0.56, 0.825), (0.955, 0.825)], 0.026, 0.72)
    for x in (0.63, 0.73, 0.83, 0.92):
        r.oval(x, 0.862, 0.020, 0.020, 0.66)
    for i in range(4):
        r.figure(0.12 + i * 0.125, 0.88, 0.38, -1, (-0.17, 0.08), (-0.20, 0.12), stride=0.17, level=0.74)
    r.line([(0.06, 0.655), (0.60, 0.705)], 0.013, 0.98)
    r.save("relief_workers")

    # PEOPLE 2, boatmen: after the boats, fish and birds of the south-west corner pavilion.
    r = Relief(5)
    for x, y in ((0.16, 0.15), (0.30, 0.10), (0.83, 0.13)):
        r.line([(x - 0.045, y - 0.022), (x, y), (x + 0.045, y - 0.022)], 0.012, 0.5)
    for i in range(6):
        x = 0.19 + i * 0.112
        r.figure(x, 0.585, 0.33, 1, (0.20, 0.12), (0.15, 0.06), stride=0.05, level=0.66)
    hull = [(0.05, 0.43), (0.10, 0.50), (0.20, 0.545), (0.80, 0.545), (0.89, 0.49), (0.95, 0.40), (0.93, 0.52), (0.84, 0.625), (0.17, 0.625), (0.07, 0.54)]
    r.poly(hull, 0.88)
    r.line([(0.17, 0.575), (0.83, 0.575)], 0.009, 1.0)
    for i in range(6):
        x = 0.255 + i * 0.112
        r.line([(x, 0.37), (x - 0.06, 0.70)], 0.012, 0.98)
        r.oval(x - 0.066, 0.715, 0.017, 0.036, 0.98)
    for y in (0.69, 0.735, 0.78, 0.825, 0.87):
        r.line([(0.04 + k * 0.023, y + 0.007 * np.sin(k * 1.1 + y * 50)) for k in range(41)], 0.007, 0.34)
    for x, y, f in ((0.14, 0.80, 1), (0.36, 0.84, -1), (0.55, 0.79, 1), (0.76, 0.85, 1), (0.88, 0.77, -1)):
        r.oval(x, y, 0.046, 0.019, 0.62)
        r.poly([(x - f * 0.04, y), (x - f * 0.07, y - 0.02), (x - f * 0.07, y + 0.02)], 0.62)
    r.save("relief_boatmen")

    # PEOPLE 3, dancers: the apsaras and devatas carved all over Angkor Wat.
    r = Relief(6)
    for x in (0.18, 0.50, 0.82):
        r.poly([(x - 0.145, 0.885), (x - 0.145, 0.30), (x - 0.08, 0.17), (x, 0.09), (x + 0.08, 0.17), (x + 0.145, 0.30), (x + 0.145, 0.885)], 0.30)
    r.ground(0.885)
    for x, face in ((0.18, 1), (0.82, -1), (0.50, 1)):
        tall = 0.60 if x == 0.50 else 0.54
        for k in range(5):
            r.oval(x + (k - 2) * 0.045, 0.872, 0.026, 0.020, 0.58)
        r.figure(x, 0.855, tall, face, (0.20, -0.18), (-0.21, 0.10), crown=3, bend=0.10, stride=0.05, skirt=False, level=0.86)
        r.line([(x - face * 0.05, 0.855 - tall * 0.44), (x - face * 0.10, 0.855 - tall * 0.24), (x - face * 0.085, 0.855 - tall * 0.12)], 0.014, 0.7)
    r.save("relief_dancers")

    # The uncarved stone: chisel tracks and the squares of a guiding grid.
    r = Relief(7)
    for _ in range(8):
        marks = []
        for _ in range(170):
            x, y, slant, run = r.rng.random(), r.rng.random(), r.rng.normal(0.9, 0.15), r.rng.uniform(0.012, 0.03)
            marks.append(r._px([(x, y), (x + np.cos(slant) * run, y + np.sin(slant) * run)]))
        r._stamp(lambda d, marks=marks: [d.line(m, fill=255, width=7) for m in marks], r.rng.uniform(0.24, 0.40))
    for k in range(1, 6):
        r.line([(k / 6, 0.04), (k / 6, 0.90)], 0.004, 0.12)
        r.line([(0.04, k / 6), (0.96, k / 6)], 0.004, 0.12)
    r.save("relief_rough")


def make_bark_pale() -> None:
    """Pale, folded bark of the great root trees (spong and fig), as at Ta Prohm; grooves run along the root (V)."""
    folds = tileable_fbm(SIZE, (2, 12), 4, 1401)
    fine = tileable_fbm(SIZE, (6, 48), 3, 1402)
    blotch = tileable_fbm(SIZE, 5, 4, 1403)
    groove = np.clip((0.44 - folds) * 6.0, 0.0, 1.0)
    albedo = lerp([0.36, 0.33, 0.27], [0.52, 0.48, 0.41], np.clip(blotch * 0.6 + fine * 0.4, 0.0, 1.0))
    albedo = lerp(albedo, [0.17, 0.15, 0.12], groove * 0.80)
    albedo = lerp(albedo, [0.27, 0.31, 0.17], np.clip((blotch - 0.57) * 4.0, 0.0, 1.0) * 0.55)  # moss film
    save_pbr("bark_pale", albedo, folds * 0.7 + fine * 0.3, np.clip(0.86 + 0.10 * fine, 0.80, 0.97), normal_strength=6.0)


def make_krama(name: str, dye: list[float]) -> None:
    """The checked krama scarf: small two-colour checks in handwoven cotton. Dye is never Virendra's crimson."""
    cells = 12
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE * cells
    across, down = (xx % 1.0 < 0.5).astype(np.float32), (yy % 1.0 < 0.5).astype(np.float32)
    thread = 0.5 + 0.25 * np.sin(xx * np.pi * 16) + 0.25 * np.sin(yy * np.pi * 16)
    wear = tileable_fbm(SIZE, 6, 4, 1301)
    albedo = lerp([0.70, 0.64, 0.52], dye, 0.12 + (across + down) * 0.40)
    albedo *= (0.84 + 0.12 * thread + 0.10 * wear)[:, :, None]
    save_pbr(name, albedo, thread * 0.7 + wear * 0.3, np.full((SIZE, SIZE), 0.92, dtype=np.float32), normal_strength=2.0)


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
    save_pbr("cloth_weave", albedo, height, rough, normal_strength=4.8, tiles=False)  # one garment, hem at the bottom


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
    make_packed_earth()
    make_ash()
    make_moss()
    make_reliefs()
    make_bark_pale()
    make_krama("krama_red", [0.46, 0.21, 0.15])
    make_krama("krama_indigo", [0.19, 0.23, 0.33])
    make_sandstone()
    make_laterite()
    make_sandstone("sandstone_block", joints=False)
    make_laterite("laterite_block", joints=False)
    make_thatch("thatch", [0.72, 0.59, 0.36], seed=501)
    make_thatch("thatch_dark", [0.58, 0.47, 0.29], seed=507)
    make_timber("timber", [0.47, 0.34, 0.22], seed=511)
    make_timber("timber_dark", [0.33, 0.24, 0.16], seed=515)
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
    print(f"Generated 36 realistic PBR texture sets in {ROOT}")


if __name__ == "__main__":
    main()
