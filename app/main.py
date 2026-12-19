import json
import logging
import secrets
import string
import sys
from contextlib import asynccontextmanager
from typing import Annotated

from fastapi import Depends, FastAPI, HTTPException
from fastapi.responses import RedirectResponse
from pydantic import BaseModel, HttpUrl
from sqlalchemy import select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.config import BASE_URL
from app.db import Base, engine, get_session
from app.models import Link


class JsonFormatter(logging.Formatter):
    """One JSON object per line, so CloudWatch can filter on fields."""

    def format(self, record):
        return json.dumps({"level": record.levelname, "message": record.getMessage(), "logger": record.name})


handler = logging.StreamHandler(sys.stdout)
handler.setFormatter(JsonFormatter())
logging.basicConfig(level=logging.INFO, handlers=[handler])
log = logging.getLogger("link-shortener")

ALPHABET = string.ascii_letters + string.digits
SessionDep = Annotated[Session, Depends(get_session)]


@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Fine for a small app. A bigger one would use Alembic migrations.
    Base.metadata.create_all(engine)
    yield


app = FastAPI(title="link-shortener", lifespan=lifespan)


class LinkIn(BaseModel):
    url: HttpUrl


class LinkOut(BaseModel):
    code: str
    short_url: str
    url: str


class Stats(BaseModel):
    code: str
    url: str
    clicks: int


def new_code(length: int = 7) -> str:
    return "".join(secrets.choice(ALPHABET) for _ in range(length))


@app.get("/health")
def health(session: SessionDep):
    try:
        session.execute(text("SELECT 1"))
    except Exception:
        log.error("database unreachable")
        raise HTTPException(status_code=503, detail="database unreachable") from None
    return {"status": "ok"}


@app.post("/links", response_model=LinkOut, status_code=201)
def create_link(body: LinkIn, session: SessionDep):
    for _ in range(5):  # retry on the rare code collision
        link = Link(code=new_code(), url=str(body.url))
        session.add(link)
        try:
            session.commit()
        except IntegrityError:
            session.rollback()
            continue
        log.info(f"created {link.code}")
        return LinkOut(code=link.code, short_url=f"{BASE_URL}/{link.code}", url=link.url)
    raise HTTPException(status_code=500, detail="could not create a unique code")


@app.get("/links/{code}/stats", response_model=Stats)
def stats(code: str, session: SessionDep):
    link = session.scalar(select(Link).where(Link.code == code))
    if not link:
        raise HTTPException(status_code=404, detail="not found")
    return Stats(code=link.code, url=link.url, clicks=link.clicks)


@app.get("/{code}")
def follow(code: str, session: SessionDep):
    link = session.scalar(select(Link).where(Link.code == code))
    if not link:
        raise HTTPException(status_code=404, detail="not found")
    link.clicks += 1
    session.commit()
    return RedirectResponse(link.url, status_code=307)
