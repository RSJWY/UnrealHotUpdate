# 02 · 建立资源快照和可追溯的依赖图

[总表](README.md) · 前置 [01](01-modules.md) · 下一阶段 [03](03-patch-plan.md)

**交付**　同一次扫描产生可供编辑器、补丁分析和 CI 使用的资源事实。对旧版本只有文件记录时仍可比较。该阶段以只读比对为主。

[执行约束](EXECUTION.md) · 核对数据归属 [K1](CONTRACTS.md#k1) 和样本 [K2](CONTRACTS.md#k2)。

[02-A](#02-a) → [02-B](#02-b) → [02-C](#02-c) → [02-D](#02-d)

<a id="02-a"></a>
## 02-A　拆出输入采集

> **范围**　C/Assets 采集器、输入接口及 E/Private/Adapters 中读取打包设置的桥接，原收集器作为对照。
>
> **禁止**　不改变项目打包设置或依赖默认策略，不在后台线程加载模块、调用 AssetRegistry 或触发保存。
>
> **验收**　给出直接根与扩展项的分列结果。空收集、只有 UFS、注册表未就绪三条路径均有独立结果，超时不是空快照。

- [x] **02-A01** 对照 `FHotUpdatePackagingSettingsHelper::ParsePackagingSettings`、`CollectMapsToCook`、`CollectAlwaysCookAssets`、`CollectStagedFilesAsUFS` 和 `FHotUpdateAssetFilter`，把直接选中的根、依赖扩展和排除规则分开记录。旧默认选择范围先保持一致，新增策略放到 [06](06-chunks.md)。
- [x] **02-A02** 建议增加 `C/Private/Assets/ProjectInputCollector.cpp`。游戏线程读取打包设置、地图、AssetRegistry、插件挂载点和自定义选区，记录输入来自哪个设置或手动选择。确认注册表就绪，允许取消与超时。避免每层递归都 `SearchAllAssets`。
- [x] **02-A03** 不再从后台临时调用会加载模块或访问 UObject 的 `CollectDependenciesAndFilterEngine`。将查询结果冻结为普通值类型，后台只读文件、计算哈希和排序。对未保存的相关包提示先保存或明确使用磁盘状态，预览不得执行自动保存。
- [x] **02-A04** 拆分采集源接口，允许测试提供内存资源和直接依赖表。生产使用当前项目适配器，测试不必启动实际 Cook。

**2027-01-02 · 02-A**　`870807e / 99daead → f2ef4cd`。本阶段验证根 `D:/HU02-20270102/`，下文 `Dev`、`Sample` 等简称指副本各自的 `Saved/HotUpdateBuild/Verification/`。`Dev` 与主工程输入一致；`Sample` 独立重放 00-C 的真实源增量，临时探针仅在副本编入。新入口 `FHotUpdateProjectInputAdapter::Collect` 在游戏线程通过 `IHotUpdateProjectInputSource` 采集；冻结值保留规则、直接根原因、直接边和只遍历不入选的外部包，不在工作线程重查依赖。旧 Builder 仍走原路径，包括旧增量 Cook 的依赖收集。

> 验证 | 02-A01 | 分别在新进程运行 HU02.Base.Legacy 和 HU02.Sample.Collect，逐版 compare_inputs.py；用旧方法分查 Hard、Soft 对照 | 三版各 1/1，退出 0。直接包根 31/32/32、扩展 217/217/217、UFS 各 2，合计 250/251/251；与 W1、W2 的键、源大小和哈希差异 0。首版另列 109 个排除项，其中 67 个外部包仅遍历 | Sample/02A-legacy01 各版 legacy.json、comparison.json；Sample/02A-project02/EditorProbe/verified.json、各版 frozen.json；Project.LegacyScope
> 验证 | 02-A02 | 隔离探针 -run=HU02Inspect 冷启动三次，与编辑器逐版 pair.py；另跑 Memory.Registry、Project.PluginAndCustom | 三次退出 0，游戏线程从未全查到全查完成，130 个挂载根。两种选区共 6 对的根、扩展、类、直接边与文件一致；超时、同步迟返、取消、注册表不可用及中途重扫均非成功空结果 | Sample/02A-project02/Commandlet 各版 editor.log、verified.json，contexts.json；Dev/02A-02/Tests/Report/index.json
> 验证 | 02-A03,02-A04 | GameUpdateEditor Win64 Development；Automation RunTests 常规组含 HotUpdate.Core.Snapshot.Input；cl /Zs /Y- 独立检查 | 对照完整编译 612/612、常规 32/32；最终增量 5/5、发现/执行/通过 40/40/40，失败跳过 0，均退出 0。新增内存 5、项目 3：空、仅 UFS、缺包、脏包、后台零访问、源销毁后读冻结值均通过。独立编译 6/6，1412 项输入不变，无 Cook | Dev/02A-before/Editor、02A-before-serial/Tests、02A-02/review.json、02A-02-post/inputs.json、02A-standalone02/checks.json；Sample/02A-project02 各版 unchanged.json

**白名单范围**　显式追加 00 的三个白名单目录后为 260/261/261。多出的 10 键来自 `/Game/Startup` 下 2 个根和经引用进入的 7 个引擎资源、1 个 TestPlugin 资源；每版均与 W3/W4 首包这 10 项的源哈希和大小一致。旧最小包第一补丁只取默认范围，不能据此判定这 10 项已删除。后两版 261 是同范围扫描结果，不是重打的最小包；范围变化判定留给 03-B02。

**复测**　首轮常规测试与另一副本构建争用 `Build.bat`，停在 TurnkeySupport 超时；串行复测通过。`02A-project01/EditorProbe` 在末版才读盘，首版 Hero 和 tuning 对照失效，改为逐版当场留样。`02A-project01/contexts.json` 另发现 ControlRig 的旧类名仅在 Commandlet 出现，经 `FCoreRedirects` 解析后 `02A-project02` 两种入口一致。最终常规测试有 1 条旧空 ManifestUrl 警告。

<a id="02-b"></a>
## 02-B　统一键和记录结构

> **范围**　C/Assets 路径规范化、C/Snapshot 源记录和文件读取器。对照现有路径转换，不切换正式打包。
>
> **禁止**　不把本机绝对路径写入 Key，不把读取失败转换为大小 0、删除或空哈希。
>
> **验收**　两个不同工程根、不同枚举顺序的快照相等。冲突、越界、多点文件名、空文件与读取错误都有可定位的断言。

`FHotUpdateSourceSnapshot` 保存版本、平台、纹理格式、资产格式、收集范围摘要、记录数组、扫描完整性和诊断。每条 `FHotUpdateSourceEntry` 至少有下列字段。

| 字段 | 约束 |
| --- | --- |
| Kind + Key | Package 使用长包名，示例 `/Game/Test/Hero`。UFS 文件使用保留扩展名的挂载路径，示例 `/Game/Test/tuning.json` |
| SourceHash、SourceBytes | 复用 `UHotUpdateFileUtils::CalculateFileHash` 和原有文件大小口径。不要使用容器哈希比较源资源 |
| ClassPath、SelectionReasons | 记录类型、根规则和引用来源。旧基线无数据时为 Unknown |
| DirectDependencies | 保存目标键和 Hard / Soft 关系，明确扫描完整性。反向索引在加载后构建 |
| Placement | 区分计划归属、已核对的实际 Chunk、未知归属。旧 `source=base/patch` 不足以推断精确 Chunk |
| LocalSourcePath | 只在执行时有效。机器绝对路径不作为对比键，不写入可共享快照 |

- [x] **02-B01** 在新采集器中消除旧 `ComputeChanges` 中「找不到虚拟映射就使用绝对路径」的回退。复用包名转换函数、`FilePathToContentMountPath` 和已挂载的插件根。无法解析时给出 `UnmappedPath`，不要隐式扩展现有可打包范围。
- [x] **02-B02** 统一路径分隔符，保留规范大小写。拒绝越界、空键、冲突的同名键及同一资源映射到多个源文件。同一来源被不同规则重复选中时合并原因。不要把 `/Game/UI2` 当作 `/Game/UI` 子目录。
- [x] **02-B03** 文件读取失败、大小为负、哈希为空、计算中发生变化、注册表未就绪都属于扫描不完整。重试一次仍不稳定时报告具体键，不能当成删除。合法空文件与读取失败分别验证。
- [x] **02-B04** 先对记录键和边排序，再生成稳定序列。并行哈希按批执行，有取消检查和并发上限。输出顺序不依赖 TMap 遍历或任务完成顺序。

**2027-01-02 · 02-B**　`692bc69 / f2ef4cd → 1519a6d`。`FHotUpdateSourceSnapshotBuilder::Build` 只接收请求和冻结输入。Core 不能引用 Editor 的 `FilePathToContentMountPath`，故 `FSourcePaths` 用已冻结的 `/Game` 根复现相同映射，逐文件与旧函数对照。包按冻结长包名和实际包头位置互证；只遍历外部包不生成文件记录。目录规则的摘要不随枚举改变，显式手选键参与摘要。`MakeStableSequence` 是比较用字节序列，不是扩展文件格式。

> 验证 | 02-B01,02-B02 | Automation 的 PortableKeys、FilesAndPackages、MappingConflicts、ScopeDigest、NeverCookBoundary、CaseConflicts；dual.py 02B-pair01 在 D、E 两个工程根分别重放 00 三版 | 六个测试通过。含中文、多点 UFS、插件、地图、UI 与 UI2、手选、大小写冲突、多源、空键、越界。实盘 6 次 Commandlet 均退出 0；默认 250/251/251、加目录 260/261/261 项，全部对齐旧映射和逐项大小、哈希。两个范围各自三版摘要不变，范围之间不同 | Dev/02B-02/Tests/Report/index.json；Sample/02B-pair01/cross-root.json、HU02Scan.cpp，另一个副本 E:/Unreal/HU02Replay-20270102/Sample 下同运行号
> 验证 | 02-B03 | PartialScan、ReadRetry、DiskHashParity；locked.ps1 02B-lock02 对副本 UFS 独占只读再释放 | 负大小、缺文件、空哈希、中断及未就绪均不能生成完整快照；一次变动重读成功，连续变动两次即停。0、19、1048613 字节三种实盘输入与原函数一致。锁定 txt_pak.txt 得 FileHashFailed、0 项、无稳定序列；释放后 1 项、144 字节，内容时间不变；两个探针均按预期退出 0 | Dev/02B-02/Tests、SourceSnapshotTests.cpp；Sample/02B-lock02/checked.json、Lock 和 Release 下的 run.json
> 验证 | 02-B04 | BoundedOutOfOrder 和双根探针；GameUpdateEditor Development、GameUpdate Development/Shipping，JsonExport 与 Test-ModuleBoundaries.ps1、常规自动化、cl /Zs /Y- | 7 次读峰值 2，首批逆序，返回时在途 0；实盘并发 1 对后台 7、逆序并替换本地路径，三版两范围 6 对序列逐字节相等。编译 19/19、77/77、66/66，模块边界、Core 独立编译 21/21 通过。常规发现/执行/通过 50/50/50，失败跳过 0，退出 0；帮助 0、缺版本 1 | Sample/02B-pair01/Observed 各版 standard.bin、withDirs.bin、editor.log；Dev/02B-01/Editor、02B-02 下各目标 run.json、modules-utf8.txt、review.json、02B-standalone01/checks.json

**线程与依赖**　`CalculateFileHash` 在读错时经 `HU_LOG` 访问 ALS 的 UObject 设置。游戏线程单并发路径直接使用原函数；后台及并行批次用同样的 1 MiB 分块、流式 SHA-1 和原 `BytesToHex`，不触发该日志分支。Core 仅私有增加 `HotUpdate`（文件工具）、`Engine`（工具基类 `UBlueprintFunctionLibrary`）、`CoreUObject`（包名语法和扩展名），没有改 Runtime。默认并发 4，上限 8。

**复核**　首次外部比较器将 A 按忽略大小写排序的边与 B 的精确排序直接比较，55 条软边集合相同但顺序不同。对照侧改按相同规则排序，仍逐项核对重复数和 B 的有序性。首次锁定探针的版本参数被 PowerShell 拆分，引用完整参数后另起 `02B-lock02`。常规测试仍有 1 条旧空 ManifestUrl 警告。未切换打包或写版本目录。

<a id="02-c"></a>
## 02-C　依赖图与原因链

> **范围**　C/Dependencies 的直接边、反向索引、最短路径查询和内存图测试。
>
> **禁止**　不一次性展开所有路径，不因 visited 去掉第二个父关系，不在图层擅自决定所有边都要入包。
>
> **验收**　环可终止，共享节点只查一次但两个父节点均可见。四种依赖策略分别断言可达集合和来源。

1. 为每个根登记来源，例如 MapsToCook、AlwaysCook、指定目录、手工选中、启动必需资源。分开处理项目资产、引擎资产、插件资产和纯文件。
2. 用队列按直接依赖展开。按 `IncludeAll / HardOnly / SoftOnly / None` 过滤遍历边，同时保存发现的硬性缺失。对当前节点只查询一次，已访问节点仍保留新的反向边。禁止无界递归。
3. 对同一目标有多个来源时保留全部父边。用稳定顺序的广度优先查找生成一条最短展示路径，UI 可以展开其他来源。环只截断当前路径，不丢失整个分支。
4. `/Script` 等非文件引用单列，不能生成虚假待打包文件。引擎资源可记录为已有提供方，需核对实际首包覆盖。软引用受策略影响，不自动等价于启动必需。
5. 对硬引用目标缺失、被排除、位于不可用的延迟包，分别保留根到目标的路径。允许外部提供的项目必须能给出来源证据。无法证明时交给 03、06 判断。

- [x] **02-C01** 以 `Map → Hero → Body` 和另一个根共享 Body 的样本验证去重。添加 `A → B → A` 以及同一对节点的不同边类型，确保可终止、边完整、输出稳定。
- [x] **02-C02** 记录扫描条目数、唯一查询次数、耗时和源字节量。大图的展开只在用户请求时生成展示树，避免把所有传递路径序列化到快照。
- [x] **02-C03** 给每条关系保留起点、终点和边类型。用同一组样本检查四种依赖策略，验证最短路径在重复运行和打乱输入后稳定，且不同父边均可查询。

**2027-01-02 · 02-C**　`ec1361c / 1519a6d → 187ff8e`。`FHotUpdateDependencyGraph::Build` 在完整直接边上建立双向索引，用队列计算策略可达键及一条前驱边；查询时才生成路径。`TraceIncomplete` 只追查同一次失败采集留下的包边，不生成文件集合。`Unknown` 不补历史关系。外部证据、排除、缺失和不可用延迟包可查，图本身不判定首包已覆盖或允许发布。

> 验证 | 02-C01 | GameUpdateEditor Win64 Development；Automation 常规组含 DependencyCycle、DependencyStability、DependencyEvidence、DependencyIncomplete、DependencyUnknown、DependencyLargeGraph | 编译 5/5，发现/执行/通过 56/56/56，失败跳过 0，退出 0。环和重复边样本共 11 条唯一边，Body 的 4 条父边保留；缺失硬边可追回指定父边，取消未查目标不报缺失。独立编译 3/3 | Dev/02C-02/review.json、Tests/Report/index.json、02C-standalone/checks.json；DependencyGraphTests.cpp
> 验证 | 02-C02 | DependencyLargeGraph 在带回边和多分支的内存图上建索引，再按需查末端 | 8193 项、8193 次唯一查询、16384 条直接边、模拟源 8590983168 字节，本次建图 0.013310999 秒；最短路径 4096 跳，查询计数不变。图查询前后 B 的序列一致 | Dev/02C-02/Tests/editor.log 的 DependencyLargeGraph: ScannedEntries；Sample/02C-pair02/HU02Graph.cpp
> 验证 | 02-C03 | oracle.py 02C-reference01 从 B 的冻结序列独立逐层求距离；dual.py 02C-pair02 HU02Graph、graph_check.py 02C-pair02 | D/E 两盘各三版、两范围、全根与仅 Map 两种视图、四策略共 96 组，7144 条路径的端点、逐跳边、最短距离及逆序重建结果一致，退出 0。1.0.1 默认 1584 条直接边，IncludeAll、HardOnly、SoftOnly、None 分别可达 251/148/48/34 个文件，查询包 316/147/113/32；仅 Map 时删除内存中的 Body 记录，None 下仍可查 Map → Hero → Body 硬边 | Sample/02C-reference01/summary.json、02C-pair02/graph-comparison.json、Observed 各版的 standard-graph.json 和 standard-map.json

**复核**　`02C-01` 测试运行期间有新的测试断言写入，输入复核检出差异；`02C-pair01` 两副本也未同时包含最终的历史未知处理。验收只取上述第二轮，三副本插件源均与提交内容一致。开发副本仍有 1 条空 ManifestUrl 警告。仅 Map 和缺项观察使用真实样本的内存投影，不改动项目资产。

<a id="02-d"></a>
## 02-D　兼容读取和持久化

> **范围**　C/Snapshot 读写、Editor 的只读转换和旧版样本测试。
>
> **禁止**　不改旧文件，不自动补全未知历史依赖，不向版本目录写扩展文件。
>
> **验收**　有效扩展、缺失扩展、摘要过期、主清单损坏、重复键冲突分别验收。读完原文件内容和修改时间不变。

- [x] **02-D01** 新建 `C/Private/Snapshot/SourceSnapshotReader.cpp`。统一 `LoadBaseFileManifest` 与 `FHotUpdateDiffTool::ParseManifestFile` 对基线的解析，保留现有版本比较工具可读的输入格式。比较模式可以报告信息不足，构建模式必须具备可用的源记录与容器信息。
- [x] **02-D02** 优先确认 `filemanifest.json` 的版本、平台、`baseVersion`、`files` 和 `containers`。没有 `packageKind` 的旧首包按现有兼容逻辑识别。对旧键沿用 `SplitHashesByAssetType` 规则，无法唯一分类时报告，不自行重命名。
- [x] **02-D03** 新增可选的 `BuildInfo/SourceSnapshot.json`，见 [08](08-config-ci.md)。基础字段包括 `schemaVersion=1`、`version`、`platform`、`fileManifestHash`、`scopeDigest`、`entries`、`edges`。只有版本、平台和文件清单摘要均匹配才使用扩展信息。旧基线缺少扩展信息时允许源哈希比较，禁止用今天的依赖图伪造历史。
- [x] **02-D04** 扩展文件损坏或版本过高时警告并退回原文件清单，必须依靠历史依赖才能证明的操作明确显示 Unknown。主清单损坏、重复键冲突或平台不符要阻断构建。
- [x] **02-D05** 先在测试目录做写入和读回。05 接入临时产物目录，08 统一留档。预览默认不落盘。

**2027-01-02 · 02-D**　`c48b983 / 187ff8e → fae99b3`。两个旧入口共用 `FHotUpdateSourceSnapshotReader::Read`，Core 私有增加 `Json` 以读取 JSON 令牌、构建 DOM 和写测试扩展。比较接受 `files`、`assets` 和 `versionInfo.versionString`；补丁 Builder 在编译和 Cook 前校验主清单，源记录与后续继承的容器取自同一次读取。调整的两个 Editor 头仅涉及私有签名和上下文；没有改公开入口、Runtime、差异算法或打包工具。扩展只允许通过 `WriteTestExtension` 在自动化 GUID 目录显式新建，不能覆盖已有文件。已更新[插件 Wiki](../Plugins/HotUpdatePlugin/Wiki/PackagingAndUpdates.md)。

> 验证 | 02-D01 | 在旧版和最终版分别运行 HU02.Reader.Editor、editor_ref.py；重跑 HotUpdate.Editor.Snapshot.ReadOnlyBaseline | 两次探针各 1/1，退出 0。11 对清单的版本、四类集合、每键大小与哈希逐项一致。40 份输入中原 ValidateConfig 接受 39 份，新版接受 10 份真实清单和 chunkId、附属文件两个有效样本，另 28 份阻断构建；files-only、assets-only 各 4 项仍可比较。12 份原件及 40 份样本的 SHA-256 和修改时间不变 | Sample/02D-before01/EditorReads、02D-pair02/EditorReads 下的 observed.json 和 review.json；验证根 Inputs/source.json、state.json
> 验证 | 02-D02 | LegacyFallback、ManifestValidation、ContainerHistory；replay.py 02D-ufs01 02D-03 02D-pair02 在两个独立副本运行旧补丁命令及 UnrealPak -List、-Test、-Extract | 三项通过。W1 无扩展、W2 有扩展，1.0.1 → 1.0.2 的 CLI 及各三条工具命令均退出 0，未 Cook。两份新清单首包均为 1.0.0，注册直接基准 1.0.1，源记录 251 项，原 Pak 或 IoStore 记录完整保留，新增单 Pak 1522 字节，解出 tuning.json 25 字节与源相同。未自动写扩展 | 验证根 02D-ufs01-W1 和 02D-ufs01-W2 下 Saved/HotUpdateBuild/Verification/02D-ufs01/result.json、editor.log、ScratchOutput
> 验证 | 02-D03,02-D05 | dual.py 02D-pair02 HU02Graph HU02Read HU02EditorReads；history_check.py、graph_check.py 及 ExtensionRoundTrip、ExtensionWriteGuards | D/E 两盘各重放 W1/W2 三版、W3/W4 两版，共 20 次写入读回。每盘 2526 条文件记录、15906 条直接边；原始字节摘要、容器顺序和来源、稳定序列、图均一致，两盘扩展逐字节相同，无本地路径。缺失或禁用扩展时文件可比、关系 Unknown；拒绝覆盖和把 261 项写给 251 项主清单。两个文件读取前后内容和时间不变 | Sample/02D-pair02/roundtrips.json、graph-comparison.json、HU02Read.cpp、Observed 各版的 W*-history.json 与 W*-SourceSnapshot.json；Final/02D-clean02/audit.json
> 验证 | 02-D04 | ExtensionFallback、cli_check.py 02D-cli01 02D-pair02；旧 -run=HotUpdate -mode=patch 执行 12 次 | 平台错、重复键、JSON 损坏、缺 Ucas、直接基准错、无容器历史各退出 1，均止于配置校验。缺扩展、匹配扩展、过期、高版本、坏 JSON 及旧 IoStore 输入各退出 0、未变 251 项；三种坏扩展均警告 InvalidSnapshotExtension，无 Cook、注册或新版本。合法扩展不能挽救损坏主清单 | Sample/02D-cli01/result.json、各次 editor.log；Dev/02D-03/Tests/Report/index.json、SourceSnapshotReaderTests.cpp

**构建和回归**　UE 5.9.0 CL 61469031、Win64。`Final/02D-clean01` 全新副本 Editor Development、Game Development/Shipping 分别 628/628、77/77、66/66。补齐四个负例后 `02D-clean02` 重编 Editor 8/8，两个游戏目标均为最新，三目标退出 0；JsonExport 1219/567/518 模块，游戏仍仅含 `HotUpdate`。帮助 0、缺版本 1。Dev `02D-03` 和 Final `02D-clean02` 常规均发现/执行/通过 63/63/63，失败跳过 0，进程 0，各有 1 条旧空 ManifestUrl 警告。完整编辑器 PIE 单独 1/1，Start → 启动 UI → 手动入口 → TopDown；3 条空 URL、1 条导航警告。副本临时 INI 已恢复，1430 项输入一致。见 `Final/02D-clean02/modules-utf8.txt`、`PIE/travel.json`、`audit.json`、`02D-after-pie/inputs.json`。

**失败与修正**　`Dev/02D-red01` 旧版新增测试实际 1 项失败，平台、覆盖重复键、仅可比较的输入三条漏检；`02D-more-red01` 两项共四条失败（包头别名、无效读模式、早于首包或晚于当前基线的来源）。两次进程虽退出 0 均按报告判失败。最终版全部重跑通过。`02D-01` 编译后输入有变化未采信；`02D-standalone01` 暴露旧 Builder 对共享头的依赖，显式补齐 Kismet 和 Json 头，`02D-standalone03` 独立检查 53/53，最后再检查 11 个受影响头源 11/11（`02D-standalone04`）。`Sample/02D-pair01` 的副本探针跨文件函数误标 static 导致链接失败，仅修正探针后以 `02D-pair02` 复验。

**阶段结论**　16 项通过。00 默认范围没有未解释的缺项。正式资源采集和差异策略未切换，W3/W4 旧补丁仍会把范围缩小造成的 10 个缺项误报为删除，逐键对照见 02-A。未实测其他平台和客户端安装。03 仍需核对所选基准与注册关系、区分范围变化和删除；05、08 才接入正式扩展暂存与留档。

### 验收

| 拟新增用例 `HotUpdate.Core.Snapshot.*` | 操作与预期 |
| --- | --- |
| PortableKeys | 同一数据在不同磁盘根和输入顺序下得到同样的键、边和摘要 |
| FilesAndPackages | 地图、资产、插件路径、中文目录、带多个点的 UFS 文件正确分类，无法映射时不输出本地路径 |
| DependencyCycle | 双向边、菱形共享、多根、软引用策略和缺失目标各有断言 |
| LegacyFallback | 旧清单、过期快照均能读取已知字段，历史未知状态可见 |
| PartialScan | 中断、磁盘读取失败、重复冲突不能生成可发布状态 |

**退出与回退**　对 00 标准样本比较新旧收集集合，逐条解释差异。未解释的缺项先保持原构建路径，禁用扩展读取后旧版本仍能参与比较。
