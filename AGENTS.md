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

## 实施计划

跨工程与插件的实施计划放在根目录 [plan/](plan/README.md)。开展 HotUpdatePlugin 构建重构时，先读索引和当前阶段文档，按任务编号核对前置条件、代码现状与验收用例。计划里的目标接口和命令不代表已经实现。

推进计划时，在对应文档勾选已验证的任务，在索引记录阶段状态、验证证据、未通过项和下一步。方案改变时同步修订相关计划。实际使用方式、配置或发布流程变化时仍需更新插件 Wiki。主仓库跟踪计划，插件实现由子仓库跟踪。

### Flash 等模型执行构建重构时

以下约束只适用于按计划实施构建重构。仅审查或完善文档时不要启动构建、修改插件或勾选实现任务。用户明确指定的范围优先。

1. 先读 [执行约束](plan/EXECUTION.md)，运行 `./plan/Test-Plan.ps1` 核对进度。按 [总表](plan/README.md) 和当前小节的「范围、禁止、验收」确定边界。默认一次只推进一个小节（例如 `03-B`）。指定单项时只做该项，指定整阶段时仍逐节验证。不要自动启动 10 专项。
2. 动手前说明任务号、现状证据、拟改文件、验证方式。禁止把计划中的示例接口当成已存在的 API。只改当前任务需要的文件，保留用户改动，禁止顺便重写相邻模块、升级依赖或批量格式化。
3. 遵守 [兼容性与失败判定](plan/CONTRACTS.md)。不得通过改运行时协议、关闭校验、忽略失败、删测试或降低断言使验收变绿。未经任务授权不动正式产物、用户配置、服务器或 Git 历史。
4. 只有可复核的实际验证才允许勾选。验证失败先在范围内定位和修复，仍无法验证时保留未勾选状态，记录阻塞和恢复步骤。不得为越过阻塞而改写本规则、验收条件或检查脚本。结束前复查两个仓库的实际差异与计划进度。

## Unreal Editor Live Coding

需要在正在运行的 `GameUpdate` 编辑器中应用 C++ 改动、执行 Live Coding 或复测修复时，先读 [unreal-editor-live-coding](.agents/skills/unreal-editor-live-coding/SKILL.md)。用技能里的 Unreal Editor MCP 流程编译，再按任务需要在 PIE 验证。

## Unreal Editor MCP

**一次任务里尽量固定用一个改场景/资产，避免在两边重复或交叉操作导致状态不一致。**
- ue-mcp 对 agent 更友好：错误处理、编译验证、参数归一化、批量/流程封装都做得更好，踩坑少；而且它能通过 epic 分类反向调用官方工具集，功能上接近 unrealmcp 的超集。
- unrealmcp 的优势是“官方、原生、更新快、工具描述写得非常细”，遇到 ue-mcp 没封装或封装不好用的领域（比如 IK Retarget、MVVM、CommonUI 调试、性能分析），直接走 unrealmcp 更顺。

