"""Password-policy gate: the variant requires 13+ characters and a symbol."""

import pytest
from test_app import client  # noqa: F401  (pytest fixture)

WEAK = {
    "12 characters": "Str0ng!Pass1",
    "no symbol": "Str0ngPassword1",
    "no digit": "Strong!Password",
    "no uppercase": "str0ng!password1",
    "no lowercase": "STR0NG!PASSWORD1",
    "common word": "password",
}


@pytest.mark.parametrize("password", WEAK.values(), ids=WEAK.keys())
def test_weak_password_is_rejected(client, password):  # noqa: F811
    r = client.post("/api/admin/check-password", json={"password": password}).json()
    assert r["min_length"] == 13
    assert r["ok"] is False


def test_strong_password_is_accepted(client):  # noqa: F811
    r = client.post("/api/admin/check-password", json={"password": "Libr@ry-Catalogue-2026"}).json()
    assert r["ok"] is True
