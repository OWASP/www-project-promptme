import importlib
import importlib.util
import sys
import types
from pathlib import Path
from unittest.mock import Mock

import pytest

REPO_ROOT = Path(__file__).parents[1]


@pytest.fixture
def dashboard(monkeypatch):
    # The CI test job does not install the dashboard's runtime-only dependencies.
    for name in ("requests", "psutil"):
        if importlib.util.find_spec(name) is None:
            monkeypatch.setitem(sys.modules, name, types.ModuleType(name))
    monkeypatch.syspath_prepend(str(REPO_ROOT))
    monkeypatch.delitem(sys.modules, "main", raising=False)
    module = importlib.import_module("main")
    monkeypatch.setattr(module, "running_apps", {})
    monkeypatch.setattr(module, "start_challenge", Mock())
    monkeypatch.setattr(module, "wait_until_responsive", Mock(return_value=True))
    return module


@pytest.fixture
def client(dashboard):
    return dashboard.app.test_client()


def test_start_launches_lab_and_redirects_to_it(dashboard, client):
    response = client.get("/start/6", base_url="http://lab.test:5000")

    dashboard.start_challenge.assert_called_once_with(5006, "challenges/LLM06_Excessive_Agency/app6.py")
    assert response.status_code == 302
    assert response.location == "http://lab.test:5006/"


def test_start_redirects_to_lab_already_running_from_dashboard(dashboard, client):
    dashboard.running_apps[5006] = Mock(poll=Mock(return_value=None))

    response = client.get("/start/6", base_url="http://lab.test:5000")

    dashboard.start_challenge.assert_not_called()
    assert response.status_code == 302
    assert response.location == "http://lab.test:5006/"


def test_start_relaunches_lab_whose_process_exited(dashboard, client):
    dashboard.running_apps[5006] = Mock(poll=Mock(return_value=1))

    response = client.get("/start/6", base_url="http://lab.test:5000")

    dashboard.start_challenge.assert_called_once()
    assert response.status_code == 302


def test_start_rejects_port_held_by_another_process(dashboard, client):
    dashboard.start_challenge.side_effect = RuntimeError("Port 5006 is already in use.")

    response = client.get("/start/6")

    assert response.status_code == 409
    dashboard.wait_until_responsive.assert_not_called()


def test_start_reports_lab_that_never_becomes_responsive(dashboard, client):
    dashboard.wait_until_responsive.return_value = False

    response = client.get("/start/6")

    assert response.status_code == 500


def test_start_rejects_unknown_challenge(dashboard, client):
    response = client.get("/start/99")

    assert response.status_code == 404
    dashboard.start_challenge.assert_not_called()


def test_dashboard_lists_every_challenge(client):
    response = client.get("/")

    assert response.status_code == 200
    page = response.get_data(as_text=True)
    assert "10 scenarios" in page
    for challenge_id in range(1, 11):
        assert f"startChallenge({challenge_id})" in page
        assert f"LLM{challenge_id:02d}" in page
