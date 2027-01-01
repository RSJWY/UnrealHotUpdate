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

- [x] **00-C01** 从同一份 1.0.0 分出独立负例。分别只删一个文件、重命名、制造同名不同大小写、排除必需依赖、让两个节点相互引用、让源文件读取失败。不要把负例带入标准版本链。
- [x] **00-C02** 准备完整包与最小包两组，各覆盖 Pak 和 IoStore。最小包中至少有一个下载容器。另准备仅有旧式 `filemanifest.json`、额外分区、签名文件和旧版注册表的脱敏样本。
- [x] **00-C03** 四种配置分别留出独立工作区。00 至少选择一组可运行配置构建完整版本链，另外三组记录是否已有旧版证据及未测原因。四组正式验收在 09-B。以下命令在已编译好测试目标并确认可跳过编译时使用。先构建 1.0.0，再应用表中 1.0.1 变更并保存，最后执行补丁命令。IoStore 补丁增加 `-iostore`，首包模式由项目打包设置决定。最小包配置见 [06](06-chunks.md)。
- [x] **00-C04** 以 1.0.1 的文件清单为直接基准，仅改变 UFS 内容，生成 1.0.2。记录调用命令、旧实现是否仍触发 Cook、两种清单中的版本值、继承容器和样本键数量。此时只记录实际偏差，不提前套用修正后的预期。

### 2027-01-01 · 147d770 / eef88dd · 样本与负例

初始隔离根 `../HU00C-20270101/`，以下 **E 盘证据**相对根下 `Saved/HotUpdateBuild/Verification/00C-2008/`。`Seed` 和 `W1`–`W4` 各自复制并核对 00-B 的 1385 个输入，Saved、Intermediate 独立。仅打包副本设置版本 `1.0.0`，追加测试地图 `/Game/Test/Map`、AlwaysCook `/Game/Test`、UFS `Test`，保留插件启动地图。见 `environment.json`、`inputs.json` 和各组 `DefaultGame.ini`。

`Seed/base_01` 创建 World、StaticMeshActor 蓝图、材质实例和 JSON。`Seed/auditbase_01` 在新进程重扫磁盘，排除仅编辑器引用，确认 Map → Hero → Body 两条硬引用，无 Icon。`Snapshots/1.0.0/` 保存四个只读源文件、`sha256.json` 和 `dependencies.json`。`W1/BuildEditor` 退出 0；`W1/Build` 复制 D3D12Core、DirectML 时拒绝访问，退出 6；同一目标加 `-NoUBA` 完成两次复制和写入 `GameUpdate.target`，退出 0，两份 DLL 的 SHA-256 与引擎原件一致，见 `W1/Build-local02/`。

> 验证 | 00-C01 | Seed 独立进程执行 generate.py cycle 01、auditcycle 01，运行 samples.py negative 01、restore-seed | 六组样本均符合输入断言：只删 tuning、同内容改名、双目录映射到仅大小写不同的键、按键排除硬依赖 Body、Hero 软引用 Map 形成环、独占读取时第二次打开报 WinError 32 且释放后哈希不变。Seed 恢复后和 W1–W4 均与原始快照一致；这是样本验证，不是旧 Builder 拦截结果 | Negative/results.json、Seed/Scripts/auditcycle_01/dependencies.json、各组 1.0.0-input.json

### 跨盘对照与实包结果

**同盘失败留样**　E 盘 W1 首包成功。1.0.1 的差异正确，增量 Cook 成功，Hero、Icon、Body 各有 `.uasset` 和 `.uexp`。随后 `GetCookedAssetPath` 将挂载点解析出的相对路径与绝对工程目录比较，报「无法确定路径归属」，Hero 入包失败，CLI 退出 1。未写补丁文件或注册新版本。见 E 盘 `W1/1.0.1-01/path-failure.json`、`editor.log:3018–3028`。此问题留给 05 的 Cook 产物路径处理；未改插件。

**1.0.1 源数据**　E 盘 `Seed/update_01` 导入 32×32 的 Icon 纹理并设置 Hero 的软引用。`Seed/auditupdate_01` 独立重读确认 Hero 仍硬引用 Body、软引用 Icon，地图未重存。两次试验用同一份 `Snapshots/1.0.1/`，依赖与实际文件差异见该目录的 `dependencies.json`、`delta.json`。

