from base64 import b64decode
from contextlib import closing
from datetime import date
from hashlib import pbkdf2_hmac, sha256
from hmac import compare_digest
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlsplit
import argparse
import json
import mimetypes
import os
import secrets
import sqlite3
import time

from classifier import predict

ROOT = Path(__file__).resolve().parent
DATABASE = ROOT / "data" / "boutique.sqlite3"
WEB_ROOT = ROOT.parent / "build" / "web"
MAX_BODY = 5 * 1024 * 1024
DEMO_ACCOUNTS = (
    ("yassine", "Atelier2026!", "client"),
    ("demo", "Demo2026!", "seller"),
)
PRODUCTS = (
    ("T-shirt écru", "Haut", "M", "Atelier", 14900, "tshirt.jpg"),
    ("Jean droit indigo", "Pantalon", "40", "Rive", 28900, "jean.jpg"),
    ("Short olive", "Short", "M", "Rive", 17900, "short.jpg"),
    ("Robe terre cuite", "Robe", "S", "Atelier", 31900, "robe.jpg"),
    ("Pull en maille", "Pull", "L", "Maison Alba", 24900, "pull.jpg"),
    ("Veste moka", "Veste", "L", "Maison Alba", 39900, "veste.jpg"),
)


class ApiError(Exception):
    def __init__(self, status, message):
        self.status = status
        self.message = message


def open_database():
    connection = sqlite3.connect(DATABASE, timeout=10)
    connection.row_factory = sqlite3.Row
    connection.execute("PRAGMA foreign_keys = ON")
    return connection


def password_hash(password, salt):
    return pbkdf2_hmac("sha256", password.encode(), salt, 310_000)


def session_key(token):
    return sha256(token.encode()).hexdigest()


