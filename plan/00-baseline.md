# 00 · 建立可复现基线

[总表](README.md) · 下一阶段 [01 模块迁移](01-modules.md)

**交付**　固定测试输入、旧产物的语义摘要、现有测试清单和可重复执行的构建记录。先保留行为证据，再决定哪些旧行为需要修正。该阶段无需新建 Core。

[执行约束](EXECUTION.md) · 核对环境与样本前先读 [K2](CONTRACTS.md#k2)。

[00-A](#00-a) → [00-B](#00-b) → [00-C](#00-c) → [00-D](#00-d)

<a id="00-a"></a>
## 00-A　固定对照环境

> **范围**　两仓库状态、引擎和项目配置只读。可建隔离工程副本、本次证据目录和环境清单。
>
> **禁止**　不要在主工程试运行打包或重设默认路径。没有核实两个工作区实际物理路径前不执行构建。
>
> **验收**　列出两仓库提交与脏文件、实用引擎路径和版本、测试工程路径。证明 Saved 和 Intermediate 不与原工程共用，记录 UBT 和 -help 结果。

- [x] **00-A01** 在主仓库和插件中各记录 `git status --short`、`git rev-parse HEAD`。记录 `GameUpdate.uproject` 的引擎关联、实际引擎版本、构建目标、平台、纹理格式、容器模式、打包设置和启动地图。
- [x] **00-A02** 为真实打包准备独立工程副本与独立 Saved、Intermediate。仅传 `-output` 仍会接触版本注册表、共享 Cook 路径与暂存配置。不要在正式版本目录重用测试版本号，也不覆盖用户配置。
- [x] **00-A03** 证据建议写入测试副本的 `Saved/HotUpdateBuild/Verification/<run-id>/`。记录命令、退出码、日志位置、配置摘要、最终文件列表。将小型无隐私测试数据放入插件测试目录。完整 Pak、缓存、密钥和个人路径不提交。
- [x] **00-A04** 核对本地 `Package.bat` 实际使用的引擎和参数。需要在已运行的编辑器中应用 C++ 改动或复测时遵循根目录 [AGENTS.md](../AGENTS.md)。修改模块描述、反射结构、Build.cs 后安排关闭编辑器的完整 UBT/UHT 验证。
- [x] **00-A05** 对比主工程与测试工程的解析后路径、引擎关联、插件目录和 Build/AutomationScripts。副本不能通过目录链接共享 Saved、Intermediate、安装缓存或版本注册表。未确认隔离时仅记录环境和路径差异。

**2027-01-01 对照环境**　副本为主工程同级 `../HU00A-20270101/`，以下运行号相对副本的 `Saved/HotUpdateBuild/Verification/`。引擎用 `E:\Unreal\Editor\UE_5.9`；`Package.bat` 写死的 D 盘路径不存在，未执行该脚本。`StripExtraPakChunks.Automation.csproj` 的回退路径也指向 D 盘，本机 `.csproj.props` 指向实际 E 盘引擎；UAT 尚未验证。

> 验证 | 00-A01 | 两仓库 git status --short --untracked-files=all、git rev-parse HEAD，核对 uproject、Build.version、Target.cs 和默认 INI | 12b8168 / 3731b27 均干净，关联 5.9，实用 5.9.0 CL 61469031；Windows Development、Pak、分 Chunk、无 IoStore，游戏启动图 /HotUpdatePlugin/Maps/Start.Start | 00A-1834/environment.json
> 验证 | 00-A02,00-A05 | 独立复制工程输入和四个插件，逐级检查重解析点，构建前后用 Get-FileHash 核对 SHA-256 | 每侧 12 条路径、1381 个输入；无链接或输入变动，Saved、Intermediate、安装缓存独立，两侧均无版本注册表及打包输出 | 00A-1834/paths.csv、inputs.csv；00A-1848/postcheck.json
> 验证 | 00-A03 | 按运行号保存命令、返回码、日志和副本文件清单 | 清单生成前共 4005 个文件，保留初次失败和复测记录 | 00A-1834/commands.txt、build.log、help.log；00A-1848/commands.txt、final-files.csv、postcheck.json
> 验证 | 00-A04 | 核对 Package.bat 两种模式；副本 Build.bat GameUpdateEditor Win64 Development -WaitMutex，默认日志级别运行 HotUpdate 帮助和缺版本号负例 | Windows 首包先编译 Game，补丁用增量 Cook，两者均传 -skipbuild；Editor 首次构建 593/593，修复后增量构建 4/4，均退出 0；默认帮助退出 0、负例退出 1，均正常关闭 | 00A-1834/environment.json、build.log；00A-native-log-01/commands.txt、build.log、help.log、missing-version.log

**退出崩溃与复测**　`00A-1834` 默认 `-help` 打印成功后退出 3。`00A-1848/postcheck.json` 的原始栈显示对象系统关闭后 `ShutdownModule` 通过 ALS 读取 `UALS_Settings`；`"-LogCmds=LogHotUpdate Warning"` 仅用于当次对照。按用户要求将退出日志改为 `UE_LOG` 后，`00A-native-log-01` 不加该参数即可正常退出。副本相对初始输入仅更新 `HotUpdate.cpp`，新旧哈希见该次 `commands.txt`。根目录 `Package.bat` 已按要求取消跟踪，仅作本地参考。

### Windows 命令模板

在**测试副本根目录**运行。下列为实施时使用的模板，本计划没有运行这些命令。`UE_ROOT` 可由本机设置。大型工程分开保留每次命令的日志，失败时先查看首个错误。

```powershell
$EngineRoot = if ($env:UE_ROOT) { $env:UE_ROOT } else { 'D:\Unreal\UE_5.9' }
$Project = (Resolve-Path '.\GameUpdate.uproject').Path
$Build = Join-Path $EngineRoot 'Engine\Build\BatchFiles\Build.bat'
$Editor = Join-Path $EngineRoot 'Engine\Binaries\Win64\UnrealEditor-Cmd.exe'
if (!(Test-Path $Build) -or !(Test-Path $Editor)) { throw '请核对 UE_ROOT' }
& $Build GameUpdateEditor Win64 Development "-Project=$Project" -WaitMutex
if ($LASTEXITCODE -ne 0) { throw 'Editor 构建失败' }
& $Editor $Project -run=HotUpdate -help -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw 'Commandlet 不可用' }
```

<a id="00-b"></a>
## 00-B　先画出现有调用边界

> **范围**　读三类 Builder、Commandlet、版本管理与已有测试。只在隔离目录写调用路径表、输出清单和测试报告。
>
> **禁止**　不能把 Wiki 的示例路径当实际产物，不能借本节修复既有缺陷。
>
> **验收**　入口表每行有真实符号与观察依据。无旧产物时标明待 00-C 采样，不虚构路径。逐组核对发现数、执行数，PIE 单列。

以下符号是初始排查入口。在新提交上复核并记录差异。

| 入口 | 追踪路径 | 记录项目 |
| --- | --- | --- |
| 基础包 | `FHotUpdateBaseVersionBuilder::BuildBaseVersion → ExecuteBuildInternal → SaveResourceHashesInGameThread` | 预收集、UAT 参数、临时文件、输出位置、注册时机 |
| 补丁 | `BuildPatchPackageAsync → BuildPatchPackage → PrepareBuild → ComputeChanges → CreatePatchContainer → BuildAndRegisterManifest` | 同步与异步预收集、全量和增量时序、无变化返回值 |
| 自定义 | `FHotUpdateCustomPackageBuilder::BuildCustomPackageAsync → ExecuteBuild` | 选中文件、依赖、容器名与优先级、是否注册 |
| 历史比较 | `FHotUpdateDiffTool::CompareManifests` 与 `HotUpdateUtils::CalculateAssetDiff` | 解析失败与空差异能否区分、排序、路径和数量 |
| 命令行 | `UHotUpdateCommandlet::Main → ExecuteBasePackage / ExecutePatchPackage` | 输入解析、默认平台、等待、退出码 |
| 最小包 | `PreComputeChunkMapping → UHotUpdateAssetManager::BuildChunkMap → StripExtraPakChunks.Automation.cs` | Chunk 0、兜底、非资产、移出的文件、必需清单 |

- [x] **00-B01** 把现有成功路径的关键产物按 [Wiki 目录布局](../Plugins/HotUpdatePlugin/Wiki/PackagingAndUpdates.md)登记。检查自定义输出时首包和基线是否真正放在同一根目录，按实际路径记录。没有历史产物时，交付源码推导的待核对路径表并标明未测，实测补入 00-C。
- [x] **00-B02** 运行现有 `HotUpdate.*` 自动化测试并记录发现的测试数量。单独记录 `HotUpdate.Startup.PIEManualEntry` 的 PIE 结果。初始源码有 8 个运行时、6 个版本树和 1 个 PIE 用例，不能把未发现用例当作通过。筛选方式见 [09](09-acceptance.md)。
- [x] **00-B03** 从每个入口追踪一次到最终写盘位置，记录谁生成路径、谁启动子进程、谁写清单、谁广播完成。区分当前源码观察和实际运行结果。没有可重放产物时先记录缺口，在 00-C 的第一次实包里补验。

**2027-01-01 · 514e13c / eef88dd**　新副本 `../HU00B-20270101/`，本节证据相对 `Saved/HotUpdateBuild/Verification/00B-1944/`。构建前后两侧 1385 个输入的 SHA-256 一致。UE 5.9 `GameUpdateEditor Win64 Development` 完整构建 596/596，退出 0。默认日志下 `-run=HotUpdate -help` 退出 0，`-mode=patch` 缺 `-version` 退出 1，均正常关闭。

**测试核对**　按完整名称比对源码、UE 发现列表、开始/成功日志和报告。各进程限时 600 秒，均未超时。下列各组发现数、执行数、通过数相同，失败和跳过均为 0。

| 运行目录 | `HotUpdate.` 后的组名与数量 | 发现 / 执行 / 通过 |
| --- | --- | --- |
| `Auto` | Manifest 2、ManifestUrl 1、Download 1、Update 1、Integrity 1、Storage 1、Version 1、Startup.ReadinessAndCommitFailure 1、Editor.VersionManagement 6、Editor.ReleaseOrganization 1 | 16 / 16 / 16 |
| `Launcher` | Launcher.ErrorDetails 1 | 1 / 1 / 1 |
| `PIE-TopDown` | Startup.PIEManualEntry 1（完整编辑器） | 1 / 1 / 1 |

`ManifestUrl.Resolution` 和 `Launcher.ErrorDetails` 分别在 `HotUpdateUrl.cpp` 和 `HotUpdateStartWidget.cpp`，不在 `Tests/` 中。前者被 `HotUpdate.Manifest` 一并匹配，后者单独补跑。合计运行时 10、编辑器非 PIE 7、PIE 1。发布整理测试只覆盖夹具，不代表打包。

**PIE 假阳性**　首次 `PIE/` 报 Success，但自动生成的 `TargetGameMap` 为空，`EnterTargetMap` 提前返回，`FHotUpdateCheckTargetMap::Update` 的 `Contains` 空串检查未能识别未切图。该次不计入通过数。仅在副本临时指定 `/Game/TopDown/Lvl_TopDown`，复测日志 `PIE-TopDown/editor.log:2944–3014` 确认插件 Start → 启动 UI → 用例调用手动入口 → 目标世界开始运行。报告有 3 条空 ManifestUrl 警告、1 条导航网格重建警告。副本 INI 已按原始字节还原；未验证下载或打包后挂载。

**00-C 待实包核对**　未找到可重放的历史构建。源码中首包 `-output` 改变游戏归档根，但双清单和最小包剥离容器仍走 `Saved/HotUpdateBuild/Versions/`；补丁自定义输出则连同清单一起改根。以下路径及六个入口的成功构建行为均未实测。

> 验证 | 00-B01 | 扫描主工程、00-A、00-B 默认及旧目录，对照 Wiki、GenerateUATCommand、GetVersionDir 和 CreatePatchContainer | 无历史实包；已列出默认及自定义根、双清单、容器、缓存与基线回退顺序，首包归档与基线分流待实测 | output-scan.csv、outputs.md、source-anchors.csv
> 验证 | 00-B02 | Build.bat GameUpdateEditor Win64 Development；Automation RunTests 分组运行并比对完整名称，独立运行 PIEManualEntry | 17 个常规用例和 1 个有效 PIE 用例均发现、执行并通过，三个进程退出 0；空目标首测另存未采信 | commands.txt、build.log、test-source-all.csv、test-results.csv、Auto/Report/index.json、Launcher/Report/index.json、PIE-TopDown/Report/index.json、postcheck.json
> 验证 | 00-B03 | CodeGraph 和副本源码追踪三类 Builder、比较面板、Commandlet 和宿主 staging 脚本，实跑帮助与缺版本号负例 | 六个入口均定位路径、进程、清单和完成责任；CLI 退出 0/1；预收集失败漏广播、仅删除可能报无变化及注册返回值未检查仅为源码观察 | calls.md、source-anchors.csv、Help/editor.log、MissingVersion/editor.log

<a id="00-c"></a>
## 00-C　准备固定样本

> **范围**　测试副本的 Content、测试设置、版本链和样本记录。制作可重放的每版源数据及操作顺序。
>
> **禁止**　不将伪造扩展名的文本当 UE 资源，不将负例混进正例，不把两种容器模式写到同一个输出根。
>
> **验收**　能从保存的 1.0.0 重建两个后续版本。保留每次输入差异、实际命令、容器文件与两种清单。旧缺陷需记录实测偏差。

计划中的路径是合成测试数据。纯逻辑测试用内存对象或临时文件，集成测试在测试副本里建立对应有效 UE 资源并保存。`h1` 等是表格简写，实际清单用现有哈希函数对真实内容计算。

| 键 | 1.0.0 | 1.0.1 | 1.0.2 | 特性 |
| --- | --- | --- | --- | --- |
| `/Game/Test/Map` | m1 | m1 | m1 | 硬引用 Hero，启动地图另设 |
| `/Game/Test/Hero` | h1 | h2 | h2 | 硬引用 Body，1.0.1 起软引用 Icon |
| `/Game/Test/Body` | b1 | b1 | b1 | 共享材质或纹理，不能因 Hero 修改就重复入包 |
| `/Game/Test/Icon` | 无 | i1 | i1 | 置于明确收集范围，检验新增软引用 |
| `/Game/Test/tuning.json` | t1 | t1 | t2 | 通过 UFS 收集，不参加 Cook |

- [ ] **00-C01** 从同一份 1.0.0 分出独立负例。分别只删一个文件、重命名、制造同名不同大小写、排除必需依赖、让两个节点相互引用、让源文件读取失败。不要把负例带入标准版本链。
- [ ] **00-C02** 准备完整包与最小包两组，各覆盖 Pak 和 IoStore。最小包中至少有一个下载容器。另准备仅有旧式 `filemanifest.json`、额外分区、签名文件和旧版注册表的脱敏样本。
- [ ] **00-C03** 四种配置分别留出独立工作区。00 至少选择一组可运行配置构建完整版本链，另外三组记录是否已有旧版证据及未测原因。四组正式验收在 09-B。以下命令在已编译好测试目标并确认可跳过编译时使用。先构建 1.0.0，再应用表中 1.0.1 变更并保存，最后执行补丁命令。IoStore 补丁增加 `-iostore`，首包模式由项目打包设置决定。最小包配置见 [06](06-chunks.md)。
- [ ] **00-C04** 以 1.0.1 的文件清单为直接基准，仅改变 UFS 内容，生成 1.0.2。记录调用命令、旧实现是否仍触发 Cook、两种清单中的版本值、继承容器和样本键数量。此时只记录实际偏差，不提前套用修正后的预期。

```powershell
& $Editor $Project -run=HotUpdate -mode=base -version=1.0.0 -platform=Windows -skipbuild -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '基础包失败' }
```

停止执行，先在测试副本保存 1.0.1 的 Hero 和 Icon，再单独运行下一段。以下示例针对 W1。

```powershell
& $Editor $Project -run=HotUpdate -mode=patch -version=1.0.1 -baseversion=1.0.0 -platform=Windows -incrementalcook -skipbuild -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '补丁失败' }
```

保留 1.0.1 基线，仅改测试副本的 tuning.json 后再运行以下命令。不要把三段连续粘贴执行。

```powershell
& $Editor $Project -run=HotUpdate -mode=patch -version=1.0.2 -baseversion=1.0.1 -platform=Windows -incrementalcook -skipbuild -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '第二个补丁失败' }
```

<a id="00-d"></a>
## 00-D　建立回归判据

> **范围**　隔离验证目录的比较器、测试数据、复现报告。必要的编辑器自动化用例仅放 E/Private/Tests。
>
> **禁止**　不为便于注入而重写生产 Builder，不把计划中的期望行为写成旧结果。
>
> **验收**　用故意改变的容器归属、缺文件、仅时间不同三组输入验证比较器，前两组暴露差异，最后一组通过。每个风险有可复现步骤或明确的未测原因。

- [ ] **00-D01** 制作语义比较器。忽略生成时间、机器根路径和无意义的集合顺序。比较版本身份、源键与哈希、实际挂载路径、必要文件集合、容器归属与优先级。保留有语义的数组顺序。每次对当次真实产物验证哈希，不要求两次 Cook 的二进制完全一致。
- [ ] **00-D02** 给下列风险写最小复现。先记录旧结果，预期修正作为独立测试，避免固化错误。用可替换的文件写入器和进程结果模拟异常，避免损坏真实项目。
- [ ] **00-D03** 生成脱敏基线摘要。分别给原始结果、期望修正、复现方式和责任阶段编号。对不能在旧实现安全注入的故障，提供确定的输入、观察点和未来可执行的测试断言，标注尚未运行。

| 观察点 | 拟复现 | 目标阶段 |
| --- | --- | --- |
| `ComputeChanges` 以新增和修改数量判断无变化 | 仅删除时是否报告成功且无变更 | 03 |
| `BuildPatchPackageAsync` 预收集失败可提前返回 | 面板能否解除忙碌、完成事件次数 | 04 |
| `CookAssets` 在部分增量场景对返回码 1 检查 `FoundCount > 0` | 两个目标仅生成一个，另一个为旧缓存 | 05 |
| 两处 Builder 调用 `RegisterVersion` 未检查返回值 | 保存注册表失败仍显示成功 | 05 |
| 静态 Chunk ID 和共享暂存文件 | 同进程重复构建、最小包之后构建完整包 | 06 |

**退出条件**　至少一条从 1.0.0 到 1.0.2 的基线链能用日志重放，其余矩阵有明确状态。无法成功的旧路径提供最小复现和影响范围。基线只读保留。回退时丢弃测试副本内本次生成的数据，不改主工程发布历史。
