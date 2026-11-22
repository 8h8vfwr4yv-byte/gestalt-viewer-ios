# Gestalt 查看（MobileGestalt 查看工具）

SwiftUI iOS App：查看 MobileGestalt 键值，并提供一套与 Nugget 类工具相同的调整界面（MobileGestalt / PosterBoard / 恢复 / 设置 四个标签页）。

## 功能

**读取（MobileGestalt 标签页）**
- 通过 `dlopen` 加载系统 `libMobileGestalt`，用 `MGCopyAnswer` 读取约 50 个常见键：`ArtworkDeviceSubType`、`ProductType`、`ProductVersion`、`BuildVersion`、`DeviceClass`、序列号/UDID、屏幕与能力类键等
- 「全部键值」列表：搜索键名（中英文备注也可搜）、点按看详情、左滑复制、导出全部列表为文本（分享）
- 读取状态在「设置」页可见：库是否加载成功、成功读取的键数

**调整（工作副本）**
- 操作：应用调整 / 还原调整 / 注销
- 调整：全天候显示、全天候显示鲜艳度、开机提示音、80% 充电上限、轻点唤醒、台前调度、Apple Pencil、操作按钮、车祸检测、关闭视差效果
- 灵动岛：启用开关、机型/位置（ArtworkDeviceSubType，含自定义值）、停用并恢复
- 高级：伪装 iOS 版本、Apple 智能、Siri AI（美国地区）、AI 设备伪装、iPadOS 模式（实验性）、安全研究设备、商店演示模式
- 自定义键：点右上角 + 添加任意键（布尔/整数/字符串），点按编辑、左滑删除
- 所有调整只改 App 内的“工作副本”，点「应用」后才尝试写入；首次修改前自动备份原始状态到 `Documents/OriginalGestalt.plist`

**PosterBoard**
- 导入 `.tendies` 包到 App 资料库、浏览、左滑删除、重置（清空资料库）、全部应用/打开/注销入口

**恢复**
- 备份当前 MobileGestalt（键值快照 + 工作副本修改，打包为 plist 存入备份库）
- 导入备份（只入备份库，不会立即写入）、本机备份列表（分享导出、恢复=载入为工作副本、左滑删除）

## ⚠️ 重要说明（必读）

- **写入是预留入口**：写入依赖设备对应的权限/漏洞，**App 本身不自带越狱、提权逻辑**。没有相应环境时点「应用」只会得到提示，修改仅保存在工作副本与备份中。
- **高版本 iOS 无权限时只会读取失败**（键值显示“读取失败”），这是系统对 `libMobileGestalt` 的访问限制，属于预期行为。
- **工具不保证一定可以修改**，仅供有条件的旧系统设备测试。使用不当可能导致功能损坏或设备变砖，请务必保留原始备份。

## 构建与安装

- GitHub Actions 使用 Xcode 27.2 / iOS 27.2 SDK（`xcode-27` runner）+ XcodeGen 构建未签名 IPA，最低系统 iOS 17.0
- 用 AltStore / SideStore 安装 `GestaltViewer.ipa`（会用你的 Apple ID 重新签名），适配侧载打包

## 项目结构

- `Sources/App.swift` — 入口、四标签外壳、读取视图模型
- `Sources/GestaltCore.swift` — 读取层（dlopen + MGCopyAnswer）、键目录、工作副本存储、备份与 PosterBoard 包管理
- `Sources/MobileGestaltView.swift` — MobileGestalt 标签页（调整/灵动岛/高级/自定义键）与全部键值浏览
- `Sources/OtherViews.swift` — PosterBoard / 恢复 / 设置标签页与使用说明
- `project.yml` — XcodeGen 工程定义（生成 `.xcodeproj`）
