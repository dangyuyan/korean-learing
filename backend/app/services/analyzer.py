import json
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError
from fastapi import HTTPException, status
from app.config import get_settings
from app.schemas import AnalysisResponse, GrammarItem, TokenItem, WordItem

SYSTEM_PROMPT = """你是专业韩语教师。请分析用户给出的单句韩语。只能返回 JSON，不得使用 Markdown。
JSON 必须严格为：{"translation":"简体中文翻译","tip":"简短学习提示","tokens":[{"text":"词块","kind":"word|particle|adverb|ending"}],"grammar":[{"label":"语法名","form":"语法形式","kind":"particle|ending|adverb","description":"中文讲解"}],"words":[{"word":"原形或原词","meaning":"中文释义","part_of_speech":"词性"}]}。
tokens 保持原文顺序，grammar 至少一项。"""

def analyze(sentence: str) -> AnalysisResponse:
    settings = get_settings()
    payload = {"model": settings.ollama_model, "stream": False, "format": "json", "messages": [{"role": "system", "content": SYSTEM_PROMPT}, {"role": "user", "content": sentence}], "options": {"temperature": 0.2}}
    request = Request(settings.ollama_url, data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"}, method="POST")
    try:
        with urlopen(request, timeout=75) as response: model_json = json.loads(response.read())["message"]["content"]
        parsed = json.loads(model_json)
        return AnalysisResponse(sentence=sentence, **parsed)
    except HTTPError as error:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=f"模型服务错误：{error.code}")
    except (URLError, TimeoutError):
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="无法连接 Ollama。请确认模型服务已启动。")
    except (json.JSONDecodeError, KeyError, ValueError) as error:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=f"模型没有遵守输出协议：{error}")
