"""Extract Korean word tables from text or scanned PDF files."""
from __future__ import annotations

import io
import re
import fitz
import pytesseract
from PIL import Image
from fastapi import HTTPException, status
from app.schemas import ImportWordItem

POS = {"명사": "名词", "동사": "动词", "형용사": "形容词", "부사": "副词", "관형사": "冠形词", "대명사": "代词", "수사": "数词", "감탄사": "感叹词", "의존명사": "依存名词", "조사": "助词"}
ROW = re.compile(r"^\s*([가-힣][가-힣·\- ]{0,40})\s+(%s)\s+(.{1,120}?)\s*$" % "|".join(POS))

def extract_words(pdf_bytes: bytes, max_pages: int = 80) -> list[ImportWordItem]:
    try:
        document = fitz.open(stream=pdf_bytes, filetype="pdf")
    except Exception as error:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="无法读取此 PDF 文件") from error
    if document.needs_pass:
        document.authenticate("")
    if document.needs_pass:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="该 PDF 需要密码，暂不支持导入")
    lines: list[str] = []
    for page in list(document)[:max_pages]:
        text = page.get_text("text").strip()
        if len(text) >= 80:
            lines.extend(text.splitlines())
        else:
            # Scan PDFs, including the supplied TOPIK directory, need OCR after rendering.
            pixmap = page.get_pixmap(matrix=fitz.Matrix(2, 2), alpha=False)
            image = Image.open(io.BytesIO(pixmap.tobytes("png")))
            try:
                lines.extend(pytesseract.image_to_string(image, lang="kor+chi_sim", config="--psm 6").splitlines())
            except pytesseract.TesseractNotFoundError as error:
                raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail="服务器未安装 OCR。请使用 Docker 运行后端，或安装 Tesseract 的 kor 与 chi_sim 语言包。") from error
    words, seen = [], set()
    def add_word(word: str, korean_pos: str, meaning: str):
        word, meaning = word.strip(), meaning.strip()
        key = (word, meaning)
        if key not in seen:
            seen.add(key); words.append(ImportWordItem(word=word, meaning=meaning, part_of_speech=POS[korean_pos]))
    for raw_line in lines:
        normalized = re.sub(r"\s+", " ", raw_line).strip(" -—|")
        match = ROW.match(normalized)
        if not match:
            continue
        word, korean_pos, meaning = (part.strip() for part in match.groups())
        meaning = re.sub(r"\s+(?:[a-zA-Z]+|[가-힣]+)$", "", meaning).strip()
        add_word(word, korean_pos, meaning)
    # PDF table extraction often returns columns as consecutive lines:
    # Korean word, Korean part of speech, Chinese meaning, optional notes.
    for index in range(1, len(lines) - 1):
        word = re.sub(r"\s+", " ", lines[index - 1]).strip()
        korean_pos = re.sub(r"\s+", "", lines[index]).strip()
        meaning = re.sub(r"\s+", " ", lines[index + 1]).strip()
        is_word = bool(re.fullmatch(r"[가-힣][가-힣·\- ]{0,40}", word))
        if korean_pos in POS and is_word and (re.search(r"[\u4e00-\u9fff]", meaning) or re.fullmatch(r"[A-Za-z ,.'-]{1,80}", meaning)):
            add_word(word, korean_pos, meaning)
    if not words:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail="未能识别出词表行。请确认 PDF 包含“韩语单词、词性、中文释义”列。")
    return words
