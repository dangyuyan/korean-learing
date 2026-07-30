from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field

class AnalyzeRequest(BaseModel): sentence: str = Field(min_length=1, max_length=500)
class StrictModel(BaseModel): model_config = ConfigDict(extra="forbid")
class GrammarItem(StrictModel): label: str; form: str; kind: str; description: str
class TokenItem(StrictModel): text: str; kind: str
class WordItem(StrictModel): word: str; meaning: str; part_of_speech: str
class AnalysisResponse(StrictModel):
    sentence: str; translation: str; tip: str
    tokens: list[TokenItem]; grammar: list[GrammarItem]; words: list[WordItem]
class ImportWordItem(BaseModel):
    word: str = Field(min_length=1, max_length=128)
    meaning: str = Field(min_length=1, max_length=255)
    part_of_speech: str = Field(default="", max_length=64)
    example: str = Field(default="", max_length=1000)
class ImportWordBookRequest(BaseModel):
    title: str = Field(min_length=1, max_length=120)
    description: str = Field(default="", max_length=500)
    words: list[ImportWordItem] = Field(min_length=1, max_length=5000)
class WordBookResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int; title: str; description: str; source: str; created_at: datetime; word_count: int = 0
class WordEntryResponse(ImportWordItem):
    model_config = ConfigDict(from_attributes=True)
    id: int; review_stage: int; next_review_at: datetime | None
class ReviewRequest(BaseModel): remembered: bool
