# 句子分析输出协议

`POST /api/v1/analysis` 的响应必须符合如下 JSON。后端会校验字段和类型；模型输出不符合协议时返回 `502`，不会将不可靠结果交给客户端。

```json
{
  "sentence": "저는 한국어를 공부하고 있어요.",
  "translation": "我正在学习韩语。",
  "tip": "「-고 있다」表示动作正在进行。",
  "tokens": [{"text": "저는", "kind": "particle"}],
  "grammar": [{"label": "进行时", "form": "-고 있다", "kind": "ending", "description": "表示正在进行的动作。"}],
  "words": [{"word": "공부하다", "meaning": "学习", "part_of_speech": "动词"}]
}
```

分析得到的词汇不会自动写入词书。词书只接收用户导入的教材，并为其中的词条维护复习进度。
