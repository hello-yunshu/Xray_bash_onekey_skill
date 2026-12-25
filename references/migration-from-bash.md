# 从 Bash 版迁移到 Go 管理器（`idleleo`）

本分支的 skill 只驱动 Go 管理器。旧 Bash 版（`setup-reality.sh` / `setup-tls.sh`）管理的根目录不会、也不能被本技能直接编辑。如果你按旧文档部署过服务器，请按本文迁移。

## 先判断当前是谁在管理

```bash
idleleo version
idleleo --lang en status --json
```

| 现象 | 结论 | 动作 |
|---|---|---|
| `idleleo` 不存在，但 `/etc/idleleo/conf/install_config.json` 存在 | 纯 Bash 安装 | 按下面「迁移步骤」操作 |
| `/etc/idleleo/conf/install_config.json` 存在且 `status --json` 退出 3/4/6 | Bash 导入态，Go 管理器拒绝只改单边配置 | 不手改 `config.json`；迁移前先备份 |
| `status --json` 退出 0 且元数据 `activeEngine` 为 Go | 已由 Go 管理器接管 | 不需要迁移，改用 `references/commands.md` |

## 迁移步骤（先备份，再切换）

1. **备份现有管理文件**（只读计划 + 生成归档）：

```bash
idleleo --lang en backup create --json
```

2. **记录现有分享信息（脱敏保存，不入聊天/日志）**：

```bash
idleleo --lang en xray share --json
```

3. **卸载旧 Bash 管理文件**（仅在用户确认后执行；`--purge` 会清理旧管理状态）：

```bash
idleleo --lang en xray uninstall --purge --json
```

4. **按新流程安装 Go 管理器**：见 `references/install.md`（下载 Release、校验 `SHA256SUMS`、`xray install`）。

5. **恢复业务参数**：用 `references/commands.md` 中的受管命令重新设置端口/传输/UUID/用户，或把自定义路由、DNS、outbound 写成 `overlay.json`，经 `references/overlay-cookbook.md` 的 `validate → diff → apply` 流程应用。

6. **验收**：

```bash
idleleo --lang en status --json
idleleo --lang en doctor --deep --json
```

## 为什么不能直接接管 Bash 配置

Go 管理器对 `config.json` 的每次变更都要能和“生成器 + overlay”重新编译的结果对上，才能保证不丢流量阻断规则、API 入口和用户列表。Bash 安装没有 Go 元数据指纹，直接接管会在第一次编辑时触发漂移保护（退出码 7）。因此本技能的规则是：

- **Bash-managed install**：停止操作，提示用户先迁移，不手改 `/etc/idleleo/conf/xray/config.json`。
- 任何失败按 `references/troubleshooting.md` 处理，不绕过退出码强行写盘。
