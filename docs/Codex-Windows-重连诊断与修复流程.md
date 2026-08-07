# Codex Windows 反复重连：诊断、修复与回退流程

## 适用范围

本流程用于 Windows 上的 Codex 桌面应用：切换项目或任务后出现“正在重新连接 1/5、2/5……”且耗时明显偏长；日志同时出现 WebSocket（网络套接字，WebSocket）超时、重复采样、回退到 HTTP，或 Windows 套接字错误 10060。

它只处理一种已验证的模式：Windows 系统代理可用，但 Codex 的安全 WebSocket（Secure WebSocket, `wss://`）没有走到该代理；显式设置当前用户的 `HTTP_PROXY` 与 `HTTPS_PROXY` 后恢复。

以下情况不要直接使用本修复：登录/授权失败、OpenAI 服务不可用、代理软件未启动、代理端口关闭、直连和代理都失败、证书拦截、DNS 故障、企业策略托管网络设置，或 macOS/Linux。

## 分发与安装

交付包为 `fix-codex-windows-reconnect.zip`。解压后应得到同名 Skill 文件夹，其中包含 `SKILL.md`、`agents/openai.yaml`、`scripts/` 和 `references/`。

个人安装时，将整个 `fix-codex-windows-reconnect` 文件夹复制到：

```text
%USERPROFILE%\.codex\skills\fix-codex-windows-reconnect
```

随后完全退出并重新打开 Codex。使用示例：

```text
请使用 $fix-codex-windows-reconnect 排查我在 Windows 上切换项目或任务后反复重连的问题。先只读诊断，不要修改设置。
```

## 标准操作流程

### 1. 记录复现条件

记录 Codex 版本、Windows 版本、代理/VPN 软件、重连发生时间，以及“切换项目”“切换任务”还是“发送消息”触发。先在一个尽量干净的 15–30 分钟时间窗内复现。

### 2. 只读诊断

默认诊断不会修改环境变量、系统代理、DNS、防火墙或证书。它只输出：

- Codex 版本与是否在运行；
- Windows 系统代理是否开启及脱敏后的地址；
- 当前用户代理环境变量是否存在；
- 本地代理端口是否监听；
- 强制直连与指定代理访问同一 Codex 端点的状态码和耗时；
- 日志中与重连相关的聚合计数和握手耗时。

任何快速返回的 401/403/404/405 只表示网络路径可达，不表示登录或模型调用成功。

### 3. 判定是否命中本模式

同时满足以下证据时，才建议修复：

1. 近期日志存在模型 WebSocket 失败、sampling retry（采样重试）、HTTP fallback（回退到 HTTP）或 10060；
2. 强制直连失败或超时；
3. 通过候选代理能快速获得 HTTP 响应；
4. 若是本地代理，其端口正在监听；
5. 当前用户的 `HTTP_PROXY`/`HTTPS_PROXY` 缺失或不一致。

如果直连与代理都失败，停止，不要写入变量；应先修复网络或代理软件。如果两者都成功且日志窗口健康，也不要改设置。

### 4. 先预览，再确认

修复脚本不带 `-Apply` 时只显示计划：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\apply_user_proxy.ps1 -ProxyUrl "http://127.0.0.1:7897"
```

核对代理地址、作用域和 `NO_PROXY` 合并结果。只有使用者明确同意这组具体值后，才加 `-Apply`。

### 5. 执行可回退修复

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\apply_user_proxy.ps1 -ProxyUrl "http://127.0.0.1:7897" -Apply
```

脚本只修改当前用户的三个变量：

- `HTTP_PROXY`：使用者确认的代理 URL；
- `HTTPS_PROXY`：同一代理 URL；
- `NO_PROXY`：保留原列表，并补入 `localhost,127.0.0.1,::1`。

修改前会把原值保存到 `%USERPROFILE%\.codex\reconnect-fix-backups`。备份内容使用 Windows 数据保护 API（Data Protection API, DPAPI）按当前用户加密；不要把备份文件发给其他人。

### 6. 完全重启并验证

完全退出 Codex，再重新打开。连续进行 3–5 次原来的切换操作，然后检查最近 15 分钟：

```powershell
python .\scripts\inspect_codex_logs.py --since-minutes 15 --pretty
```

建议的通过标准：

- `model_ws_success` 大于 0；
- `model_ws_failure = 0`；
- `model_retry = 0`；
- `http_fallback = 0`；
- 界面不再出现长时间的 1/5–5/5 重连。

应同时满足日志和实际操作体验，不以单次成功下结论。

### 7. 回退

先预览：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\restore_user_proxy.ps1 -BackupPath "<备份文件路径>"
```

确认后执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\restore_user_proxy.ps1 -BackupPath "<备份文件路径>" -Apply
```

回退后再次完全重启 Codex。

## 隐私与安全要求

- 不输出日志正文 `feedback_log_body`。
- 不输出 Cookie、Authorization、令牌、JWT、完整响应头或响应体。
- 代理 URL 如含用户名或密码，对外只显示协议、主机和端口。
- 不修改机器级环境变量、Windows 系统代理、DNS、防火墙、证书或代理软件配置。
- 企业设备应先遵循管理员策略；不要绕过组织安全控制。

## 依据与边界

OpenAI Codex 当前源码显示：安全 WebSocket 的环境代理回退顺序为 `HTTPS_PROXY`、`HTTP_PROXY`、`ALL_PROXY`，并携带 `NO_PROXY`。见 [OpenAI Codex `outbound_proxy.rs`](https://github.com/openai/codex/blob/main/codex-rs/http-client/src/outbound_proxy.rs)。

OpenAI Codex 社区 issue [#29958](https://github.com/openai/codex/issues/29958)记录过同类 Windows 现象：系统代理下 HTTPS 可用，但 WebSocket 超时；设置 `HTTP_PROXY`/`HTTPS_PROXY` 后正常。该 issue 是旁证，不代表所有重连都具有同一原因，也不是产品保证。

由于 Codex 会更新，长期分发此流程时应重新核对当前源码、日志 target 名称和脚本匹配规则。
