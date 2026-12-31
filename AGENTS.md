# UnrealHotUpdate

<!-- CODEGRAPH_START -->
## CodeGraph

In repositories indexed by CodeGraph (a `.codegraph/` directory exists at the repo root), reach for it BEFORE grep/find or reading files when you need to understand or locate code:

- **MCP tool** (when available): `codegraph_explore` answers most code questions in one call — the relevant symbols' verbatim source plus the call paths between them, including dynamic-dispatch hops grep can't follow. Name a file or symbol in the query to read its current line-numbered source. If it's listed but deferred, load it by name via tool search.
- **Shell** (always works): `codegraph explore "<symbol names or question>"` prints the same output.

If there is no `.codegraph/` directory, skip CodeGraph entirely — indexing is the user's decision.
<!-- CODEGRAPH_END -->

## HotUpdatePlugin 子仓库

在 `Plugins/HotUpdatePlugin/` 下工作时，遵循该子仓库的 [AGENTS.md](Plugins/HotUpdatePlugin/AGENTS.md)。插件使用说明和发布流程维护在子仓库的 [Wiki](Plugins/HotUpdatePlugin/Wiki/README.md)。

## Unreal Editor Live Coding

需要在正在运行的 `GameUpdate` 编辑器中应用 C++ 改动、执行 Live Coding 或复测修复时，先读 [unreal-editor-live-coding](.agents/skills/unreal-editor-live-coding/SKILL.md)。用技能里的 Unreal Editor MCP 流程编译，再按任务需要在 PIE 验证。

## Unreal Editor MCP

**一次任务里尽量固定用一个改场景/资产，避免在两边重复或交叉操作导致状态不一致。**
- ue-mcp 对 agent 更友好：错误处理、编译验证、参数归一化、批量/流程封装都做得更好，踩坑少；而且它能通过 epic 分类反向调用官方工具集，功能上接近 unrealmcp 的超集。
- unrealmcp 的优势是“官方、原生、更新快、工具描述写得非常细”，遇到 ue-mcp 没封装或封装不好用的领域（比如 IK Retarget、MVVM、CommonUI 调试、性能分析），直接走 unrealmcp 更顺。

