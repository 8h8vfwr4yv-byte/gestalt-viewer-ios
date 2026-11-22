import Foundation

// MARK: - MobileGestalt 读取层
// 通过 dlopen 加载系统 libMobileGestalt，调用 MGCopyAnswer 读取键值。
// 高版本 iOS 上该库对普通 App 有访问限制，读取可能失败——这是预期行为，界面会如实显示。

typealias MGCopyAnswerFn = @convention(c) (CFString) -> CFTypeRef?

enum GestaltValue: Equatable {
    case string(String)
    case number(NSNumber)
    case bool(Bool)
    case array([String])
    case dictionary(String)   // 字典/其他复杂类型 → 描述文本
    case data(Int)            // Data → 字节数
    case failed               // 读取失败（无权限或键不存在）
    case unsupported          // 库未能加载

    var displayText: String {
        switch self {
        case .string(let s): return s
        case .number(let n): return n.stringValue
        case .bool(let b): return b ? "true (1)" : "false (0)"
        case .array(let a): return "[" + a.joined(separator: ", ") + "]"
        case .dictionary(let d): return d
        case .data(let n): return "<Data: \(n) 字节>"
        case .failed: return "读取失败"
        case .unsupported: return "库未加载"
        }
    }

    var succeeded: Bool {
        switch self {
        case .failed, .unsupported: return false
        default: return true
        }
    }
}

struct GestaltKeyInfo: Identifiable {
    var id: String { key }
    let key: String
    let note: String
}

enum GestaltReader {
    // 常见键目录（名称 + 中文备注）
    static let catalog: [GestaltKeyInfo] = [
        .init(key: "ArtworkDeviceSubType", note: "设备子类型（灵动岛位置等由此决定）"),
        .init(key: "ArtworkDeviceProductDescription", note: "设备外观描述"),
        .init(key: "ProductType", note: "设备型号标识（如 iPhone17,1）"),
        .init(key: "ProductVersion", note: "系统版本"),
        .init(key: "BuildVersion", note: "系统构建号"),
        .init(key: "DeviceClass", note: "设备类别（iPhone / iPad …）"),
        .init(key: "HWModelStr", note: "硬件型号字符串"),
        .init(key: "HardwareModel", note: "硬件型号"),
        .init(key: "BoardId", note: "主板 ID"),
        .init(key: "ChipID", note: "芯片 ID"),
        .init(key: "UniqueChipID", note: "ECID"),
        .init(key: "SerialNumber", note: "序列号"),
        .init(key: "UniqueDeviceID", note: "UDID"),
        .init(key: "DeviceName", note: "设备名称（部分系统受限）"),
        .init(key: "RegionInfo", note: "销售地区"),
        .init(key: "RegionCode", note: "地区代码"),
        .init(key: "ModelNumber", note: "型号号码"),
        .init(key: "MarketingPartNumber", note: "销售型号"),
        .init(key: "DeviceColor", note: "设备颜色"),
        .init(key: "DeviceEnclosureColor", note: "外壳颜色"),
        .init(key: "CPUArchitecture", note: "CPU 架构"),
        .init(key: "HasMesa", note: "是否带指纹（Touch ID）"),
        .init(key: "HasSEP", note: "是否有安全隔区"),
        .init(key: "PearlIDCapability", note: "面容 ID 能力"),
        .init(key: "DeviceSupportsFaceTime", note: "是否支持 FaceTime"),
        .init(key: "DeviceSupportsAlwaysOnDisplay", note: "是否支持全天候显示"),
        .init(key: "DeviceHasDynamicIsland", note: "是否有灵动岛"),
        .init(key: "HasDynamicIsland", note: "灵动岛（另一键名）"),
        .init(key: "DeviceSupportsProMotion", note: "是否支持 ProMotion"),
        .init(key: "MaximumSCRNScale", note: "屏幕缩放倍数"),
        .init(key: "MainScreenStaticInfo", note: "主屏幕信息"),
        .init(key: "DeviceCornerRadius", note: "屏幕圆角半径"),
        .init(key: "ScreenDimensions", note: "屏幕尺寸信息"),
        .init(key: "InternalBuild", note: "是否为内部构建"),
        .init(key: "IsSimulator", note: "是否为模拟器"),
        .init(key: "SecurityResearchDevice", note: "是否为安全研究设备"),
        .init(key: "RetailDemoEnabled", note: "商店演示模式"),
        .init(key: "HasBaseband", note: "是否有基带"),
        .init(key: "BasebandSerialNumber", note: "基带序列号"),
        .init(key: "FirmwareVersion", note: "固件版本"),
        .init(key: "MLBSerialNumber", note: "主板序列号"),
        .init(key: "SupportedDeviceFamilies", note: "支持的设备家族"),
        .init(key: "ApNonce", note: "ApNonce"),
        .init(key: "InverseDeviceID", note: "InverseDeviceID"),
        .init(key: "UserAssignedDeviceName", note: "用户设定的设备名（部分系统受限）"),
        .init(key: "SoftwareBehavior", note: "软件行为标志"),
        .init(key: "ReleaseType", note: "发布类型"),
        .init(key: "ProvisioningProfileType", note: "配置类型"),
        .init(key: "HasAppleIntelligence", note: "Apple 智能（社区键名，可能不存在）")
    ]

