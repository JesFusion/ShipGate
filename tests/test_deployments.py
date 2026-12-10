def test_create_deployment_returns_201_with_pending_status(client) -> None:
    payload = {"image_tag": "sha-abc123", "environment": "production", "triggered_by": "github-actions"}
    response = client.post("/deployments", json=payload)
    assert response.status_code == 201
    body = response.json()
    assert body["image_tag"] == "sha-abc123"
    assert body["status"] == "pending"


def test_list_deployments_orders_newest_first(client) -> None:
    client.post("/deployments", json={"image_tag": "sha-1", "environment": "staging", "triggered_by": "ci"})
    client.post("/deployments", json={"image_tag": "sha-2", "environment": "staging", "triggered_by": "ci"})
    response = client.get("/deployments")
    body = response.json()
    assert len(body) == 2
    assert body[0]["image_tag"] == "sha-2"


def test_get_missing_deployment_returns_404(client) -> None:
    response = client.get("/deployments/does-not-exist")
    assert response.status_code == 404


def test_create_deployment_rejects_missing_fields(client) -> None:
    response = client.post("/deployments", json={"image_tag": "sha-abc123"})
    assert response.status_code == 422
