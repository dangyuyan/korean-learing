from fastapi import APIRouter, Depends, Header, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.database import get_db
from app.models import WordBookEntry
from app.schemas import SaveWordsRequest, WordResponse
router = APIRouter(prefix="/words", tags=["words"])
def device_id(x_device_id: str = Header(min_length=16, max_length=64)) -> str:
    if not x_device_id.startswith("device_"): raise HTTPException(400, "无效的设备标识")
    return x_device_id
@router.get("", response_model=list[WordResponse])
def list_words(owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    return list(db.scalars(select(WordBookEntry).where(WordBookEntry.owner_id == owner_id).order_by(WordBookEntry.id.desc())))
@router.post("", response_model=list[WordResponse], status_code=status.HTTP_201_CREATED)
def save_words(payload: SaveWordsRequest, owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    existing = {(entry.word, entry.meaning) for entry in db.scalars(select(WordBookEntry).where(WordBookEntry.owner_id == owner_id))}
    entries = [WordBookEntry(owner_id=owner_id, source_sentence=payload.source_sentence, **word.model_dump()) for word in payload.words if (word.word, word.meaning) not in existing]
    db.add_all(entries); db.commit()
    for entry in entries: db.refresh(entry)
    return entries