    private static var copyAnswer: MGCopyAnswerFn?
    private static var loaded = false

    static func loadLibrary() {
        guard !loaded else { return }
        loaded = true
        let paths = [
            "/usr/lib/libMobileGestalt.dylib",
            "/usr/lib/system/libsystem_kernel.dylib"
        ]
        for path in paths {
            if let handle = dlopen(path, RTLD_NOW) {
                if let sym = dlsym(handle, "MGCopyAnswer") {
                    copyAnswer = unsafeBitCast(sym, to: MGCopyAnswerFn.self)
                    return
                }
            }
        }
        // 再尝试默认搜索路径
        if let handle = dlopen("libMobileGestalt.dylib", RTLD_NOW),
           let sym = dlsym(handle, "MGCopyAnswer") {
            copyAnswer = unsafeBitCast(sym, to: MGCopyAnswerFn.self)
        }
    }

    static var libraryAvailable: Bool {
        loadLibrary()
        return copyAnswer != nil
    }

    static func read(_ key: String) -> GestaltValue {
        loadLibrary()
        guard let fn = copyAnswer else { return .unsupported }
        guard let raw = fn(key as CFString) else { return .failed }
        return convert(raw)
    }

    private static func convert(_ raw: CFTypeRef) -> GestaltValue {
        if let s = raw as? String { return .string(s) }
        if let b = raw as? Bool, CFGetTypeID(raw) == CFBooleanGetTypeID() { return .bool(b) }
        if let n = raw as? NSNumber { return .number(n) }
        if let a = raw as? [Any] {
            return .array(a.map { "\($0)" })
        }
        if let d = raw as? Data { return .data(d.count) }
        if let dict = raw as? [String: Any] {
            let body = dict.keys.sorted().map { "\($0)" }.joined(separator: ", ")
            return .dictionary("{\(body)}")
        }
        return .dictionary("\(raw)")
    }

    static func readAll() -> [(GestaltKeyInfo, GestaltValue)] {
        catalog.map { ($0, read($0.key)) }
    }

    static func exportText(_ rows: [(GestaltKeyInfo, GestaltValue)]) -> String {
        var lines = ["MobileGestalt 键值导出", "导出时间：\(Date())", ""]
        for (info, value) in rows {
            lines.append("\(info.key) = \(value.displayText)")
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - 覆盖（待应用修改）存储
// 所有调整先写入"工作副本"，仅在点按"应用"后才尝试写入系统；
// 本 App 不自带越狱/提权逻辑，实际写入依赖设备对应的权限/漏洞环境。

enum OverrideValue: Equatable, Codable {
    case bool(Bool)
    case int(Int)
    case string(String)

    var displayText: String {
        switch self {
        case .bool(let b): return b ? "true" : "false"
        case .int(let i): return "\(i)"
        case .string(let s): return s
        }
    }
}

final class OverrideStore: ObservableObject {
    @Published var overrides: [String: OverrideValue] = [:] {
        didSet { persist() }
    }

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Overrides.plist")
    }
    var originalBackupURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("OriginalGestalt.plist")
    }

    init() {
        if let data = try? Data(contentsOf: fileURL),
           let dict = try? PropertyListDecoder().decode([String: OverrideValue].self, from: data) {
            overrides = dict
        }
    }

    private func persist() {
        if let data = try? PropertyListEncoder().encode(overrides) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func bool(_ key: String) -> Bool {
        if case .bool(let b) = overrides[key] { return b }
        return false
    }

    func setBool(_ key: String, _ value: Bool) {
        ensureOriginalBackup()
        if value { overrides[key] = .bool(true) } else { overrides.removeValue(forKey: key) }
    }

    func set(_ key: String, _ value: OverrideValue?) {
        ensureOriginalBackup()
        if let value { overrides[key] = value } else { overrides.removeValue(forKey: key) }
    }

    func clearAll() {
        overrides.removeAll()
    }

    /// 首次修改前自动备份原始（空覆盖）状态，与截图中的行为一致
    private func ensureOriginalBackup() {
        guard !FileManager.default.fileExists(atPath: originalBackupURL.path) else { return }
        let snapshot: [String: Any] = [
            "date": Date(),
            "note": "自动备份：首次修改前的原始状态（无覆盖）",
            "overrides": [:] as [String: Any]
        ]
        if let data = try? PropertyListSerialization.data(fromPropertyList: snapshot, format: .xml, options: 0) {
            try? data.write(to: originalBackupURL, options: .atomic)
        }
    }
}

// MARK: - 备份管理（恢复标签页）

struct GestaltBackup: Identifiable {
    let id: String
    let url: URL
    let date: Date
    let size: Int
}

enum BackupManager {
    static var backupsDir: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func list() -> [GestaltBackup] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: backupsDir, includingPropertiesForKeys: [.creationDateKey, .fileSizeKey]) else { return [] }
        return files.filter { $0.pathExtension == "plist" }.map { url in
            let vals = try? url.resourceValues(forKeys: [.creationDateKey, .fileSizeKey])
            return GestaltBackup(id: url.lastPathComponent, url: url,
                                 date: vals?.creationDate ?? Date(),
                                 size: vals?.fileSize ?? 0)
        }.sorted { $0.date > $1.date }
    }