**跨盘重放**　引擎仍在 E 盘。新建 `D:/HU00C-20270101/W1` 至 `W4`，以下 **D 盘证据**相对 `D:/HU00C-20270101/Saved/HotUpdateBuild/Verification/00C-cross/`。每组独立编译 Editor、Game，退出码均为 0。W1 首包与 E 盘对照的 250 个键、源大小、哈希全部一致，原补丁在跨盘目录成功。各组 `<版本>-01/` 有 `command.json`、`result.json`、`editor.log` 及当次实际存在的清单和注册表副本。表中数字是旧 Commandlet 的退出码，**勾选表示已完成采样，不表示四组发布验收通过**。

| 副本 | 首包 1.0.0 | 1.0.1 | 1.0.2 |
| --- | --- | --- | --- |
| W1 完整 Pak | 0。`-output` 只改游戏归档至 `Saved/Archive00C/`，基线仍在 `Saved/HotUpdateBuild/Versions/` | 0。增量 Cook 包含 Body，实际 Pak 样本仅 Hero、Icon | 0。新 Pak 1522 字节，无 Cook |
| W2 完整 IoStore | 0。保留 Chunk 0 和 `global.utoc/.ucas` | 0。全量 Cook，同名 Pak、Utoc、Ucas；两个补丁的清单和文件都随 `-output` 到 `Saved/Patch00C/` | 0。仅新增 1522 字节 Pak，清单仍为 `iostore`，无 Cook |
| W3 最小 Pak / None | UAT 0，CLI 1。移出 Chunk 1 和 999 两个 Pak | 无已注册首包，未跑 | 未跑 |
| W4 最小 IoStore / Size 256 MB | UAT 0，CLI 1。保留全局容器，移出 Chunk 1 三件套和 999 Pak | 无已注册首包，未跑 | 未跑 |

**最小包失败留样**　W3、W4 都用 `-minimal "-whitelist=/Game/Startup;/Game/UMG;/Game/TopDown/Blueprints"`，分别加 `-chunkstrategy=None`、`-chunkstrategy=Size -chunksize=256`。`BasePackage.json` 声明的两个容器及其 2 / 4 个文件与实物一致，Map、Hero、Body 在 Chunk 1，tuning 在 `pakchunk999-Windows_NonAssets`，均不在 Chunk 0。随后两组都报「容器清单不完整或重复: pakchunk1-Windows」，无双清单、无注册表，**不可发布**。见 W3、W4 的 `minimal-check.json`、`base-members.json`；首个校验错误分别在 `1.0.0-01/editor.log:3572`、`:3732`。源码定位：`CollectContainerFiles` 未设置默认空的 `OriginVersion`，`SaveResourceHashesInGameThread` 在 `BuildManifestJson` 写入来源版本前就调用了要求有效来源版本的 `HotUpdateIntegrity::ValidateManifest`。原样本保留，单独修复与复测见下文。

> 验证 | 00-C02 | 四组实跑首包，按 BasePackage.json 对照磁盘，用 UnrealPak -List、-ListContainer 和 -Test 核实；运行 fixtures.py、extras.py 的夹具检查 | 四种配置均取得真实首包及容器样本，最小包各移出 2 个容器但发布失败。旧 files、assets 两种单清单各 4 键，旧注册表路径可回读。附属文件夹具的三件套副本及合成 _s1.ucas、.sig 共 5 项大小和 SHA-1 匹配；不代表真实分区或签名验证 | D 盘各组 verified.json、Listed-1.0.0/inventory.json、Compatibility/legacy-check.json、compatibility-check.json
> 验证 | 00-C03 | 从同一冻结源逐版执行 W1、W2 首包及两个补丁；检查双清单、注册表、列包结果和增量归档回放 | 两条链各 0/0/0，文件清单均为 250→251→251 项。1.0.1 样本新增 Icon、修改 Hero、未变 3、删除 0。源包按 4+2+1 个文件回放，三版逐文件 SHA-256 一致。四组共 12 个实际 Pak 用 UnrealPak -Verify 校验 10644 个条目，数量与 -List 逐包一致，失败 0；主工程 1385 个输入未变 | D 盘 W1、W2 的 same-inputs.json、chain.json、verified.json，W2/IoList02-1.0.1-Patch_1.0.1_P/container.csv、replay-check.json、pak-verify.json、postcheck.json
> 验证 | 00-C04 | W1、W2 各指定 1.0.1/Windows/filemanifest.json 为直接基准，只将 tuning.speed 从 100 改为 125，核对 Cook 日志、缓存大小与修改时间、历史文件 SHA-1 及 UnrealPak 解包字节 | 两组 Cook 启动 0 次，639 / 2803 个缓存文件状态未变。两份清单均为 1.0.2、baseVersion=1.0.0，注册表直接基准 1.0.1。保留 5 个样本键，仅 tuning 修改，继承 1.0.1 容器及所有伴随文件，新增 1.0.2 Pak。解包与源逐字节一致；另有旧工具的挂载点占位文件 | D 盘 W1、W2 的 1.0.2-01/cook-observation.json、manifest.json、filemanifest.json、VersionRegistry.json、UFS-extracted/、verified.json

