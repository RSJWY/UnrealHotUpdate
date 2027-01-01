# 01 · 拆出 HotUpdateCore，保持旧工程可用

[总表](README.md) · 前置 [00](00-baseline.md) · 下一阶段 [02](02-snapshot.md)

**交付**　可以从 Editor 目标和无人值守 Commandlet 使用的构建模块。先建立依赖边界，只搬迁不会改变反射路径的逻辑。后续阶段逐步迁移服务，禁止一次性移动整个 Public 目录。

[执行约束](EXECUTION.md) · 核对模块边界 [K1](CONTRACTS.md#k1)。

[01-A](#01-a) → [01-B](#01-b) → [01-C](#01-c) → [01-D](#01-d)

<a id="01-a"></a>
## 01-A　建立模块骨架

> **范围**　P/HotUpdatePlugin.uplugin、C 模块骨架与加载测试、E/HotUpdateEditor.Build.cs、E/Private/HotUpdateEditor.cpp 的命令行 UI 守卫。
>
> **禁止**　不移动任何反射声明，不迁移 Builder，不将 Core 注册为 Runtime。
>
> **验收**　先完整编译 Editor，运行 -help 和 HotUpdate.Core.Module.Load，再确认游戏目标未带入新模块。普通编辑器菜单只注册一次。

- [x] **01-A01** 在 [HotUpdatePlugin.uplugin](../Plugins/HotUpdatePlugin/HotUpdatePlugin.uplugin) 增加 `HotUpdateCore`，初始 `Type=Editor`、`LoadingPhase=Default`。保留 `HotUpdate` 的 Runtime / PreDefault 和 `HotUpdateEditor` 的 Editor / Default。检查宿主项目是否有同名模块。
- [x] **01-A02** 新建 `C/HotUpdateCore.Build.cs`、`Public/HotUpdateCore.h`、`Private/HotUpdateCore.cpp` 和独立日志类别 `LogHotUpdateCore`。模块启动只注册必要的服务或日志。不要打开窗口、扫描全项目或触发注册表迁移。
- [x] **01-A03** 初始公开依赖只列公开头确实需要的 Core、CoreUObject、Engine、HotUpdate。Json、JsonUtilities、Projects、PakFile、AssetRegistry、UnrealEd、DeveloperToolSettings 等按实现引入。不要将 ContentBrowser、ToolMenus、MainFrame、Slate 控件引入 Core。
- [x] **01-A04** 在 `E/HotUpdateEditor.Build.cs` 先私有引用 Core。若编辑器公共头直接暴露 Core 类型再转为公开依赖，优先前置声明。保留编辑器直接使用的 Runtime 依赖。Runtime 不允许反向引用 Core 或 Editor。
- [x] **01-A05** 处理 `E/Private/HotUpdateEditor.cpp` 的 `StartupModule / ShutdownModule`。当前启动时直接初始化样式、菜单和 Tab。Commandlet 中跳过 UI 注册，关闭时只注销确实注册过的对象。保留命令类的加载，不把整个模块改成 EditorNoCommandlet。
- [x] **01-A06** 加一个不依赖 Slate 的自动化用例 `HotUpdate.Core.Module.Load`。验证命令行启动能加载服务，游戏目标编译不需要构建模块。

```text
HotUpdateEditor    Slate、面板状态、旧 UCLASS 入口、反射配置转换
   ├─ HotUpdateCore    纯数据、资源分析、构建执行、校验、报告
   │     └─ HotUpdate  共享清单模型、路径安全、文件完整性
   └─ HotUpdate        编辑器直接使用的运行时 API
```

**2027-01-02 · 01-A**　主仓库 `94fe72d`，插件 `7e7c655 → 7d79611`，UE 5.9.0 CL 61469031。下文 A–C 的运行号相对 `D:/HU01-20270102/Dev/Saved/HotUpdateBuild/Verification/`。独立副本不共享主工程 Saved 或 Intermediate。骨架公开头只用 Core 的日志声明，暂不引入其余依赖；Editor 为后续转发私有引用 HotUpdateCore。图中 Core → HotUpdate 是后续按需使用的依赖，并非骨架已引入。

> 验证 | 01-A01,01-A02,01-A03,01-A04 | 检查宿主与插件声明，Build.bat GameUpdateEditor Win64 Development -WaitMutex，前后 -Mode=JsonExport 对比依赖 | 无重名；完整构建 602/602 退出 0，三个插件 DLL 齐全。Editor 1218→1219 个模块，仅新增 Editor/Default 的 HotUpdateCore，仅依赖 Core；HotUpdateEditor 私有增加该项，Runtime 依赖不变。1389 个输入核对一致 | 01A-before、01A-01 的 GameUpdateEditor-Development.json；01A-01/Editor/build.log、boundary.json；01A-after/inputs.json
> 验证 | 01-A05 | UnrealEditor-Cmd -run=HotUpdate -help；另以 -ExecutePythonScript 进入普通编辑器，查找两个 ToolMenu 并执行 obj dump | 两次退出 0。帮助进程加载 Core、跳过 UI，菜单注册 0 次；归一化日志路径和启动开关后与 00-B 命令日志 54 行一致。普通编辑器注册 1 次，工具菜单 HotUpdateTools、工具栏 HotUpdateToolsToolbar 各 1 项。两次均正常注销退出 | 01A-01/Help/editor.log、Menu02/editor.log、boundary.json
> 验证 | 01-A06 | Automation RunTests HotUpdate.Core.Module.Load；Build.bat GameUpdate Win64 Development -WaitMutex -NoUBA 并核对目标清单 | 自动化发现/执行/通过 1/1/1，失败和跳过 0，TestExit 0。游戏完整编译 77/77 退出 0，567 个模块与迁移前相同，插件仅 HotUpdate | 01A-01/Load/Report/index.json、Development/build.log、GameUpdate-Development.checked.json

<a id="01-b"></a>
## 01-B　处理反射、日志和旧头文件

> **范围**　E/HotUpdateUtils 的路径函数、C/Paths 与对应转发头和兼容测试。其余旧类型只核查引用。
>
> **禁止**　不得直接挪动 HotUpdateEditorTypes.h、添加大范围 Redirect 或重排已有枚举。
>
> **验收**　固定旧目录、新目录、自定义目录和同名跨平台记录，比较迁移前后的只读查找结果。打开旧面板没有丢失配置或类型。

[HotUpdateEditorTypes.h](../Plugins/HotUpdatePlugin/Source/HotUpdateEditor/Public/HotUpdateEditorTypes.h) 有较多 `UENUM(BlueprintType)`、`USTRUCT(BlueprintType)`。直接移到新模块会改变 `/Script/HotUpdateEditor` 下的类型标识。首轮采用下表策略。

| 现有类型或文件 | 放置与兼容方式 |
| --- | --- |
| `UHotUpdateEditorSettings`、`UHotUpdateCommandlet` | 仍在 Editor，保持设置节名和 `-run=HotUpdate` 可发现。只将解析后执行逻辑交给 Core，检查命令行下不会初始化窗口 |
| `FHotUpdatePatchPackageConfig`、`FHotUpdateCustomPackageConfig`、`FHotUpdateBaseVersionBuildConfig` | 原声明保留，分别通过一个适配器转为新请求。现有枚举、默认值、委托、输出返回值逐字段映射 |
| `EHotUpdatePlatform` | 注册表按整数保存。固定 Windows=0、Android=1、IOS=2、Linux=3，不重排。Core 使用显式映射表，未知值给错误 |
| `FHotUpdateDiffReport`、`FHotUpdateEditorVersionInfo` | 初期保留旧反射类型。Core 使用不同名的普通 C++ 数据，边界转换。保留旧版本树逻辑 |
| `HotUpdateEditor.h`、`HotUpdateNotificationHelper`、`HotUpdateEditorStyle` | UI 只在 Editor。旧业务文件依赖编辑器日志的地方改为 Core 日志或诊断，不将通知服务透传进 Core |
| 普通函数与不依赖反射的类 | 按职责迁移实现，跨模块符号使用 `HOTUPDATECORE_API`。如旧头仍被外部引用，保留转发头或薄包装，避免两份实现 |

- [x] **01-B01** 在主项目和插件搜索 `/Script/HotUpdateEditor`、`HotUpdateEditorTypes.h`、配置键、反射类型及外部引用。记录仍有消费者的入口。对旧版编辑器设置、蓝图加载、面板恢复做一次冒烟验证。
- [x] **01-B02** 对照迁移前后 `/Script/HotUpdateEditor` 下的类型清单，逐项核对枚举数字和配置节。若发现必须移动反射类型，另列 Core Redirects、配置迁移、旧资产加载和重新保存测试，本轮禁止批量改模块名。
- [x] **01-B03** 第一批仅提取无 UI、无 Editor 类型的路径与版本目录计算服务，保留 `HotUpdateUtils` 转发。验证默认、指定根、旧 `HotUpdateVersions` 和 `BaseVersionBuilds` 根的查找顺序。预览应使用只读入口。

**2027-01-02 · 01-B**　`36dfba3 / 7d79611 → 8cbeb6b`。迁移前 24 个文件包含旧类型头，52 个文件引用反射类型，20 个文件使用 `HotUpdateUtils`，均在 Editor 内。消费者包括 Commandlet、三类 Builder、VersionManager、IoStoreBuilder、设置与 Widgets。五个 `HotUpdate.LastUsed.*` 面板节仍使用 `GEditorPerProjectIni`。496 个资产和地图未检出旧模块字面路径；蓝图冒烟只证明现有资产可加载，不声称它们引用了 Editor 类型。

> 验证 | 01-B01,01-B02 | 扫描主项目、四个插件及配置；在迁移前后编入同一隔离探针，Automation RunTests HU01.Compat.Probe，compare_legacy.py 比对 | 两次各发现/执行/通过 1/1/1，退出 0。139 项观测无差异，含 33 个注册类型、34 个枚举值（含 MAX）、15 个配置字段和 Editor/Plugins/HotUpdate。平台仍为 0/1/2/3。BP_TopDownCharacter、BP_DoorFrame 蓝图及生成类加载成功，旧设置 7/1701 和更新面板版本 7.1.9、自定义输出、非首项基准 7.1.0 均恢复，能选择自定义根及 Android_ASTC | 01B-before02 和 01B-compare01 的 consumers.json、observed.json、audit.json、Probe/Report/index.json、HU01LegacyProbe.cpp
> 验证 | 01-B03 | 编译 GameUpdateEditor Win64 Development；Automation RunTests HotUpdate.Core+HotUpdate.Editor.Paths+HotUpdate.Editor.Compatibility+HotUpdate.Editor.VersionManagement+HotUpdate.Editor.ReleaseOrganization；去除临时探针后复查 -run=HotUpdate -help | 纯插件构建 10/10，发现/执行/通过 13/13/13，失败、跳过、警告均 0，帮助退出 0。默认查找顺序为 Versions、HotUpdateVersions、Base、BaseVersionBuilds，显式根不回退；同名四平台与纹理目录、空版本、越根、非法平台和旧前缀边界通过。15 份夹具哈希未变，未迁移旧表 | 01B-01/Editor/build.log、Paths/Report/index.json、RestoredEditor/build.log、Help/editor.log；01B-compare01/audit.json、fixtured.json

<a id="01-c"></a>
## 01-C　确定贯穿各阶段的输入与结果

> **范围**　C/Public/Build 的纯数据与工具接口、E/Private/Adapters 的转换器和转换测试。
>
> **禁止**　不让 Core include 编辑器类型，不在转换函数中扫描资产、调用打包程序或改写配置。
>
> **验收**　三类请求均有逐字段对照。已收集为空与未收集可区分，Skip 与 Incremental 同时提供时符合旧入口优先级。

建议在 `C/Public/Build/` 下增加下列类型。名称供后续文档引用，真实代码以仓库现有同义类型优先。类型不应携带 UObject 或面板引用。

| 数据 | 最小字段 | 谁能修改 |
| --- | --- | --- |
| `FHotUpdateBuildRequest` | Kind、TargetVersion、ParentVersion、BaselineFile、Platform、TextureFormat、OutputRoot、CookMode、ContainerMode、可选的选择规则和分包参数 | Editor 或 CLI 适配器组装，校验后冻结 |
| `FHotUpdateBuildContext` | RunId、冻结请求、ResolvedPaths、原始首包版本、SourceSnapshot、Diff、Plan、工具执行状态、产物集合 | 本次构建执行器拥有，步骤只写本步骤输出 |
| `FHotUpdateDiagnostic` | Code、Severity、Step、ResourceKey、Message、Remedy | 服务生成，UI 和日志按 Code 展示，不解析本地化文本 |
| `FHotUpdateBuildOutcome` | Status、Diagnostics、Artifacts、ReportPath、ParentVersion、RootBaseVersion、阶段耗时 | 最终一次性返回，旧结果由适配器生成 |

**选项解析表**

| 旧值 | 目标处理 |
| --- | --- |
| `BaseVersion` 和 `BaseFileManifestPath` | 作为直接基准请求，实际首包从基线解析。不得在执行中改写传入 Config |
| `bSkipCook / bIncrementalCook` | 兼容旧入口时 Skip 优先，其次 Incremental，否则 Full。新预设只接受单个枚举值 |
| `bSkipBuild` | 只影响项目编译，不跳过分析、产物验证或清单校验 |
| `bSynchronousMode` | 属于执行方式，不写入业务预设或资源指纹 |
| `PreCollected* / AssetPaths / NonAssetPaths` | 区分显式选择、已完成收集的空列表和未收集。不能用数组长度判断是否需要再次扫描 |
| `IoStoreConfig`、自定义包名称、优先级 | 传递可复现的非敏感参数。敏感配置由本机解析，禁止写入报告 |

- [ ] **01-C01** 建立 `E/Private/Adapters/` 中的请求和结果转换。每个旧字段标注「直接映射 / 推导 / UI 专用 / 暂未支持」。不支持的有效选项必须显式诊断，不静默丢弃。
- [ ] **01-C02** 尚未迁移的工具若仍依赖 Editor 反射类型，由 Core 定义窄接口，Editor 创建适配对象并在启动单次任务时传入。例如 Core 传入普通容器请求，Editor 适配到 `FHotUpdateIoStoreConfig`，调用原生成器后返回文件记录。工具实现独立后再移除中间转换，禁止 Core 直接包含旧 Builder 头。
- [ ] **01-C03** 对 Windows、Android 纹理配置、Shipping、默认路径、用户路径、空的非资产列表、只选非资产分别做往返测试。用同一份显式配置从面板与 CLI 入口构造等价请求。

<a id="01-d"></a>
## 01-D　迁移边界与验收

> **范围**　模块依赖测试、编译报告和 01 已改文件的最小修正。
>
> **禁止**　不引入扫描、预览或提前切换正式构建，不把 Live Coding 成功当完整 UHT 通过。
>
> **验收**　保留三个目标配置的完整构建、旧命令行、旧工程反射加载、版本树与旧打包入口结果。

| 后续阶段 | 迁移源 | Core 中的职责 |
| --- | --- | --- |
| 02–03 | `AssetFilter / PackagingSettingsHelper / DiffTool / Utils` | 采集输入、依赖边、差异与计划。图标、展示文本留在 Editor |
| 04–05 | 三个 Builder、`PackageHelper / IoStoreBuilder / VersionManager` | 流程、原生工具包装、核对、提交。旧 Builder 仅适配外部调用 |
| 06–08 | `ChunkManager / Commandlet / Widgets` | 分包决策、预设解码、报告。原本的交互逻辑不移入 Core |

- [ ] **01-D01** 运行 Editor Development、游戏 Development 和 Shipping 编译。检查构建日志与游戏目标模块清单，确认新模块没有进入游戏。再运行 `-run=HotUpdate -help` 和 00 的测试。
- [ ] **01-D02** 关闭 Unity Build 或通过独立编译验证头文件依赖，检查 Core 的 Public 头无 Editor 私有路径，检查日志声明和符号导出无重复。
- [ ] **01-D03** 确认旧注册表不改写平台数值，旧面板可以选择基准，命令行仍进入原模式。该阶段尚未切换打包执行路径。

**回退**　若有反射资产无法打开，先恢复原类型所在模块和声明，再撤销对应的调用迁移。保留已有测试和只读模块骨架，不通过重存用户资产来掩盖兼容问题。
