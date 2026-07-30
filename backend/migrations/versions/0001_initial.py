"""initial word book table"""
from alembic import op
import sqlalchemy as sa
revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None
def upgrade():
    op.create_table("word_book_entries", sa.Column("id", sa.Integer(), primary_key=True), sa.Column("owner_id", sa.String(64), nullable=False), sa.Column("word", sa.String(128), nullable=False), sa.Column("meaning", sa.String(255), nullable=False), sa.Column("part_of_speech", sa.String(64), nullable=False), sa.Column("source_sentence", sa.String(1000), nullable=False), sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()), sa.UniqueConstraint("owner_id", "word", "meaning", name="uq_word_book_entry"))
    op.create_index("ix_word_book_entries_owner_id", "word_book_entries", ["owner_id"])
def downgrade(): op.drop_table("word_book_entries")
