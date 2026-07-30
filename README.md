# 한마디 App

韩语学习 App 的跨端工程：Flutter 手机端 + FastAPI 后端。核心能力是将韩语句子提交给 Ollama 大模型，获取严格 JSON 格式的语法分析，并将用户选择的词汇保存到个人词书。

词书支持 CSV 粘贴和 PDF 导入。已验证可从 `TOPIK初级词汇目录.pdf` 的表格中提取 1,454 个词条。

## 目录

```text
backend/     FastAPI、鉴权、词书 API、大模型分析、Alembic 迁移
mobile/      Flutter iOS / Android 客户端
infra/       本地 PostgreSQL 容器
docs/        API 输出协议与开发说明
```

## 本地启动

1. 安装并启动 [Ollama](https://ollama.com/)，拉取免费模型：`ollama pull qwen2.5:7b`。
2. 启动后端：

   ```bash
   cd backend
   cp .env.example .env
   python3 -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   uvicorn app.main:app --reload
   ```

3. 启动 Flutter：

   ```bash
   cd mobile
   flutter pub get
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
   ```

Android 模拟器使用 `10.0.2.2`；iOS 模拟器可改为 `http://127.0.0.1:8000/api/v1`；真机应填写局域网或生产 API 地址。

### Web 端

后端启动后，在另一个终端运行：

```bash
python3 -m http.server 5173 --directory web
```

浏览器打开 <http://127.0.0.1:5173>。Web 端支持句子解析、CSV/PDF 词书导入和翻卡复习。

详见 [docs/development.md](docs/development.md)、[docs/analysis-contract.md](docs/analysis-contract.md) 和 [docs/word-book-import.md](docs/word-book-import.md)。
