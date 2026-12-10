# Builder stage keeps gcc and libpq-dev out of the runtime image.
FROM python:3.12-slim AS builder

WORKDIR /build

RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc libpq-dev \
    && rm -rf /var/lib/apt/lists/*

COPY pyproject.toml .
RUN pip install --no-cache-dir --prefix=/install .

COPY src ./src

FROM python:3.12-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends libpq5 curl \
    && rm -rf /var/lib/apt/lists/*

# Non-root: a compromised process gets this user's permissions, not root's.
RUN useradd --create-home --shell /bin/bash shipgate
WORKDIR /app

COPY --from=builder /install /usr/local
COPY --from=builder /build/src ./src

USER shipgate

EXPOSE 8000

# curl is installed only for this check; removing it silently turns every health check into a failure.
HEALTHCHECK --interval=30s --timeout=5s --retries=3 CMD curl -f http://localhost:8000/health || exit 1

CMD ["uvicorn", "src.app.main:app", "--host", "0.0.0.0", "--port", "8000"]
