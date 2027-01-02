# 03 · 差异计算与补丁预览

[总表](README.md) · 前置 [02](02-snapshot.md) · 下一阶段 [04](04-pipeline.md)

**交付**　纯数据入口 `AnalyzePatch(Request, Baseline, Current, Graph)` 产生差异、诊断和拟执行计划。调用它不编译、不 Cook、不写构建目录、不注册版本。测试可用伪执行器证明外部调用次数为零。

[执行约束](EXECUTION.md) · 核对 [K2 资源键与版本](CONTRACTS.md#k2) 和 [K3 失败判定](CONTRACTS.md#k3)。

[03-A](#03-a) → [03-B](#03-b) → [03-C](#03-c) → [03-D](#03-d)

<a id="03-a"></a>
## 03-A　明确版本身份

> **范围**　C/Planning 的基准解析、C/Paths 只读查询与测试。E/HotUpdateVersionManager 只可增加无写入查询适配。
>
> **禁止**　不调用会迁移注册表的读取链，不从路径名猜版本，不混淆 Parent 与 Root。
>
> **验收**　按 K2 验证 1.0.2 的三种版本身份。显式错误文件不能回退自动查找，无本地注册记录的合法基线仍可解析。

- [x] **03-A01** 将 [现有补丁 Builder](../Plugins/HotUpdatePlugin/Source/HotUpdateEditor/Private/HotUpdatePatchPackageBuilder.cpp) 中 `LoadBaseFileManifest`、`ExtractVersionFromManifest` 和 `BuildAndRegisterManifest` 的基准解析收敛到一处。只读查找现有路径，避免预览调用会顺带保存迁移结果的 `LoadVersionRegistry`。
- [x] **03-A02** 显式指定基线时必须使用指定文件。不存在、不可读或不匹配时失败，不偷偷搜索别的版本。自动查找保留新旧目录顺序。版本通过现有 `FHotUpdateVersionInfo::FromString` 校验，禁止以字符串字典序比较版本。
- [x] **03-A03** 从请求、文件和注册表交叉确认平台、目标版本、基准版本、资产格式。显式指定的可移植基线允许没有本地注册记录。若记录存在且关系冲突、跨平台、成环或目标等于基准，要给出可操作错误。
- [x] **03-A04** 解析不修改传入请求。以链式补丁为例，下表是必须用测试锁定的映射。

| 1.0.2 的数据 | 值 |
| --- | --- |
| ParentVersion、所读基线的 `version.version` | 1.0.1 |
| 新注册表记录的 `baseVersion` | 1.0.1 |
| RootBaseVersion、新 `manifest.json` 和 `filemanifest.json` 的 `baseVersion` | 1.0.0 |
| 继承的最小包容器、第一补丁容器、本次新容器的 `version` | 分别为 1.0.0、1.0.1、1.0.2 |

**2027-01-02 · 03-A**　主仓库 `82a2bea`、插件 `fae99b3 → 9d4b92c`。下文各运行号相对 `D:/HU03-20270102/<副本>/Saved/HotUpdateBuild/Verification/`。`FHotUpdatePatchBaselineResolver::Resolve` 是预览的唯一基准解析入口，复用 02-D 的 Build 读取模式。实际 `ExtractVersionFromManifest` 在 Utils 而非 Builder，插件内无调用；按本节边界不更换正式构建、注册和 CLI 入口。注册表没有独立格式字段，不能用 `utocPath` 推断；保留清单资产格式和请求模式，待 03-C 按变更类型判定。

> 验证 | 03-A01,03-A02 | Dev 执行 `python -B check.py 03A-01`，Sample 在 `HU03.Baseline.Core` 运行前独占锁定显式文件，释放后另起进程复测 | Editor 5/5、常规发现/执行/通过 69/69/69，失败 0，退出 0；Baseline 六项覆盖四层目录和三处表。实盘两轮各执行 50 例，阻断 15→14，仅锁定项从 InvalidManifest 恢复；无效、缺失及错版显式文件均未改读有效默认文件。旧表未迁移 | Dev `03A-01/review.json`、`03A-standalone02/checks.json`（无 PCH 3/3）；Sample `03A-resolve01/Locked/lock.json`、`03A-resolve01/checked.json`
> 验证 | 03-A03,03-A04 | `HU03.Baseline.Old` 对照旧 ValidateConfig，`python -B audit_A.py 03A-resolve01` 核对 W1–W4 共 10 份真实清单、注册表和附属文件；运行 `HotUpdate.Core.Plan.Baseline` | 旧校验放行同版、倒序及 1..2；新解析按数值拒绝并拦截跨平台、跳过历史来源及成环。每轮自动、显式、无表三种读取共 30 例身份一致，请求未变。W1/W2 的 1.0.2 双清单根为 1.0.0、注册直接基准为 1.0.1；W3/W4 仅核对已有来源并验证新来源映射，未生成实包。两轮探针各 1/1，退出 0 | Sample `03A-control01/Observe/old.json`、`03A-resolve01/Observe/resolved.json`；`C/Private/Tests/PatchBaselineResolverTests.cpp` 的 Chain、Versions、HistoricalOrigins

<a id="03-b"></a>
## 03-B　单一差异算法

> **范围**　C/Diff 纯比较器、差异分类、E/HotUpdateDiffTool 只读适配与同源比较测试。
>
> **禁止**　不调用 Cook、注册、UI 保存或真实发布。不能通过清空 Deleted、缩小范围、只测 Added 来得到成功。
>
> **验收**　用 K2 的精确键集对照。只删、混删、排除、读失败、无变化五类分别检查原因码，不能只断言总数。

- [x] **03-B01** 把 `HotUpdateUtils::CalculateAssetDiff` 的集合比较提取为无 I/O 的 `CompareSnapshots`。基准和当前条目以规范键作并集，独立产生 Added、Modified、Unchanged 和缺失候选。稳定排序。旧的 `CompareManifests` 走同一算法，路径和版本显示分开。
- [x] **03-B02** 先核对扫描完整性与收集范围。键从范围消失不等于从磁盘删除。范围变化标为 `OutOfScope`，文件状态无法核实时为 `Unknown`。已确认删除才归入 Deleted。旧基线没有范围摘要时，只针对缺失键逐项追查，不能把全部旧清单拒之门外。
- [x] **03-B03** 依赖边变化单独记录 `DependencyChanged`。历史未知时不报假变化。相同源哈希但依赖或 Cook 条件可能改变输出时，标记待复核，提供扩大 Cook 范围的依据。没有确证不能只按依赖边变化自动重发所有上游资产。
- [x] **03-B04** 新增与修改展示旧值、新值、源大小、原因和依赖路径。分别统计「实际将打包的源字节总和」「相对基线增减」「预计需要 Cook 的包数」。同键去重，删除不抵扣本次下载量。没有实测数据时不显示压缩后大小。

### 缺失与删除的第一版策略

| 情形 | 结果 | 后续动作 |
| --- | --- | --- |
| 无差异且无阻塞诊断 | NoChanges | 预览可查看，构建正常退出，不写新版本、不生成空补丁 |
| 仅删除 | Blocked / DeletionUnsupported | 列出旧路径和引用，恢复资源或发布新首包 |
| 新增、修改和删除混合 | Blocked / DeletionUnsupported | 可以查看增改清单，禁止静默忽略删除再发布 |
| 重命名 | 旧键删除、新键新增 | 如果哈希相同提示可能改名，不自动认定重定向已完成 |
| 规则排除旧文件 | Blocked / ScopeChanged | 显示排除规则和旧键，恢复范围或重新建立首包 |
| 源读取失败、旧文件无法解释 | Blocked / IncompleteScan | 展示失败原因和重扫入口，不能落入无变化分支 |

这是拟新增的保守发布策略，实施前先完成 00 的回归样本。历史版本比较仅显示结论，不限制打开或导出。首轮不承诺通过删除清单项、空包或覆盖文件让旧 Pak/IoStore 资源失效。

**2027-01-02 · 03-B**　主仓库 `d9d5144`、插件 `9d4b92c → fc4981c`。`HotUpdateDiff::CompareSnapshots` 只读冻结值；采集侧为缺失规范键提供证据，不能把空结果当成已核实删除。`bHistoryOnly` 只输出历史清单的四类差集，状态 `Compared` 不授权发布。旧 Builder 仍直接依赖 `HotUpdateUtils::CalculateAssetDiff`，所以只将该方法改为兼容转发，保留原枚举范围、输出次序、追加语义和描述，不在正式打包时启用阻断策略。

> 验证 | 03-B01,03-B02 | Dev `python -B check.py 03B-02`；Sample 旧版与新版 `HU03.History`，`python -B audit_B.py 03B-history02 03B-unit03` | Editor 5/5，常规发现/执行/通过 75/75/75，失败 0；新版探针 3/3，退出均为 0。70 对历史清单 14006 行及 122 组旧 API 的分类、哈希、大小与原值一致；无版本号不再展示路径。W3/W4 各 10 个缺失键：旧表无证据 Unknown，逐键确认范围后 OutOfScope，恢复范围 259 未变、删除 0。仅删、混删和同哈希改名均阻断，读错或截断不算删除 | Dev `03B-02/review.json`、`03B-unit03/checks.json`（独立 8/8）；Sample `03B-before01`、`03B-utility01`、`03B-history02/Observe/adapter-checked.json`、`03B-history02/checked.json`
> 验证 | 03-B03,03-B04 | `HotUpdate.Core.Diff`、`HU03.History.Diff` 对照 02-D 扩展、逆序输入和无扩展历史，另改边、Cook 条件和 Body 源记录 | W1/W2 三组 K2 增改源字节/相对增量/变更 UE 包数分别 36354/+10812/2、25/0/0、36379/+10812/2；仅删 tuning 为 0/−25/0。Hero 仅变边时单列 DependencyChanged 和复核，不重发；旧边未知不报变化。修改 Body 可查 Hero → Body。相同键数但边过期的图、状态与类型不符均阻断 | Dev `03B-red01/Tests/Report/index.json`、`03B-02/Tests/Report/index.json`；Sample `03B-history02/Observe/diff.json`（51 组，含完整工程和五键投影）

<a id="03-c"></a>
## 03-C　构造 `FHotUpdatePatchPlan`

> **范围**　C/Planning 的补丁计划、提供方、摘要与复核。外部执行依赖用计数替身。
>
> **禁止**　不依赖后续 Pipeline 才能分析，不把所有 Cook 依赖并进入包集合，不信任任意外部文件路径。
>
> **验收**　Hero 变更不导致 Body 重新入包。UFS-only 的 Cook 集合为空。变更源、范围或基线后旧摘要失效，换磁盘根仍一致。

| 字段 | 生成规则 |
| --- | --- |
| Identity | TargetVersion、ParentVersion、RootBaseVersion、平台、有效容器模式 |
| CookMode / PackagesToCook | Full 用明确的全量标志，Incremental 为新增和修改的 UE 资产及所需依赖，Skip 只检查缓存。纯 UFS 变化选择 None，不用空数组隐含全量 |
| PackagesToPack | 变更的 UE 包及经核实缺少提供方、可合法补入的依赖。每项记录理由 |
| FilesToPack | 新增和修改的非资产挂载键，不送入 UE Cook |
| InheritedContainers | 来自直接基线的可下载容器，保留所有必要文件、版本和原次序 |
| RequiredCookOutputs | 执行前能确定的主文件、适用的伴随文件和格式元数据。Cook 后补充实际清单，未预期的变化转为诊断 |
| Estimates / Diagnostics | 估算口径、未知项、警告和阻断错误 |
| InputDigest / PlanDigest | 输入摘要和稳定计划摘要，供预览复核与 CI 比较 |

- [x] **03-C01** 对每个引用目标记录提供方，区分首包已提供、历史容器已提供、本次新增、引擎已提供或未知。已有且未改的依赖可以参加 Cook，默认不重复打包。无法证明必需依赖可用时不要继续。
- [x] **03-C02** 变更 UE 资产时校验 `version.assetFormat` 与目标格式，缺省按现有旧清单兼容分支提供诊断并要求验证。纯非资产补丁允许 Pak，仍保留原链的 UE 资产格式。自定义包不假设存在版本基线。
- [x] **03-C03** `InputDigest` 包括规范化的有效配置、版本、平台、引擎与构建选项、基线内容、范围和源记录、依赖边。`PlanDigest` 额外包含步骤选择与入包、继承和分配决策。排序后以固定编码计算。排除时间、RunId、机器根路径与 UI 状态。输出路径和缓存存在性单独复核。
- [x] **03-C04** 实现预览后构建所需的复核函数，以单测模拟点击，重新采集并复核，包含新出现的文件。摘要变化返回 `PlanStale` 并显示差异，需刷新预览。执行期间发现输入变动时中止提交。直接命令行构建可在同一次调用分析并执行，不信任外部 JSON 所列的任意文件路径。
- [x] **03-C05** 对 K2 的三组比较逐一验证实际 Cook 模式、UE 入包键、UFS 入包键和历史提供方。检查只读预览没有隐式调用版本迁移、写设置或触发外部进程。

**2027-01-02 · 03-C**　主仓库 `6bde415`、插件 `fc4981c → 0819db0`。`HotUpdatePlanning::AnalyzePatch` 只消费请求、已解析基准、当前快照、同次的图和可选核实事实。`RevalidatePatch` 重新采集后计算新计划，在 `BeforeBuild`、`BeforeCommit` 分别核对本机输出与适用的 Cook 记录。只接受复核后返回的 `Ready` 作为后续执行依据。没有引入外部计划导入、正式构建或提交逻辑。

> 验证 | 03-C01,03-C02,03-C05 | Dev `python -B check.py 03C-03`、`HotUpdate.Core.Plan.Analysis`；先用 UnrealPak 只读列包，再在 Sample 两盘运行 `HU03.Planning.Projections` | Editor 4/4、常规发现/执行/通过 82/82/82，失败 0、退出 0。W1–W4 用 00 的五键投影和实物提供方：首个补丁增量 Cook Body/Hero/Icon，只打 Hero/Icon；链式第二补丁仅 tuning.json，None、Pak、原资产格式不变；直接 0→2 同时入这三项。最小包 Body 来自历史 Chunk 1，链式 Hero 来自第一补丁。缺证据、格式不符及未知未核实均阻断。各盘 106 组中 Ready 83、NoChanges 4、Blocked 19，测量区内子进程增量 0、22 项配置与目录无变化 | `D:/HU03-20270102/Evidence/03C-list01/facts.json`（19 次列包、28 个文件）、`C-inputs.json`；Dev `03C-modules01/script-providers.json`、`03C-unit03/checks.json`（独立 6/6）；Sample `03C-pair03/checked.json`、`DiskD/guard-Plans.json`
> 验证 | 03-C03,03-C04 | Sample `python -B planprobe.py all 03C-pair03 03C-03`、`python -B audit_C.py 03C-pair03 03C-unit03`，从 00-C 源增量重新枚举并读取，另盘改变时间戳和枚举顺序 | D、E 各发现/执行/通过 2/2/2，退出 0。每盘两关口、Incremental/Skip 共 116 次复核：80 PlanStale、10 本机输出或缓存阻断、26 Ready。新增文件重新枚举到 6 键，同长改写、范围、引擎、边、选项和基线变化均失效；篡改的路径不交给本机核验。两盘全部计划和复核结果一致。改输出根不影响可移植摘要，仍单独检查 | Sample `03C-pair03/DiskD`、`DiskE` 下 `plans.json`、`refresh.json`、`guard-Refresh.json`；Dev `03C-03/Tests/Report/index.json`

这里的实物核对限于 00 的五个源键、两个引擎资产和两个脚本模块，未以源文件清单冒充整包提供方清单。W3/W4 的 1.0.2 是根据 00 增量分析的计划，不是已生成的版本。缓存和提交关口由可计数的核验替身模拟，不代表真实执行验收。

<a id="03-d"></a>
## 03-D　先跑纯逻辑用例

> **范围**　C/Private/Tests 的 Plan 测试、03 的必要修正、预览前后副作用记录。
>
> **禁止**　不在本节接入正式 Builder 或修改 UI。测试不得给被测函数预先填好期望计划。
>
> **验收**　下表每行至少有真实输入、结果断言和未调用项断言。执行前后比较 K3 中的受保护目录和配置。

| `HotUpdate.Core.Plan.*` | 样本 | 断言 |
| --- | --- | --- |
| AddModify | 00 中 1.0.0 → 1.0.1 | 新增 Icon、修改 Hero，Body 已有，入包 2，未变 3 |
| ExternalOnly | 1.0.1 → 1.0.2 | 仅 tuning.json，Cook 调用 0，旧容器保留，Root 和 Parent 不同 |
| NoChanges | 输入不变 | NoChanges，无产物、无新注册 |
| DeleteOnly / MixedDelete | 仅删、删改、重命名 | 均阻断，错误可定位，比较仍能查看 |
| ScopeOrReadFailure | 排除、文件被锁、快照截断 | 不将范围变化或失败计作已删除 |
| FormatMismatch | IoStore 首包，新增 UE 资产但选择 Pak | 阻断。仅 UFS 的对照组可继续 |
| PreviewReadOnly | 注入计数器并比较关键目录前后摘要 | 构建进程、注册写入、INI 修改、发布输出均为 0 |
| Stale | 预览后改内容、基线、规则、增加文件 | 均拒用旧计划。仅调面板列宽不影响计划 |

- [x] **03-D01** 为本节表中所有数据行建立可重复的测试，保留实际测试全名和每行的关键断言。无变化与删除都可能没有待打包文件，必须分别断言最终状态。
- [x] **03-D02** 对预览注入可计数的编译、Cook、打包、版本写入替身。旧目录与新目录分别取前后清单，显式输出报告之外均不得写入。
- [x] **03-D03** 对同一组基线分别从比较适配器和预览入口执行。输出只在一边出现的键、对应原因和修正证据，无法解释时不切换调用方。

**切换条件**　对现有可比较样本，旧比较面板与新比较服务的四类数目需逐键核对。未解释差异禁止接到正式构建。回退仅撤掉读取新计划的适配器，保留负例。

**2027-01-02 · 03-D**　主仓库 `0895d70`、插件 `0819db0 → 966fdcd`。共享夹具只准备输入，保留 A 和 C 原有 13 个测试体。`FRun` 的正控用生成的计划调用替身，再隔离检查每次预览。Core 不反向依赖 Editor，实际 `FHotUpdateDiffTool` 对照在 Sample 另行运行。

以下 9 个新增测试按上表顺序注册于 [PatchPlanTests.cpp](../Plugins/HotUpdatePlugin/Source/HotUpdateCore/Private/Tests/PatchPlanTests.cpp)，`DeleteOnly`、`MixedDelete` 分别执行：

```text
HotUpdate.Core.Plan.AddModify
HotUpdate.Core.Plan.ExternalOnly
HotUpdate.Core.Plan.NoChanges
HotUpdate.Core.Plan.DeleteOnly
HotUpdate.Core.Plan.MixedDelete
HotUpdate.Core.Plan.ScopeOrReadFailure
HotUpdate.Core.Plan.FormatMismatch
HotUpdate.Core.Plan.PreviewReadOnly
HotUpdate.Core.Plan.Stale
```

> 验证 | 03-D01,03-D02 | 干净 Final `python -B check.py 03D-clean01 final targets help`，另跑 `Automation RunTests HotUpdate.Core.Plan` 和 `HotUpdate.Startup.PIEManualEntry`；Sample `HU03.Final.PhysicalRead` | UE 5.9 Editor Development 638/638、Game Development 77/77、Shipping 66/66，退出 0；游戏目标只含 HotUpdate。常规发现/执行/通过 91/91/91，Plan 子集复跑 22/22/22，PIE 1/1/1，均无失败或跳过，退出 0。七类替身正控各 1 次，预览均 0 次；带旧表迁移候选的 GUID 目录前后清单一致。实盘独占锁导致 FileHashFailed 和 IncompleteScan，删除 0，释放后 Ready。独立探针核对每个测量窗口 22 项及子进程增量 0 | Final `03D-clean01/audit.json`、`Plan/Report/index.json`、`PIE/travel.json`、`modules-utf8.txt`，`03D-standalone01/checks.json`（70/70）；Sample `03D-final01/Locked`、`Observe/guard-Lock.json`
> 验证 | 03-D03 | Sample `HU03.Final.Parity` 对同源输入执行 `CompareManifests` 和 `AnalyzePatch`，再运行 `python -B parity.py 03D-final01` 独立核对分类、键、大小、哈希和原因 | 84 对、14340 行；四类完全相同 66 对，18 对共 72 个分类差异均为历史清单独有的删除项：42 次 ScopeChanged、30 次 IncompleteScan，未解释 0。W3/W4 恢复原范围后稳定序列与 02 采集一致，各 259 未变、删除 0。五键正负投影 28 对全部一致。最后同版独立探针共执行并通过 12 次，退出 0 | Sample `03D-final01/Observe/parity.json`、`key-deltas.json`、`checked.json`；首次改名对照 `03D-control02/first-deltas.json` → `D:/HU03-20270102/D2-input-correction.json` → `03D-compare01/checked.json`

**解释与边界**　初次负例使用了不同测试名 `retuned.json` 和 `renamed.json`，4 对实际不一致，停止验收后从磁盘重采集比较清单，未放宽断言。同版与反向源对照只将源内容投影到新的测试目标版本，不是允许降级构建。以 1.0.0 → 1.0.1 为例，核对实际容器成员和游戏目标模块后，完整工程 W1/W2 仍各有 71 个硬引用目标缺少提供方证据，恢复原范围的 W3/W4 各 78 个（含 Niagara 资源和编辑器脚本引用）。这些不在五键样本内，无法证明可用不等于文件已删除。预览保留 `MissingProvider` 阻断和引用路径，不能将逐键一致当成可发布。未切换正式 Builder、面板构建或 CLI 发布规则。
