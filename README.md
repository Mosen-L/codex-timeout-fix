# Codex Timeout Fix

一个仅面向 Windows 的 Codex 插件，用于诊断耗时很长的重复重连，并安全修复与代理有关的传输超时。

*A Windows-only Codex plugin for diagnosing slow reconnect loops and repairing proxy-related transport timeouts safely.*

## 主要功能 / What it does

- 首先通过只读检查诊断反复出现的 `正在重新连接 2/5...`。<br>
  *Diagnoses repeated `Reconnecting 2/5...` loops with read-only checks first.*
- 对比直连与用户认可的代理连接，避免仅凭现象猜测。<br>
  *Compares direct and approved-proxy connectivity instead of guessing.*
- 只汇总 Codex 日志中的事件数量和耗时，不输出原始日志或敏感信息。<br>
  *Inspects recent Codex logs as aggregate counts and timings—never raw secrets.*
- 应用修复前先展示预览，并要求用户明确批准。<br>
  *Previews any proposed repair and requires explicit approval before writing.*
- 使用 Windows 数据保护 API（Windows Data Protection API, DPAPI）保护备份，并支持回滚。<br>
  *Protects backups with Windows DPAPI and supports rollback.*

插件只会调整当前用户的 `HTTP_PROXY`、`HTTPS_PROXY` 和 `NO_PROXY`。它不会修改 Windows 系统代理、域名系统（Domain Name System, DNS）、防火墙、证书或代理软件设置。

*The plugin changes only current-user `HTTP_PROXY`, `HTTPS_PROXY`, and `NO_PROXY` values. It does not modify the Windows system proxy, DNS, firewall, certificates, or proxy application settings.*

## 安装 / Install

添加此仓库作为插件市场，然后安装插件：

*Add this repository as a plugin marketplace, then install the plugin:*

```text
codex plugin marketplace add Mosen-L/codex-timeout-fix
codex plugin add codex-timeout-fix@codex-timeout-fix
```

如果插件没有立即出现，请重启 Codex 或 ChatGPT 桌面应用。

*Restart Codex or the ChatGPT desktop app if the plugin does not appear immediately.*

## 使用 / Use

向 Codex 发送：

```text
使用 $fix-codex-windows-reconnect 诊断 Windows 上反复发生的重连。先执行只读检查，未经我批准不要修改任何设置。
```

*Ask Codex:*

```text
Use $fix-codex-windows-reconnect to diagnose repeated reconnects on Windows. Start with read-only checks and do not change settings without my approval.
```

也可以要求它只检查近期日志、仅预览修复方案，或从受保护的备份中回滚。

*You can also request a recent-log-only diagnosis, a repair preview, or rollback from the protected backup.*

## 环境要求 / Requirements

- Windows 10 或 Windows 11<br>
  *Windows 10 or Windows 11*
- Codex，或带有 Codex 的 ChatGPT 桌面应用<br>
  *Codex or the ChatGPT desktop app with Codex*
- PowerShell 5.1 或更高版本<br>
  *PowerShell 5.1+*
- Python 3.10 或更高版本，用于汇总检查 SQLite 日志<br>
  *Python 3.10+ for aggregated SQLite log inspection*
- `curl.exe`，用于对比直连与代理连接<br>
  *`curl.exe` for direct/proxy reachability tests*

## 适用范围 / Scope

这是一个以证据为基础的修复流程，并非通用超时修复工具。当证据指向身份验证、服务可用性、DNS、传输层安全协议（Transport Layer Security, TLS）拦截、代理端口未监听、企业策略或整体网络故障时，它会停止自动修复并说明原因。

*This is an evidence-driven repair workflow, not a universal timeout fix. It stops when evidence points to authentication, service availability, DNS, TLS interception, a closed proxy listener, enterprise policy, or a generally broken network path.*

## 文档 / Documentation

- [中文诊断与修复流程 / Chinese diagnostic and repair procedure](docs/Codex-Windows-重连诊断与修复流程.md)
- [隐私说明 / Privacy](PRIVACY.md) · [使用条款 / Terms](TERMS.md) · [支持 / Support](SUPPORT.md)
- [OpenAI Codex 出站代理解析源码 / Outbound proxy resolver](https://github.com/openai/codex/blob/main/codex-rs/http-client/src/outbound_proxy.rs)

## 许可证 / License

[MIT](LICENSE)。这是独立的社区项目，与 OpenAI 无隶属关系，也未获得 OpenAI 官方背书。

*[MIT](LICENSE). Independent community project; not affiliated with or endorsed by OpenAI.*