def setup(demo=False):
    DATABASE.parent.mkdir(parents=True, exist_ok=True)
    with closing(open_database()) as db, db:
        db.executescript("""
            PRAGMA journal_mode = WAL;
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY,
                login TEXT NOT NULL UNIQUE COLLATE NOCASE,
                salt BLOB NOT NULL,
                password_hash BLOB NOT NULL,
                role TEXT NOT NULL DEFAULT 'client' CHECK(role IN ('client', 'seller')),
                birthday TEXT NOT NULL DEFAULT '',
                address TEXT NOT NULL DEFAULT '',
                postal_code TEXT NOT NULL DEFAULT '',
                city TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE IF NOT EXISTS products (
                id INTEGER PRIMARY KEY,
                title TEXT NOT NULL,
                category TEXT NOT NULL,
                size TEXT NOT NULL,
                brand TEXT NOT NULL,
                price_cents INTEGER NOT NULL CHECK(price_cents > 0),
                content_type TEXT NOT NULL,
                image BLOB NOT NULL
            );
            CREATE TABLE IF NOT EXISTS cart (
                user_id INTEGER NOT NULL REFERENCES users(id),
                product_id INTEGER NOT NULL REFERENCES products(id),
                selected_size TEXT NOT NULL DEFAULT '',
                PRIMARY KEY (user_id, product_id)
            );
            CREATE TABLE IF NOT EXISTS sessions (
                token TEXT PRIMARY KEY,
                user_id INTEGER NOT NULL REFERENCES users(id),
                expires_at INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS favorites (
                user_id INTEGER NOT NULL REFERENCES users(id),
                product_id INTEGER NOT NULL REFERENCES products(id),
                PRIMARY KEY (user_id, product_id)
            );
        """)
        db.execute("DELETE FROM sessions WHERE length(token) != 64")
        if "stock" not in {c["name"] for c in db.execute("PRAGMA table_info(products)")}:
            db.execute("ALTER TABLE products ADD COLUMN stock INTEGER NOT NULL DEFAULT 1 CHECK(stock >= 0)")
        db.execute("""CREATE TABLE IF NOT EXISTS orders (
            id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id),
            created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
            payment TEXT NOT NULL, total_cents INTEGER NOT NULL)""")
        db.execute("""CREATE TABLE IF NOT EXISTS order_items (
            order_id INTEGER NOT NULL REFERENCES orders(id), product_id INTEGER NOT NULL REFERENCES products(id),
            title TEXT NOT NULL, size TEXT NOT NULL, price_cents INTEGER NOT NULL,
            PRIMARY KEY(order_id, product_id))""")
        if "status" not in {c["name"] for c in db.execute("PRAGMA table_info(orders)")}:
            db.execute("ALTER TABLE orders ADD COLUMN status TEXT NOT NULL DEFAULT 'confirmed' CHECK(status IN ('confirmed','preparing','shipped','delivered','cancelled'))")
        cart_columns = {
            column["name"]
            for column in db.execute("PRAGMA table_info(cart)")
        }
        if "selected_size" not in cart_columns:
            db.execute(
                "ALTER TABLE cart ADD COLUMN selected_size TEXT NOT NULL DEFAULT ''"
            )
        db.execute("UPDATE cart SET selected_size = (SELECT size FROM products WHERE id = cart.product_id)")
        user_columns = {
            column["name"] for column in db.execute("PRAGMA table_info(users)")
        }
        if "role" not in user_columns:
            db.execute(
                "ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'client' "
                "CHECK(role IN ('client', 'seller'))"
            )
        for login, password, role in (DEMO_ACCOUNTS if demo else ()):
            if not db.execute("SELECT 1 FROM users WHERE login = ?", (login,)).fetchone():
                salt = secrets.token_bytes(16)
                db.execute(
                    "INSERT INTO users (login, salt, password_hash, role) "
                    "VALUES (?, ?, ?, ?)",
                    (login, salt, password_hash(password, salt), role),
                )
        if not db.execute("SELECT 1 FROM products LIMIT 1").fetchone():
            for title, category, size, brand, price, filename in PRODUCTS:
                image = (ROOT / "catalogue" / filename).read_bytes()
                db.execute(
                    """INSERT INTO products
                       (title, category, size, brand, price_cents, content_type, image)
                       VALUES (?, ?, ?, ?, ?, 'image/jpeg', ?)""",
                    (title, category, size, brand, price, image),
                )


def field(data, key, limit, required=False):
    value = data.get(key, "")
    if not isinstance(value, str):
        raise ApiError(400, f"Champ incorrect : {key}.")
    if key != "password":
        value = value.strip()
    if len(value) > limit or (required and not value):
        raise ApiError(400, f"Champ incorrect : {key}.")
    return value


def product(row, selected_size=None):
    size = selected_size or row["size"]
    return {
        "id": row["id"],
        "title": row["title"],
        "category": row["category"],
        "size": size,
        "brand": row["brand"],
        "priceCents": row["price_cents"],
        "stock": row["stock"],
        "imageUrl": f"/api/images/{row['id']}",
    }


def profile(db, user_id):
    row = db.execute(
        "SELECT login, role, birthday, address, postal_code, city "
        "FROM users WHERE id = ?",
        (user_id,),
    ).fetchone()
    return {
        "login": row["login"],
        "role": row["role"],
        "birthday": row["birthday"],
        "address": row["address"],
        "postalCode": row["postal_code"],
        "city": row["city"],
    }


def image_bytes(data, key):
    try:
        encoded = data[key]
        if not isinstance(encoded, str):
            raise ValueError()
        return b64decode(encoded, validate=True)
    except (KeyError, ValueError):
        raise ApiError(400, "Image invalide.") from None


def category_for(data):
    try:
        return predict(image_bytes(data, "sample"))
    except ValueError as error:
        raise ApiError(400, str(error)) from error


PRODUCT_COLUMNS = "p.id, p.title, p.category, p.size, p.brand, p.price_cents, p.stock"


