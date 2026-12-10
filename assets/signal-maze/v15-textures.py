import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "v15")
SEED = 20261209
GRID = 8
FRAME = 128
SUPER = 4
RING_SIZE = 256


def rotation(axis, angle):
    axis = np.asarray(axis, dtype=np.float64)
    axis = axis / np.linalg.norm(axis)
    x, y, z = axis
    c, s = np.cos(angle), np.sin(angle)
    t = 1 - c
    return np.array(
        [
            [t * x * x + c, t * x * y - s * z, t * x * z + s * y],
            [t * x * y + s * z, t * y * y + c, t * y * z - s * x],
            [t * x * z - s * y, t * y * z + s * x, t * z * z + c],
        ]
    )


def value_noise(rng, cells, size):
    lattice = rng.random((cells + 1, cells + 1))
    lattice[-1, :] = lattice[0, :]
    lattice[:, -1] = lattice[:, 0]
    coords = np.linspace(0, cells, size, endpoint=False)
    i = np.floor(coords).astype(int)
    f = coords - i
    f = f * f * (3 - 2 * f)
    a = lattice[np.ix_(i, i)]
    b = lattice[np.ix_(i, i + 1)]
    c = lattice[np.ix_(i + 1, i)]
    d = lattice[np.ix_(i + 1, i + 1)]
    fx = f[None, :]
    fy = f[:, None]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def flake_texture(rng, size):
    field = np.zeros((size, size))
    amplitude = 1.0
    total = 0.0
    for cells in (3, 6, 12, 24):
        field += amplitude * value_noise(rng, cells, size)
        total += amplitude
        amplitude *= 0.55
    return field / total


def flake_radius(phi, harmonics):
    radius = np.ones_like(phi)
    for k, amplitude, phase in harmonics:
        radius += amplitude * np.cos(k * phi + phase)
    return radius


def render_flake(rng):
    harmonics = [
        (2, 0.22, rng.uniform(0, 2 * np.pi)),
        (3, 0.16, rng.uniform(0, 2 * np.pi)),
        (5, 0.1, rng.uniform(0, 2 * np.pi)),
        (7, 0.07, rng.uniform(0, 2 * np.pi)),
        (11, 0.04, rng.uniform(0, 2 * np.pi)),
    ]
    reach = 1 + sum(amplitude for _, amplitude, _ in harmonics)
    base_radius = 0.43 / reach
    texture_size = 256
    texture = flake_texture(rng, texture_size)
    holes = flake_texture(rng, texture_size)
    size = FRAME * SUPER
    axis_y, axis_x = np.meshgrid(np.linspace(0.5, -0.5, size), np.linspace(-0.5, 0.5, size), indexing="ij")
    light = np.array([0.35, 0.6, 0.72])
    light /= np.linalg.norm(light)
    view = np.array([0.0, 0.0, 1.0])
    half = light + view
    half /= np.linalg.norm(half)
    tumble_axis = np.array([0.55, 1.0, 0.18])
    frames = []
    count = GRID * GRID
    for index in range(count):
        angle = 2 * np.pi * index / count
        spin = rotation([0, 0, 1], 0.55 * np.sin(angle) + 0.3)
        matrix = spin @ rotation(tumble_axis, angle) @ rotation([1, 0, 0], 0.35 * np.sin(2 * angle))
        normal = matrix @ np.array([0.0, 0.0, 1.0])
        plane = matrix[:2, :2]
        determinant = plane[0, 0] * plane[1, 1] - plane[0, 1] * plane[1, 0]
        if abs(determinant) < 0.02:
            determinant = 0.02 if determinant >= 0 else -0.02
        inverse = np.array([[plane[1, 1], -plane[0, 1]], [-plane[1, 0], plane[0, 0]]]) / determinant
        local_x = inverse[0, 0] * axis_x + inverse[0, 1] * axis_y
        local_y = inverse[1, 0] * axis_x + inverse[1, 1] * axis_y
        distance = np.sqrt(local_x * local_x + local_y * local_y)
        phi = np.arctan2(local_y, local_x)
        edge = base_radius * flake_radius(phi, harmonics)
        inside = distance < edge
        u = ((local_x / 0.9 + 0.5) % 1.0 * texture_size).astype(int) % texture_size
        v = ((local_y / 0.9 + 0.5) % 1.0 * texture_size).astype(int) % texture_size
        grain = texture[v, u]
        hole = holes[v, u]
        rim = np.clip((edge - distance) / (base_radius * 0.35), 0, 1)
        coverage = inside & ~((hole > 0.66) & (rim > 0.25) & (rim < 0.95))
        facing = abs(float(normal @ light))
        glint = abs(float(normal @ half)) ** 36
        shade = 0.3 + 0.55 * facing + 0.9 * glint
        value = np.clip(shade * (0.62 + 0.55 * grain) * (0.7 + 0.3 * rim), 0, 1)
        alpha = coverage.astype(np.float64) * (0.55 + 0.45 * np.clip(rim * 2.2, 0, 1))
        value_small = (value * alpha).reshape(FRAME, SUPER, FRAME, SUPER).sum(axis=(1, 3))
        alpha_small = alpha.reshape(FRAME, SUPER, FRAME, SUPER).mean(axis=(1, 3))
        weight = alpha.reshape(FRAME, SUPER, FRAME, SUPER).sum(axis=(1, 3))
        color = np.where(weight > 1e-6, value_small / np.maximum(weight, 1e-6), shade * 0.8)
        frames.append((np.clip(color, 0, 1), np.clip(alpha_small, 0, 1)))
    return frames


