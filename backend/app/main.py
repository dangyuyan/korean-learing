from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.config import get_settings
from app.database import Base, engine
from app.routers import analysis, word_books

settings = get_settings()
app = FastAPI(title="한마디 API", version="1.0.0")
app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origin_list or ["*"], allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
app.include_router(analysis.router, prefix="/api/v1")
app.include_router(word_books.router, prefix="/api/v1")
@app.on_event("startup")
def development_tables():
    if settings.app_env == "development": Base.metadata.create_all(bind=engine)
@app.get("/health")
def health(): return {"status": "ok", "model": settings.ollama_model}
