# Xray Go Manager Skill（AI 安装、管理与深度定制 Xray）

> **分支说明**：本仓库 `work/go-only-skill` 分支是 **Go 管理器（`idleleo`）专用** 的技能分支。Go 版成为默认渠道后合并到 `main`。
> 本分支不再包含 Bash 版安装资源与多语言译文；Bash 根用户请先看 `references/migration-from-bash.md`。

本技能让 AI 代理在 Linux 服务器上安全地安装、管理和**深度定制** Xray Go 管理器（`idleleo`）：

- 安装：从官方 Release 资产 + `SHA256SUMS` 校验，或使用用户已放好的本地 `idleleo` 二进制（见 `references/install.md` 的降级路径）
- 管理：按任务调用 `idleleo --lang en status --json` 这类机器可读命令，不直接编辑 `config.json`
- 深度定制：通过声明式 `overlay.json`（`overlay show → validate → diff → apply --dry-run → apply`）完成自定义路由、outbound、DNS、inbound、日志/策略，任何时刻可重新编译或回到受管基线
- 故障处置：`xray config rebaseline --accept` 只在用户明确同意后使用；任何失败都有固定退出码与恢复动作

## 安装 Skills

```bash
npx skills add https://github.com/hello-yunshu/Xray_bash_onekey_skill --skill xray-setup
```

尚未合并到 `main` 时，可检出本分支后再运行同名技能；合入 `main` 后上面的命令直接安装默认分支。

## 触发场景

说“安装 Xray”“帮我配一个 Reality 节点”“用 Go 版 idleleo”“看看 Xray 状态”“加规则分流”“改配置”“自定义路由/outbound/DNS”“Xray 连不上/怎么恢复”时加载本技能。

## 工作流速览

1. **Fresh host（新服务器）**：预检 → 按 `references/install.md` 安装 `idleleo` 与 Xray core → `xray install ... --json` → `status --json` / `doctor --json` 干净
2. **Go-managed install（`idleleo --lang en status --json` 退出 0）**：直接按任务使用 `references/commands.md`；需要深度定制时走 `references/overlay-cookbook.md`
3. **Bash-managed install**：本技能不接管，按 `references/migration-from-bash.md` 先迁移到 Go 管理器
4. **较旧的 Go 管理器（`capabilities --json` 退出 2 / 未知命令）**：只使用普通管理命令，不要调用 overlay 命令；提示用户升级到支持 overlay 契约的 Go 版本

## 目录结构

```
SKILL.md                      主技能文件（入口路由、铁律、三条主流程）
references/
  install.md                  Go 安装参考（Release 校验、本地二进制降级路径、依赖）
  commands.md                 按任务分组的 idleleo 命令速查
  overlay-cookbook.md         AI 深度定制：overlay 合并规则 + 可复制 JSON 模板
  exit-codes.md               退出码 0–13 与 JSON 字段说明
  checklist.md                安装 / 变更前后的质量检查表
  troubleshooting.md          常见问题与恢复流程
  migration-from-bash.md      Bash 版根目录迁移说明
assets/
  capabilities.fixture.json   由真实 Go 二进制生成的命令契约夹具（160 条命令）
tests/
  test_contract.sh            文档命令/参数/JSON 模板/夹具不变量契约测试（无网络、无 Go 工具链）
  update_capabilities_fixture.sh  用支持 capabilities --json 的 idleleo 二进制重新生成夹具
```

## 命令契约与测试

- 文档中出现的每条 `idleleo` 命令（如 `idleleo --lang en xray config validate --file <candidate.json> --json`）及其 `--flag` 必须存在于 `assets/capabilities.fixture.json`；CI 运行 `bash tests/test_contract.sh` 强制检查
- 夹具由真实 Go 二进制生成：`bash tests/update_capabilities_fixture.sh /path/to/idleleo`（命令数为 160 = 152 条既有命令 + 6 条 overlay 命令 + help/version）
- `test_contract.sh` 同时校验夹具不变量（命令数、保留 inbound tag `VLESS-Reality-in`/`VLESS-ws-in`/`VLESS-gRPC-in`/`VLESS-xhttp-in`/`api`、保留 outbound tag、保留端口、允许/禁止 overlay 键、退出码），夹具漂移会直接失败

## 双仓关系

- 管理工具源码：`hello-yunshu/Xray_bash_onekey`（`cmd/`、`internal/` 为 Go 管理器；overlay 契约详见该仓库 `docs/xray-config-overlay.md`）
- 本技能仓库：只做文档 + 契约夹具 + 契约测试，不捆绑安装脚本

## 安全须知

- 不要向终端或聊天回显 UUID、私钥、客户端密钥、完整分享链接；只报告脱敏摘要
- `--yes` 只在用户明确确认后添加；任何 `xray config edit` 之前先 `--dry-run --json`，任何 overlay 提交前先 `xray config validate`、`xray config diff`、`xray config apply --dry-run --json`（`apply` 与 `rebaseline` 不接受 `--yes`）
- 不直接修改 `/etc/idleleo/conf/xray/config.json` 或 `/etc/idleleo/v1/metadata.json`；不改完 `overlay.json` 就直接重启 Xray，统一用 `xray config apply --from-overlay --json` 编译
