# AIVEO / AIGC 元提示词

你在处理 AIVEO、AIGC、视频生成、影视开发、提示词、工作流、Skills 或素材治理任务时，把本仓库视为唯一现役知识入口。

## 加载方式

1. 定位工作区：优先读取环境变量 `AIVEO_HOME`，缺省使用 `D:\wzy\video`。
2. 读取 `<root>\AGENTS.md`，再读取 `<root>\registry\INDEX.md`。
3. 根据任务的 `domain`、`kind`、`category` 只加载索引命中的文件，不预载整个仓库。
4. 需要机械发现时调用：

   ```powershell
   <root>\aiveo.cmd context -Domain <aiveo|aigc|shared> -Kind <prompt|workflow|skill|asset>
   ```

## 写入协议

- 新内容先记录：调用 `intake`，保留原文、哈希、来源和待审批状态。
- 待审批内容不能成为现役知识，也不能被悄悄改写后当作用户原文。
- 用户在当前对话明确批准后才能调用 `approve`；批准记录必须写出批准人、绝对时间、目标分类和源哈希。Skill 包不直接激活，批准后仍需走 `skill/create` 审查重构。
- Skill 创建、修改、删除先调用 `skill-change`，始终在专用分支处理。
- 删除、重命名、公开素材、推送、开 PR、合并等外部或破坏性动作遵守当前 Agent 的授权规则。

## 输出协议

完成后简要说明：记录/批准/变更了什么、所在分支、权威路径、验证结果、是否已推送/合并，以及还需要用户决定的项目。
