import sqlite3
from pathlib import Path
from datetime import datetime
from contextlib import closing

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "data" / "boutique.sqlite3"

if not DATABASE.is_file():
    raise SystemExit("Base de donnees introuvable.")

stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
backup = DATABASE.with_name(
    f"boutique_stock_backup_{stamp}.sqlite3"
)

with closing(sqlite3.connect(DATABASE, timeout=10)) as db:
    with closing(sqlite3.connect(backup)) as dest:
        db.backup(dest)

    columns = {
        row[1]
        for row in db.execute("PRAGMA table_info(products)")
    }

    with db:
        if "stock" not in columns:
            db.execute("""
                ALTER TABLE products
                ADD COLUMN stock INTEGER
                NOT NULL DEFAULT 1
                CHECK(stock >= 0)
            """)
            print("[OK] Colonne stock ajoutee.")
        else:
            print("[OK] Colonne stock deja presente.")

    total = db.execute(
        "SELECT COUNT(*) FROM products"
    ).fetchone()[0]

    available = db.execute(
        "SELECT COUNT(*) FROM products WHERE stock > 0"
    ).fetchone()[0]

    integrity = db.execute(
        "PRAGMA integrity_check"
    ).fetchone()[0]

    print(f"Total articles : {total}")
    print(f"Articles disponibles : {available}")
    print(f"Integrite SQLite : {integrity}")
    print(f"Sauvegarde : {backup.name}")