class Handler(BaseHTTPRequestHandler):
    def cors_headers(self):
        origin = self.headers.get("Origin", "")
        parsed = urlsplit(origin)
        if parsed.scheme == "http" and parsed.hostname in ("localhost", "127.0.0.1"):
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Vary", "Origin")

    def reply(self, status, body=b"", content_type="application/json; charset=utf-8"):
        self.send_response(status)
        self.cors_headers()
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def json_reply(self, status, data):
        self.reply(status, json.dumps(data, ensure_ascii=False).encode())

    def do_OPTIONS(self):
        self.send_response(HTTPStatus.NO_CONTENT)
        self.cors_headers()
        self.send_header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        self.end_headers()

    def json_body(self):
        try:
            length = int(self.headers.get("Content-Length", 0))
            if length < 0 or length > MAX_BODY:
                raise ApiError(413, "Le fichier est trop volumineux.")
            body = json.loads(self.rfile.read(length))
            if not isinstance(body, dict):
                raise ValueError()
            return body
        except ValueError:
            raise ApiError(400, "Données invalides.") from None

    def require_user(self, db):
        authorization = self.headers.get("Authorization", "")
        if not authorization.startswith("Bearer ") or not authorization[7:] or len(authorization) > 256:
            raise ApiError(401, "Connectez-vous pour continuer.")
        token = session_key(authorization[7:])
        session = db.execute(
            """SELECT s.user_id, u.role FROM sessions s
               JOIN users u ON u.id = s.user_id
               WHERE s.token = ? AND s.expires_at > ?""",
            (token, int(time.time())),
        ).fetchone()
        if session is None:
            raise ApiError(401, "Connectez-vous pour continuer.")
        return session["user_id"], token, session["role"]

    def dispatch(self):
        try:
            path = unquote(urlsplit(self.path).path)
            if not path.startswith("/api/") and self.command == "GET":
                self.static(path)
                return
            with closing(open_database()) as db, db:
                status, result = self.api(db, path, self.command)
            if isinstance(result, tuple):
                self.reply(status, *result)
            else:
                self.json_reply(status, result)
        except ApiError as error:
            self.json_reply(error.status, {"error": error.message})
        except (BrokenPipeError, ConnectionResetError):
            return
        except Exception as error:
            self.log_error("Erreur interne : %s", error)
            self.json_reply(500, {"error": "Le serveur n’a pas pu terminer l’opération."})

    do_GET = do_POST = do_PUT = do_DELETE = dispatch

    def static(self, path):
        target = (WEB_ROOT / (path.lstrip("/") or "index.html")).resolve()
        if not target.is_relative_to(WEB_ROOT.resolve()) or not target.is_file():
            raise ApiError(404, "Page introuvable. Compilez Flutter Web depuis la racine du projet.")
        self.reply(200, target.read_bytes(), mimetypes.guess_type(target)[0] or "application/octet-stream")

    def api(self, db, path, method):
        if path == "/api/health" and method == "GET":
            return 200, {"status": "ok"}

        if path == "/api/register" and method == "POST":
            data = self.json_body()
            login = field(data, "login", 100, required=True)
            password = field(data, "password", 128, required=True)
            if not 3 <= len(login) <= 100 or not all(c.isalnum() or c in "_.-" for c in login):
                raise ApiError(400, "Identifiant invalide (3 caractères minimum).")
            if len(password) < 8:
                raise ApiError(400, "Utilisez au moins huit caractères pour le mot de passe.")
            salt = secrets.token_bytes(16)
            try:
                db.execute(
                    "INSERT INTO users (login, salt, password_hash, role) VALUES (?, ?, ?, 'client')",
                    (login, salt, password_hash(password, salt)),
                )
            except sqlite3.IntegrityError:
                raise ApiError(409, "Cet identifiant est déjà utilisé.") from None
            return 201, {"registered": True}

        if path == "/api/login" and method == "POST":
            data = self.json_body()
            login = field(data, "login", 100, required=True)
            password = field(data, "password", 128, required=True)
            user = db.execute("SELECT * FROM users WHERE login = ?", (login,)).fetchone()
            salt = user["salt"] if user else bytes(16)
            calculated = password_hash(password, salt)
            if not user or not compare_digest(calculated, user["password_hash"]):
                raise ApiError(401, "Login ou mot de passe incorrect.")
            token = secrets.token_urlsafe(32)
            now = int(time.time())
            db.execute("DELETE FROM sessions WHERE expires_at <= ?", (now,))
            db.execute("INSERT INTO sessions VALUES (?, ?, ?)", (session_key(token), user["id"], now + 86400))
            return 200, {
                "token": token,
                "role": user["role"],
                "profile": profile(db, user["id"]),
            }

        if path.startswith("/api/images/") and method == "GET":
            row = db.execute(
                "SELECT image, content_type FROM products WHERE id = ?", (path.rsplit("/", 1)[1],)
            ).fetchone()
            if row is None:
                raise ApiError(404, "Image introuvable.")
            return 200, (row["image"], row["content_type"])

        user_id, token, role = self.require_user(db)

        if path == "/api/logout" and method == "POST":
            db.execute("DELETE FROM sessions WHERE token = ?", (token,))
            return 200, {}

        if path == "/api/products" and method == "GET":
            rows = db.execute(f"SELECT {PRODUCT_COLUMNS} FROM products p ORDER BY p.id")
            return 200, {"items": [product(row) for row in rows]}

        if path == "/api/favorites" and method == "GET":
            if role != "client":
                raise ApiError(403, "Les favoris sont réservés aux clients.")
            rows = db.execute(
                f"""SELECT {PRODUCT_COLUMNS} FROM products p
                    JOIN favorites f ON f.product_id = p.id
                    WHERE f.user_id = ? ORDER BY p.id""",
                (user_id,),
            )
            return 200, {"items": [product(row) for row in rows]}

        if path.startswith("/api/favorites/") and method in ("PUT", "DELETE"):
            if role != "client":
                raise ApiError(403, "Les favoris sont réservés aux clients.")
            key = path.removeprefix("/api/favorites/")
            if not db.execute("SELECT 1 FROM products WHERE id = ?", (key,)).fetchone():
                raise ApiError(404, "Vêtement introuvable.")
            if method == "PUT":
                db.execute("INSERT OR IGNORE INTO favorites VALUES (?, ?)", (user_id, key))
            else:
                db.execute("DELETE FROM favorites WHERE user_id = ? AND product_id = ?", (user_id, key))
            return 200, {}

        if path == "/api/cart" and method == "GET":
            if role != "client":
                raise ApiError(403, "Le panier est réservé aux clients.")
            rows = db.execute(
                f"""SELECT {PRODUCT_COLUMNS}, c.selected_size FROM products p JOIN cart c ON c.product_id = p.id
                    WHERE c.user_id = ? ORDER BY p.id""",
                (user_id,),
            )
            items = [
                product(row)
                for row in rows
            ]
            return 200, {"items": items, "totalCents": sum(item["priceCents"] for item in items)}

        if path.startswith("/api/cart/") and method in ("PUT", "DELETE"):
            if role != "client":
                raise ApiError(403, "Le panier est réservé aux clients.")
            parts = path.removeprefix("/api/cart/").split("/")
            key = parts[0]
            item = db.execute("SELECT size, stock FROM products WHERE id = ?", (key,)).fetchone()
            if item is None:
                raise ApiError(404, "Vêtement introuvable.")
            if method == "PUT":
                selected_size = unquote(parts[1]) if len(parts) > 1 else ""
                if item["stock"] <= 0:
                    raise ApiError(409, "Article épuisé.")
                if selected_size != item["size"]:
                    raise ApiError(400, "Choisissez une taille valide.")
                db.execute(
                    "DELETE FROM cart WHERE user_id = ? AND product_id = ?",
                    (user_id, key),
                )
                db.execute(
                    "INSERT INTO cart (user_id, product_id, selected_size) VALUES (?, ?, ?)",
                    (user_id, key, selected_size),
                )
            else:
                db.execute("DELETE FROM cart WHERE user_id = ? AND product_id = ?", (user_id, key))
            return 200, {}

        if path.startswith("/api/seller/products/") and method == "PUT":
            if role != "seller":
                raise ApiError(403, "Accès réservé aux vendeurs.")
            key = path.removeprefix("/api/seller/products/")
            data = self.json_body()
            title = field(data, "title", 100, required=True)
            brand = field(data, "brand", 80, required=True)
            size = field(data, "size", 30, required=True)
            price = data.get("priceCents")
            stock = data.get("stock")
            expected = data.get("expectedStock")
            if type(price) is not int or not 1 <= price <= 99999900:
                raise ApiError(400, "Prix invalide.")
            if type(stock) is not int or not 0 <= stock <= 9999 or type(expected) is not int:
                raise ApiError(400, "Stock invalide.")
            db.execute("BEGIN IMMEDIATE")
            old = db.execute("SELECT stock FROM products WHERE id=?", (key,)).fetchone()
            if old is None:
                raise ApiError(404, "Article introuvable.")
            if old["stock"] != expected:
                raise ApiError(409, "Le stock a changé. Fermez puis actualisez la liste.")
            db.execute("UPDATE products SET title=?, brand=?, size=?, price_cents=?, stock=? WHERE id=?", (title, brand, size, price, stock, key))
            db.execute("UPDATE cart SET selected_size=? WHERE product_id=?", (size, key))
            return 200, {}

        if path == "/api/seller/orders" and method == "GET":
            if role != "seller":
                raise ApiError(403, "Accès réservé aux vendeurs.")
            rows = db.execute("SELECT o.*, u.login FROM orders o JOIN users u ON u.id=o.user_id ORDER BY o.id DESC").fetchall()
            return 200, {"items": [dict(r) | {"items": [dict(i) for i in db.execute("SELECT title,size,price_cents FROM order_items WHERE order_id=?", (r["id"],))]} for r in rows]}

        if path.startswith("/api/seller/orders/") and method == "PUT":
            if role != "seller":
                raise ApiError(403, "Accès réservé aux vendeurs.")
            key = path.removeprefix("/api/seller/orders/")
            status = self.json_body().get("status")
            transitions = {"confirmed": ("preparing", "cancelled"), "preparing": ("shipped", "cancelled"), "shipped": ("delivered",), "delivered": (), "cancelled": ()}
            db.execute("BEGIN IMMEDIATE")
            old = db.execute("SELECT status FROM orders WHERE id=?", (key,)).fetchone()
            if old is None:
                raise ApiError(404, "Commande introuvable.")
            if status == old["status"]:
                return 200, {"status": status}
            if status not in transitions[old["status"]]:
                raise ApiError(409, "Transition de statut interdite.")
            if status == "cancelled":
                db.execute("UPDATE products SET stock=stock+1 WHERE id IN (SELECT product_id FROM order_items WHERE order_id=?)", (key,))
            db.execute("UPDATE orders SET status=? WHERE id=?", (status, key))
            return 200, {"status": status}

        if (path == "/api/seller/dashboard" or path.startswith("/api/seller/dashboard/")) and method == "GET":
            if role != "seller":
                raise ApiError(403, "Accès réservé aux vendeurs.")
            period = path.rsplit("/", 1)[-1]
            period = "7" if period == "dashboard" else period
            if period not in ("7", "30", "365"):
                raise ApiError(400, "Période invalide.")
            days = int(period)
            offset = f"-{days - 1} days"
            condition = "date(o.created_at) BETWEEN date('now', ?) AND date('now')"
            valid = condition + " AND o.status != 'cancelled'"
            totals = db.execute(f"SELECT COUNT(*) AS orders, COALESCE(SUM(o.total_cents),0) AS revenue FROM orders o WHERE {valid}", (offset,)).fetchone()
            sold = db.execute(f"SELECT COUNT(*) FROM order_items i JOIN orders o ON o.id=i.order_id WHERE {valid}", (offset,)).fetchone()[0]
            daily = [dict(r) for r in db.execute(f"SELECT date(o.created_at) AS label, SUM(o.total_cents) AS value FROM orders o WHERE {valid} GROUP BY date(o.created_at) ORDER BY label", (offset,))]
            from datetime import timedelta
            today = date.fromisoformat(db.execute("SELECT date('now')").fetchone()[0])
            values = {r['label']: r['value'] for r in daily}
            if days == 365:
                monthly = {}
                for i in range(days):
                    key = (today - timedelta(days=days-1-i)).isoformat()
                    monthly[key[:7]] = monthly.get(key[:7], 0) + values.get(key, 0)
                daily = [{"label": k, "value": v} for k, v in monthly.items()]
            else:
                daily = [{"label": k, "value": values.get(k, 0)} for k in ((today-timedelta(days=days-1-i)).isoformat() for i in range(days))]
            return 200, {
                "period": days, "orders": totals["orders"], "revenue": totals["revenue"],
                "average": round(totals["revenue"] / totals["orders"]) if totals["orders"] else 0,
                "clients": db.execute("SELECT COUNT(*) FROM users WHERE role='client'").fetchone()[0],
                "available": db.execute("SELECT COUNT(*) FROM products WHERE stock>0").fetchone()[0],
                "stock": db.execute("SELECT COALESCE(SUM(stock),0) FROM products").fetchone()[0],
                "sold": sold, "daily": daily,
                "categories": [dict(r) for r in db.execute(f"SELECT p.category AS label, COUNT(*) AS value FROM order_items i JOIN products p ON p.id=i.product_id JOIN orders o ON o.id=i.order_id WHERE {valid} GROUP BY p.category ORDER BY value DESC", (offset,))],
                "statuses": [dict(r) for r in db.execute(f"SELECT o.status AS label, COUNT(*) AS value FROM orders o WHERE {condition} GROUP BY o.status", (offset,))],
                "top": [dict(r) for r in db.execute(f"SELECT i.title AS label, COUNT(*) AS value FROM order_items i JOIN orders o ON o.id=i.order_id WHERE {valid} GROUP BY i.product_id, i.title ORDER BY value DESC, label LIMIT 10", (offset,))],
                "recent": [dict(r) for r in db.execute(f"SELECT o.id, o.created_at, o.total_cents, o.status, u.login FROM orders o JOIN users u ON u.id=o.user_id WHERE {condition} ORDER BY o.id DESC LIMIT 10", (offset,))],
            }

        if path == "/api/orders" and method in ("GET", "POST"):
            if role != "client":
                raise ApiError(403, "Commandes réservées aux clients.")
            if method == "GET":
                orders = []
                for row in db.execute("SELECT * FROM orders WHERE user_id = ? ORDER BY id DESC", (user_id,)):
                    orders.append({"id": row["id"], "createdAt": row["created_at"],
                        "status": row["status"], "payment": row["payment"], "totalCents": row["total_cents"],
                        "items": [dict(i) for i in db.execute("SELECT title, size, price_cents FROM order_items WHERE order_id = ?", (row["id"],))]})
                return 200, {"items": orders}
            payment = self.json_body().get("payment")
            if payment not in ("card", "delivery"):
                raise ApiError(400, "Mode de paiement invalide.")
            db.execute("BEGIN IMMEDIATE")
            rows = db.execute("SELECT p.* FROM products p JOIN cart c ON c.product_id=p.id WHERE c.user_id=?", (user_id,)).fetchall()
            if not rows:
                raise ApiError(400, "Panier vide.")
            if any(row["stock"] <= 0 for row in rows):
                raise ApiError(409, "Un article du panier est épuisé.")
            total = sum(row["price_cents"] for row in rows)
            order_id = db.execute("INSERT INTO orders(user_id,payment,total_cents) VALUES (?,?,?)", (user_id,payment,total)).lastrowid
            for row in rows:
                changed = db.execute("UPDATE products SET stock=stock-1 WHERE id=? AND stock>0", (row["id"],))
                if changed.rowcount != 1:
                    raise ApiError(409, "Article épuisé.")
                db.execute("INSERT INTO order_items VALUES (?,?,?,?,?)", (order_id,row["id"],row["title"],row["size"],row["price_cents"]))
            db.execute("DELETE FROM cart WHERE user_id=?", (user_id,))
            return 201, {"id": order_id, "totalCents": total}

        if path == "/api/profile" and method == "GET":
            return 200, profile(db, user_id)

        if path == "/api/profile" and method == "PUT":
            data = self.json_body()
            birthday = field(data, "birthday", 10)
            if birthday:
                try:
                    parsed_birthday = date.fromisoformat(birthday)
                    if parsed_birthday.isoformat() != birthday or parsed_birthday > date.today():
                        raise ValueError()
                except ValueError:
                    raise ApiError(400, "La date d’anniversaire est invalide.") from None
            address = field(data, "address", 180)
            postal_code = field(data, "postalCode", 10)
            if postal_code and (not postal_code.isascii() or not postal_code.isdecimal()):
                raise ApiError(400, "Le code postal doit contenir uniquement des chiffres.")
            city = field(data, "city", 100)
            password = field(data, "password", 128)
            if password:
                if len(password) < 8:
                    raise ApiError(400, "Utilisez au moins huit caractères pour le mot de passe.")
                salt = secrets.token_bytes(16)
                db.execute(
                    "UPDATE users SET salt = ?, password_hash = ? WHERE id = ?",
                    (salt, password_hash(password, salt), user_id),
                )
                db.execute("DELETE FROM sessions WHERE user_id = ? AND token != ?", (user_id, token))
            db.execute(
                "UPDATE users SET birthday = ?, address = ?, postal_code = ?, city = ? WHERE id = ?",
                (birthday, address, postal_code, city, user_id),
            )
            return 200, profile(db, user_id)

        if path == "/api/classify" and method == "POST":
            if role != "seller":
                raise ApiError(403, "Seul un vendeur peut ajouter un vêtement.")
            return 200, {"category": category_for(self.json_body())}

        if path == "/api/products" and method == "POST":
            if role != "seller":
                raise ApiError(403, "Seul un vendeur peut ajouter un vêtement.")
            data = self.json_body()
            title = field(data, "title", 100, required=True)
            size = field(data, "size", 30, required=True)
            brand = field(data, "brand", 80, required=True)
            price = data.get("price")
            if type(price) is not int or not 0 < price <= 999999:
                raise ApiError(400, "Saisissez un prix entier compris entre 1 et 999 999 DH.")
            image = image_bytes(data, "image")
            if not image.startswith(b"\x89PNG\r\n\x1a\n") or len(image) > 3 * 1024 * 1024:
                raise ApiError(400, "L’image est invalide ou dépasse 3 Mo après redimensionnement.")
            category = category_for(data)
            row = db.execute(
                """INSERT INTO products (title, category, size, brand, price_cents, content_type, image)
                   VALUES (?, ?, ?, ?, ?, 'image/png', ?) RETURNING *""",
                (title, category, size, brand, price * 100, image),
            ).fetchone()
            return 201, product(row)

        raise ApiError(404, "Ressource introuvable.")


def main():
    global DATABASE
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--database", type=Path, default=DATABASE)
    parser.add_argument("--demo", action="store_true", help="Create local demo accounts if absent")
    args = parser.parse_args()
    DATABASE = args.database
    setup(demo=args.demo)
    with ThreadingHTTPServer(("127.0.0.1", args.port), Handler) as server:
        print(f"Friperie Atelier · http://127.0.0.1:{server.server_port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
