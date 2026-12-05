from pathlib import Path
from datetime import datetime
from contextlib import closing
import sqlite3

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "data" / "boutique.sqlite3"
CATALOGUE = ROOT / "catalogue"

PRODUCTS = [
    ("T-shirt blanc premium", "Haut", "M", "Zara", 129, "tshirt.jpg"),
    ("T-shirt noir oversize", "Haut", "L", "H&M", 149, "tshirt.jpg"),
    ("T-shirt beige casual", "Haut", "S", "Mango", 119, "tshirt.jpg"),
    ("Polo classique marine", "Haut", "L", "Lacoste", 249, "tshirt.jpg"),
    ("T-shirt streetwear", "Haut", "XL", "Bershka", 179, "tshirt.jpg"),
    ("Polo coton premium", "Haut", "M", "Ralph Lauren", 299, "tshirt.jpg"),

    ("Chemise blanche en lin", "Chemise", "M", "Massimo Dutti", 249, "tshirt.jpg"),
    ("Chemise bleue classique", "Chemise", "L", "Zara", 199, "tshirt.jpg"),
    ("Chemise rayee", "Chemise", "S", "Mango", 179, "tshirt.jpg"),
    ("Chemise casual oversize", "Chemise", "XL", "H&M", 219, "tshirt.jpg"),

    ("Jean bleu vintage", "Pantalon", "M", "Levi's", 299, "jean.jpg"),
    ("Jean coupe droite", "Pantalon", "L", "Zara", 249, "jean.jpg"),
    ("Jean slim noir", "Pantalon", "M", "Bershka", 229, "jean.jpg"),
    ("Pantalon cargo", "Pantalon", "XL", "Pull&Bear", 279, "jean.jpg"),
    ("Pantalon casual", "Pantalon", "S", "Mango", 199, "jean.jpg"),

    ("Veste vintage", "Veste", "L", "Zara", 349, "veste.jpg"),
    ("Veste denim", "Veste", "M", "Levi's", 399, "veste.jpg"),
    ("Blazer classique", "Veste", "S", "Mango", 329, "veste.jpg"),
    ("Manteau oversize", "Veste", "XL", "H&M", 499, "veste.jpg"),
    ("Trench intemporel", "Veste", "L", "Massimo Dutti", 549, "veste.jpg"),

    ("Robe elegante", "Robe", "S", "Zara", 299, "robe.jpg"),
    ("Robe longue", "Robe", "M", "Mango", 349, "robe.jpg"),
    ("Robe casual", "Robe", "L", "H&M", 199, "robe.jpg"),
    ("Robe vintage", "Robe", "M", "Stradivarius", 259, "robe.jpg"),

    ("Pull en laine", "Pull", "M", "Massimo Dutti", 299, "pull.jpg"),
    ("Sweat oversize", "Pull", "XL", "Bershka", 249, "pull.jpg"),
    ("Pull casual", "Pull", "L", "Zara", 199, "pull.jpg"),
    ("Sweat streetwear", "Pull", "2XL", "Adidas", 329, "pull.jpg"),

    ("Short casual", "Short", "M", "Pull&Bear", 149, "short.jpg"),
    ("Short ete", "Short", "L", "H&M", 129, "short.jpg"),
]

def main():
    if not DATABASE.is_file():
        raise SystemExit("Base SQLite introuvable. Lancez server/app.py.")

    for item in PRODUCTS:
        image_path = CATALOGUE / item[-1]
        if not image_path.is_file():
            raise SystemExit(f"Image introuvable : {image_path}")

    stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    backup = DATABASE.with_name(f"boutique_backup_{stamp}.sqlite3")

    with closing(sqlite3.connect(DATABASE, timeout=10)) as db:
        with closing(sqlite3.connect(backup)) as destination:
            db.backup(destination)

        inserted = 0
        skipped = 0

        with db:
            for title, category, size, brand, price, filename in PRODUCTS:
                exists = db.execute(
                    """
                    SELECT id FROM products
                    WHERE title = ? AND brand = ? AND size = ?
                    """,
                    (title, brand, size),
                ).fetchone()

                if exists:
                    skipped += 1
                    continue

                image = (CATALOGUE / filename).read_bytes()

                db.execute(
                    """
                    INSERT INTO products
                    (title, category, size, brand,
                     price_cents, content_type, image)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        title, category, size, brand,
                        price * 100, "image/jpeg", image,
                    ),
                )

                inserted += 1
                print(f"[OK] {title} - {price} DH")

        total = db.execute(
            "SELECT COUNT(*) FROM products"
        ).fetchone()[0]

    print("\n" + "=" * 45)
    print("CATALOGUE MIS A JOUR")
    print(f"Articles ajoutes : {inserted}")
    print(f"Doublons ignores : {skipped}")
    print(f"Total des articles : {total}")
    print(f"Sauvegarde : {backup.name}")
    print("=" * 45)

if __name__ == "__main__":
    main()
