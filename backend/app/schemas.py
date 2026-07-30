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
class SaveWordsRequest(BaseModel): source_sentence: str = Field(min_length=1, max_length=500); words: list[WordItem] = Field(min_length=1, max_length=30)
class WordResponse(WordItem):
    model_config = ConfigDict(from_attributes=True)
    id: int; source_sentence: str; created_at: datetime
