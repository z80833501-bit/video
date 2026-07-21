# 本地接入与调用

## 默认路径

- 仓库：`D:\wzy\video`
- Codex Skill：`C:\Users\wzy\.codex\skills\aiveo-aigc-neat-freak`
- 全局入口：`C:\Users\wzy\.codex\AGENTS.md` 中的受管指针
- 用户环境变量：`AIVEO_HOME=D:\wzy\video`
- 定时任务：`AIVEO-AIGC Workspace Sync`

## 安装或修复本地接入

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File D:\wzy\video\scripts\Install-LocalIntegration.ps1 `
  -RegisterScheduledTask
```

安装脚本使用目录联接让 Codex Skill 指向仓库真身，因此仓库快进同步后无需再复制 Skill。若目标位置已有不同内容，脚本会停止而不是覆盖。

## 单一命令入口

```powershell
D:\wzy\video\aiveo.cmd help
```

所有操作也可以通过 `scripts/aiveo.ps1` 调用。该入口只做参数路由，具体行为仍由各脚本和 `AGENTS.md` 约束。

