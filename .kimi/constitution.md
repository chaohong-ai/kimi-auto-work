> **定位：** 本文件是 `.ai/constitution.md` 的 Kimi 专属补充，仅提供代码级示例和 Kimi 特有约束。
> **原则不在此重复** — 核心原则见 `.ai/constitution.md`，本文件仅在命中具体编码场景时按需加载。

---

## 1. 错误处理示例（补充 §2 明确性、§9 错误分层）

```go
// ✅ 正确：捕获时记录日志 + 包装上下文
func (s *Service) Create(ctx context.Context, req *CreateReq) error {
    item, err := s.repo.Create(ctx, req)
    if err != nil {
        s.logger.Error("create failed", zap.Error(err), zap.String("id", req.ID))
        return fmt.Errorf("create: %w", err)
    }
    _ = item
    return nil
}

// ❌ 错误：只返回 error，没有日志
func (s *Service) Create(ctx context.Context, req *CreateReq) error {
    _, err := s.repo.Create(ctx, req)
    if err != nil {
        return fmt.Errorf("create: %w", err) // 缺少日志
    }
    return nil
}
```

## 2. 依赖反转示例（补充 §3 低耦合、单一职责）

```go
// ✅ 正确：Service 依赖自己定义的接口
type Repository interface {
    Create(ctx context.Context, item *Item) error
    FindByID(ctx context.Context, id string) (*Item, error)
}

type Service struct {
    repo Repository
    log  *zap.Logger
}

// ❌ 错误：Service 直接依赖具体基础设施
import "go.mongodb.org/mongo-driver/mongo"

type Service struct {
    col *mongo.Collection
}
```

## 3. 并发安全示例（补充 §5 并发与任务安全）

```go
// ✅ 正确：defer 释放锁
func (m *Manager) Get(id string) *Item {
    m.mu.RLock()
    defer m.mu.RUnlock()
    return m.items[id]
}
```

- 所有可能阻塞的操作必须接受 `context.Context`
- 启动的 goroutine 必须有退出机制（context cancellation 或 done channel）

## 4. 控制块拆分（补充 §3 低耦合）

当 `if` 或 `for` 语句块内的代码超过 10 行时，封装成独立函数：

```go
// ✅ 正确：复杂逻辑封装
func (h *Handler) Process(items []Item) {
    for _, item := range items {
        if item.NeedsProcessing() {
            h.processItem(item)
        }
    }
}
```

## 5. Kimi 专属约束

- **禁止模型执行 Git 命令**：`git add` / `commit` / `push` / `reset` / `checkout` / `switch` / `stash` 一律由外层编排脚本或用户执行。
- **禁止模型直接修改 `.git/` 内任何文件**。
- **文档是跨执行单元唯一通信方式**：每个 Kimi 调用/Agent 的输入输出必须持久化为文件。
- **机械门禁优先**：编译/测试不通过，不进入 AI review。
- **上下文修复**：同类错误反复出现时，优先更新 `.ai/` 或 `.kimi/` 中的规则，而不是只在单次 review 里指出。
