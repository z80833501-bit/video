# Seedance Clean 候选审查

状态：`pending-user-approval`，不得作为现役 Skill 加载。

## 已确认

- 原文件是 ZIP 格式的 `.skill` 包，内部只有 `seedance-clean/SKILL.md`。
- 未发现脚本、外链或可执行载荷。
- 原包 SHA-256 见同目录 `record.json`。

## 入库前必须修复

- 触发描述会把普通“构建镜头/场景”请求误判为 Seedance，并且“讲解技巧”与“只输出提示词”互相冲突。
- Prompt 模板中的 `CAMERA` 顺序与检查表要求不一致。
- “只允许正向表述”与模板自身的 `does not`、`no drift`、`not strikes` 等规则冲突。
- 资产标签、上下文隔离、英语限定、离散 FOV、8K/bitrate 等规则过度绝对，部分没有与当前 Seedance 2.0 能力边界对齐。
- 主体过长，镜头参考表和特殊协议应迁入 `references/`，核心 `SKILL.md` 只保留触发、流程、安全边界和输出合同。

## 建议

不要原样批准。若决定采用，先从 `main` 创建 `skill/create/seedance-clean-*` 分支，重构、增加触发近邻测试和真实提示词回归，再进入用户审批与合并流程。

