"""Supervised shape classifier for clothing photos on a plain background."""

from functools import lru_cache
from math import hypot
from random import Random
from statistics import median

SIDE = 48
GRID = 10
EXAMPLES = {
    # Vertices describe the visible contour of a garment laid flat, from neck
    # or waist down to the hem. Dimensions retain the garment's aspect ratio.
    "Haut": ((-10, 0), (-18, 3), (-29, 13), (-22, 24), (-16, 19),
             (-15, 43), (15, 43), (16, 19), (22, 24), (29, 13),
             (18, 3), (10, 0), (6, 4), (-6, 4)),
    "Pantalon": ((-14, 0), (14, 0), (13, 28), (10, 63), (3, 63),
                 (0, 30), (-3, 63), (-10, 63), (-13, 28)),
    "Short": ((-19, 0), (19, 0), (21, 27), (4, 29), (0, 18),
              (-4, 29), (-21, 27)),
    "Robe": ((-12, 0), (-6, 0), (-4, 6), (4, 6), (6, 0), (12, 0),
             (12, 11), (9, 20), (22, 62), (-22, 62), (-9, 20), (-12, 11)),
    "Pull": ((-8, 0), (-19, 3), (-30, 42), (-23, 47), (-16, 25),
             (-16, 45), (16, 45), (16, 25), (23, 47), (30, 42),
             (19, 3), (8, 0), (6, 4), (-6, 4)),
    "Veste": ((-8, 0), (8, 0), (12, 6), (20, 10), (26, 29), (34, 57),
              (26, 59), (17, 28), (18, 59), (-18, 59), (-17, 28), (-26, 59),
              (-34, 57), (-26, 29), (-20, 10), (-12, 6)),
}


def inside(x, y, polygon):
    contained = False
    for (ax, ay), (bx, by) in zip(polygon, (*polygon[1:], polygon[0])):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            contained = not contained
    return contained


def features(mask):
    if len(mask) < 55:
        raise ValueError("Vêtement difficile à isoler. Choisissez une photo sur fond uni.")
    xs, ys = zip(*mask)
    left, top = min(xs), min(ys)
    width, height = max(xs) - left + 1, max(ys) - top + 1
    if width < 7 or height < 7:
        raise ValueError("Le vêtement doit occuper une plus grande partie de la photo.")
    bins = [0] * (GRID * GRID)
    for x, y in mask:
        bins[((y - top) * GRID // height) * GRID + (x - left) * GRID // width] += 1
    coverage = GRID * GRID / (width * height)
    aspect = width / height
    return (*[min(1., value * coverage) for value in bins], min(2.5, aspect))


@lru_cache(maxsize=1)
def train():
    random = Random(42)
    samples = []
    for label, contour in EXAMPLES.items():
        for _ in range(16):
            x_scale = random.uniform(.8, 1.2)
            y_scale = random.uniform(.85, 1.15)
            distorted = [
                (x * x_scale + random.uniform(-1.4, 1.4),
                 y * y_scale + random.uniform(-1.4, 1.4))
                for x, y in contour
            ]
            xs, ys = zip(*distorted)
            scale = 40 / max(max(xs) - min(xs), max(ys) - min(ys))
            polygon = [((x - min(xs)) * scale + 3, (y - min(ys)) * scale + 3)
                       for x, y in distorted]
            mask = [(x, y) for y in range(SIDE) for x in range(SIDE) if inside(x, y, polygon)]
            samples.append((features(mask), label))
    return samples


def garment_mask(rgb):
    pixels = list(zip(rgb[::3], rgb[1::3], rgb[2::3]))
    border = [p for i, p in enumerate(pixels)
              if min(i % SIDE, i // SIDE, SIDE - 1 - i % SIDE, SIDE - 1 - i // SIDE) < 2]
    background = [median(channel) for channel in zip(*border)]
    distances = [hypot(*(value - base for value, base in zip(pixel, background)))
                 for pixel in pixels]
    threshold = max(16, median(
        d for i, d in enumerate(distances)
        if i < SIDE or i >= SIDE * (SIDE - 1) or i % SIDE in (0, SIDE - 1)
    ) * 2.2 + 8)
    foreground = {(i % SIDE, i // SIDE) for i, d in enumerate(distances) if d > threshold}

    # Keep the largest connected region to ignore small background details.
    largest = []
    while foreground:
        queue = [foreground.pop()]
        for x, y in queue:
            for point in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if point in foreground:
                    foreground.remove(point)
                    queue.append(point)
        if len(queue) > len(largest):
            largest = queue
    return largest


def predict(sample):
    if len(sample) != SIDE * SIDE * 3:
        raise ValueError("Échantillon d’image invalide.")
    vector = features(garment_mask(sample))

    def distance(training_sample):
        comparison, _ = training_sample
        return sum((a - b) ** 2 for a, b in zip(vector[:-1], comparison[:-1])) + (
            16 * (vector[-1] - comparison[-1]) ** 2
        )

    neighbors = sorted(train(), key=distance)[:5]
    votes = {}
    for example in neighbors:
        label = example[1]
        votes[label] = votes.get(label, 0) + 1 / (1 + distance(example))
    return max(votes, key=votes.get)
