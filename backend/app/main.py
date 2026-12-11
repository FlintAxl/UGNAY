from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import settings
from .database import init_indexes
from .routers import admin as admin_router
from .routers import announcements as announcements_router
from .routers import auth as auth_router
from .routers import contributions as contributions_router
from .routers import logistics as logistics_router
from .routers import notifications as notifications_router
from .routers import pmes as pmes_router
from .routers import production as production_router
from .routers import seminars as seminars_router


@asynccontextmanager
async def lifespan(app: FastAPI):
    await init_indexes()
    yield


app = FastAPI(title="Ugnay API", lifespan=lifespan)

raw_cors = (settings.CORS_ORIGINS or "").strip()
cors_origins = ["*"] if raw_cors in ("", "*") else [o.strip() for o in raw_cors.split(",") if o.strip()]

app.add_middleware(CORSMiddleware, allow_origins=cors_origins, allow_methods=["*"],
                   allow_headers=["*"])

app.include_router(auth_router.router, prefix="/api/v1")
app.include_router(admin_router.router, prefix="/api/v1")
app.include_router(logistics_router.router, prefix="/api/v1")
app.include_router(production_router.router, prefix="/api/v1")
app.include_router(pmes_router.router, prefix="/api/v1")
app.include_router(seminars_router.admin_router, prefix="/api/v1")
app.include_router(seminars_router.member_router, prefix="/api/v1")
app.include_router(announcements_router.public_router, prefix="/api/v1")
app.include_router(announcements_router.admin_router, prefix="/api/v1")
app.include_router(contributions_router.router, prefix="/api/v1")
app.include_router(notifications_router.router, prefix="/api/v1")


@app.get("/health")
def health():
    return {"status": "ok"} 