**复查注意**　`matrix-02.log` 保留了原始失败。首次 IoStore 列表脚本缺少可执行文件参数，未运行该检查；修正后以 `IoList02-*` 新目录读实际容器，W2 从现有首包继续，见 `resume-03.log`、`W2-resume.json`。W1 首次准备 1.0.2 时复制继承只读属性，尚未调用 UE；原副本留在 `W1/preparation-01-readonly/`，改用只复制内容后重新冻结。没有做客户端安装、下载或挂载验收。

### 2027-01-01 · W3/W4 首包来源版本修复（用户单独指定）

主仓库 `147d770`，插件 `eef88dd → 7e7c655`。仅改 `HotUpdateBaseVersionBuilder.cpp`：`SaveResourceHashesInGameThread` 收集本次移出的两类容器后、校验前填入首包版本，`BuildManifestJson` 直接序列化已校验的 `Container.OriginVersion`。未改运行时、补丁继承规则或分包设置。以下是独立复测，不替代旧采样或后续阶段验收。

新副本 `D:/HUMinFix-20270101/W3`、`W4`，证据相对 `D:/HUMinFix-20270101/Saved/HotUpdateBuild/Verification/minimal-01/`。对照 00-C 的 1385 个工程输入，仅上面一个源码文件不同；复用各组原测试 INI、1.0.0 快照和最小包参数。两组 `GameUpdateEditor`（596/596）与 `GameUpdate` 均编译成功，UAT、首包 CLI 均退出 0。每组 `BasePackage.json`、双清单、实物及注册表一致：2 个容器来源均为 `1.0.0`，W3 的 2 个文件、W4 的 4 个文件逐个核对大小和 SHA-1。六个首包相关 Pak 的 `-List` 与 `-Verify` 共 5320 项一致，W4 另用 `-ListContainer` 核对 Chunk 0/1。见各组 `1.0.0-01/{result,validation-01,inventory-01}.json`、`audit02.json`。常规自动化发现、执行、通过各 17，警告和失败均为 0，见 `W3/Auto-01/checked.json`。自动化与 W4 编译重叠时启动曾停在 0%，`W3/Auto-01/editor.log:1260–1261` 显示约 259 秒后 UBT AutoSDK 返回 0，已自行退出；复测宜串行加 `-nosplash`。

**独立偏差：补丁收集范围。** 仅叠加 1.0.1 的 Hero、Icon，分别指定本组 1.0.0 的 `filemanifest.json`，W3 增量 Cook，W4 使用 `-iostore`。两组补丁 CLI 均为 0，容器来源依次为 `1.0.0 / 1.0.0 / 1.0.1`，旧文件未变，新增容器的样本仅 Hero、Icon。但两组核对脚本均因 **额外报告删除 10 项** 退出 1。最小包合并白名单及依赖，补丁 `CollectAssets` 仅按打包设置收集；首包多出的 7 个引擎、2 个 Startup、1 个 TestPlugin 键仍在磁盘，大小和 SHA-1 与首包逐项相同。见各组 `1.0.1-01/chain-check.json` 和 `audit02.json`。保留失败交给 02/03-B02 处理，未继续 1.0.2，未做客户端安装或发布。

