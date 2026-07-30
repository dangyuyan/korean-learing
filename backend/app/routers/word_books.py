from datetime import datetime, timedelta, timezone
from fastapi import APIRouter, Depends, File, Form, Header, HTTPException, UploadFile, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session
from app.database import get_db
from app.models import WordBook, WordBookEntry
from app.schemas import ImportWordBookRequest, ReviewRequest, WordBookResponse, WordEntryResponse
from app.services.pdf_importer import extract_words

router = APIRouter(prefix="/word-books", tags=["word-books"])
def device_id(x_device_id: str = Header(min_length=16, max_length=64)) -> str:
    if not x_device_id.startswith("device_"): raise HTTPException(400, "无效的设备标识")
    return x_device_id
def owned_book(book_id: int, owner_id: str, db: Session) -> WordBook:
    book = db.scalar(select(WordBook).where(WordBook.id == book_id, WordBook.owner_id == owner_id))
    if not book: raise HTTPException(404, "词书不存在")
    return book
@router.get("", response_model=list[WordBookResponse])
def list_books(owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    rows = db.execute(select(WordBook, func.count(WordBookEntry.id)).outerjoin(WordBookEntry).where(WordBook.owner_id == owner_id).group_by(WordBook.id).order_by(WordBook.id.desc()))
    return [WordBookResponse.model_validate(book).model_copy(update={"word_count": count}) for book, count in rows]
@router.post("/import", response_model=WordBookResponse, status_code=status.HTTP_201_CREATED)
def import_book(payload: ImportWordBookRequest, owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    book = WordBook(owner_id=owner_id, title=payload.title, description=payload.description, source="import")
    db.add(book); db.flush()
    db.add_all([WordBookEntry(word_book_id=book.id, **word.model_dump()) for word in payload.words])
    db.commit(); db.refresh(book)
    return WordBookResponse.model_validate(book).model_copy(update={"word_count": len(payload.words)})
@router.post("/preview-pdf", response_model=ImportWordBookRequest)
async def preview_pdf(file: UploadFile = File(...), title: str = Form(default="导入词书"), _: str = Depends(device_id)):
    if file.content_type not in {"application/pdf", "application/x-pdf"} and not (file.filename or "").lower().endswith(".pdf"):
        raise HTTPException(400, "请上传 PDF 文件")
    content = await file.read()
    if len(content) > 25 * 1024 * 1024:
        raise HTTPException(413, "PDF 文件不能超过 25 MB")
    return ImportWordBookRequest(title=title.strip() or "导入词书", words=extract_words(content))
@router.get("/{book_id}/words", response_model=list[WordEntryResponse])
def list_book_words(book_id: int, owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    owned_book(book_id, owner_id, db)
    return list(db.scalars(select(WordBookEntry).where(WordBookEntry.word_book_id == book_id).order_by(WordBookEntry.id)))
@router.get("/{book_id}/study", response_model=list[WordEntryResponse])
def study_words(book_id: int, limit: int = 20, owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    owned_book(book_id, owner_id, db); now = datetime.now(timezone.utc)
    statement = select(WordBookEntry).where(WordBookEntry.word_book_id == book_id, (WordBookEntry.next_review_at.is_(None)) | (WordBookEntry.next_review_at <= now)).order_by(WordBookEntry.review_stage, WordBookEntry.id).limit(min(max(limit, 1), 50))
    return list(db.scalars(statement))
@router.post("/{book_id}/words/{word_id}/review", response_model=WordEntryResponse)
def review_word(book_id: int, word_id: int, payload: ReviewRequest, owner_id: str = Depends(device_id), db: Session = Depends(get_db)):
    owned_book(book_id, owner_id, db)
    entry = db.scalar(select(WordBookEntry).where(WordBookEntry.id == word_id, WordBookEntry.word_book_id == book_id))
    if not entry: raise HTTPException(404, "词条不存在")
    entry.review_stage = min(entry.review_stage + 1, 6) if payload.remembered else 0
    days = [1, 2, 4, 7, 14, 30, 60][entry.review_stage]
    entry.next_review_at = datetime.now(timezone.utc) + timedelta(days=days)
    db.commit(); db.refresh(entry); return entry
