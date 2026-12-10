def test_create_incident_without_deployment_link(client) -> None:
    response = client.post("/incidents", json={"title": "terraform drift detected", "severity": "medium"})
    assert response.status_code == 201
    assert response.json()["deployment_id"] is None


def test_create_incident_rejects_unknown_deployment_id(client) -> None:
    response = client.post("/incidents", json={"title": "bad deploy", "severity": "high", "deployment_id": "ghost-id"})
    assert response.status_code == 400


def test_create_incident_links_to_real_deployment(client) -> None:
    deployment_response = client.post("/deployments", json={"image_tag": "sha-bad", "environment": "production", "triggered_by": "ci"})
    deployment_id = deployment_response.json()["id"]
    incident_response = client.post("/incidents", json={"title": "5xx spike after deploy", "severity": "critical", "deployment_id": deployment_id})
    assert incident_response.status_code == 201
    assert incident_response.json()["deployment_id"] == deployment_id


def test_resolve_incident_flips_resolved_flag(client) -> None:
    incident_response = client.post("/incidents", json={"title": "flaky health check", "severity": "low"})
    incident_id = incident_response.json()["id"]
    resolve_response = client.post(f"/incidents/{incident_id}/resolve")
    assert resolve_response.status_code == 200
    assert resolve_response.json()["resolved"] is True
