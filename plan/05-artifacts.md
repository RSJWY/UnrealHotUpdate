# 05 · 接入原生工具、验证产物和提交版本

[总表](README.md) · 前置 [04](04-pipeline.md) · 下一阶段 [06](06-chunks.md)

**交付**　用同一执行器调用现有 UE 工具链，保证成功结果对应可用产物。**执行顺序固定为 05-A → 05-D → 05-B → 05-C → 05-E**，编号保留以兼容历史引用。先校验工具和隔离提交，再接入补丁、自定义、基础包。每类单独验收。05 在可选的新路径上试跑，09 通过后才切换默认入口。

[执行约束](EXECUTION.md) · 核对 [K4 工具产物](CONTRACTS.md#k4) 和 [K5 提交恢复](CONTRACTS.md#k5)。

[05-A](#05-a) → [05-D](#05-d) → [05-B](#05-b) → [05-C](#05-c) → [05-E](#05-e)

<a id="05-a"></a>
## 05-A　隔离原生工具并检查 Cook

> **范围**　C/Cooker、E/HotUpdatePackageHelper 工具调用适配、Cook 缓存与产物测试。
>
> **禁止**　不得将空的增量列表传给全量重载，不接受部分命中，不以删除旧缓存作为验证通过的手段。
>
> **验收**　分别测 0 退出缺目标、1 退出有旧文件、Skip 跨平台、IoStore 缺元数据、纯 UFS。记录命令参数和工具调用次数。

- [x] **05-A01** 从 `FHotUpdatePackageHelper::CompileProject / CookAssets / GetPatchCookedPlatformDir` 提取工具调用，保留平台参数和已有的增量模式。命令参数按实际平台转义，覆盖含空格、中文路径。工具结果记录启动状态、退出码、耗时、脱敏日志和本次输出目录。
- [x] **05-A02** 禁止把空增量列表传入表示全量的旧重载。Full 明确执行全量，Incremental 仅发送计划中的包，None 不启动 Cook，Skip 只验证已有产物。不要顺便变更基础包 UAT 的原生 Cook 方式。
- [x] **05-A03** 新增 `ValidateCookOutputs`。按计划逐包解析实际的 `.uasset` 或 `.umap`，验证需要的伴随文件。处理 `.uexp`、`.ubulk`、`.m.ubulk`、`.ubulk2`、`.uptnl` 的现有匹配方式，区分可选与必需项。不能要求每个包都存在所有扩展名。
- [x] **05-A04** 移除通过「任一目标文件存在」接受非零退出码的路径。默认非零失败。若特定工具确有可接受的返回码，必须记录平台、版本和验证样例，且仍需证明所有目标均正确生成。旧文件存在本身不能证明本次成功。
- [x] **05-A05** 建立本机 Cook 缓存记录，包含平台、纹理、引擎、资产格式、相关设置、已覆盖的源及依赖摘要、输出清单与元数据摘要。写入成功后才能用于下次 Skip。检测未知、跨平台或过期输入时引导重新 Cook，提供明确迁移提示，禁止自动使用无法证明来源的旧缓存。
- [x] **05-A06** IoStore 有 UE 包时检查 `<CookDir>/<项目>/Metadata/packagestore.manifest` 和 `scriptobjects.bin`。保留 `Saved/HotUpdateBuild/IoStoreCook/<平台>/` 与传统 Cook 路径分离。纯 UFS 变化不强制要求 IoStore 元数据。

> 验证 | 05-A01,05-A02,05-A03,05-A04 | D:/HU05-20270102 下 python -B before.py 05A-red01；check.py 05A-final01 targets help；standalone.py 05A-final01；packet05A.py 05A-real02 rebuild Build（HU05CASE=Win Test）；legacy05A.py 05A-legacy01；oldfull05A.py 05A-legacy-full01 | 旧工具替身 1/1 复现退出 1 部分旧文件与 0 缺件误过、空列表变全量；新增 .ubulk2 断言旧版 0/1（UE 0，报告 2 错）。新版三目标、模块及 83 个独立编译单元退出 0，常规发现/执行/通过 121/121/121，失败 0。7 组平台参数各编译、Cook 一次；5 种必需旁文件缺件均阻断。带空格路径真实 UBT 1 次退出 0；旧 CLI 增量 Pak 和全量 IoStore 各 Cook 1 次退出 0，各 251 条源记录 | 各副本 Saved/HotUpdateBuild/Verification/ 下 Sample/05A-red01 的 checked.json、sidecar-red.json，Dev/05A-final01 的 review.json、compile.json、verified.json，Win Test/05A-real02/Build、Win Test/05A-legacy01、Tools/05A-legacy-full01 的 checked.json
> 验证 | 05-A05,05-A06 | python -B unicode05A.py 05A-unicode03 05A-real02 PakIncremental PakSkip IoFull IoSkip PakRejectMissing IoRejectMissing PakRejectDependency PakRejectSource IoRejectSettings PakRejectPlatform UFS；audit05A.py | 11 个独立 UE 进程各发现/执行/通过 1/1/1，退出 0。中文及空格路径真实增量只发 Body、Hero、Icon，读回 6 文件；IoStore Full 无包参数，读回 10 文件含两份元数据。各一次 Cook，两个 Skip 均 0 次且 SHA-1 逐件相同。缺 Hero.uexp 或 scriptobjects.bin、换平台、改依赖/源/设置全部拒绝；纯 UFS 无产物、无 Cook。替身另测跨格式、同大小替换、缓存写失败和损坏后重建 | Win 中文/05A-unicode03 各操作的 commands.json、checked.json 和 precompiled.json；Dev/05A-final01/verified.json，HotUpdate.Core.Cooker.*

**05-A 边界**　旧补丁在 Diff 前调用全量时没有目标清单，显式 `CookAllAssets` 仅核对本次 AssetRegistry 和适用元数据，不给 Skip 签发证明。旧补丁、自定义各调整一处全量调用；规划器与 Cook 共用五种后缀，避免旧计划先拒绝 `.ubulk2`。原生 Cook 在中文路径实测通过；该路径编译 Editor 时 MSVC 在无 BOM 的 UTF-8 响应文件对应的 PCH 路径报 C1083，关闭 UBA 仍失败，实测用输入一致的 `Win Test` 副本编译的模块独立复制，不是中文目录原地编译成功。未切默认入口。

<a id="05-d"></a>
## 05-D　可恢复的本地提交

> **范围**　C/Build 的本地提交与恢复、C/Version、E/HotUpdateVersionManager 的候选表保存与读回、原 Builder 的注册失败传播。
>
> **禁止**　不直接覆写旧表，不发布到远端。验证使用隔离根和合成产物，尚不切换真实工具输出路径。
>
> **验收**　按 K5 逐断点注入失败。重复两次恢复后各平台记录、原容器与目录归属一致。真实生产接入留在后续小节。

当前两个 Builder 调用 `RegisterVersion` 后未检查布尔返回值，`RegisterVersion` 又先修改内存表再保存。迁移时一起处理这两处。

1. **预检**　持有 04 的排他权，检查目标版本、平台、最终路径、可写性和磁盘空间。首轮对已存在的同版本同平台目录或注册记录返回 `TargetExists`，引导改版本或走现有受保护的清理流程。绝不隐式覆盖已有补丁。
2. **准备**　每个输出根在同卷创建唯一临时兄弟目录。写入容器、清单和构建资料，完整读回。生成候选注册表，记录最终路径，保留其他版本与平台。提交前再次确认输入未过期。
3. **提交**　在 Saved 下记录本次 RunId、预期目录、原注册表摘要和提交阶段。逐个将已校验的临时目录改名到最终位置。最后以同目录临时文件替换注册表，检查返回值并读回，成功后才替换内存视图。多个目录与不同盘之间没有整体原子性。
4. **失败**　只撤回本次确定创建的目录。注册表写入失败时保留已验证旧表并刷新内存。替换状态不确定时按摘要核实，不能直接删除已被注册的文件。还原失败时保留现场和诊断，停止继续构建该目标。
5. **恢复**　下次写任务开始前检查未完成记录。注册表与产物均匹配则补记完成，旧表仍生效则隔离未提交目录，存在外部修改则停止自动恢复。只读预览不负责清理。清理必须验证路径和所有权。
6. **通知**　成功只表示本地构建和注册完成。自定义包跳过注册操作。不得修改线上 `latest.json`。更新 [Wiki](../Plugins/HotUpdatePlugin/Wiki/PackagingAndUpdates.md) 中的重名、Skip 缓存和失败恢复说明。

- [ ] **05-D01** 先向现有两处 Builder 传播 RegisterVersion 的失败。模拟返回 false，断言用户收到失败、没有成功通知和虚假内存记录。
- [ ] **05-D02** 实现同版本冲突、输出可写性、每个输出根同卷暂存和原注册表摘要检查。产生包含最终路径的候选表，保持已有平台记录。
- [ ] **05-D03** 建立本轮提交记录。按顺序完成临时目录读回、最终目录改名、替换注册表、重新解析和更新内存。用独立测试根，不要求 05-B 的真实生成器已迁移。
- [ ] **05-D04** 对 K5 每个断点模拟重启，比较旧表、候选表、产物与归属。对已处理记录再恢复一次，确认无重复移动、删除或注册。
- [ ] **05-D05** 测试目标目录存在、其他平台同名、外部进程改表、用户插入文件和取消竞争。存在不确定所有权时保留现场；记录重试与 Wiki 说明。

<a id="05-b"></a>
## 05-B　补丁与自定义容器

> **范围**　C/Containers、E/HotUpdateIoStoreBuilder 与补丁、自定义 Builder 的容器步骤适配。测试使用空暂存根。
>
> **禁止**　不能直接生成到正式目录，不改变容器命名、挂载优先级或自定义包注册语义，不擅自新增运行时格式。
>
> **验收**　用 Pak、IoStore 混合输入与 UFS-only 三组校验响应、实际容器与返回文件列表。附属分区和同名旁文件不能漏。

对照 [HotUpdateIoStoreBuilder.cpp](../Plugins/HotUpdatePlugin/Source/HotUpdateEditor/Private/HotUpdateIoStoreBuilder.cpp) 和 `CreatePatchContainer`。保留 UnrealPak 及其现有参数生成方式，第一步只改输入、返回值和校验。

| 输入 | 应交给工具的内容 | 最终交付 |
| --- | --- | --- |
| Pak 模式 | UE Cook 文件与 UFS 挂载项进入 Pak 响应文件 | `Patch_<版本>_P.pak` |
| IoStore 且含 UE 包 | UE 包进入 IoStore 响应，UFS 进入 Pak，保留配套 Pak | 同名 `.pak / .utoc / .ucas` 及实际生成的必要附属文件 |
| 仅 UFS | 只生成 Pak 响应，无 UE Cook | 单一 Pak，清单仍保留链的 UE 资产格式 |
| 自定义包 | 使用手工选择、配置名或优先级生成的名称 | `CustomPackages/<版本>/<平台>/` 对应产物，无版本注册 |

- [ ] **05-B01** 旧 `OutResult.UtocPath` 在 Pak 模式可能指向 `.pak`。新内部结果用有类型的文件列表，含用途、相对路径、字节数、哈希和所属版本。旧接口只在适配层转换，避免重复计算大小。
- [ ] **05-B02** 生成响应文件前对比计划键、解析出的 Cook 输入与挂载路径，拒绝同一路径多来源和未解析文件。自定义包名必须是合法的单一文件名。当前不支持的任意外部目录映射不能擅自塞进 Content。
- [ ] **05-B03** 让生成器面向空的本次临时目录。收集主文件、实际分区 `_sN.ucas` 和匹配的 `.sig / .bin` 等关联文件，确认从工具输出到归档、清单、验证都未丢失。禁止把临时的 global 文件、响应文件或密钥文件放进补丁。
- [ ] **05-B04** 在可用工具下列出 Pak 挂载项和 IoStore 包 ID，区分伴随文件与独立资源。与计划按逻辑键核对。无法列出时标记未验证并要求安装加载测试补足，不得把响应文件存在当成已验证容器内容。
- [ ] **05-B05** 为 `BuildPatchPackage` 提供使用计划实际入包集合的容器适配器，在暂存根单测。`BuildCustomPackageAsync` 保持原入口与选择语义，所需依赖可参与 Cook，自定义输出不混入补丁版本链。

<a id="05-c"></a>
## 05-C　基础包与清单写入

> **范围**　C/Build 和 C/Containers 的清单与暂存逻辑，三类 Builder 的接入及边界测试。保持 UAT 和 Runtime 输入协议。
>
> **禁止**　不得让新清单引用临时路径，不改写继承容器版本，不能在未验证提交机制前切换写入。
>
> **验收**　依次核对补丁、自定义、基础包。每种先在隔离副本对照再接入，保存各自成功和失败记录。正式默认切换受 09 约束。

- [ ] **05-C01** 基础包依次迁移 `GenerateUATCommand`、暂存输入、`ExecuteUATPackage`、`CheckBuildOutput`、`WritePackagedIni`、`CollectContainerFiles` 和 `SaveResourceHashesInGameThread`。保留打包配置、Android 纹理参数、`-HotUpdateBasePackage` 与最小包参数。所有输出路径来自本次路径表。
- [ ] **05-C02** 同步检查 `-archivedirectory`、`-HotUpdateOutputDir` 和 `SaveResourceHashesInGameThread` 内对 `GetVersionDir` 的调用。前两者分别指向本轮暂存的首包与版本 Paks 目录，后者从同一份暂存路径表读取。注册表和用户界面只记录最终路径，防止 UAT 与清单生成器写入不同目录。
- [ ] **05-C03** 区分最终可执行首包目录、版本目录和暂存目录。`-output` 指定首包目录时仍按当前规则生成独立基线。验证 Windows 产物中的 `<项目>/HotUpdate/BasePackage.json` 和 `HotUpdate.ini`。最小包沿用 [06 的三方约定](06-chunks.md)，先保持 00 的映射。
- [ ] **05-C04** 两类版本复用一套容器文件写入逻辑。用 `UHotUpdateFileUtils::WriteContainerFilesToJson` 等现有 API，保持 `packageKind`、`version`、`baseVersion`、`containers`、`diffSummary` 等现有适用字段，不能要求旧首包文件清单具有补丁独有字段。
- [ ] **05-C05** `filemanifest.json` 依据完整且被本次构建覆盖的源快照生成。沿用 `files[].filePath / fileHash / fileSize / source`。按 00 对照确认旧 `source` 语义，单独记录实际提供方。不能只写变更项或将尚未成功打包的源记为已提供。
- [ ] **05-C06** 旧容器从直接基线继承，版本缺失仅按已验证的旧格式兼容路径补充。核对相同身份冲突、路径越界、缺失主文件和必要附属文件。历史容器不复制到新版本目录，不改写容器版本。
- [ ] **05-C07** 用运行时解析函数读回两份清单，核对 `HotUpdateIntegrity::ValidateManifest`、`GetFiles`、`VerifyFile` 的适用条件。按所属版本定位旧文件。外部基线只有清单时，明确记录历史容器未实测，部署验收前在完整版本镜像上补验。不能把发布目录直接当客户端安装目录传给校验器。

<a id="05-e"></a>
## 05-E　故障注入与真实验证

> **范围**　05 的失败注入、真实产物测试、注册表恢复对照和对应发布 Wiki。
>
> **禁止**　不能以替身代替实际两次连续补丁。不得在真正的发布目录测试写入失败。
>
> **验收**　下表每项有执行记录。至少复核一条 Windows 实包链和一次真实注册失败后的重试。保留未覆盖的平台清单。

| 场景 | 应有结果 |
| --- | --- |
| Cook 返回 1，仅部分生成，或返回 0 但目标缺失 | 失败并列出缺失键，未调 UnrealPak |
| 缺 IoStore 元数据、跨格式缓存、旧源指纹 | 拒绝 Skip 并给出重新 Cook 方法 |
| 第二个容器文件移动失败、清单写入失败 | 旧版目录不变，无新注册。仅本轮临时项可清理 |
| 注册表路径不可写、替换失败、目录已提交时模拟进程退出 | 下次能区分未提交与已提交，不丢其他版本，不误删旧文件 |
| 同一版本下另一平台已存在 | 另一个平台记录和目录保留 |
| 1.0.0 → 1.0.1 → 1.0.2 | 最后基线含全部 5 个样本键，1.0.2 只发布新的 UFS Pak，旧引用仍可解析 |
| 自定义包只选 UFS、混选、非法名称 | 合法时产物符合选择且不注册，非法时无写入 |

- [ ] **05-E01** 逐项运行本节表中的工具异常与提交异常，给出预期错误、实际错误、是否运行后续工具及目录和注册表前后对照。
- [ ] **05-E02** 在独立副本重放 00 版本链，验证 1.0.2 只新增 UFS Pak、资产格式和旧引用保留。实包清单按五项样本的键集投影核对。
- [ ] **05-E03** 独立验证自定义包不注册，重名不会覆盖，失败后既有版本仍可读。逐入口记录已接入的新代码及尚未切换的默认路径。

**回退**　每次只切一种 Builder。回退到上一已验收实现前先完成未结束提交的恢复。保留新旧可读的历史清单，不用切换后台实现作为绕过删除或产物校验的办法。
