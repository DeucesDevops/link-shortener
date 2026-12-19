import os

# Tests use SQLite, so they need no database server.
os.environ.setdefault("DATABASE_URL", "sqlite:///./test.db")
