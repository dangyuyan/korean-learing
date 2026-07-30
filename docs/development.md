# 开发指南

## 后端

后端以 `/api/v1` 为统一前缀。词书接口必须携带客户端安全存储的 `X-Device-Id`；开发环境自动建表；团队协作或生产环境请使用 `alembic upgrade head`。

数据库只存 `word_books` 与 `word_book_entries`，它们是用户导入的学习教材和对应的复习状态；不会持久化完整句子分析结果或账号。当前以设备标识隔离词书；如果需要跨设备同步，应接入独立认证服务并将其用户 ID 作为 `owner_id`，不要在词书数据库中新增账号资料。

## 移动端

执行 `flutter create . --platforms=android,ios` 后，Flutter 会补全原生工程目录；工程中的 `lib/main.dart` 是已实现的第一版分析页。不要将 `API_BASE_URL` 写死在源码中，使用 `--dart-define` 注入。

## 上线前清单

- 将 `DATABASE_URL` 改为托管 PostgreSQL。
- 将 Ollama 放在仅后端可访问的私有网络，或替换 `services/analyzer.py` 为兼容的模型供应商。
- 增加速率限制、审计日志、账号找回与删除账号能力。
