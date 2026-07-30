"""imported word books and spaced-repetition entries"""
from alembic import op
import sqlalchemy as sa
revision = "0001_initial"; down_revision = None; branch_labels = None; depends_on = None
def upgrade():
    op.create_table("word_books", sa.Column("id", sa.Integer(), primary_key=True), sa.Column("owner_id", sa.String(64), nullable=False), sa.Column("title", sa.String(120), nullable=False), sa.Column("description", sa.String(500), nullable=False), sa.Column("source", sa.String(40), nullable=False), sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()))
    op.create_index("ix_word_books_owner_id", "word_books", ["owner_id"])
    op.create_table("word_book_entries", sa.Column("id", sa.Integer(), primary_key=True), sa.Column("word_book_id", sa.Integer(), sa.ForeignKey("word_books.id", ondelete="CASCADE"), nullable=False), sa.Column("word", sa.String(128), nullable=False), sa.Column("meaning", sa.String(255), nullable=False), sa.Column("part_of_speech", sa.String(64), nullable=False), sa.Column("example", sa.Text(), nullable=False), sa.Column("review_stage", sa.Integer(), nullable=False), sa.Column("next_review_at", sa.DateTime(timezone=True)), sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()), sa.UniqueConstraint("word_book_id", "word", "meaning", name="uq_word_book_entry"))
    op.create_index("ix_word_book_entries_word_book_id", "word_book_entries", ["word_book_id"])
def downgrade(): op.drop_table("word_book_entries"); op.drop_table("word_books")
