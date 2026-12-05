import json
from http.server import ThreadingHTTPServer
from pathlib import Path
import sys
import tempfile
from threading import Thread
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "server"))
import app


class StoreRoleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.original_database = app.DATABASE
        cls.temporary_directory = tempfile.TemporaryDirectory()
        app.DATABASE = Path(cls.temporary_directory.name) / "roles.sqlite3"
        app.setup(demo=True)
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), app.Handler)
        cls.server_thread = Thread(target=cls.server.serve_forever, daemon=True)
        cls.server_thread.start()
        cls.base_url = f"http://127.0.0.1:{cls.server.server_port}/api/"
        client = cls.request(
            "login",
            "POST",
            data={"login": "yassine", "password": "Atelier2026!"},
        )
        seller = cls.request(
            "login",
            "POST",
            data={"login": "demo", "password": "Demo2026!"},
        )
        if client[0] != 200 or client[1].get("role") != "client":
            raise AssertionError("The yassine account must have the client role.")
        cls.client_token = client[1]["token"]
        if seller[0] != 200 or seller[1].get("role") != "seller":
            raise AssertionError("The demo account must have the seller role.")
        cls.seller_token = seller[1]["token"]

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.server_thread.join()
        app.DATABASE = cls.original_database
        cls.temporary_directory.cleanup()

    @classmethod
    def request(cls, path, method="GET", token=None, data=None):
        body = None if data is None else json.dumps(data).encode()
        headers = {}
        if token is not None:
            headers["Authorization"] = f"Bearer {token}"
        if body is not None:
            headers["Content-Type"] = "application/json"
        request = Request(
            cls.base_url + path,
            data=body,
            headers=headers,
            method=method,
        )
        try:
            with urlopen(request, timeout=5) as response:
                return response.status, json.loads(response.read())
        except HTTPError as error:
            return error.code, json.loads(error.read())

    def test_clients_cannot_publish_or_classify(self):
        for path in ("products", "classify"):
            with self.subTest(path=path):
                status, _ = self.request(
                    path,
                    "POST",
                    token=self.client_token,
                    data={},
                )
                self.assertEqual(status, 403)

    def test_sellers_cannot_use_customer_features(self):
        for path in ("cart", "favorites"):
            with self.subTest(path=path):
                status, _ = self.request(path, token=self.seller_token)
                self.assertEqual(status, 403)

    def test_seller_publish_requests_reach_validation(self):
        for path in ("products", "classify"):
            with self.subTest(path=path):
                status, _ = self.request(
                    path,
                    "POST",
                    token=self.seller_token,
                    data={},
                )
                self.assertEqual(status, 400)


if __name__ == "__main__":
    unittest.main()
