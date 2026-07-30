# 词书导入与背词 API

词书是背词功能的教材来源，与句子分析结果完全分离。客户端可使用 `POST /api/v1/word-books/import` 导入一个词书；请求须带 `X-Device-Id`。

```json
{
  "title": "TOPIK I 核心词汇",
  "description": "第一单元",
  "words": [
    {
      "word": "안녕하세요",
      "meaning": "你好",
      "part_of_speech": "感叹词",
      "example": "안녕하세요?"
    }
  ]
}
```

App 当前提供 CSV 粘贴导入：首行为可选表头，列顺序是 `word,meaning,part_of_speech,example`。

也可上传 PDF：`POST /api/v1/word-books/preview-pdf` 接收 `multipart/form-data` 中的 `file` 与可选 `title`，返回同样的词书结构供用户预览并确认。文本型 PDF 会直接提取文字；扫描型 PDF 会使用韩语和简体中文 OCR。当前单个文件上限为 25 MB。

背词流程使用：

- `GET /word-books/{book_id}/study`：获取到期或未学习词条；
- `POST /word-books/{book_id}/words/{word_id}/review`：传入 `{ "remembered": true }` 或 `false`；
- 服务端依据记忆阶段安排 1、2、4、7、14、30、60 天后的下一次复习。

Flutter 客户端的“开始背词”按钮会打开翻卡页面：先显示韩语单词，点击后展示释义、词性和例句，再由用户选择“记得”或“不记得”。
