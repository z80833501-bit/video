# AIVEO / AIGC Workspace Rules

本仓库是 AIVEO、AIGC、影视工作流、提示词、Skills 与相关素材规划的唯一现役来源。

## 每次进入仓库

1. 先读本文件。
2. 再读 `registry/INDEX.md`，只加载当前任务命中的路径。
3. 涉及治理、审批、分支或同步时，读 `docs/GOVERNANCE.md`。
4. 不要递归加载全部提示词、素材或 Skills；通过 `scripts/Get-Context.ps1` 按需发现。

## 内容生命周期

- 收到新的提示词、工作流或 Skill 草稿时，先调用 `aiveo.cmd intake` 记录原文、来源哈希和待审批状态。
- “记录”不等于“批准”。没有当前对话中用户的明确批准，不得把待审批内容移动到 `prompts/approved/`，不得代表用户填写批准凭证。
- 用户明确批准 prompt、workflow 或 asset 后，调用 `aiveo.cmd approve`，按 `domain/category` 归类，更新注册表，并在 `promote/<kind>/*` 分支提交。Skill 候选包必须改走 `skill/create/*` 审查重构。
- `main` 只保存已经批准、验证通过的现役内容和治理基础设施。

## Skill 生命周期

- Skill 的 `create`、`modify`、`delete` 必须先调用 `aiveo.cmd skill-change` 创建独立 `skill/<action>/*` 分支及变更记录。
- 修改前读完整 `SKILL.md` 及本次会影响的 references/scripts/assets。
- 删除必须有用户明确批准；先生成 tombstone，搜索非历史引用，更新 `registry/catalog.json`，再删除现役目录。
- 不直接在 `main` 修改或删除 Skill，不自动合并分支。

## Git 与外部动作

- 分支命名和审批证据以 `docs/GOVERNANCE.md` 为准。
- 提交前运行 `aiveo.cmd validate`。
- 推送、创建 PR 和合并应清楚区分；PR 通过不等于已合并，合并不等于本地已同步。
- 定时维护只允许 `fetch`、`pull --ff-only`、验证和本地报告。禁止定时任务自动提交、推送、审批、合并或删除。

## 上下文纪律

- `AGENTS.md` 只放会影响 Agent 行为的稳定规则。
- 使用方法、架构和运维细节放 `docs/`。
- 历史过程放 Git、审批记录或 tombstone，不在规则文件追加流水账。
- 同一现役事实只保留一个权威版本，其他位置使用短指针。
- 不提交密钥、令牌、浏览器会话、个人隐私或未获准公开的素材。

## 完成标准

交付前报告：当前分支、改动文件、审批状态、验证结果、远端状态和仍为 `pending` 的项目。不要把未推送、未批准或未合并描述成完成。
