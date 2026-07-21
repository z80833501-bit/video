# AIVEO / AIGC 工作流中心

这个仓库是 AIVEO、AIGC、影视开发相关提示词、Skills、工作流和素材规范的唯一现役来源。

## 核心规则

- 新提示词、工作流、Skill 候选和素材先记录到独立 `intake/<kind>/*` 分支，不直接进入 `main`。
- 只有用户明确批准后，prompt、workflow 和 asset 才会通过 `promote/<kind>/*` 分支归类；Skill 包必须在 `skill/create/*` 上审查重构。
- Skill 的创建、修改、删除都必须在 `skill/<action>/*` 分支完成。
- 删除 Skill 需要用户明确批准、退役记录、引用扫描和注册表更新。
- 定期维护可以拉取、验证和生成报告，但不会自动批准、合并、删除或推送。
- `AGENTS.md` 是 Agent 的默认入口；`registry/INDEX.md` 是扁平上下文索引。

## 本地入口

默认工作目录：`D:\wzy\video`

```powershell
# 查看相关上下文
.\aiveo.cmd context -Domain shared

# 记录新提示词，自动创建 intake 分支并提交
.\aiveo.cmd intake -SourcePath D:\path\prompt.md -Title "标题" -Kind prompt -Domain aigc

# 用户明确批准 prompt、workflow 或 asset 后归类
.\aiveo.cmd approve -Id <intake-id> -Category shot -UserApproved

# 为 Skill 变更创建治理分支
.\aiveo.cmd skill-change -Name my-skill -Action modify -Reason "调整触发边界"

# 验证仓库
.\aiveo.cmd validate

# 手动同步与洁癖审计
.\aiveo.cmd sync
```

详细流程见 [治理规则](docs/GOVERNANCE.md) 和 [本地接入](docs/LOCAL_SETUP.md)。