### 版本链重放（W1）

在新的跨盘隔离副本中使用同一提交、该组 `DefaultGame.ini` 和 00-A 的引擎变量（本机 `UE_ROOT=E:\Unreal\Editor\UE_5.9`）。先解开 D 盘证据中的 `source-deltas.zip` 到工程外。每次只将对应版本的 `Content/Test/` 覆盖到副本的同名目录，保留未变文件，对照该版 `sha256.json`。先放入 1.0.0，编译 `GameUpdateEditor` 和 `GameUpdate Win64 Development`（Game 加 `-NoUBA`），再执行下列各步。**不要在已留档的副本重复打同一版本。**

```powershell
$Saved = Join-Path (Split-Path $Project) 'Saved'
& $Editor $Project -run=HotUpdate -mode=base -version=1.0.0 -platform=Windows -skipbuild "-output=$Saved/Archive00C" -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '基础包失败' }
```

检查首包及双清单，应用 1.0.1 的 Hero 和 Icon，再单独运行下一段。

```powershell
& $Editor $Project -run=HotUpdate -mode=patch -version=1.0.1 -baseversion=1.0.0 -platform=Windows -incrementalcook -skipbuild -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '补丁失败' }
```

保留 1.0.1 基线，仅改测试副本的 tuning.json 后再运行以下命令。不要把三段连续粘贴执行。

```powershell
& $Editor $Project -run=HotUpdate -mode=patch -version=1.0.2 -baseversion=1.0.1 "-manifest=$Saved/HotUpdateBuild/Versions/1.0.1/Windows/filemanifest.json" -platform=Windows -incrementalcook -skipbuild -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '第二个补丁失败' }
```

<a id="00-d"></a>
## 00-D　建立回归判据

> **范围**　隔离验证目录的比较器、测试数据、复现报告。必要的编辑器自动化用例仅放 E/Private/Tests。
>
> **禁止**　不为便于注入而重写生产 Builder，不把计划中的期望行为写成旧结果。
>
> **验收**　用故意改变的容器归属、缺文件、仅时间不同三组输入验证比较器，前两组暴露差异，最后一组通过。每个风险有可复现步骤或明确的未测原因。

- [x] **00-D01** 制作语义比较器。忽略生成时间、机器根路径和无意义的集合顺序。比较版本身份、源键与哈希、实际挂载路径、必要文件集合、容器归属与优先级。保留有语义的数组顺序。每次对当次真实产物验证哈希，不要求两次 Cook 的二进制完全一致。
- [x] **00-D02** 给下列风险写最小复现。先记录旧结果，预期修正作为独立测试，避免固化错误。用可替换的文件写入器和进程结果模拟异常，避免损坏真实项目。
- [x] **00-D03** 生成脱敏基线摘要。分别给原始结果、期望修正、复现方式和责任阶段编号。对不能在旧实现安全注入的故障，提供确定的输入、观察点和未来可执行的测试断言，标注尚未运行。

| 观察点 | 拟复现 | 目标阶段 |
| --- | --- | --- |
| `ComputeChanges` 以新增和修改数量判断无变化 | 仅删除时是否报告成功且无变更 | 03 |
| `BuildPatchPackageAsync` 预收集失败可提前返回 | 面板能否解除忙碌、完成事件次数 | 04 |
| `CookAssets` 在部分增量场景对返回码 1 检查 `FoundCount > 0` | 两个目标仅生成一个，另一个为旧缓存 | 05 |
| 两处 Builder 调用 `RegisterVersion` 未检查返回值 | 保存注册表失败仍显示成功 | 05 |
| 静态 Chunk ID 和共享暂存文件 | 同进程重复构建、最小包之后构建完整包 | 06 |

**退出条件**　至少一条从 1.0.0 到 1.0.2 的基线链能用日志重放，其余矩阵有明确状态。无法成功的旧路径提供最小复现和影响范围。基线只读保留。回退时丢弃测试副本内本次生成的数据，不改主工程发布历史。

### 2027-01-01 · 00-D 回归对照