def flake_atlas():
    rng = np.random.default_rng(SEED)
    frames = render_flake(rng)
    size = GRID * FRAME
    atlas = np.zeros((size, size, 4), dtype=np.float64)
    for index, (color, alpha) in enumerate(frames):
        row, column = divmod(index, GRID)
        tile = atlas[row * FRAME : (row + 1) * FRAME, column * FRAME : (column + 1) * FRAME]
        tile[..., 0] = color
        tile[..., 1] = color * 0.97
        tile[..., 2] = color * 0.93
        tile[..., 3] = alpha
    return Image.fromarray((atlas * 255 + 0.5).astype(np.uint8), "RGBA")


def ripple_ring():
    rng = np.random.default_rng(SEED + 1)
    axis = np.linspace(-1, 1, RING_SIZE)
    x, y = np.meshgrid(axis, axis)
    radius = np.sqrt(x * x + y * y)
    phi = np.arctan2(y, x)
    wobble = np.zeros_like(phi)
    breakup = np.zeros_like(phi)
    for k in (2, 3, 5, 8):
        wobble += rng.uniform(0.004, 0.012) * np.cos(k * phi + rng.uniform(0, 2 * np.pi))
        breakup += rng.uniform(0.08, 0.2) * np.cos(k * phi + rng.uniform(0, 2 * np.pi))
    outer = np.exp(-(((radius - 0.74 - wobble) / 0.055) ** 2))
    inner = 0.45 * np.exp(-(((radius - 0.46 + wobble) / 0.045) ** 2))
    alpha = np.clip((outer + inner) * (0.78 + breakup), 0, 1)
    alpha *= np.clip((0.98 - radius) / 0.08, 0, 1)
    image = np.zeros((RING_SIZE, RING_SIZE, 4), dtype=np.float64)
    image[..., :3] = 1
    image[..., 3] = alpha
    return Image.fromarray((image * 255 + 0.5).astype(np.uint8), "RGBA")


def main():
    os.makedirs(OUT, exist_ok=True)
    flake_atlas().save(os.path.join(OUT, "flake-flipbook.png"))
    ripple_ring().save(os.path.join(OUT, "ripple-ring.png"))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
