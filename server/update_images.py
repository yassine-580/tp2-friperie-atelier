import kagglehub
import sqlite3
import csv
import random

from pathlib import Path
from datetime import datetime
from contextlib import closing

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "data" / "boutique.sqlite3"

print("Telechargement des photos...")

dataset = Path(kagglehub.dataset_download(
    "paramaggarwal/fashion-product-images-dataset"
))

styles = next(dataset.rglob("styles.csv"))
images = next(p for p in dataset.rglob("images") if p.is_dir())

with styles.open(encoding="utf-8", newline="") as f:
    rows = list(csv.DictReader(f))

mapping = [
    ("T-shirt blanc premium", "Tshirts", "White"),
    ("T-shirt noir oversize", "Tshirts", "Black"),
    ("T-shirt beige casual", "Tshirts", "Beige"),
    ("Polo classique marine", "Tshirts", "Navy Blue"),
    ("T-shirt streetwear", "Tshirts", None),
    ("Polo coton premium", "Tshirts", None),

    ("Chemise blanche en lin", "Shirts", "White"),
    ("Chemise bleue classique", "Shirts", "Blue"),
    ("Chemise rayee", "Shirts", None),
    ("Chemise casual oversize", "Shirts", None),

    ("Jean bleu vintage", "Jeans", "Blue"),
    ("Jean coupe droite", "Jeans", None),
    ("Jean slim noir", "Jeans", "Black"),
    ("Pantalon cargo", "Trousers", "Olive"),
    ("Pantalon casual", "Trousers", "Beige"),

    ("Veste vintage", "Jackets", None),
    ("Veste denim", "Jackets", "Blue"),
    ("Blazer classique", "Blazers", None),
    ("Manteau oversize", "Jackets", None),
    ("Trench intemporel", "Jackets", "Beige"),

    ("Robe elegante", "Dresses", "Black"),
    ("Robe longue", "Dresses", None),
    ("Robe casual", "Dresses", "Blue"),
    ("Robe vintage", "Dresses", None),

    ("Pull en laine", "Sweaters", None),
    ("Sweat oversize", "Sweatshirts", "Black"),
    ("Pull casual", "Sweaters", "Grey"),
    ("Sweat streetwear", "Sweatshirts", None),

    ("Short casual", "Shorts", "Beige"),
    ("Short ete", "Shorts", "Blue"),
]

random.seed(42)
used = set()
updated = 0

backup = DATABASE.with_name(
    "boutique_photos_backup_" +
    datetime.now().strftime("%Y%m%d_%H%M%S_%f") +
    ".sqlite3"
)

with closing(sqlite3.connect(DATABASE, timeout=10)) as db:
    with closing(sqlite3.connect(backup)) as dest:
        db.backup(dest)

    with db:
        for title, article_type, color in mapping:

            candidates = [
                row for row in rows
                if row.get("articleType") == article_type
                and row.get("id") not in used
                and (images / (str(row.get("id")) + ".jpg")).is_file()
            ]

            preferred = [
                row for row in candidates
                if row.get("baseColour") == color
            ]

            if color and preferred:
                candidates = preferred

            if not candidates:
                print("[IGNORE]", title)
                continue

            chosen = random.choice(candidates)
            image_id = chosen["id"]

            photo = (images / (image_id + ".jpg")).read_bytes()

            result = db.execute(
                """
                UPDATE products
                SET image = ?, content_type = ?
                WHERE title = ?
                """,
                (photo, "image/jpeg", title)
            )

            if result.rowcount:
                used.add(image_id)
                updated += result.rowcount
                print("[OK]", title, "-", image_id)

print("=" * 45)
print("Photos mises a jour :", updated)
print("Photos distinctes :", len(used))
print("Sauvegarde :", backup)
print("=" * 45)


