# call-agents

[English](README.md) | 中文

<p>
  <img alt="版本 0.2.2" src="https://img.shields.io/badge/version-0.2.2-d97757?style=flat-square">
  <a href="https://github.com/fannshinnmiinndexi-hub/call-agent/actions/workflows/selftest.yml"><img alt="自测" src="https://github.com/fannshinnmiinndexi-hub/call-agent/actions/workflows/selftest.yml/badge.svg"></a>
  <img alt="Windows、Linux、macOS" src="https://img.shields.io/badge/self--test-Windows%20%7C%20Linux%20%7C%20macOS-3b82c4?style=flat-square">
  <img alt="PowerShell 5.1 和 7" src="https://img.shields.io/badge/PowerShell-5.1%20%7C%207-3a9f6b?style=flat-square">
  <a href="https://claude.com/claude-code"><img alt="用 Claude Code 构建" src="https://img.shields.io/badge/built%20with-Claude%20Code-d97757?style=flat-square"></a>
  <a href="LICENSE"><img alt="MIT 许可" src="https://img.shields.io/badge/license-MIT-7a7870?style=flat-square"></a>
</p>

<img alt="工作原理：调用方 Agent 把任务说明交给 runner，runner 通过适配器并行发给每个成员（Claude Code、Codex、Grok、DeepSeek 或任何其他 Agent CLI），并带着各自的会话 ID 返回每个回答。下方：/localize 找到 CLI，为每个写一个适配器，按约定测试，列出通过的成员" src="docs/images/how-it-works.svg">

版本 0.2.2（2026-12-08）。自测在 Windows、Linux 和 macOS 上通过；真实的 Agent CLI 只在 Windows 上配置和使用过。见 `tests/tested-on.md`。

**call-agents** 让一个 AI Agent 调用同一台电脑上安装的其他 AI Agent，比如 Claude、Codex、Gemini 或 Grok，就像调用自己的子 Agent 一样。调用方写一份任务说明（brief），成员在自己的 CLI 里用自己的模型和工具完成，回答再交回调用方核对。适合「换一个模型」本身就是目的的时候：独立的第二次求解、只有某个 Agent 能访问的信息源，或调用方自己不擅长的能力。任何 Agent 都可以当调用方，成员也可以任意组合。插件不带固定的 Agent 列表；`/localize` 会找出电脑上装了哪些 CLI，并逐个配置好。

**runner**（`runner/`）把任务说明发给成员，返回成员的回答和会话 ID。成员以完整权限无人值守地运行，就像用户亲自启动它一样。一次调用可以把同一份或不同的任务说明同时发给多个成员；它们并行运行，等全部完成或到达时限时，runner 返回所有回答。要继续一段对话，调用方把会话 ID 传回即可。runner 自己不留记录：每个 CLI 把会话保存在自己的主目录里。

**适配器**把 runner 连接到各个 CLI。适配器是一个小脚本，把 runner 的选项翻译成某个 CLI 的参数，并读取它的输出。runner 本身对任何具体的 CLI 一无所知。

上层是**两个 skill**。`/localize` 负责配置一台电脑：找出已安装的 CLI，为每个编写并测试适配器，把通过的成员列进名单。适配器和名单放在任何项目之外的一个文件夹里：用户主目录下的 `.call-agents`（例如 `C:\Users\<name>\.call-agents`）。要换一个文件夹，把环境变量 `CALL_AGENTS_HOME` 设为它的路径。`/call-agents` 是调用方遵循的流程：选择一个或多个成员，写任务说明，运行，需要时继续会话，最后核对回答。

## 要求

- **PowerShell。**Windows 自带 Windows PowerShell 5.1。在 macOS 和 Linux 上，请先安装 PowerShell 7（`pwsh`）。自测在 Windows 上两个版本都通过，在 Linux 和 macOS 上用 PowerShell 7 通过。
- **能运行命令、能读写文件的调用方。**没有 shell 的 Agent 无法使用这个插件。
- **一个能力足够的 Agent 来运行 `/localize`。**配置一个成员需要探查它的 CLI、编写并调试适配器。配置好以后，任何调用方都可以使用 `/call-agents`。

## 安装

把这个文件夹固定放在一个地方，然后让每个要当调用方的 Agent 能看到这两个 skill：把 `skills/call-agents` 和 `skills/localize` 链接或复制到该 Agent 的 skills 文件夹，或者在它的说明里告诉它这两个 `SKILL.md` 在哪里。skill 通过这个文件夹找到 runner，所以安装后不要移动它。最后，让任意一个调用方运行 `/localize`。以后每次安装、更新或卸载 Agent CLI，都再运行一次。

在新电脑上配置任何 Agent 之前，想先检查 runner，可以运行 `tests/selftest.ps1`。它使用一个假成员，不需要任何账号，也不产生费用。

## 更新记录
- 0.2.2（2026-12-08）：在 GitHub 上发布。`/call-agents` 的描述加上了引号，让严格的 YAML 解析器也能接受这个 skill 的 frontmatter（其中的 "the point: an" 被读成了嵌套映射）。首次通过 GitHub 工作流在 Linux 和 macOS 上运行自测：19 项全部通过。
- 0.2.1（2026-10-10）：新增假成员（`tests/fake`）和 `tests/selftest.ps1`，对 runner 做 19 项测试，不需要 Agent 账号、不产生费用；新增在 Windows、Linux 和 macOS 上运行它们的 GitHub 工作流。
- 0.2（2026-10-10）：新增 `tests/runner-tests.ps1`，用真实成员端到端测试 runner 的各个选项。约定第 6 条：脚本只用 ASCII 字符，因为 Windows PowerShell 5.1 会读错不带 BOM 的 UTF-8 脚本。验证了 PowerShell 7 在 Windows 上可用。
- 0.1（2026-10-09）：第一版。包括 runner、适配器约定及其测试，Claude Code、Codex、Grok 和 DeepSeek 的配置方法，以及两个 skill。在 Windows 11 上以 Claude 和 Grok 为调用方测试过。

## 许可

MIT，见 `LICENSE`。
