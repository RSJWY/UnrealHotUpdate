# 04 · 构建执行器、线程和取消

[总表](README.md) · 前置 [03](03-patch-plan.md) · 下一阶段 [05](05-artifacts.md)

**交付**　同一组步骤既能在面板异步执行，也能在 Commandlet 同步运行。每个请求只有一次结束通知。原生打包调用在 05 逐个接入，本阶段先用可注入的测试步骤验证控制流。

[执行约束](EXECUTION.md) · 核对 [K3 状态与副作用](CONTRACTS.md#k3)。

[04-A](#04-a) → [04-B](#04-b) → [04-C](#04-c) → [04-D](#04-d)

<a id="04-a"></a>
## 04-A　最小执行接口

> **范围**　C/Public/Build 与 C/Private/Pipeline 的执行器、步骤表和纯数据测试。
>
> **禁止**　不实现通用作业框架，不启动真实 UE 子进程，不替换正式 Builder。
>
> **验收**　将每个步骤 ID 追加到记录器，检查三种模式和预览顺序，任一步失败后不会调用后续业务步骤。

- [x] **04-A01** 在 `C/Public/Build/` 定义执行入口、结果、取消句柄、只读进度快照。在 `C/Private/Pipeline/` 实现串行步骤表和执行器。第一版使用静态步骤列表，不做全局插件注册系统或通用任务图。
- [x] **04-A02** 每步声明稳定的 StepId、执行线程、所需输入和输出。同步步骤返回 Continue、Skipped、StopNoChanges、Blocked、Failed 或 Cancelled，加诊断列表。异步调度只由执行器负责，步骤不得自行广播整个构建完成。
- [x] **04-A03** 最终状态为 Succeeded、NoChanges、Blocked、Failed、Cancelled。只有成功提交才为 Succeeded。NoChanges 对旧自动化保持正常退出，面板明确显示没有新版本。无法启动的请求也应返回一次可识别的结果。
- [x] **04-A04** 每次创建独立上下文和 RunId，步骤传递上下文引用，订阅者只读进度副本。禁止把上一轮的 `CurrentConfig`、`CurrentResult`、取消标记或 Chunk 计数器当作下一轮输入。

> 验证 | 04-A01,04-A02,04-A03,04-A04 | D:/HU04-20270102 下 python -B check.py 04A-01，GameUpdateEditor Win64 Development + 常规 Automation | 编译 38/38、发现/执行/通过 95/95/95，退出均 0。OrderedSteps 对齐 7/10/9 步和各 2 步预览，FailEachStep 覆盖 26 处失败、单次通知和重试，Terminals 与 RunIsolation 核对提交确认、无变化、启动失败及取消隔离 | Dev/Saved/HotUpdateBuild/Verification/04A-01/audit.json、new-cases.json，HotUpdateBuildPipelineTests.cpp

### 三种流程

| 顺序 | 基础包 | 补丁包 | 自定义包 |
| --- | --- | --- | --- |
| 1 | 校验版本、平台、打包设置 | 校验请求并解析直接基线 | 校验选择、输出名和优先级 |
| 2 | 扫描、预分包、启动依赖检查 | 02 快照、03 差异和计划 | 解析选中文件、只扩展 Cook 所需依赖 |
| 3 | 写暂存输入，执行 UAT | 复核计划，按需编译、Cook | 按需编译、Cook |
| 4 | 核对暂存目录、身份与移出的文件 | 验 Cook 输出，生成并核对容器 | 同补丁容器步骤 |
| 5 | 生成资产基线、首包关联清单 | 继承历史容器，生成两种清单 | 仅生成自定义包与本地报告 |
| 6 | 校验、提交与注册 | 校验、提交与注册 | 提交到自定义目录，不注册 |
| 结束 | 清理本次暂存并发出结果 | 同左 | 同左 |

预览只执行步骤 1–2。审计发生在创建发布产物之前。补丁现在的 `PrepareBuild` 可能先做全量 Cook，迁移时把编译和 Cook 移到计划之后。编译若改变有效输入，需重新校验计划。

<a id="04-b"></a>
## 04-B　线程与所有权

> **范围**　C/Pipeline 的线程调度、任务所有权、进度事件、E/Private/Adapters 桥接，以及原入口的早退修复。
>
> **禁止**　禁止后台访问 Slate、跨线程捕获栈上引用、游戏线程等待自身回调。旧 Builder 的正式构建逻辑仍保留。
>
> **验收**　预收集失败回调一次。同步栈对象、关窗、异步完成和任务销毁四个场景均无悬挂回调，结果一致。

| 操作 | 执行约束 |
| --- | --- |
| 读 UDeveloperSettings、AssetRegistry、UObject、路径转换所需模块 | 统一放在游戏线程采集，提前加载必要模块 |
| 源文件读写、排序、哈希、纯差异计算、子进程监视 | 异步模式使用工作线程，输入为已冻结的普通数据。后台不访问 Slate 或未确认线程安全的 UE 对象 |
| 刷新面板、通知、委托 | 切回游戏线程。用弱引用和 RunId 过滤已关闭面板与过期回调 |
| 同步 Commandlet | 在所属线程按顺序调用，不把任务派回正被阻塞的游戏线程。没有面板依赖，不要求 Builder 必须由共享指针构造 |

- [x] **04-B01** 逐处处理 `BuildPatchPackageAsync` 预收集失败、`BuildBaseVersion` 的同步栈对象与异步 `AsShared`、`ExecuteBuildInternal` 的 Promise 等待、`BuildCustomPackageAsync` 预解析和 `UHotUpdateCommandlet` 的等待循环。测试早退、失败和关窗。
- [x] **04-B02** 异步路径由服务持有任务直到终态，面板只订阅。游戏线程分段继续，禁止游戏线程等待需要游戏线程才能完成的 Future。模块关闭时停止接单、请求取消、解除委托并确认后台不再执行卸载模块代码。
- [x] **04-B03** 进度通知含阶段、当前项、总数、消息和是否可取消。阶段内单调，未知总量只显示忙碌。后台批量采样，避免每个哈希都向 UI 排一个任务。

> 验证 | 04-B01,04-B02,04-B03 | D:/HU04-20270102 下 python -B check.py 04B-fix01 final help；run.py Final 04B-fix01/InvalidBase base -- -version=invalid -platform=Windows；probe04Bgreen.py 04B-green02 4.2.3；variant04B.py 04B-variants03 4.5 new；branches04B.py 04B-patch01；replay04B.py run 和 compare | Editor、常规与定向退出 0，发现/执行/通过分别 110/110/110、7/7/7。早退逐次计数、栈对象、保活、关闭、4096 项采样、四组同步异步对照和首包哈希期取消通过。隔离探针 1/1、6/6、7/7：异步补丁依赖查询回到 GT，空依赖不调 Cook，首包 244 次哈希移至后台且逐项相同。旧 CLI 帮助/缺版本/非法首包退出 0/1/1；另用 Legacy 真实重放 W1 三版均退出 0，00-D 对照差异 0 | 各副本 Saved/HotUpdateBuild/Verification/ 下 Final 04B-fix01/audit.json、handoff.json，Sample 04B-red01、04B-green02 的 thread-check.json，04B-variants03、04B-patch01 的 checked.json，Replay 04B-W1/comparison.json

**旧入口复核**　初验 `Dev/04B-03` 的 101 条自动化覆盖了新执行器和旧 Builder 的早退，但没进入旧异步补丁查依赖及首包 UAT 后计算哈希的分支。隔离复现时在访问 AssetRegistry 前拦下工作线程调用，首包 244 次哈希均在游戏线程。修复后用旧任务托管器分段继续，直到最终回调才释放占用。Sample 使用暂存输入和 Cook 失败替身；实际 UAT、Cook 和列包对照仅来自 Replay 的旧 CLI，不是新执行器接入实包。

<a id="04-c"></a>
## 04-C　并发、失败与清理

> **范围**　C/Pipeline 的写任务互斥、取消、工作目录所有权和故障注入接口。
>
> **禁止**　拒绝第二个任务不能取消第一个。不得按进程名杀进程，也不得删除来历不明的文件。
>
> **验收**　在临时根模拟两个进程争用、工具运行期取消及提交期取消。释放锁后可重试，完成次数为一。

1. 预览仅创建内存会话。准备实际构建时先获得项目级独占权并复核输入。默认同项目只运行一个写任务，覆盖 Editor 与独立 Commandlet。跨进程使用操作系统可释放的互斥机制或排他文件句柄，按规范工程路径标识。不同项目显式共享输出时也要拒绝目标冲突。
2. 每轮独立工作目录。已有共享的 `Intermediate/MinimalPackageConfig.json` 和 `HotUpdateBasePackage.json` 由一个作用域对象管理。遇到来源不明的残留先诊断，不能覆盖别的任务或误用旧映射。
3. 收到取消后停止安排新步骤。轮询长操作，工具支持安全取消时只终止本次启动的进程树。否则等待退出并丢弃本次结果。不得清理还在被工具写入的文件。
4. 进入最终提交前检查最后一次取消。进入不可中断的提交小节后禁用取消，完成或回滚后返回真实结果。绝不先广播成功再保存注册表。
5. 所有路径统一收尾，按逆序释放临时文件、锁和订阅。首个业务错误保留，清理失败追加诊断。用一次性结束保护避免错误回调与取消竞争重复发出结果。

- [x] **04-C01** 为日志和进度注入收集器，为编译、Cook、打包、保存注册表注入替身。真实生产路径保留一个实现。保留旧委托签名，将 `NoChanges` 映射为兼容结果并由 UI 区别提示。
- [x] **04-C02** 在 Editor 的构建入口保留单一实现选择点。04 仅通过测试注入选择执行器。05–08 在隔离工程中显式选择新实现进行实包验证，记录选中的路径和 RunId，面板与 CLI 共用该选择。选择状态不写入正式预设、用户 INI 或 Runtime。新路径失败不得自动转用旧实现。禁止为了对照在同一输出目录同时跑两次实际构建。
- [x] **04-C03** 实现写任务互斥、取消检查、提交前最终检查和单次收尾。模拟两个进程争用同一工程以及两个工程写同一输出，第二个请求不应污染第一个请求的状态。
- [x] **04-C04** 用可延迟完成的外部工具替身验证取消顺序。工具退出或确认安全停止之前，不删除它使用的临时文件，晚到事件不能让取消结果翻转为成功。

> 验证 | 04-C01,04-C02,04-C03,04-C04 | D:/HU04-20270102 下 python -B check.py 04C-verify01 final targets help；run.py Final 04C-fix01/Tests tests HotUpdate.Core.Pipeline+HotUpdate.Editor.Pipeline+HotUpdate.Core.Config.Results；locks.py Final 04C-fix01；panel04C.py 04C-fix01 04C-panel-red02 04C-fix01 | Win64 三目标、依赖及 Automation 退出 0，常规 112/112、定向 22/22、独立 Slate 2/2。三个面板收到 NoChanges 均不报成功、历史刷新 0；成功对照刷新 1。入口失败不回退，非法首包 Legacy 退出 1。真实 UE 进程 108020 持有，104364 两类冲突均 0 步、完成一次，98376 重试各 7 步。原路径替换后拒写且保留两目录，重试成功；延迟工具尾写后清理，提交前取消零提交，提交中报告真实结果 | 各副本 Saved/HotUpdateBuild/Verification/ 下 Final 04C-verify01/audit.json、04C-fix01/handoff.json、Lock/checked.json、InvalidBase/editor.log；Dev 04C-fix01/Panel/Report/index.json

**归属复核**　同轮项目和输出路径规范化后相同只取一把锁，其他请求仍会冲突。工作目录除 `.owner` 外，还比对创建时持有的目录句柄对应的卷和文件 ID（非 Windows 使用设备号和 inode）。无法确认归属时不经该目录写入共享配置，不递归清理，保留诊断。这里只在 Win64 实测，正式入口仍走旧 Builder。

<a id="04-d"></a>
## 04-D　验收与回退

> **范围**　Pipeline 自动化、临时进程测试和已改调度逻辑的回归修复。
>
> **禁止**　不得以模拟步骤成功宣称真实打包通过，不在同一路径双跑。
>
> **验收**　覆盖下表全部场景，保存每步调用次序、线程、最终状态、通知次数、释放情况与下一轮启动结果。

| 拟新增 `HotUpdate.Core.Pipeline.*` | 断言 |
| --- | --- |
| OrderedSteps | 三条路径执行顺序与上表一致。NoChanges 和 Blocked 之后没有工具调用 |
| FailEachStep | 逐步注入失败，后续步骤调用数为 0，完成事件 1 次，下一次可以启动 |
| SyncAsyncParity | 同输入得到相同计划、错误码和结果。同步栈对象不会访问 AsShared |
| CancelDuringWork | 扫描、Cook、写清单前取消均无注册，工具退出后才清理 |
| ClosedPanel / Busy | 关窗无悬挂回调，第二次请求不重置第一轮状态，跨进程并发只有一方获得写权 |
| CommitRace | 提交开始后取消不产生「显示取消但实际发布」的矛盾 |

- [x] **04-D01** 依次在每个步骤的开始与完成处注入失败，保存后续步骤未运行、终态唯一和资源释放的证明。
- [x] **04-D02** 同步与异步回放同一输入。断言结果、错误和执行顺序一致，验证栈对象和面板生命周期。
- [x] **04-D03** 覆盖取消、重复请求、进程竞争、提交期间取消及下一次重试。分别记录替身与实际执行过的路径，不能将两类证据合并。

> 验证 | 04-D01,04-D02,04-D03 | D:/HU04-20270102 下 python -B check.py 04D-final02 final targets help；stand04Dfinal.py 04D-final02；panel04C.py 04D-final02 04C-fix01 04D-final02；locks.py Final 04D-final02；pie04Dfinal.ps1；matrix.py 04D-final02；audit04Dfinal.py | Win64 三目标、模块检查及 79 个独立编译单元退出 0；常规发现/执行/通过 112/112/112，独立 Pipeline 21/21、PIE 1/1、Slate 2/2，失败 0。两轮各 52 个故障断点，后续 0 步、完成一次、重试 52/52。4 对回放的请求、线程序列、结果和错误均符合预期；补丁计划双摘要及键一致。三处取消均零注册，延迟工具尾写后清理，提交竞争的通知与实际结果一致。真实三进程各 1/1，两类冲突均 Busy，重试各 7 步。旧 CLI 帮助/缺版本/非法首包退出 0/1/1 | 各副本 Saved/HotUpdateBuild/Verification/ 下 Clean 04D-rebuild01；Final 04D-final02 下 audit.json、compile.json、matrix.json（318 个独立 RunId）、verified.json、Lock/checked.json、PIE/travel.json；Dev 同运行号 Panel/Report/index.json

**复核边界**

- `SyncAsyncParity` 的补丁成功与 Cook 失败场景分别用 `Sample(0, 2)` 独立运行 `AnalyzePatch`。Cook 集合是 Body、Hero、Icon，UE 入包集合只有 Hero、Icon，UFS 为 tuning.json。分析使用真实纯数据算法，编译、Cook、出包、提交仍是替身。
- `Dev/04D-negative01/comparison.json`：仅在隔离副本同时注入异步请求标记变动、`RevalidatePatch` 跑错线程和成功回调误报取消。旧断言 2/2 误过；补强后两项均检出，UE 进程仍返回 0，按报告判失败。已恢复副本并重编，以上正式验收不含注入。
- `Clean/04D-W1/comparison.json`：另用 `replay04D.py run`、`replay04D.py compare` 重放旧 CLI，三版日志分别确认 `BuildRoute=Legacy`。清单和实物列包与 00-D 对照差异 0，纯 UFS 版未调 Cook。这不是新执行器的实包验收。

**退出条件**　新执行器通过上述用例，面板和命令行现有入口仍可运行。执行器未接真实产物时在进度表标明仅通过替身测试。若线程切换异常，停用新入口并回到旧 Builder，不关闭已验证的前置保护。
