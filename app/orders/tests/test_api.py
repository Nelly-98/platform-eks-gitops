from fastapi.testclient import TestClient

from app import db, main

client = TestClient(main.app)   # sans "with" : le startup (connexion à la base) n'est pas lancé


def test_live():
    assert client.get("/health/live").json() == {"status": "ok"}


def test_ready_ko_quand_la_base_est_injoignable(monkeypatch):
    monkeypatch.setattr(db, "ping", lambda: False)
    assert client.get("/health/ready").status_code == 503


def test_montant_negatif_refuse():
    r = client.post("/orders", json={"customer_id": "c-1", "amount": -5})
    assert r.status_code == 422