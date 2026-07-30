from datetime import datetime
from sqlalchemy import DateTime, String, UniqueConstraint, func
from sqlalchemy.orm import Mapped, mapped_column
from app.database import Base

class WordBookEntry(Base):
    __tablename__ = "word_book_entries"
    __table_args__ = (UniqueConstraint("owner_id", "word", "meaning", name="uq_word_book_entry"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    owner_id: Mapped[str] = mapped_column(String(64), index=True)
    word: Mapped[str] = mapped_column(String(128))
    meaning: Mapped[str] = mapped_column(String(255))
    part_of_speech: Mapped[str] = mapped_column(String(64))
    source_sentence: Mapped[str] = mapped_column(String(1000))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
