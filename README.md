# Xray Go Manager Skill（AI 安装、管理与深度定制 Xray）

> **分支说明**：本仓库 `work/go-only-skill` 分支是 **Go 管理器（`idleleo`）专用** 的技能分支。Go 版成为默认渠道后合并到 `main`。
> 本分支不再包含 Bash 版安装资源与多语言译文；Bash 根用户请先看 `references/migration-from-bash.md`。

本技能让 AI 代理在 Linux 服务器上安全地安装、管理和**深度定制** Xray Go 管理器（`idleleo`）：

- 安装：从官方 Release 资产 + `SHA256SUMS` 校验，或使用用户已放好的本地 `idleleo` 二进制（见 `references/install.md` 的降级路径）
- 管理：按任务调用 `idleleo --lang en status --json` 这类机器可读命令，不直接编辑 `config.json`
- 深度定制：通过声明式 `overlay.json`（`overlay show → validate → diff → apply --dry-run → apply --yes`）完成自定义路由、outbound、DNS、inbound、日志/策略，任何时刻可重新编译或回到受管基线
- 故障处置：`xray config rebaseline --accept --yes` 只在用户明确同意后使用；任何失败都有固定退出码与恢复动作

## 安装 Skills

```bash
npx skills add https://github.com/hello-yunshu/Xray_bash_onekey_skill --skill xray-setup
```

尚未合并到 `main` 时，上面的默认命令会安装 `main` 的旧版技能；请先显式检出 `work/go-only-skill`（例如 `npx skills add https://github.com/hello-yunshu/Xray_bash_onekey_skill --skill xray-setup#work/go-only-skill`，或先 `git clone --branch work/go-only-skill` 后从本地目录安装）。合入 `main` 后上面的命令才直接安装本分支内容。

## 合并到 main 的门槛

本分支**不会**在本会话合并到 `main`。合并必须同时满足以下 7 项：

1. Go 成为默认安装渠道；
2. Go 侧 overlay 与 `capabilities` 全部实现并发布；
3. 用真实 Release 产物重新生成 `assets/capabilities.fixture.json`；
4. Go 仓库与 Skill 仓库 CI 全绿；
5. Bash → Go 迁移说明（`references/migration-from-bash.md`）就位；
6. 分支名与文档通过评审；
7. 用户明确批准合并。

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
  capabilities.fixture.json   由干净提交构建的真实 Go 二进制生成的命令契约夹具（160 条命令，含 generatedFrom 元数据）
tests/
  test_contract.sh            文档命令/参数/JSON 模板/夹具不变量契约测试（无网络、无 Go 工具链）
  update_capabilities_fixture.sh  用支持 capabilities --json 的 idleleo 二进制重新生成夹具
```

## 命令契约与测试

- 文档中出现的每条 `idleleo` 命令（如 `idleleo --lang en xray config validate --file <candidate.json> --json`）及其 `--flag` 必须存在于 `assets/capabilities.fixture.json`；CI 运行 `bash tests/test_contract.sh` 强制检查
- 夹具由干净提交构建的真实 Go 二进制生成：`bash tests/update_capabilities_fixture.sh /path/to/idleleo <40位提交SHA>`（命令数为 160 = 152 条既有命令 + 6 条 overlay 命令 + help/version），并在顶层记录 `generatedFrom{repo,commit,date,version}`
- `test_contract.sh` 同时校验夹具不变量（命令数、`generatedFrom`、`binary{name,version}`、`flags[].name/type` 对象去重排序、13 项字符串键 `exitCodes`、`config.*` 新字段名与 `mergeRules`、保留 inbound/outbound tag 与端口、允许/禁止 overlay 键），并校验文档中非 dry-run 的 `apply` 与所有 `rebaseline` 都带 `--yes`

## 双仓关系

- 管理工具源码：`hello-yunshu/Xray_bash_onekey`（`cmd/`、`internal/` 为 Go 管理器；overlay 契约详见该仓库 `docs/xray-config-overlay.md`）
- 本技能仓库：只做文档 + 契约夹具 + 契约测试，不捆绑安装脚本

## 安全须知

- 不要向终端或聊天回显 UUID、私钥、客户端密钥、完整分享链接；只报告脱敏摘要
- `--yes` 只在用户明确确认后添加；任何 `xray config edit` 之前先 `--dry-run --json`，任何 overlay 提交前先 `xray config validate`、`xray config diff`、`xray config apply --dry-run --json`。非 dry-run `xray config apply` 与 `xray config rebaseline` 必须带 `--yes`（缺 `--yes` 退出码 2 且零写盘）
- `ownership=manual` 时所有会改写 `config.json` 的命令一律退出 2 并提示 `config ownership is manual`；只读命令与 `--dry-run` 仍可用，仅 `xray config rebaseline --accept --yes` 切回 `managed`
- 不直接修改 `/etc/idleleo/conf/xray/config.json` 或 `/etc/idleleo/v1/metadata.json`；不改完 `overlay.json` 就直接重启 Xray，统一用 `xray config apply --from-overlay --yes --json` 编译