    static func makeBackup(rows: [(GestaltKeyInfo, GestaltValue)], overrides: [String: OverrideValue]) -> GestaltBackup? {
        var values: [String: String] = [:]
        for (info, value) in rows { values[info.key] = value.displayText }
        var ov: [String: Any] = [:]
        for (k, v) in overrides {
            switch v {
            case .bool(let b): ov[k] = b
            case .int(let i): ov[k] = i
            case .string(let s): ov[k] = s
            }
        }
        let snapshot: [String: Any] = ["date": Date(), "values": values, "overrides": ov]
        let name = "Gestalt-\(Int(Date().timeIntervalSince1970)).plist"
        let url = backupsDir.appendingPathComponent(name)
        if let data = try? PropertyListSerialization.data(fromPropertyList: snapshot, format: .xml, options: 0),
           (try? data.write(to: url, options: .atomic)) != nil {
            let vals = try? url.resourceValues(forKeys: [.creationDateKey, .fileSizeKey])
            return GestaltBackup(id: name, url: url, date: vals?.creationDate ?? Date(), size: vals?.fileSize ?? 0)
        }
        return nil
    }

    static func importBackup(from src: URL) -> Bool {
        let accessing = src.startAccessingSecurityScopedResource()
        defer { if accessing { src.stopAccessingSecurityScopedResource() } }
        let dest = backupsDir.appendingPathComponent(src.lastPathComponent)
        if FileManager.default.fileExists(atPath: dest.path) { try? FileManager.default.removeItem(at: dest) }
        return (try? FileManager.default.copyItem(at: src, to: dest)) != nil
    }

    static func overrides(in backup: GestaltBackup) -> [String: OverrideValue]? {
        guard let data = try? Data(contentsOf: backup.url),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let ov = obj["overrides"] as? [String: Any] else { return nil }
        var result: [String: OverrideValue] = [:]
        for (k, v) in ov {
            if let b = v as? Bool { result[k] = .bool(b) }
            else if let i = v as? Int { result[k] = .int(i) }
            else if let s = v as? String { result[k] = .string(s) }
        }
        return result
    }
}

// MARK: - PosterBoard 包管理

struct TendiesPack: Identifiable {
    let id: String
    let url: URL
    let size: Int
}

enum PosterBoardManager {
    static var packsDir: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PosterBoardPacks", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func list() -> [TendiesPack] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: packsDir, includingPropertiesForKeys: [.fileSizeKey]) else { return [] }
        return files.filter { $0.pathExtension == "tendies" }.map { url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            return TendiesPack(id: url.lastPathComponent, url: url, size: size)
        }.sorted { $0.id < $1.id }
    }

    static func importPack(from src: URL) -> Bool {
        let accessing = src.startAccessingSecurityScopedResource()
        defer { if accessing { src.stopAccessingSecurityScopedResource() } }
        let dest = packsDir.appendingPathComponent(src.lastPathComponent)
        if FileManager.default.fileExists(atPath: dest.path) { try? FileManager.default.removeItem(at: dest) }
        return (try? FileManager.default.copyItem(at: src, to: dest)) != nil
    }

    static func removeAll() {
        for pack in list() { try? FileManager.default.removeItem(at: pack.url) }
    }

    static func remove(_ pack: TendiesPack) {
        try? FileManager.default.removeItem(at: pack.url)
    }
}

func formatBytes(_ n: Int) -> String {
    if n >= 1_048_576 { return String(format: "%.1f MB", Double(n) / 1_048_576) }
    if n >= 1024 { return "\(n / 1024) KB" }
    return "\(n) B"
}
