# 08 · 构建预设、版本留档与命令行

[总表](README.md) · 前置 [05](05-artifacts.md)、[06](06-chunks.md)、[07](07-editor.md) · 下一阶段 [09](09-acceptance.md)

**交付**　面板和 CI 能复用一份可审查的非敏感构建配置，历史版本保留有效参数和结果。下文新增 JSON 和参数均为拟实施接口，实施前只能使用 [00 的现有命令](00-baseline.md)。

[执行约束](EXECUTION.md) · 核对 [K1 数据归属](CONTRACTS.md#k1) 和 [K3 退出判定](CONTRACTS.md#k3)。

[08-A](#08-a) → [08-B](#08-b) → [08-C](#08-c) → [08-D](#08-d)

<a id="08-a"></a>
## 08-A　区分预设、有效配置与个人偏好

> **范围**　C/Config 预设解码、编码和 E/Private/Adapters 参数转换，使用临时预设与合成敏感值测试。
>
> **禁止**　禁止直接序列化所有反射字段或完整 EditorSettings。不得提交实际密钥、个人目录或覆盖项目默认配置。
>
> **验收**　显式 false 能覆盖 true，缺省字段不覆盖预设。配置往返摘要一致，错误定位到具体字段。

| 数据 | 存储方式 | 恢复规则 |
| --- | --- | --- |
| 可共享预设 | 导入导出的 JSON，可选存放在 `Config/HotUpdate/Presets/` | 只有显式选择才加载；不含临时状态 |
| 本次有效配置 | 成功版本旁的 `BuildInfo/BuildConfig.json` | 保存已解析的非敏感参数，注明引擎、工程、插件版本与输入摘要 |
| 个人面板偏好 | 保留现有 `EditorPerProjectUserSettings.ini` | 仅面板使用，不影响无人值守构建 |
| 本机凭据与加密材料 | 继续从受控本机设置读取 | 仅记录是否启用和非敏感标识，绝不导出原值 |

拟定 v1 预设样例。示例用 00 的 Windows IoStore 测试组，基线采用自动查找。

```json
{
  "schemaVersion": 1,
  "mode": "patch",
  "version": "1.0.1",
  "baseVersion": "1.0.0",
  "platform": "Windows",
  "assetFormat": "iostore",
  "cookMode": "incremental",
  "skipBuild": true,
  "dependencyPolicy": "IncludeAll"
}
```

- [ ] **08-A01** 在 `C/Private/Config/` 实现显式字段白名单和版本解析。`mode` 为 base 或 patch，`version` 为目标，`baseVersion` 为直接比较基准。`manifest` 可指定文件基线，`output` 可指定输出根。配置中相对路径统一相对工程根，旧命令行路径保留原解释方式。输出报告使用可移植路径。
- [ ] **08-A02** 基础包配置覆盖构建类型、纹理格式、最小包、白名单、None/Size 分包和容量。首包资产格式由项目设置决定，配置指定时用于一致性检查。补丁覆盖直接基线、Full/Incremental/Skip、依赖、压缩和资产格式。涉及密钥的选项在本地安全解析，缺失时明确失败，不能悄悄关闭。
- [ ] **08-A03** 自定义包可由面板导出和导入，标明 `mode=custom`，保存选择键、名称和优先级。首轮命令行仍只支持 base/patch，传入 custom 明确返回不支持。不要把个人绝对文件列表误当跨机器可用配置。
- [ ] **08-A04** 解析优先级从低到高为业务默认值及项目设置、显式预设、显式 UI 编辑或命令行覆盖。加载预设不能混入上次面板残留值。只为实际出现的参数覆盖，允许布尔显式 false。旧无值开关仍表示 true。冲突选项输出字段级错误。
- [ ] **08-A05** 新预设严格校验未知字段、高版本、非法枚举、缺失必选字段、负容量及不适用组合。旧 CLI 对未知平台等已有默认回退时先保留并给出警告。缺省与显式空值要分别测试。
- [ ] **08-A06** 规范化输出排序、UTF-8、字段大小写和数值单位。配置往返后有效输入及计划摘要一致。相同配置不保证后来修改过的源文件能重建相同产物，报告提示源版本与输入差异。

<a id="08-b"></a>
## 08-B　命令行与 CI

> **范围**　E/HotUpdateCommandlet、C/Config 的 CLI 解析、同步调度接线和帮助示例。需要时只更新 Package.bat 参数兼容部分。
>
> **禁止**　不更换 -run 名，不在校验前把缺省值写死，不触发远程动作。正式报告留档由 08-C 完成。
>
> **验收**　旧命令仍可运行。新参数用最小报告先验证 Ready、NoChanges、Blocked 和过期摘要，记录进程码和实际副作用。

保留 `UHotUpdateCommandlet::Main` 的类位置及 `-run=HotUpdate`。先识别 `-help`、预设和显式参数，再校验最终版本号、平台与模式。共用 01 的适配器和 04 的同步执行器。

| 参数 | 约定 |
| --- | --- |
| 原有参数 | 保留 `-mode -version -baseversion -platform -output -manifest -shipping -skipbuild -minimal -whitelist -chunkstrategy -chunksize -textureformat -skipcook -incrementalcook -iostore -help` |
| 拟增 `-config=<path>` | 显式加载预设，可被后续显式参数覆盖，非法路径直接失败 |
| 拟增 `-dryrun` | 运行可用的分析和分包预检，停止于工具调用前。只输出日志或显式选择的报告 |
| 拟增 `-report=<path>` | 写机器可读摘要。目标不能覆盖输入基线、注册表、发布目录和其他构建产物 |
| 拟增 `-expectplan=<digest>` | 重算并对比上次批准的计划摘要，输入过期返回失败。不能直接执行外部计划中的文件指令 |

**拟定命令示例**　使用 [00](00-baseline.md) 初始化的变量，预先创建上述预设。示例只执行分析。

```powershell
$Preset = Join-Path $PWD 'Config\HotUpdate\Presets\WindowsPatch.json'
$RunId = [guid]::NewGuid().ToString('N')
$Report = Join-Path $PWD "Saved\HotUpdateBuild\Verification\$RunId\preview.json"
& $Editor $Project -run=HotUpdate "-config=$Preset" -dryrun "-report=$Report" -unattended -nop4
if ($LASTEXITCODE -ne 0) { throw '补丁预检未通过' }
if (!(Test-Path -LiteralPath $Report)) { throw '没有生成预检报告' }
$Preview = Get-Content -LiteralPath $Report -Raw | ConvertFrom-Json
if ($Preview.status -eq 'NoChanges') { Write-Output '本次无变更' }
elseif ($Preview.status -eq 'Ready' -and $Preview.planDigest) { Write-Output $Preview.planDigest }
else { throw '报告中缺少有效计划或预检未通过' }
```

- [ ] **08-B01** 预览结果为 Ready、NoChanges、Blocked、Failed 或 Cancelled。正式执行采用 04 的状态。保留进程码 0 表示成功、可执行预览或无变化，1 表示失败、阻塞或取消。CI 只有在正式结果为 Succeeded 且验证完成时才收集可发布文件。
- [ ] **08-B02** 建议流程为编译、跑测试、生成预览、检查诊断、携带 `-expectplan` 正式构建、读回清单、留存报告。NoChanges 结束且不上传。CI 发布服务器操作不在本次实现范围。
- [ ] **08-B03** `Main` 当前会输出完整参数。改为白名单摘要，检查工具命令行、异常和失败日志也不包含凭据、加密材料或受保护的本地配置内容。同步更新 `-help` 和 [Package.bat](../Package.bat) 的既有示例，保持原位置参数可用。
- [ ] **08-B04** 为 -config、-dryrun、-report、-expectplan 补齐解析、帮助和最小报告结果。将真正执行的前置条件与参数解析分别测试，失败时不能写出成功状态。

<a id="08-c"></a>
## 08-C　构建报告与配置回放

> **范围**　C/Reports、05 的留档接点、E/Widgets 历史查看和回放。
>
> **禁止**　不把 BuildInfo 放入发布白名单，不让覆盖已有版本成为回放默认动作。
>
> **验收**　有效配置可回放到新目标，旧版缺附件时降级。验证报告导出失败与本地提交成功可同时被准确表达。

成功时写入对应 `filemanifest.json` 所在目录的 `BuildInfo/`。自定义包放自身输出目录下。所有文件按 05 的本次工作目录准备，核心留档写入失败则停止提交。失败或取消的诊断放 `Saved/HotUpdateBuild/Reports/<run-id>/`，避免形成未成功的版本目录。

| 文件 | 内容 |
| --- | --- |
| `BuildConfig.json` | 有效配置、配置版本、来源标识、引擎与工具版本、可选代码版本。可导入字段放在独立 `config` 对象中 |
| `SourceSnapshot.json` | 02 的完整键、哈希、依赖边、范围和清单关联摘要。没有历史数据就标未知 |
| `DiffReport.json` | 直接基准、目标、四类变化、缺失原因和依赖变化。仅适用于比较 |
| `PatchPlan.json` | 计划摘要、Cook 和入包集合、预计体积、历史提供方。仅适用于补丁 |
| `ChunkReport.json` | 06 的预期和实际映射、冲突、兜底与证据，未执行则在总报告注明 |
| `BuildReport.json` | RunId、状态、步骤耗时、版本关系、产物清单与实测大小、诊断、验证范围 |

- [ ] **08-C01** 报告包含 `schemaVersion`、`runId`、`status`、`mode`、`platform`、`version`、`planDigest`、`diagnostics` 和 `artifacts`。每个诊断至少含 code、severity、step、message、remedy，可选 key。时间用 UTC，耗时用毫秒，大小用字节。没有可靠值时用 null 加原因。
- [ ] **08-C02** 提交前暂存报告不对外表示构建成功。05 提交后完成状态更新，进程中断时按提交记录恢复。外部 `-report` 复制失败要单列为报告导出错误并使 CI 感知，不能误称已经提交的版本不存在。部署白名单排除所有 BuildInfo、filemanifest 和日志。
- [ ] **08-C03** 版本管理加入查看报告和复制配置。缺文件时降级到原有版本信息，配置不支持时提示版本号。复制到新版本必须重新选择目标并重算输入，不覆盖旧记录。

<a id="08-d"></a>
## 08-D　验收

> **范围**　配置、报告和命令行对照测试、旧批处理样例及 Wiki。
>
> **禁止**　不能用不同默认值冒充同一输入，也不能因报告无法读取而只看进程返回码。
>
> **验收**　三条入口使用相同显式值时摘要一致，错误预设被拦截，日志和报告不含合成敏感标记。

- [ ] **08-D01** 用同一份显式配置对比 UI、旧 CLI、新预设 CLI 三条路径的有效参数、差异键、计划摘要与产物身份。保留旧 CLI 的默认值对照，避免把历史默认差异误判为同配置差异。
- [ ] **08-D02** 运行单元测试覆盖 UTF-8、中文与空格、未知版本、字段拼写错误、显式 false、相对路径、命令行覆盖、无变化、报告目录不可写、预览后改源文件。
- [ ] **08-D03** 使用合成标记代替秘密值，扫描导出、失败报告和日志，确保标记无泄露。对生成的文件逐份解析，核对 02 的快照关联和 05 的文件集合。
- [ ] **08-D04** 同步更新使用说明、CI 示例、配置字段表、重建限制和服务器应上传的文件列表。回退时旧参数和原清单仍可单独使用，无需删除历史留档。
- [ ] **08-D05** 将相同配置的 dryrun 摘要用于正式构建。一次保持输入不变，另一次修改 UFS 后仍传旧摘要。分别验证正常提交与拒绝过期计划，旧报告不被误读。
