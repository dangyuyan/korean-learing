from datetime import datetime
from sqlalchemy import DateTime, ForeignKey, Integer, String, Text, UniqueConstraint, func
from sqlalchemy.orm import Mapped, mapped_column
from app.database import Base

class WordBook(Base):
    __tablename__ = "word_books"
    id: Mapped[int] = mapped_column(primary_key=True)
    owner_id: Mapped[str] = mapped_column(String(64), index=True)
    title: Mapped[str] = mapped_column(String(120))
    description: Mapped[str] = mapped_column(String(500), default="")
    source: Mapped[str] = mapped_column(String(40), default="import")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

class WordBookEntry(Base):
    __tablename__ = "word_book_entries"
    __table_args__ = (UniqueConstraint("word_book_id", "word", "meaning", name="uq_word_book_entry"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    word_book_id: Mapped[int] = mapped_column(ForeignKey("word_books.id", ondelete="CASCADE"), index=True)
    word: Mapped[str] = mapped_column(String(128))
    meaning: Mapped[str] = mapped_column(String(255))
    part_of_speech: Mapped[str] = mapped_column(String(64), default="")
    example: Mapped[str] = mapped_column(Text, default="")
    review_stage: Mapped[int] = mapped_column(Integer, default=0)
    next_review_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
