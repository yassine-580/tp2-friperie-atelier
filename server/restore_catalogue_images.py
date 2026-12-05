from pathlib import Path
from contextlib import closing
import sqlite3
import json

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "data" / "boutique.sqlite3"
PHOTOS = ROOT.parent / "photos_atelier"

def main():
    if not DATABASE.is_file():
        raise SystemExit("Initialisez le backend avant de continuer.")

    manifest = json.loads(
        (PHOTOS / "manifest.json").read_text(encoding="utf-8-sig")
    )

    updated = 0
    missing = 0

    with closing(sqlite3.connect(DATABASE, timeout=10)) as db:
        with db:
            for image_id, title in manifest:
                path = PHOTOS / f"{image_id}.jpg"

                if not path.is_file():
                    print(f"[ABSENT] {path.name}")
                    missing += 1
                    continue

                result = db.execute(
                    """
                    UPDATE products
                    SET image = ?, content_type = ?
                    WHERE title = ?
                    """,
                    (path.read_bytes(), "image/jpeg", title)
                )

                updated += result.rowcount

                if result.rowcount:
                    print(f"[OK] {title}")
                else:
                    print(f"[ABSENT] Produit : {title}")
                    missing += 1

    print(f"Articles mis a jour : {updated}")
    print(f"Ressources manquantes : {missing}")

if __name__ == "__main__":
    main()
