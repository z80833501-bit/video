# 内容与 Skill 治理

## 状态模型

```text
captured
  -> pending-user-approval
  -> approved-on-promotion-branch
  -> validated
  -> pull-requested
  -> merged-to-main
  -> locally-synced
```

任何状态都不能越级表述。特别是“已记录”不等于“已批准”，“已推送”不等于“已合并”。

## 内容分类

- `domain`: `aiveo`、`aigc`、`shared`
- `kind`: `prompt`、`workflow`、`skill`、`asset`
- Prompt `category`: `ideation`、`story`、`shot`、`character`、`style`、`audio`、`post-production`、`general`

注册表 `registry/catalog.json` 是机器可读真身，`registry/INDEX.md` 是面向 Agent 的扁平索引。

## 内容收件与审批

1. `aiveo.cmd intake` 创建 `intake/<kind>/<slug>-<timestamp>` 分支。
2. 原始文件进入对应 `intake/<kind-plural>/<id>/`，同时记录 SHA-256、来源和建议目标。
3. 没有用户明确批准时，内容停留在 intake 分支。
4. 用户批准 prompt、workflow 或 asset 后，从 intake 分支创建 `promote/<kind>/<id>` 分支。
5. `aiveo.cmd approve` 按领域和分类归档、生成批准凭证、更新注册表并提交。
6. 验证通过后才允许推送或创建 PR；合并仍由用户或仓库规则决定。

Skill 候选包不会从 intake 直接解压激活。批准只允许进入下一阶段：回到干净 `main`，创建 `skill/create/*` 分支，审查并重构包内容，再验证和提交。

审批不能由 Agent 猜测。脚本的 `-UserApproved` 只是一道机械门，Agent 仍必须在当前对话中看到用户明确批准。

## Skill 分支

| 动作 | 分支前缀 | 必须处理 |
|---|---|---|
| 创建 | `skill/create/` | frontmatter、触发边界、references/scripts、evals、注册表 |
| 修改 | `skill/modify/` | 原技能快照/差异、回归 evals、版本或变更理由、注册表 |
| 删除 | `skill/delete/` | 用户批准、tombstone、引用扫描、替代路径、注册表退役 |

Skill 删除不能直接在 `main` 执行。Git 历史不是足够的退役说明，必须在 `governance/tombstones/skills/` 保留可检索记录。

## 自动维护边界

计划任务可以：

- `git fetch --prune`
- 在干净的 `main` 上执行 `git pull --ff-only`
- 验证目录、注册表路径与索引、Skill frontmatter/references/evals 和 PowerShell 语法
- 在 `.local/reports/` 写本地报告

计划任务不可以：

- 创建批准凭证
- 自动提交、推送、创建或合并 PR
- 修改、移动或删除现役内容
- 在存在本地未提交更改时切换分支或拉取

## 完成门禁

每次变更至少运行：

```powershell
.\aiveo.cmd validate
git status --short --branch
git diff --check
```

涉及脚本时还要运行 `tests/Run-Tests.ps1`。涉及远端时分别报告本地提交、远端分支、PR、合并四种状态。
