from contextlib import closing
import unittest
from concurrent.futures import ThreadPoolExecutor
import test_server_roles as roles
import app

class SecurityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        roles.StoreRoleTests.setUpClass()
        cls.request = roles.StoreRoleTests.request
        cls.seller = roles.StoreRoleTests.seller_token
        cls.a = roles.StoreRoleTests.client_token
        cls.request('register','POST',data={'login':'audit_client','password':'AuditTest2026!','role':'seller'})
        status, result = cls.request('login','POST',data={'login':'audit_client','password':'AuditTest2026!'})
        assert status == 200 and result['role'] == 'client'
        cls.b = result['token']
    @classmethod
    def tearDownClass(cls):
        roles.StoreRoleTests.tearDownClass()
    def test_access(self):
        for path in ('seller/dashboard','seller/orders','orders','profile'):
            self.assertEqual(self.request(path)[0],401)
        for path in ('seller/dashboard','seller/orders'):
            self.assertEqual(self.request(path,token=self.b)[0],403)
        self.assertEqual(self.request('seller/products/1','PUT',self.b,{})[0],403)
        self.assertEqual(self.request('seller/orders/1','PUT',self.b,{})[0],403)
    def test_session_hash_and_logout(self):
        status,result=self.request('login','POST',data={'login':'audit_client','password':'AuditTest2026!'})
        self.assertEqual(status,200)
        token=result['token']
        with closing(app.open_database()) as db, db:
            self.assertIsNone(db.execute('SELECT 1 FROM sessions WHERE token=?',(token,)).fetchone())
            self.assertIsNotNone(db.execute('SELECT 1 FROM sessions WHERE token=?',(app.session_key(token),)).fetchone())
        self.assertEqual(self.request('logout','POST',token)[0],200)
        self.assertEqual(self.request('profile',token=token)[0],401)
    def test_checkout_race_and_cancel(self):
        for token in (self.a,self.b):
            self.assertEqual(self.request('cart/1/M','PUT',token)[0],200)
        with ThreadPoolExecutor(max_workers=2) as pool:
            results=list(pool.map(lambda t:self.request('orders','POST',t,{'payment':'delivery'}),(self.a,self.b)))
        self.assertEqual(sorted(r[0] for r in results),[201,409])
        winner=0 if results[0][0]==201 else 1
        order=results[winner][1]['id']; tokens=(self.a,self.b)
        self.assertEqual(len(self.request('orders',token=tokens[winner])[1]['items']),1)
        self.assertEqual(self.request('orders',token=tokens[1-winner])[1]['items'],[])
        for _ in range(2):
            self.assertEqual(self.request(f'seller/orders/{order}','PUT',self.seller,{'status':'cancelled'})[0],200)
        with closing(app.open_database()) as db, db:
            self.assertEqual(db.execute('SELECT stock FROM products WHERE id=1').fetchone()[0],1)
        self.assertEqual(self.request(f'seller/orders/{order}','PUT',self.seller,{'status':'shipped'})[0],409)
    def test_setup_does_not_promote(self):
        with closing(app.open_database()) as db, db:
            db.execute("UPDATE users SET role='client' WHERE login='demo'")
        try:
            app.setup(demo=True)
            with closing(app.open_database()) as db, db:
                self.assertEqual(db.execute("SELECT role FROM users WHERE login='demo'").fetchone()[0],'client')
        finally:
            with closing(app.open_database()) as db, db:
                db.execute("UPDATE users SET role='seller' WHERE login='demo'")