主仓库 `8829cdf`，插件 `7e7c655`，UE 5.9.0 Windows Development。下文 `$V` 为 `D:/HU00D-20270101/Saved/HotUpdateBuild/Verification/00D-2326`。**验收的是比较器、复现与证据，不是旧实现符合修正目标。** 仅删除用真实 Commandlet；其余四项将固定提交的 C++ 分支摘录编译到独立进程，以进程返回值、收集结果、注册写入器和内存文件集作替身。没有改生产 Builder。

> 验证 | 00-D01 | 在证据目录执行 python -B capture.py scan02、python -B test_compare.py tests02 | 21 次 UnrealPak 列包均退出 0，四组 10 版、28 个实物逐件核对 SHA-1 和大小；比较器发现、执行、通过 17/17/17，退出 0。错归属、缺 .ucas、仅时间分别返回 2/2/0，调换容器顺序返回 1，不同 Cook 字节且各自哈希有效的等义夹具返回 0 | compare.py、scan02/W1–W4、tests02/tests.log、matrix.json、archive.json、test_*/result.json
> 验证 | 00-D02 | 主工程根执行 python -B "$V/cli.py" 01、python -B "$V/probe.py" probe01、python -B "$V/targets.py" risks01 01 probe01 | 无变化和仅删除 CLI 均退出 0；摘录编译和运行均退出 0。独立目标断言 24 条，13 符合、11 偏差，退出 1，保留为后续修正对照 | control-01、delete-01 的 input.json、result.json、editor.log；probe01/sources.json、probe.cpp、run.log；risks01/targets.json
> 验证 | 00-D03 | 逐项核对五类风险的输入、旧结果、修正断言、责任和未测原因；Select-String 检查摘要及三份 JSON | 4 份均未检出盘符路径、用户目录、本机用户名、网址或所查凭据字段；原始日志仅本地保留 | baseline.md、risks01/targets.json、tests02/archive.json、tests02/matrix.json、evidence-sha256.csv

**重放边界**　W1/W2 取 00-C 原链，W3/W4 取来源版本修复后至 1.0.1 的独立链，仍有各 10 项误删。按上文 W1 步骤可重建；本轮从 `source-deltas.zip` 在内存依次应用 4+2+1 个文件，逐版核对 SHA-256、历史命令、退出码和两份清单，未重打三版。首次 `scan01` 的逐件日志因版本号中的点重名，改为追加扩展名后用全新 `scan02` 重列，快照一致。后续按 `baseline.md` 用新目录采集，再用 `python -B compare.py scan02/W1 <新采集目录>/trial` 比较；0 等义，1 语义差异，2 输入无效。元数据变更后须重采，比较时重新读取实物验哈希。

| 责任 | 本次原始结果 | 后续独立断言与未测范围 |
| --- | --- | --- |
| 03-B02、03-D01 | 仅省略 `/Game/Test/tuning.json`，删除 1、未变 249；对照删除 0、未变 250。两次均报构建成功，无 Cook、无注册、无新版本。见 `delete-01/editor.log:2407–2419` | 仅确认删除应阻断并列键，CLI 1；对照才是 NoChanges |
| 04-B01 | 预收集返回 false，摘录内 Builder 已空闲，面板忙碌，入队与完成均 0 | 无安全的设置读取失败注入点，实际 Slate 未测；应在游戏线程通知失败一次并可再次点击 |
| 05-A04 | 两目标仅 Hero 新鲜、Icon 缺失或陈旧，Pak 增量返回 1 均放行；返回 0 两种格式均放行 | 只测返回分支，未诱发真实工具故障；应检查每个目标，失败不打包、不注册 |
| 05-D03、05-D04 | 写入器返回 false，内存候选已添加、磁盘替身仍为旧表，首包和补丁两处仍报成功 | 未破坏真实表或执行恢复；应失败、CLI 1，按 K5 检查重启及二次恢复 |
| 06-B02 | 同进程自动 ID 连取 0/1，显式 1 得 1/1。最小→完整及预置残留后完整，退出均无暂存残留 | 正常首包有起始值保护，不能从自动分支推断实包漂移。固定共享路径仅用内存替身，真实连续 UAT 未测；应保持映射稳定且完整包不继承最小配置 |
