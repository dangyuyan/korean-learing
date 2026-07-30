from fastapi import APIRouter
from app.schemas import AnalyzeRequest, AnalysisResponse
from app.services.analyzer import analyze
router = APIRouter(prefix="/analysis", tags=["analysis"])
@router.post("", response_model=AnalysisResponse)
def sentence_analysis(payload: AnalyzeRequest): return analyze(payload.sentence.strip())
