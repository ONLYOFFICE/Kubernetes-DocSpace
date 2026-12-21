"""The portal is reachable through the router and routes requests correctly."""
import re

from support import endpoints
from support.client import preview
from support.constants import HTML_MARKER, HTTP_NOT_FOUND, HTTP_OK, HTTP_REJECTED


def test_root_page_is_served(portal):
    """The root page returns HTML."""
    response = portal.get(endpoints.ROOT)

    assert response.status_code == HTTP_OK, preview(response)
    assert HTML_MARKER in response.text.lower(), "root page should return HTML"


def test_healthchecks_service_is_alive(portal):
    """The healthchecks service behind the router answers (enabled in the chart by default)."""
    response = portal.get(endpoints.HEALTH_LIVENESS)

    assert response.status_code == HTTP_OK, preview(response)


def test_socket_endpoint_opens_a_session(admin):
    """The router passes /socket.io to the hub in Studio, which opens an Engine.IO session."""
    response = admin.get(endpoints.SOCKET_HANDSHAKE)

    assert response.status_code == HTTP_OK, preview(response)
    assert response.text.startswith('0{"sid":'), preview(response)


def test_socket_session_id_carries_the_mark_of_its_pod(admin):
    """Studio starts the session ID with the mark of its pod, by which the router finds the pod of the session."""
    response = admin.get(endpoints.SOCKET_HANDSHAKE)

    assert response.status_code == HTTP_OK, preview(response)
    assert re.match(r'^0\{"sid":"[0-9a-f]{8}\.[A-Za-z0-9_-]{20}"', response.text), preview(response)


def test_socket_endpoint_refuses_an_anonymous_client(portal):
    """Without a token, a cookie or a share key the hub refuses the handshake; 404 or 502 would mean the route is lost."""
    response = portal.get(endpoints.SOCKET_HANDSHAKE)

    assert response.status_code in HTTP_REJECTED, preview(response)


def test_unknown_api_path_returns_404_not_gateway_error(portal):
    """An unknown API path gives 404; 502/503 would mean the router lost its upstream."""
    response = portal.get(endpoints.UNKNOWN_API)

    assert response.status_code == HTTP_NOT_FOUND, preview(response)
