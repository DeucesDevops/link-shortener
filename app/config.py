import os
from urllib.parse import quote_plus


def database_url() -> str:
    """DATABASE_URL wins. On ECS the parts come in separately:
    DB_HOST and DB_NAME as plain env vars, DB_USER and DB_PASSWORD from Secrets Manager."""
    url = os.getenv("DATABASE_URL")
    if url:
        return url
    user = quote_plus(os.environ["DB_USER"])
    password = quote_plus(os.environ["DB_PASSWORD"])
    host = os.environ["DB_HOST"]
    name = os.getenv("DB_NAME", "links")
    return f"postgresql+psycopg://{user}:{password}@{host}:5432/{name}"


BASE_URL = os.getenv("BASE_URL", "http://localhost:8000")
