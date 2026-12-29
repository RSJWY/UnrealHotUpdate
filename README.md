# HotUpdatePlugin

Unreal Engine 5.9 热更新（OTA 补丁）插件，支持 Pak/IoStore 打包、增量/差异更新、版本对比和运行时补丁下载挂载。

## 目录

- [功能特性](#功能特性)
- [环境要求](#环境要求)
- [快速开始](#快速开始)
- [打包命令](#打包命令)
- [分包功能](#分包功能)
- [项目架构](#项目架构)
- [目录结构](#目录结构)
- [配置参考](#配置参考)
- [常见问题](#常见问题)
- [License](#license)

## 功能特性

| 功能 | 说明 |
|------|------|
| 运行时热更新 | 支持联机更新（HTTP 下载）与本地模式（手动拷贝热更资源后复制安装），共用差异对比、SHA1 校验与挂载流程 |
| 增量更新 | 基于 IoStore/Pak 容器级别的差异下载，仅下载哈希变化的容器 |
| 多平台下载 | HTTP 下载器（Windows/Mac/Linux，以及当前 Android/iOS 工厂路径），支持暂停/恢复/重试 |
| Pak/IoStore 挂载 | 运行时动态挂载/卸载 Pak/IoStore 文件，支持加密密钥注册 |
| 版本管理 | JSON 清单格式（latest.json 两步发现），支持链式更新（1.0.0 → 1.0.1 → 1.0.2） |
| 编辑器工具 | 4 合 1 Slate 面板：基础包构建、热更包打包、版本对比、Pak 查看器 |
| Blueprint 支持 | 所有运行时 API 均可从蓝图调用 |
| 分包功能 | 支持 2 种分包策略（不分包、按大小分包），灵活管理资源模块化下载 |
| 最小包模式 | 首包瘦身，pakchunk0 随安装包分发，pakchunk1+ 通过 CDN 热更新下载 |
| 容器格式支持 | 同时支持 IoStore（.utoc/.ucas）和传统 Pak 格式 |

## 环境要求

- Unreal Engine 5.9
- Visual Studio 2022 / Rider
- Android SDK（Android 打包需要）
- Linux 工具链（Linux 打包需要；本机原生构建或 Windows 交叉编译按引擎要求配置）
- 目标平台：Windows / Android / iOS / Linux

> **Linux 验证状态**：Linux 平台枚举、打包参数、工具路径、UI 和版本管理代码已接入，Win64 编辑器模块已编译链接通过；Linux 目标打包及 Linux 客户端的下载、校验和挂载尚未实测。

## 快速开始

### 打开项目

1. 克隆仓库
2. 右键 `GameUpdate.uproject` → Generate Visual Studio project files
3. 打开 `GameUpdate.uproject`

### 配置热更新服务器

编辑运行时配置文件 `HotUpdate/HotUpdate.ini`（首次运行若不存在会自动创建一次，之后启动只读不写、绝不覆写；也可手动新建）：

- 开发环境路径：`<工程根>/HotUpdate/HotUpdate.ini`
- Windows 打包后路径：`<包根>/GameUpdate/HotUpdate/HotUpdate.ini`。通过热更新工具打首包时，构建器会将项目配置写到这里；项目配置缺失时会生成默认配置。
- 若安装目录无写权限，自动回退到 `FPaths::ProjectSavedDir()/HotUpdate/HotUpdate.ini`
- 修改后重启游戏生效；删除该文件可在下次启动按内置默认值重新生成

```ini
[Server]
; ManifestUrl 指向 latest.json（版本发现入口），不是 manifest.json 本身（仅联机模式使用）
ManifestUrl="http://your-server.com/hotpatch/latest.json"

[Storage]
LocalPakDirectory="Saved/HotUpdate"
LocalSourceDirectory="LocalHotUpdate"

[Behavior]
UpdateMode=Online
```

### 本地模式与联机更新模式

通过 `HotUpdate.ini` 的 `[Behavior] UpdateMode` 切换（不区分大小写，默认 `Online`）：

- **联机更新模式（`UpdateMode=Online`）**：沿用 HTTP 请求 `ManifestUrl`（`latest.json`）→ 请求对应平台的 `manifestUrl`（`manifest.json`）→ 并发下载差异容器 → 校验挂载。
- **本地模式（`UpdateMode=Local`）**：不发起任何网络请求。将热更构建产物手动拷贝到 `LocalSourceDirectory`（相对路径基于 `ProjectDir`，打包后 `<包根>/<项目名>/`，也可填绝对路径），插件读取本地清单并对比已安装版本，在后台把差异容器复制到 `LocalPakDirectory`（`LocalPakDirectory/<ContainerVersion>/...`），随后执行相同的大小/SHA1 校验、挂载和版本持久化。

本地模式支持的 `LocalSourceDirectory` 内容（三选一即可）：

1. **完整服务器目录（推荐）**：直接把原本要部署到服务器的目录拷过来，`latest.json` 中的 `manifestUrl` 可以是 HTTP 地址也可以是相对路径，插件会自动映射到本地版本目录：
   ```text
   LocalHotUpdate/
   ├── latest.json
   └── 0.2/
       └── Windows/
           ├── manifest.json
           └── Paks/Patch_0.2_P.pak
   ```
2. **单个清单目录**：直接包含 `manifest.json` 和 `Paks/` 的目录（如 `Saved/HotUpdateBuild/Versions/0.2/Windows/`）。
3. **多版本目录根目录**：没有 `latest.json` 时递归搜索 `manifest.json`，优先匹配当前平台目录并取版本号最高的一份。

其他说明：

- 若源目录已存在某个文件，但内容（大小或哈希）与目标目录一致，本地复制会自动跳过；目标文件已手动提前放到正确版本目录且哈希正确时也可直接复用。
- 手动拷贝时务必同时拷贝版本目录下的 `manifest.json` 与 `Paks/`（或 `*.utoc`/`*.ucas`）。源文件缺失或大小不符会在复制前报错，界面可修正文件后点“重新检查”。
- 本地模式同样支持 `bAutoDownload`（为 `False` 时界面显示“安装本地更新”按钮）和 `bAutoEnterTargetMap`；重启后会自动挂载已安装补丁。
- 蓝图/C++ 也可在 `CheckForUpdate()` 前调用 `SetUpdateMode(Local)` / `SetUpdateMode(Online)` 临时切换（优先于 ini 的 `UpdateMode`），本地源目录读取 ini 中的 `LocalSourceDirectory`。

同时在 `Config/DefaultEngine.ini` 中配置自定义 AssetManager（分包必需）：

```ini
[/Script/Engine.Engine]
AssetManagerClassName=/Script/HotUpdate.HotUpdateAssetManager
```

### C++ 快速示例

```cpp
#include "HotUpdateManager.h"

void StartHotUpdate()
{
    UHotUpdateManager* Manager = GetGameInstance()->GetSubsystem<UHotUpdateManager>();
    Manager->OnVersionCheckComplete.AddDynamic(this, &MyClass::OnCheckComplete);
    Manager->CheckForUpdate();
}

void OnCheckComplete(const FHotUpdateVersionCheckResult& Result)
{
    if (Result.bHasUpdate)
    {
        UE_LOG(LogTemp, Log, TEXT("发现新版本: %s"), *Result.LatestVersion.VersionString);
        Manager->StartDownload();
    }
}
```

> **注意**：当 `bAutoDownload=True` 时，`CheckForUpdate()` 检测到更新后会自动调用 `StartDownload()`，无需手动调用。

### 蓝图调用

所有运行时 API 均可在蓝图中直接调用：

1. 获取 `HotUpdateManager` Subsystem
2. 调用 `CheckForUpdate` 检查更新
3. 绑定 `OnVersionCheckComplete` 事件处理结果
4. 调用 `StartDownload` 开始下载
5. 绑定 `OnDownloadProgress` 监控进度
6. 调用 `ApplyUpdate` 应用补丁

## 打包命令

在编辑器中通过 **HotUpdateEditor** 面板操作，或使用命令行：

### 包类型说明

**基础包**：包含完整游戏资源的初始版本包

![基础包说明](Plugins/HotUpdatePlugin/Resources/base_package.png)

**更新包**：基于基础包的差异补丁，仅包含变更资源

![更新包说明](Plugins/HotUpdatePlugin/Resources/hot_package.png)

### 标准打包

```bash
# 构建基础包
UnrealEditor-Cmd GameUpdate -run=HotUpdate -mode=base -version=1.0.0 -platform=Windows

# 构建增量补丁
UnrealEditor-Cmd GameUpdate -run=HotUpdate -mode=patch -version=1.0.1 -baseversion=1.0.0 -platform=Windows
```

**完整参数说明**：

| 参数 | 适用模式 | 说明 |
|------|----------|------|
| `-mode=` | both | 打包模式：`base`（基础包）或 `patch`（补丁包） |
| `-version=` | both | 版本号（如 `1.0.0`） |
| `-baseversion=` | patch | 基础版本号（patch 模式必需） |
| `-platform=` | both | 目标平台：`Windows`、`Android`、`IOS`、`Linux` |
| `-output=` | both | 输出目录路径（可选，默认 base 为 `Saved/HotUpdateBuild/Base`，patch 为 `Saved/HotUpdateBuild/Versions`） |
| `-manifest=` | patch | 基础版本清单路径（可选，默认 filemanifest.json，依次搜索 `Saved/HotUpdateBuild/Versions/<ver>/`、旧 `Saved/HotUpdateVersions/<ver>/`、`Saved/HotUpdateBuild/Base/<ver>/` 和旧 `Saved/BaseVersionBuilds/<ver>/`） |
| `-shipping` | base | 发布版本构建（默认 Development） |
| `-skipbuild` | both | 跳过编译步骤 |
| `-minimal` | base | 启用最小包模式 |
| `-whitelist=` | base | 白名单目录（分号分隔，如 `/Game/UI;/Game/Startup`） |
| `-textureformat=` | base | Android 纹理格式：`ETC2`、`ASTC`、`DXT`、`Multi` |
| `-includebasecontainers` | patch | 包含基础版本容器（完整热更模式） |
| `-basecontainerdir=` | patch | 基础容器目录路径（可选，自动搜索） |
| `-skipcook` | patch | 跳过 Cook 步骤 |
| `-incrementalcook` | patch | 增量 Cook（仅 Cook 变更资产） |
| `-help` | both | 显示帮助 |

### 最小包模式打包

最小包模式用于构建"瘦身"首包，将 pakchunk1+ 资源分离到热更新目录，仅 pakchunk0 打包到最终安装包。

> **注意**：最小包模式依赖 UAT Automation 脚本（`Build/AutomationScripts/StripExtraPakChunks.Automation.csproj`），
> 该 `.automation.csproj` 文件必须与 `.Automation.cs` 源码一同存在，UAT 才能发现、编译并加载 `CustomStagingHandler`。

**Windows 平台**：

```bash
UnrealEditor-Cmd GameUpdate -run=HotUpdate -mode=base -version=1.0.0 \
    -platform=Windows \
    -minimal \
    -whitelist="/Game/UI;/Game/Startup"
```

**Android 平台**：

```bash
UnrealEditor-Cmd GameUpdate -run=HotUpdate -mode=base -version=1.0.0 \
    -platform=Android \
    -minimal \
    -whitelist="/Game/UI;/Game/Startup" \
    -textureformat=ASTC
```

**最小包参数说明**：

| 参数 | 说明 |
|------|------|
| `-minimal` | 启用最小包模式 |
| `-whitelist=<paths>` | 白名单目录（分号分隔），必须打包到 Chunk 0 |
| `-textureformat=<fmt>` | Android 纹理格式：ETC2、ASTC、DXT、Multi（Android 必需） |

### 部署到服务器

使用 `upload_hotpatch.py` 脚本将构建产物上传到 CDN 服务器：

```bash
# 安装依赖
pip install paramiko

# 执行上传（需修改脚本中的服务器地址和版本号配置）
python upload_hotpatch.py
```

脚本工作流程：

1. 通过 SSH/SFTP 连接服务器
2. 上传补丁产物 `Saved/HotUpdateBuild/Versions/<version>/<platform>/` 中的 `manifest.json` 与 `Paks/`（自定义包产物在 `Saved/HotUpdateBuild/CustomPackages/` 下）
3. 在服务器生成 `latest.json`（指向最新版本的 manifest.json）
4. 设置文件权限并验证 HTTP 可访问

`latest.json` 格式示例（按平台组织）：

```json
{
  "platforms": {
    "Windows": {
      "manifestUrl": "http://your-server.com/hotpatch/1.0.1/Windows/manifest.json"
    },
    "Android": {
      "manifestUrl": "http://your-server.com/hotpatch/1.0.1/Android/manifest.json"
    },
    "Linux": {
      "manifestUrl": "http://your-server.com/hotpatch/1.0.1/Linux/manifest.json"
    }
  }
}
```

> **提示**：使用前需修改脚本中的 `HOST`、`REMOTE_BASE`、`UPLOAD_ITEMS`、`LATEST_VERSIONS` 等配置项。运行时客户端根据当前平台自动选择对应的 manifestUrl，若 `platforms` 中无当前平台则报错。普通 Linux 游戏包的平台键为 `Linux`；Client/Server 等目标变体以 `FPlatformProperties::PlatformName()` 的实际返回值为准（如 `LinuxClient`、`LinuxServer`）。

## 分包功能

插件支持将游戏资源按不同策略划分到多个 Chunk 中，便于实现增量下载、模块化管理和按需加载。

### 分包策略

| 策略 | 说明 | 适用场景 |
|------|------|----------|
| `None` | 不分包，所有资源打包成一个 Chunk | 小型项目、快速原型 |
| `Size` | 按大小分包，超过 MaxChunkSizeMB 自动分割 | 控制单个包体积，大项目推荐 |

> **注意**：相比旧版本，已移除 Directory、AssetType、PrimaryAsset、Hybrid 策略，简化为两种核心策略。

### 配置方式

#### 编辑器面板配置

在 **HotUpdateEditor** 的 Base Version Panel 中配置分包参数：

- **分包策略**：选择 ChunkStrategy（None 或 Size）
- **按大小分包配置**：设置 SizeBasedConfig（MaxChunkSizeMB、ChunkNamePrefix 等）
- **最小包模式**：启用 MinimalPackage 并配置白名单

#### 最小包 Chunk 分配规则

启用最小包模式后，Chunk 分配规则如下：

| Chunk ID | 内容 | 说明 |
|----------|------|------|
| Chunk 0 | 白名单资源 + 所有依赖（硬依赖+软依赖） | 随首包安装 |
| Chunk 11 | 其余所有资源 | 通过热更新下载 |

> **依赖策略**：当前版本默认使用 `IncludeAll` 策略，白名单资源的所有依赖（硬依赖+软依赖）都会进入 Chunk 0。

#### 代码配置示例

```cpp
// 基础版本构建配置
FHotUpdateBaseVersionBuildConfig Config;
Config.VersionString = "1.0.0";
Config.Platform = EHotUpdatePlatform::Windows;
Config.BuildConfiguration = EHotUpdateBuildConfiguration::Development;

// 最小包模式配置（可选）
Config.MinimalPackageConfig.bEnableMinimalPackage = true;
```

### 按大小分包配置字段

| 字段 | 类型 | 说明 |
|------|------|------|
| `MaxChunkSizeMB` | int32 | 最大 Chunk 大小（默认 256MB） |
| `ChunkNamePrefix` | FString | Chunk 名称前缀（默认 `Chunk`） |
| `ChunkIdStart` | int32 | Chunk ID 起始值 |
| `bSortBySize` | bool | 是否按大小排序（大资源优先打包） |

### 最小包模式

最小包模式用于构建只包含必要资源的"瘦身"基础包，其余资源通过热更新下载。

```cpp
// 最小包配置
FHotUpdateMinimalPackageConfig MinimalConfig;
MinimalConfig.bEnableMinimalPackage = true;

// 白名单目录（必须打包到 Chunk 0）
MinimalConfig.WhitelistDirectories.Add(FDirectoryPath{"/Game/UI"});
MinimalConfig.WhitelistDirectories.Add(FDirectoryPath{"/Game/Startup"});
```

**最小包工作流程**：

1. 编辑器打包时将 Chunk 分配规则写入 `Intermediate/MinimalPackageConfig.json`
2. Cook 阶段，`HotUpdateAssetManager` 读取配置文件进行 Chunk 分配：
   - 白名单资源及其依赖 → Chunk 0
   - 其余资源 → Chunk 11
3. UAT Staging 阶段，`StripExtraPakChunks.Automation.cs` 将 pakchunk1+ 移动到热更输出目录
4. 最终安装包只包含 pakchunk0，pakchunk1+ 通过 CDN 分发

> **依赖处理**：白名单资源的所有依赖（硬依赖+软依赖）都会自动进入 Chunk 0，确保首包可正常运行。

### 运行时 Chunk 管理

运行时通过 `UHotUpdatePakManager` 管理 Chunk 的挂载和卸载：

```cpp
// 获取 Chunk 信息
TArray<FHotUpdateChunkInfo> Chunks = HotUpdateManager->GetLoadedChunks();

// Chunk 按 Priority 顺序挂载（优先级小的先加载）
// 依赖关系自动处理：父 Chunk 先于子 Chunk 加载

// Chunk 加载状态
EHotUpdateChunkState State = HotUpdateManager->GetChunkState(ChunkId);
```

## 项目架构

### 插件模块

| 模块 | 类型 | 说明 |
|------|------|------|
| HotUpdate | Runtime | 运行时热更新核心，随游戏发布 |
| HotUpdateEditor | Editor | 编辑器打包工具，仅开发时使用 |

### 运行时核心类

| 类 | 说明 |
|----|------|
| `UHotUpdateManager` | 核心调度器，流程：CheckForUpdate → StartDownload → ApplyUpdate |
| `UHotUpdateDownloaderBase` | 下载器抽象基类，定义统一接口和工厂方法 `CreateDownloader()` |
| `UHotUpdateHttpDownloader` | HTTP 并发下载（Windows/Mac/Linux），基于 UE FHttpModule，暂停/恢复/断点续传 |
| `UHotUpdateAndroidDownloader` | Android 原生下载器占位类，当前工厂未使用 |
| `UHotUpdateIOSDownloader` | iOS 原生下载器占位类，当前工厂未使用 |
| `UHotUpdatePakManager` | Pak/IoStore 挂载/卸载/校验，支持两种容器格式，加密密钥注册 |
| `UHotUpdateManifestParser` | JSON 清单解析/保存，支持 IoStore 和 Pak 格式字段 |
| `UHotUpdateIncrementalCalculator` | 增量差异计算（容器级别） |
| `UHotUpdateVersionStorage` | 本地版本与 manifest 持久化 |
| `UHotUpdateAssetManager` | 自定义 AssetManager，通过 ChunkMapping 配置文件实现 Chunk 分配 |
| `UHotUpdateSettings` | 运行时配置（读取独立散文件 `HotUpdate/HotUpdate.ini`，缺失时自动创建一次、绝不覆写） |
| `UHotUpdateFileUtils` | 文件工具类，Hash 计算、路径处理等 |

### 下载模块架构

下载模块使用工厂模式，在编译时根据目标平台选择下载器实现。当前工厂在 Android、iOS 和桌面平台都实例化 `UHotUpdateHttpDownloader`；Android/iOS 原生下载器类仍是占位实现，尚未接入工厂：

```cpp
UHotUpdateDownloaderBase* UHotUpdateDownloaderBase::CreateDownloader(UObject* Outer)
{
#if PLATFORM_ANDROID
    return NewObject<UHotUpdateHttpDownloader>(Outer);
#elif PLATFORM_IOS
    return NewObject<UHotUpdateHttpDownloader>(Outer);
#else
    return NewObject<UHotUpdateHttpDownloader>(Outer);
#endif
}
```

**当前下载实现对比**：

| 平台 | 当前下载器 | 后台下载 |
|------|-----------|----------|
| Windows/Mac/Linux | `UHotUpdateHttpDownloader`（UE FHttpModule），支持并发、暂停/恢复和 HTTP Range 断点续传 | 不支持 |
| Android/iOS | 当前同样使用 `UHotUpdateHttpDownloader`；原生下载器为占位实现 | 不支持（原生后台下载未接入） |

所有下载器共享同一任务队列模式：`PendingTasks → ActiveTasks → CompletedTasks`。基类 `UHotUpdateDownloaderBase` 提供了 `AddDownloadTasks` 和 `AddContainerDownloadTasks` 的默认实现（遍历调用 `AddDownloadTask`），子类只需重写单任务接口。

### 版本发现与增量更新

#### latest.json 两步版本发现

`CheckForUpdate()` 是两步流程，不是单次 HTTP 请求：

1. 请求 `ManifestUrl`（配置为 `latest.json` 的固定 URL）
2. 解析 `latest.json`，通过 `FPlatformProperties::PlatformName()` 获取当前平台，在 `platforms` 字段中查找对应平台的 `manifestUrl`
3. 从 `latest.json` 所在目录解析相对 `manifestUrl`，再请求实际 `manifest.json`。相对地址可带一个开头的 `/`，也可以直接填完整 URL。
4. 从 `manifest.json` 所在目录下载同版本的补丁文件。已有部署如使用 `ResourceBaseUrl`，可继续保留该项以使用旧下载布局。

这种设计将"最新版本是什么"的查询与 manifest 本身解耦，同时支持多平台差异化部署。

#### 容器级增量下载

增量比较在 **容器级别**进行（IoStore 或 Pak，不是单个文件级别）：

1. `CalculateIncrementalDownload()` 按 `ChunkId` 比较本地与服务端 manifest 中每个容器
2. IoStore 格式：比较 `UcasHash` 和 `UtocHash`，哈希相同的容器跳过
3. Pak 格式：比较 `PakHash`，哈希相同的容器跳过
4. 增量单位是 `.utoc` + `.ucas` 对或单个 `.pak` 文件，不是单个资产

更新成功后，`UHotUpdateVersionStorage` 将完整服务端 manifest 缓存到本地磁盘。下次 `CheckForUpdate()` 时加载缓存 manifest 与服务端比较计算增量下载列表。无本地 manifest 时执行全量下载。

#### Manifest 数据结构

Manifest JSON 格式包含以下字段：

| 字段 | 类型 | 说明 |
|------|------|------|
| `packageKind` | int32 | 包类型：0=基础包，1=热更包 |
| `version` | object | 版本信息（version、platform、timestamp） |
| `baseVersion` | string | 基础版本号（仅热更包有效） |
| `containers` | array | 容器列表（支持 IoStore 和 Pak 格式） |

**容器信息字段**：

| 字段 | 适用格式 | 说明 |
|------|----------|------|
| `containerName` | both | 容器名称 |
| `containerType` | both | 容器类型：`base_xxx` 或 `patch_xxx` |
| `chunkId` | both | Chunk ID |
| `utocPath/utocSize/utocHash` | IoStore | .utoc 文件路径/大小/SHA1 |
| `ucasPath/ucasSize/ucasHash` | IoStore | .ucas 文件路径/大小/SHA1 |
| `pakPath/pakSize/pakHash` | Pak | .pak 文件路径/大小/SHA1 |

> **热更包 Manifest 特性**：热更新包的 manifest 只包含 patch 容器（chunkId != 0），不包含基础包 pakchunk0，避免重复下载基础资源。

#### Auto-Download

`bAutoDownload=True` 时，`CheckForUpdate()` 检测到更新后自动在 `HandleVersionCheckResponse` 回调中调用 `StartDownload()`，一次 `CheckForUpdate()` 调用即可触发整个下载流程。

### 编辑器面板

| 面板 | 说明 |
|------|------|
| Base Version Panel | 构建完整基础包（支持最小包模式） |
| Packaging Panel | 构建热更包/差异包 |
| Version Diff Panel | 版本对比 |
| Pak Viewer Panel | 查看 Pak/IoStore 内容 |

### 数据流

```
编辑器: 资源 → Chunk 分配（ChunkMapping 配置） → IoStore/Pak 构建 → 清单生成 → 版本注册
运行时: 检查更新(HTTP) → 平台发现(latest.json) → 解析清单 → 增量计算(容器级) → 下载(并发) → 校验哈希 → 挂载容器 → 更新版本
```

## 目录结构

```
GameUpdate/
├── Config/                          # 项目配置
├── Content/                         # UE 资产
├── Source/GameUpdate/               # 游戏模块
│   └── UI/HotUpdateWidget.h         # 运行时 UMG 热更新界面
├── Plugins/HotUpdatePlugin/
│   └── Source/
│       ├── HotUpdate/               # 运行时模块
│       │   ├── Public/              # 头文件
│       │   │   ├── Core/            # 核心类
│       │   │   │   ├── HotUpdateManager.h           # 核心调度器
│       │   │   │   ├── HotUpdateSettings.h          # 运行时 ini 配置加载（HotUpdate.ini）
│       │   │   │   ├── HotUpdateTypes.h             # 核心类型定义
│       │   │   │   ├── HotUpdatePakTypes.h           # Pak 相关类型
│       │   │   │   └── HotUpdateVersionStorage.h     # 版本持久化
│       │   │   ├── Download/        # 下载相关
│       │   │   │   ├── HotUpdateDownloaderBase.h     # 下载器抽象基类 + 工厂
│       │   │   │   ├── HotUpdateHttpDownloader.h     # HTTP 下载器（桌面平台）
│       │   │   │   ├── HotUpdateAndroidDownloader.h  # Android 原生下载器占位类
│       │   │   │   └── HotUpdateIOSDownloader.h     # iOS 原生下载器占位类
│       │   │   ├── Manifest/        # 清单相关
│       │   │   │   ├── HotUpdateManifest.h           # 清单数据结构与解析
│       │   │   └── Pak/             # Pak 管理
│       │   │       ├── HotUpdatePakManager.h         # Pak 挂载/卸载/校验
│       │   │   ├── HotUpdateAssetManager.h           # 自定义 AssetManager
│       │   │   └── HotUpdateFileUtils.h              # 文件工具类
│       │   └── Private/             # 实现文件
│       └── HotUpdateEditor/         # 编辑器模块
│           ├── Public/
│           │   ├── HotUpdateEditorTypes.h            # 编辑器类型定义
│           │   ├── HotUpdateCommandlet.h             # 命令行打包入口
│           │   └── ...
│           └── Private/
│               └── Widgets/         # Slate 面板
├── Build/                           # 自动化脚本
│   └── AutomationScripts/           # UAT Automation 模块
│       ├── StripExtraPakChunks.Automation.cs     # CustomStagingHandler 源码
│       └── StripExtraPakChunks.Automation.csproj # UAT 模块项目文件（必须）
└── upload_hotpatch.py               # 部署脚本：上传热更文件并生成 latest.json
```

## 配置参考

### HotUpdate/HotUpdate.ini

运行时唯一配置文件，由 `UHotUpdateSettings::Get()` 首次访问时读取。文件已存在时只读不写（用独立 `FConfigFile` 解析，不经 `GConfig` 缓存、不调 `SaveConfig`/`Flush`）；缺失时按内置默认值创建一次。URL 非法或数值越界时会回退默认值或做范围收敛，并输出 Warning 日志，不会改动 ini 文件内容。

```ini
[Server]
ManifestUrl="http://your-server.com/hotpatch/latest.json"  ; 版本发现入口（latest.json）
RequestTimeout=30.0                                        ; 请求超时秒数（>=1）

[Download]
MaxConcurrentDownloads=3                                   ; 1~10
MaxRetryCount=3                                            ; 0~10
RetryInterval=2.0                                          ; 1~60
bEnableResume=True
DownloadTimeout=300.0                                      ; >=10

[Storage]
LocalPakDirectory="Saved/HotUpdate"
bAutoCleanupOldVersions=True
LocalSourceDirectory="LocalHotUpdate"                    ; Local 模式手动拷贝资源目录（绝对路径或相对 ProjectDir）

[Behavior]
UpdateMode=Online                                          ; Online=联机 HTTP 下载；Local=本地拷贝
bAutoCheckOnStartup=True
bAutoDownload=True                                         ; 检测到更新后自动下载

[Launcher]
TargetGameMap="/Game/TopDown/Lvl_TopDown"                   ; 热更完成后进入的正式地图
bAutoEnterTargetMap=True
```

### DefaultGame.ini

分包仍需在打包配置中启用 Chunk：

```ini
[/Script/UnrealEd.ProjectPackagingSettings]
bGenerateChunks=True                                        ; 启用分包（最小包模式必需）
```

### DefaultEngine.ini

```ini
[/Script/Engine.Engine]
AssetManagerClassName=/Script/HotUpdate.HotUpdateAssetManager  ; 使用自定义 AssetManager（分包必需）
```

### 调试日志

```ini
[Core.Log]
LogHotUpdate=Verbose
LogHotUpdateEditor=Verbose
```

## 常见问题

### Pak 挂载失败怎么办？

检查以下项：

1. Pak 文件路径是否正确（相对路径应基于项目根目录）
2. 加密密钥是否已注册（通过 `RegisterEncryptionKey`）
3. Pak 文件是否已损坏（校验 SHA1 哈希值）
4. Chunk 加载顺序是否正确（依赖关系需先加载父 Chunk）

### 如何调试热更新流程？

在 `Config/DefaultGame.ini` 中启用调试日志：

```ini
[Core.Log]
LogHotUpdate=Verbose
LogHotUpdateEditor=Verbose
```

同时可在蓝图或 C++ 中绑定各个回调事件，监控流程状态。

### 支持哪些平台？下载器如何选择？

打包工具支持 Windows、Android、iOS 和 Linux 目标平台。运行时当前统一使用 HTTP 下载器；Linux 的代码路径已接入，但目标打包和客户端运行尚未实测：

| 平台 | 当前下载器 | 后台下载 |
|------|--------|----------|
| Windows/Mac/Linux | `UHotUpdateHttpDownloader`（UE FHttpModule） | 不支持 |
| Android | `UHotUpdateHttpDownloader`；原生 DownloadManager 类为占位实现 | 不支持 |
| iOS | `UHotUpdateHttpDownloader`；原生 NSURLSession 类为占位实现 | 不支持 |

平台选择通过 `UHotUpdateDownloaderBase::CreateDownloader()` 工厂方法在编译时决定（`#if PLATFORM_*`），非运行时多态。

### 增量更新如何工作？

增量更新通过 `CalculateIncrementalDownload()` 在 **容器级别**计算差异（IoStore 或 Pak）：

1. 比对新旧版本 Manifest 中每个 Chunk 下的容器
2. IoStore 格式：按 `UcasHash` 和 `UtocHash` 比较，哈希相同的容器整体跳过
3. Pak 格式：按 `PakHash` 比较，哈希相同的容器跳过
4. 仅下载哈希变化的容器（`.utoc` + `.ucas` 对或 `.pak` 文件）
5. 支持链式更新（1.0.0 → 1.0.1 → 1.0.2）
6. 无本地缓存 manifest 时执行全量下载

> **注意**：增量单位是容器（`.utoc` + `.ucas` 对或 `.pak` 文件），不是单个资产文件。热更包 Manifest 只包含 patch 容器（chunkId != 0），不包含基础包 pakchunk0。

### latest.json 是什么？为什么不是直接请求 manifest.json？

`ManifestUrl` 指向的是一个固定的 `latest.json` URL，而非 manifest 本身。`latest.json` 是一个按平台组织的轻量级重定向文件：

```json
{
  "platforms": {
    "Windows": { "manifestUrl": "http://server/hotpatch/1.0.1/Windows/manifest.json" },
    "Android": { "manifestUrl": "http://server/hotpatch/1.0.1/Android/manifest.json" },
    "Linux": { "manifestUrl": "http://server/hotpatch/1.0.1/Linux/manifest.json" }
  }
}
```

运行时客户端通过 `FPlatformProperties::PlatformName()` 获取当前平台标识，自动选择对应的 manifestUrl。若 `platforms` 中无当前平台条目，会输出错误日志并取消更新流程。

好处：
- 版本发布时只需更新 `latest.json`，无需移动 manifest 文件
- 客户端始终请求同一个 URL 即可获取最新版本
- 多平台支持：不同平台下载不同路径的资源
- 若响应直接包含 manifest 数据（无 `platforms` 字段），则作为 manifest 解析（向后兼容）

### HTTP 连接失败

**症状**：`CheckForUpdate` 返回错误，无法获取 Manifest

**解决方案**：

1. 检查 `ManifestUrl` 配置是否正确
2. 检查服务器是否可访问（浏览器直接访问 URL 测试）
3. 检查防火墙/网络代理设置
4. 确保 `bAllowHttpConnection=True`（HTTP 需显式启用，HTTPS 无需此设置）

### Pak 校验失败

**症状**：下载完成后校验哈希不匹配

**解决方案**：

1. 重新下载补丁文件
2. 检查 CDN 文件完整性
3. 确认 Manifest 中的哈希值与实际文件一致
4. 检查是否有文件传输过程中的编码问题

### 版本解析错误

**症状**：Manifest 解析失败，JSON 格式错误

**解决方案**：

1. 检查 Manifest JSON 格式是否正确（使用 JSON 校验工具）
2. 确认版本字符串格式符合规范（如 `1.0.0`）
3. 检查 Manifest 版本号是否与插件兼容（当前版本 2）

### Chunk 加载顺序问题

**症状**：资源加载失败，依赖资源未找到

**解决方案**：

1. 检查 Chunk 的 `Priority` 设置（数值小的先加载）
2. 确认依赖关系配置正确（父 Chunk 先于子 Chunk）
3. 查看日志确认加载顺序

### 最小包 StripExtraPakChunks 未执行

**症状**：最小包模式打包后，staging 目录中仍保留 pakchunk1+ 文件，未被移到热更输出目录

**解决方案**：

1. 确认 `Build/AutomationScripts/StripExtraPakChunks.Automation.csproj` 文件存在 — UAT 只识别 `.automation.csproj` 文件来加载项目 Automation 脚本，仅有 `.Automation.cs` 源码不会被编译加载
2. 检查 UAT 日志中是否有 `Loading script DLL: ...StripExtraPakChunks.Automation.dll` — 如没有说明脚本未被加载
3. 确认打包命令中传入了 `-ScriptsForProject=<.uproject路径>` 参数（由插件自动添加）

### 蓝图调用无响应

**症状**：蓝图调用 `CheckForUpdate` 后无回调

**解决方案**：

1. 确认已正确绑定事件（使用 `BindEvent` 或 `AddDynamic`）
2. 检查目标对象是否有效（未被销毁）
3. 查看日志确认异步任务是否启动

## License

[MIT](LICENSE)

Copyright czm. All Rights Reserved.
