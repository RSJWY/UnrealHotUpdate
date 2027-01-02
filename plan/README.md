# HotUpdatePlugin 构建重构实施计划

本计划面向 `GameUpdate`（UE 5.9）。从一次真实补丁构建出发，让开发者在 Cook 前知道哪些资源会进入补丁、为什么进入、哪些问题会阻止发布，并让编辑器和自动化构建得到相同结果。

**初始状态**　建立计划时尚未实施。最新状态以本页进度表、分项勾选和验证记录为准。首次从 [00-A 固定对照环境](00-baseline.md#00-a) 开始。初次静态核对时主仓库为 `0a039f9`，插件子仓库为 `3731b27`。开始实施时先记录实际版本，后续按符号定位，行号可能变化。

## 给 Flash 的入口

先读 [执行约束](EXECUTION.md)，再看当前小节开头的范围、禁止项和验收条件。遇到版本关系、删除、Cook、提交或恢复问题，按 [K1–K5 兼容性与失败判定](CONTRACTS.md) 逐项核对。每个勾选项有固定编号。未执行的检查不能记作已通过。

在主仓库根运行 `./plan/Test-Plan.ps1` 查看下一小节。使用 `./plan/Test-Plan.ps1 -Task 00-A01` 核对某个具体任务。脚本只读本目录，检查编号、勾选、证据对应关系和前置进度，不会启动 Unreal 或修改文件。它不能代替业务验证。

**可直接复制给 Flash 的首轮指令**

> 按 plan 实施，先运行只读进度检查。本次只做 00-A。先列出当前两仓库状态、要读写的路径和验证步骤。使用独立测试副本，禁止改主工程配置或插件实现。按实际结果勾选、附证据并更新索引。未通过的保留未勾选，报告首个阻塞、已完成内容和下个编号。

**接续指令**

> 按 plan 执行下一未完成小节。核对上次的实测证据与当前代码。先复现再修改，只动本节所需文件。逐项复核禁止行为和验收条件，更新勾选与证据，完成本节后交接，不自行扩展到其他阶段。

## 按什么顺序做

下面每行对应一个可以独立验收的阶段。编号也是交接时使用的任务前缀。00–09 构成首轮实施，10 按项目需求单独排期。按表自上而下执行，阶段内遵循文档小节顺序。05 先做提交保护，顺序为 A → D → B → C → E。可以记录后续阶段的负例，不得提前勾选。

| 阶段 | 先完成 | 交付物与停止点 | 状态 |
| --- | --- | --- | --- |
| [00 基线与测试样本](00-baseline.md) | 无 | 能重放现有构建，区分已知问题和回归 | 已验收 |
| [01 模块与迁移边界](01-modules.md) | 00 | Core 可独立编译，旧入口、类型和配置仍可用 | 已验收 |
| [02 资源快照与依赖](02-snapshot.md) | 01 | 新旧清单可读，每个入选项可追溯 | 已验收 |
| [03 差异与补丁计划](03-patch-plan.md) | 02 | 无副作用预览，能区分无变化、删除和缺失 | 已验收 |
| [04 构建执行与取消](04-pipeline.md) | 03 | 统一同步和异步路径，失败不继续，完成只通知一次 | 已验收 |
| [05 打包、校验与提交](05-artifacts.md) | 04 | 三类构建迁移，真实产物可校验，注册失败可恢复 | 进行中 |
| [06 分包与首包审计](06-chunks.md) | 02、05 | 最小包计划能与实际 Chunk 和首包身份核对 | 待实施 |
| [07 编辑器交互](07-editor.md) | 03、04、06 | 可查来源、预览、定位阻塞项并用同一计划构建 | 待实施 |
| [08 配置、报告与 CI](08-config-ci.md) | 05、06、07 | 面板与命令行共用预设，可重现和复查历史 | 待实施 |
| [09 端到端验收](09-acceptance.md) | 00–08 | 矩阵有证据，旧入口完成切换，Wiki 同步 | 待实施 |
| [10 后续专项](10-extensions.md) | 各项单列 | 业务分组、资源发现、Shader、WP、性能专项 | 按需 |

**可提前交付的两个节点**

- 做完 03，可以通过自动化用例检查资源变化和删除策略。实际打包仍走原路径，不能宣称现有构建已执行新规则。
- 做完 05，优先用一套 Windows 首包和两个连续补丁验证新后端。基础包和自定义包逐条切换，保留原面板入口。06–08 在这条路径上增加审计与操作能力。

## 架构决策

借鉴 HotPatcher 的[分阶段构建](https://github.com/hxhb/HotPatcher/blob/aa0f09b276284184807077c2818df4af6491283c/HotPatcher/Source/HotPatcherCore/Private/CreatePatch/PatcherProxy.cpp#L200-L219)、[分包遗漏检查](https://github.com/hxhb/HotPatcher/blob/aa0f09b276284184807077c2818df4af6491283c/HotPatcher/Source/HotPatcherCore/Private/CreatePatch/PatcherProxy.cpp#L441-L489)和配置留档思路。插件保持独立，不新增 HotPatcher 依赖，不复制其自定义 PackageWriter 或引擎私有成员访问代码。

```text
编辑器面板 / Commandlet
    ↓ 解析选项，冻结输入
资源快照 + 依赖图 → 差异报告 → 补丁计划 → 分包审计
                                  ↓
                         执行器按计划调原生工具
                                  ↓
              核对产物 → 写清单 → 提交目录与注册表
                                  ↓
                  现有客户端检查、下载、安装与回退
```

| 设计问题 | 本轮决策 |
| --- | --- |
| 哪部分进入游戏 | 保留 HotUpdate 运行时。构建服务放到仅编辑器目标使用的 HotUpdateCore，Slate 和旧入口适配留在 HotUpdateEditor |
| 怎样防止预览与构建不一致 | 预览产生可比较的计划，执行前复核输入指纹，执行后按相同条目核对产物 |
| 谁负责 Cook | 继续使用基础包 UAT、补丁与自定义包的原生 Cook、UnrealPak。构建步骤负责组织和验证 |
| 哪份数据能发布 | 仅发布已有协议要求的文件。构建配置、快照、审计报告不下发，不向客户端暴露本机路径 |
| 删除如何处理 | 首轮记录删除意图并阻止含未解决删除的补丁发布。重新发首包可真正移除资源。旧容器隐藏机制单独设计 |
| 平台范围 | 首轮以 Windows 实机闭环为验收样板，保留 Android、IOS、Linux 接口与历史数据。平台实测结果逐项登记 |
| 哪些改动另外立项 | 客户端协议变化、运行时按需 DLC、云端上传、新加密方案和多进程 Cook 均不与本轮混发 |

## 不能破坏的约定

1. 以 `1.0.0 → 1.0.1 → 1.0.2` 为例，最后一版的直接比较基准是 `1.0.1`，注册表记录这个值。发布清单和文件清单里的 `baseVersion` 都是 `1.0.0`。保留每个历史容器自己的版本。
2. `filemanifest.json` 继续表示该版本的完整资源基线。`manifest.json` 给客户端使用。`BasePackage.json` 属于首包，`latest.json` 为部署入口。构建不能自动切换服务器入口。
3. 客户端的必要容器、分区文件、大小、哈希校验、安装提交和回退策略保持有效。最小包缺资源时禁止放行。
4. `Saved/HotUpdateBuild/` 与运行时 `Saved/HotUpdate/` 隔离。保留现有默认目录、自定义输出和旧路径查找。共享的 Intermediate 文件、Cook 缓存和注册表需要并发保护。
5. 计划文件归主仓库。文中 `P/` 代指 [Plugins/HotUpdatePlugin/](../Plugins/HotUpdatePlugin/)，`E/` 代指其 `Source/HotUpdateEditor/`，`C/` 为拟增的 `Source/HotUpdateCore/`，`R/` 为 `Source/HotUpdate/`。各阶段的新增文件名和接口名都是提案。

## 实施与交接方式

- 默认每次选一个小节，例如 `03-B`。指定 `03-B02` 时只处理该项。读本页、对应章节和关联测试，先复现或写失败用例，再改实现。一个变更尽量只做迁移或行为修正中的一种。
- 每阶段完成后按 [09 的证据规则](09-acceptance.md)核对。按 [证据格式](EXECUTION.md) 逐节登记实际验证，只勾选通过的任务，索引状态用「待实施 / 进行中 / 阻塞 / 已验收」。跳过的测试写明影响，不将编译通过视为打包验证。
- 主仓库和子仓库分别看状态。修改插件流程、配置、产物时同步 [发布 Wiki](../Plugins/HotUpdatePlugin/Wiki/PackagingAndUpdates.md)、[版本管理](../Plugins/HotUpdatePlugin/Wiki/VersionManagement.md) 或 [迁移指南](../Plugins/HotUpdatePlugin/MIGRATION.md)。计划只跟踪设计与执行。
- 执行中需要调整决策时，在原章节更新约定和测试，再记录理由。不要把同一条协议在多个文件中分别改成不同版本。

| 任务 | 主仓库 / 插件版本 | 验证命令或证据路径 | 未通过项与下一步 |
| --- | --- | --- | --- |
| 规划 | 0a039f9 / 3731b27 | 静态梳理，未运行 UE 构建 | 从 00-A01 开始 |
| [00-A 固定对照环境](00-baseline.md#00-a) | 12b8168 / 3731b27 → edc3afd（退出日志修复） | `../HU00A-20270101/Saved/HotUpdateBuild/Verification/`：`00A-1834` 隔离核对、Editor 构建退出 0、默认帮助崩溃退出 3；`00A-1848` 日志级别对照；`00A-native-log-01` 改用 UE_LOG 后默认帮助退出 0、缺版本号退出 1 | 本机 `Package.bat` 已取消跟踪。未打包。下一步 `./plan/Test-Plan.ps1 -Task 00-B01`，核对旧入口和产物。 |
| [00-B 调用边界与现有测试](00-baseline.md#00-b) | 514e13c / eef88dd | `../HU00B-20270101/Saved/HotUpdateBuild/Verification/00B-1944/`：`outputs.md`、`calls.md`、`test-results.csv`。Editor 构建 596/596，常规 17/17，独立 PIE 1/1，CLI 帮助与负例退出 0/1。 | 空目标 PIE 首次假阳性，指定 TopDown 后已核实切图，4 条警告。无旧实包，首包自定义输出与基线分流待实测。下一步 `./plan/Test-Plan.ps1 -Task 00-C01`，准备独立样本和负例。 |
| [00-C 固定样本与旧构建实测](00-baseline.md#00-c) | 147d770 / eef88dd | `../HU00C-20270101/Saved/HotUpdateBuild/Verification/00C-2008/`：六组负例、同盘失败。`D:/HU00C-20270101/Saved/HotUpdateBuild/Verification/00C-cross/`：`source-deltas.zip`、`replay-check.json`、`postcheck.json`。W1、W2 均重放至 1.0.2，仅 UFS 时未启动 Cook；12 个 Pak 测试通过。 | 同盘 W1 的相对路径匹配失败，跨盘同输入成功。W3/W4 各移出两个容器，UAT 0、首包清单校验失败 CLI 1，未注册、未跑后续补丁；详见 `minimal-check.json`。只完成采样，未切换正式入口。下一步 `./plan/Test-Plan.ps1 -Task 00-D01`。 |
| [00-C 后单独修复 W3/W4](00-baseline.md#00-c) | 147d770 / eef88dd → 7e7c655 | `D:/HUMinFix-20270101/Saved/HotUpdateBuild/Verification/minimal-01/audit02.json`：最小 Pak、IoStore 首包 CLI 均从 1 变为 0，双清单、来源版本、文件哈希和注册表已核对，常规自动化 17/17。 | 1.0.1 继承来源正确，但两组补丁都将 10 个未变的白名单及依赖键误报删除，差异核对失败，未发布。留给 02/03-B02。下一步仍为 `./plan/Test-Plan.ps1 -Task 00-D01`。 |
| [00-D 回归判据](00-baseline.md#00-d) | 8829cdf / 7e7c655 | `D:/HU00D-20270101/Saved/HotUpdateBuild/Verification/00D-2326/`：`baseline.md`、`scan02/`、`tests02/tests.log`、`risks01/targets.json`。重核四组 10 版、28 个实物，比较器 17/17。W1/W2 源增量及历史链可重放。 | 基线已验收，未修正旧行为。目标断言 13/24 符合；真实 CLI 仅删除仍报成功，另 10 条偏差来自离线分支，非完整 UE 验收。W3/W4 误删仍待处理。下一步 `./plan/Test-Plan.ps1 -Task 01-A01`。 |
| [01-A 模块骨架](01-modules.md#01-a) | 94fe72d / 7d79611 | `D:/HU01-20270102/Dev/Saved/HotUpdateBuild/Verification/01A-01/boundary.json`：Editor 602/602、Game Development 77/77，帮助 0、加载 1/1、菜单和工具栏各 1 项。游戏目标仍仅含 Runtime。 | UBT 返回 0 后打印日志遇到 GBK 编码错误，已保留原始结果并重解析；首次 Python 不能直接读 Sections，Menu02 用原生对象转储核实。未切换打包。下一步 `./plan/Test-Plan.ps1 -Task 01-B01`。 |
| [01-B 旧类型与路径](01-modules.md#01-b) | 36dfba3 / 8cbeb6b | `D:/HU01-20270102/Dev/Saved/HotUpdateBuild/Verification/`：`01B-01/Paths` 13/13，`01B-before02`、`01B-compare01` 各 1/1；`audit.json` 139 项一致。旧类型、设置、蓝图、面板和只读查找均已核对。 | 初次探针统计只识别 HotUpdate 前缀，修正外部报告读取后重新采样。仅迁移路径，不改旧注册和打包入口。下一步 `./plan/Test-Plan.ps1 -Task 01-C01`。 |
| [01-C 请求、结果与工具边界](01-modules.md#01-c) | 6015048 / ef1614a | `D:/HU01-20270102/Dev/Saved/HotUpdateBuild/Verification/`：`01C-03/Auto` 22/22，`01C-pair01` 入口重放 1/1，`01C-smoke02/checked.json` 真实单文件 Pak 生成、列包、校验与解包通过。 | 真实工具仅测非资产；IoStore 三件套使用替身，不替代后续实包验收。未切换正式入口。下一步 `./plan/Test-Plan.ps1 -Task 01-D01`，干净副本验证三目标、独立编译和旧入口。 |
| [01-D 迁移边界验收](01-modules.md#01-d) | 52106df / 99daead | `D:/HU01-20270102/Clean/Saved/HotUpdateBuild/Verification/`：`01D-02` 三目标退出 0，自动化 32/32、PIE 1/1；`01D-standalone` 25/25，旧表及基准选择、真实自定义 Pak 与 IoStore 三件套通过。`Final/Saved/HotUpdateBuild/Verification/01D-W1b` 重放三版，00 对照差异 0。 | 01 全部 15 项已验收。修复缺失头依赖，保留空 URL 和导航警告记录。正式打包仍走原入口，W3/W4 误删等旧偏差尚未修正。下一步 `./plan/Test-Plan.ps1 -Task 02-A01`，本次不启动 02。 |
| [02-A 拆出输入采集](02-snapshot.md#02-a) | 870807e / f2ef4cd | `D:/HU02-20270102/` 各副本 `Saved/HotUpdateBuild/Verification/`：Dev `02A-02` 常规 40/40、`02A-standalone02` 6/6；Sample `02A-project02/contexts.json` 三版两种范围的编辑器与 Commandlet 结果一致。 | 首轮构建争用超时、跨版取样和旧类名差异均已复测。保留原白名单范围可找回全部 10 个未变键，未切换打包。下一步 `./plan/Test-Plan.ps1 -Task 02-B01`。 |
| [02-B 统一键和源记录](02-snapshot.md#02-b) | 692bc69 / 1519a6d | 沿用 02-A 验证根。Dev `02B-01`、`02B-02` 三目标退出 0，常规 50/50，Core 独立编译 21/21。Sample `02B-pair01/cross-root.json` 两盘三版两范围字节一致；`02B-lock02/checked.json` 实盘锁定阻断、释放恢复。 | 外部边排序和参数拆分已复核，保留空 URL 警告。旧入口不变。下一步 `./plan/Test-Plan.ps1 -Task 02-C01`。 |
| [02-C 依赖图与原因链](02-snapshot.md#02-c) | ec1361c / 187ff8e | Dev `02C-02` 常规 56/56，8193 节点各查询一次；Sample `02C-reference01`、`02C-pair02/graph-comparison.json` 独立校验四种策略，96 组共 7144 条最短路径对齐。 | 首轮输入变化，重编并在两盘使用同版源码复核。图不判断发布；未改正式打包。下一步 `./plan/Test-Plan.ps1 -Task 02-D01`。 |
| [02-D 兼容读取和持久化](02-snapshot.md#02-d) | c48b983 / fae99b3 | `D:/HU02-20270102/Final/Saved/HotUpdateBuild/Verification/02D-clean02/audit.json`：三目标退出 0、常规 63/63、PIE 1/1。Sample `02D-pair02` 20 次扩展往返、11 对旧报告一致；`02D-cli01` 12 条 CLI 正负例；`02D-ufs01-W1`、`02D-ufs01-W2` 各重放 UFS 补丁。 | 02 全部 16 项已验收。两轮漏检、独立编译缺头和探针链接失败均已复测。扩展默认不写，最小包范围判断仍留给 03-B02。下一步 `./plan/Test-Plan.ps1 -Task 03-A01`，本次止于 02。 |
| [03-A 明确版本身份](03-patch-plan.md#03-a) | 82a2bea / 9d4b92c | `D:/HU03-20270102/` 各副本 `Saved/HotUpdateBuild/Verification/`：Dev `03A-before/baseline.json`、`03A-01` 常规 63→69 全过；Sample `03A-resolve01/checked.json` 真实历史 10 份、锁定/释放各 50 例，原始 33 份文件未变。 | 旧版构建期间新增的 3 个源文件触发前后差异，已对齐旧版 1430 项和新版 1433 项。W3/W4 旧清单 3 个纯 Pak 继承时类型字符串改变，来源和文件逐项一致，见 `legacy-type-observation.json`。保留空 URL 警告；未切换正式打包。下一步 `./plan/Test-Plan.ps1 -Task 03-B01`。 |
| [03-B 单一差异算法](03-patch-plan.md#03-b) | d9d5144 / fc4981c | Dev `03B-02` 常规 75/75、独立 8/8。Sample `03B-history02/checked.json` 70 对历史清单、122 组旧接口、51 组 Core 差异；W3/W4 已逐键区分范围变化与删除。 | 追加反例首轮 2/4、进程仍为 0；修复过期图、UFS 状态和旧边未知时的直接依赖复核，纠正 TSet 编译错误后复测通过。仅转发旧比较，不切换发布规则。下一步 `./plan/Test-Plan.ps1 -Task 03-C01`。 |
| [03-C 构造补丁计划](03-patch-plan.md#03-c) | 6bde415 / 0819db0 | Dev `03C-03` 常规 82/82、独立 6/6。Sample `03C-pair03/checked.json` 两盘各 106 组计划、116 次复核，五键投影与历史实物对齐。 | 首轮进程计数器因目录尾斜杠未挂接，规范化后重测。`03C-red01` 暴露同版重选基线、快照格式矛盾及改名提示被清理，已修复并重跑。未启用正式预览/打包入口。下一步 `./plan/Test-Plan.ps1 -Task 03-D01`。 |
| [03-D 预览回归与只读验收](03-patch-plan.md#03-d) | 0895d70 / 966fdcd | `D:/HU03-20270102/Final/Saved/HotUpdateBuild/Verification/03D-clean01/audit.json`：三目标退出 0，常规 91/91、Plan 子集 22/22、PIE 1/1，独立编译 70/70。Sample `03D-final01/key-deltas.json`：84 对 14340 行，未解释差异 0。 | 03 共 16 项已验收。旧基准探针和改名夹具错配已修正；PIE 有 3 条空 URL 和 1 条导航警告。全工程样本有 71 或 78 个硬引用目标缺少提供方物证，保留阻断，未切正式构建。下一步 `./plan/Test-Plan.ps1 -Task 04-A01`，本次止于 03。 |
| [04-A 最小执行接口](04-pipeline.md#04-a) | 27142a9 / 6b96d24 | `D:/HU04-20270102/Dev/Saved/HotUpdateBuild/Verification/`：`04A-before/baseline.json` 91/91 → `04A-01/audit.json` 95/95。静态步骤用替身验证，预览 Ready 非提交。 | 旧版采样后源端已有四处新改动，回查旧副本 1447 项摘要一致；新版前后 1450 项一致，空 URL 警告 1 条。未切正式入口。下一步 `./plan/Test-Plan.ps1 -Task 04-B01`。 |
| [04-B 线程与所有权](04-pipeline.md#04-b) | b97b4a5 / 3a34513 | Dev `04B-03` 常规 101/101，异步补丁线程序列 GWGWWWWWWG；移除首包 Promise 和 CLI 轮询，旧 Builder 由模块托管到终态。 | `04B-02` 核验时服务源码变动，已重编重测；保留空 URL 警告 1 条。未切正式入口。下一步 `./plan/Test-Plan.ps1 -Task 04-C01`。 |
| [04-C 并发、失败与清理](04-pipeline.md#04-c) | 3aa51b2 / 130ca25 | Dev `04C-03` 常规 108/108；`Lock/checked.json` 三个 UE 进程各 1/1；`04C-panel01` 三面板构造，真实补丁控件收到替身 NoChanges 不报成功。写锁与清理仅用于新执行器。 | `04C-01` 异步栈对象触发 AsWeak 断言退出 3；增加三入口所有权检查和拒绝回归后通过。共享配置要求同卷硬链接，异常保留诊断；尚未接真实工具。下一步 `./plan/Test-Plan.ps1 -Task 04-D01`。 |
| [04-D 验收与回退](04-pipeline.md#04-d) | 28a8d47 / 8350170 | `D:/HU04-20270102/Final/Saved/HotUpdateBuild/Verification/`：`04D-before` 干净三目标 648/648、77/77、66/66；仅更新四个测试文件后 `04D-clean01` 三目标及依赖复核，常规 109/109、Pipeline 18/18、PIE 1/1。双进程实测两类写冲突，第三进程重试成功。 | 04 共 14 项已验收。PIE 有 3 条空 URL 和 1 条导航警告，目标切图已核对。新执行器的打包、提交与注册仅经替身验证，正式面板与 CLI 仍走旧 Builder。下一步 `./plan/Test-Plan.ps1 -Task 05-A01`，本次止于 04。 |
| [04-B 复核旧入口线程交接](04-pipeline.md#04-b) | e76bd78 / 9827fb6 | 同一验证根：Final `04A-recheck1531` 对照 4/4，`04B-fix01` 常规 110/110、定向 7/7。Sample `04B-red01` 复现后台查依赖、GT 哈希，`04B-green02` 修复后 244 条一致；`04B-variants03` 暂存 6/6、`04B-patch01` 替身 7/7。Replay `04B-W1` 旧 CLI 实包 1.0.0 → 1.0.2，清单和列包对照差异 0。 | Replay 首次 Game 复制 DirectML、再测 D3D12Core 被拒，核对原件后仅在副本补齐缺失 DLL、串行 UBT 退出 0，见 `04B-W1game03/copy-audit.json`。常规空 URL 警告 1 条。未切换正式路径，下一步按本次范围复测 04-C、04-D。 |
| [04-C 复核工作目录与无变化结果](04-pipeline.md#04-c) | 40741ce / a7288be | Final `04C-fix01` 编译 51/51、定向 22/22、三个进程各 1/1，`04C-verify01` 三目标及模块校验退出 0、常规 112/112；Dev `04C-fix01` 真实 Slate 接收替身结果 2/2。 | Final `04C-red01` 的同键误拒与目录替换共 4 个失败断言、Dev `04C-panel-red02` 首包及自定义包误报成功与多刷新共 3 个失败断言，均已修复重测。常规空 URL 警告 1 条，非 Windows 未测。下一步复测 04-D。 |
| [04-D 复核验收矩阵](04-pipeline.md#04-d) | 7556a3d / 83dbe9f | `D:/HU04-20270102/` 各副本 `Saved/HotUpdateBuild/Verification/`：Clean `04D-rebuild01` 干净三目标 648/648、77/77、66/66；补强两个测试文件后 Final `04D-final02/verified.json` 核对 318 个运行号，常规 112/112、Pipeline 21/21、独立编译 79/79、三进程、PIE 1/1、Dev Slate 2/2。Clean `04D-W1` 旧 CLI 三版实包对照差异 0。 | Dev `04D-negative01` 中旧断言漏掉的三种故障均已检出，已恢复副本。常规 1 条空 URL 警告，PIE 3 条空 URL、1 条导航警告，已核实切图。04 的 14 项复核完毕；新执行器只接真实纯数据分析，工具与提交仍用替身，未切正式入口。下一编号 `05-A01`，本次止于 04。 |
| [05-A 原生工具和逐包校验](05-artifacts.md#05-a) | ae5f59a / 69c3b4f | `D:/HU05-20270102/` 各副本 `Saved/HotUpdateBuild/Verification/`：Dev `05A-before` 三目标 648/648、77/77、66/66，常规 112/112 → `05A-final01/verified.json` 121/121，独立编译 83/83；Sample `05A-red01` 旧误报，Win Test `05A-real02` UBT、Win 中文 `05A-unicode03` 真实 Cook 与缓存对照 11/11，两个 Legacy CLI 退出 0。 | `05A-compile01` 同步到测试写入中途的未闭合条件编译，补齐后重测。`05A-native01/02` 中文路径 MSVC C1083，另用同源独立模块验证 Cook；采样编码及源变动已重核。常规空 URL 警告 1 条，非 Windows 只核参数。下一编号 `05-D01`，尚未切换默认入口。 |
