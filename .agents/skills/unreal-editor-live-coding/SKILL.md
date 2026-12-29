---
name: unreal-editor-live-coding
description: 通过 Unreal Editor MCP 在打开的 GameUpdate 编辑器里编译应用 C++ 改动，并按需在 PIE 验证。用户要求 Live Coding、热编译或在当前编辑器里验证 C++ 修复时使用。
---

# Unreal Editor Live Coding

## 编译当前编辑器

1. 在工具发现中查找 `mcp__unrealmcp__call_tool` 和 `mcp__unrealmcp__describe_toolsets`。通过 `describe_toolsets` 查看 `LiveCodingToolset.LiveCodingToolset` 的当前工具。需要确认连接目标时，用 `SlateInspectorToolset.SlateInspectorToolset.Windows` 查看编辑器标题，再用 `SceneCaptureToolset.SceneCaptureToolset.ListWorlds` 核对当前关卡。
2. 调用 `IsLiveCodingReady`。如果会话启动时关闭了 Live Coding，调用同一工具集的 `EnableLiveCoding`，然后等 `IsLiveCodingReady` 返回 `true`。已在初始化时直接等待就绪。
3. 调用一次 `CompileLiveCoding` 并等待完成。若 `functions.exec` 返回运行中的 cell，用 `functions.wait` 继续等待。查看返回的 `Result` 和编译输出，确认是编译成功、无需编译还是编译失败。失败时根据具体诊断处理。

通过 `functions.exec` 调用时，三个 Live Coding 工具都用同一工具集名称，并省略 `arguments`。例如查询就绪状态：

```javascript
const result = await tools.mcp__unrealmcp__call_tool({
  toolset_name: "LiveCodingToolset.LiveCodingToolset",
  tool_name: "IsLiveCodingReady",
});
text(result.content);
```

编辑器已打开时优先走这条路径。命令行 UBT 可能遇到正在运行的编辑器持有的 `Global\LiveCoding_...` 互斥锁。MCP 不可用或未连接本项目时，说明连接情况，根据用户要的是当前会话热编译还是常规构建决定下一步。

## 在 PIE 验证改动

- 用 `EditorToolset.EditorAppToolset.IsPIERunning` 和 `SceneCaptureToolset.SceneCaptureToolset.ListWorlds` 确认编辑器和 PIE 地图。需要复测插件的启动切图时，从 `/HotUpdatePlugin/Maps/Start` 开始。确认编辑器已打开该地图后，可用 `StartPIE` 启动普通 PIE。
- 需要点界面时，用 `SlateInspectorToolset.SlateInspectorToolset` 的 `Windows`、`Observe` 和 `Snapshot` 找到控件或游戏视口。若快照只显示视口，可对它调用 `Screenshot`，再用 `Click` 的 `params.position` 按视口内的归一化坐标点击。
- 验证切图时，用 `ListWorlds` 确认 PIE 进入目标地图，再执行与修复对应的实际操作。例如点击 `Lvl_TopDown` 的可走地面并确认角色移动。通过手动「进入游戏」验证时，在结果中注明使用了手动入口。
- 完成后用 `StopPIE` 停止为本次验证启动的会话。如果调用过 `Observe`，用 `Unobserve` 清理本次观察。
