import SwiftUI
import UniformTypeIdentifiers

// MARK: - MobileGestalt 标签页：操作 / 调整 / 灵动岛 / 高级 / 自定义键

struct MobileGestaltView: View {
    @EnvironmentObject var store: OverrideStore
    @EnvironmentObject var model: GestaltViewModel

    @State private var showApplyAlert = false
    @State private var applyMessage = ""
    @State private var showRespringAlert = false
    @State private var showRestoreConfirm = false
    @State private var editingKey: String? = nil
    @State private var showAddKey = false

    // 已知调整项占用的键（不重复出现在自定义键列表里）
    static let knownKeys: Set<String> = [
        "AlwaysOnDisplay", "AlwaysOnDisplayVibrancy", "BootChime", "ChargeLimit80Percent",
        "TapToWake", "StageManager", "ApplePencilSupport", "ActionButton", "CrashDetection",
        "ParallaxDisabled", "AppleIntelligence", "SiriAI-US", "iPadOSMode",
        "SecurityResearchDevice", "RetailDemoMode",
        "CacheExtra.ArtworkDeviceSubType", "CacheExtra.ProductVersion", "CacheExtra.ProductType"
    ]

    var customKeys: [String] {
        store.overrides.keys.filter { !Self.knownKeys.contains($0) }.sorted()
    }

    var body: some View {
        NavigationStack {
            List {
                deviceSection
                actionSection
                tweakSection
                dynamicIslandSection
                advancedSection
                customKeySection
            }
            .navigationTitle("MobileGestalt")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("还原") { showRestoreConfirm = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack {
                        Button { showAddKey = true } label: { Image(systemName: "plus") }
                        Button("应用") { attemptApply() }
                            .disabled(store.overrides.isEmpty)
                    }
                }
            }
            .onAppear { if !model.loaded { model.reload() } }
            .alert("应用调整", isPresented: $showApplyAlert) {
                Button("知道了", role: .cancel) {}
            } message: { Text(applyMessage) }
            .alert("注销", isPresented: $showRespringAlert) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("注销（重启 SpringBoard）需要具备权限的环境才能执行，本 App 不自带提权逻辑，无法直接注销。")
            }
            .alert("还原调整？", isPresented: $showRestoreConfirm) {
                Button("取消", role: .cancel) {}
                Button("还原", role: .destructive) { store.clearAll() }
            } message: {
                Text("将清除全部待应用的修改，恢复为原始设置。")
            }
            .sheet(isPresented: $showAddKey) {
                KeyEditorView(keyName: "", value: .bool(true), isNew: true) { k, v in
                    store.set(k, v)
                }
            }
            .sheet(item: Binding(
                get: { editingKey.map { EditingKey(name: $0) } },
                set: { editingKey = $0?.name }
            )) { item in
                KeyEditorView(keyName: item.name, value: store.overrides[item.name] ?? .bool(true), isNew: false) { k, v in
                    store.set(k, v)
                }
            }
        }
    }

    // MARK: 设备信息 + 全部键值入口

    private var deviceSection: some View {
        Section("设备信息") {
            infoRow("机型标识", key: "ProductType")
            infoRow("系统版本", key: "ProductVersion")
            infoRow("设备子类型", key: "ArtworkDeviceSubType")
            NavigationLink {
                KeyBrowserView()
            } label: {
                HStack {
                    Text("全部键值")
                    Spacer()
                    if model.loaded {
                        Text("成功 \(model.successCount)/\(model.rows.count)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func infoRow(_ title: String, key: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(model.value(for: key)?.displayText ?? "…")
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: 操作

    private var actionSection: some View {
        Section("操作") {
            Button("应用调整") { attemptApply() }
            Button("还原调整", role: .destructive) { showRestoreConfirm = true }
            Button("注销") { showRespringAlert = true }
        }
    }

    // MARK: 调整（开关）

    private func toggleRow(_ title: String, key: String) -> some View {
        Toggle(title, isOn: Binding(
            get: { store.bool(key) },
            set: { store.setBool(key, $0) }
        ))
    }

    private var tweakSection: some View {
        Section {
            toggleRow("全天候显示", key: "AlwaysOnDisplay")
            toggleRow("全天候显示鲜艳度", key: "AlwaysOnDisplayVibrancy")
            toggleRow("开机提示音", key: "BootChime")
            toggleRow("80% 充电上限", key: "ChargeLimit80Percent")
            toggleRow("轻点唤醒", key: "TapToWake")
            toggleRow("台前调度", key: "StageManager")
            toggleRow("Apple Pencil", key: "ApplePencilSupport")
            toggleRow("操作按钮", key: "ActionButton")
            toggleRow("车祸检测", key: "CrashDetection")
            toggleRow("关闭视差效果", key: "ParallaxDisabled")
        } header: {
            Text("调整")
        } footer: {
            Text("如果使用不当，这些调整可能导致功能损坏或设备变砖。原始备份位于 Documents/OriginalGestalt.plist。")
        }
    }

    // MARK: 灵动岛

    private var subtypeOverride: Int? {
        if case .int(let i) = store.overrides["CacheExtra.ArtworkDeviceSubType"] { return i }
        return nil
    }

    private var dynamicIslandSection: some View {
        Section {
            Toggle("启用灵动岛", isOn: Binding(
                get: { subtypeOverride != nil },
                set: { on in
                    store.set("CacheExtra.ArtworkDeviceSubType", on ? .int(2622) : nil)
                }
            ))
            NavigationLink {
                SubtypePickerView()
            } label: {
                HStack {
                    Text("机型 / 位置")
                    Spacer()
                    Text(subtypeOverride.map { "自定义 (\($0))" } ?? "原始 (0)")
                        .foregroundStyle(.secondary)
                }
            }
            Button("停用并恢复为原始设置", role: .destructive) {
                store.set("CacheExtra.ArtworkDeviceSubType", nil)
            }
        } header: {
            Text("灵动岛")
        } footer: {
            Text("ArtworkDeviceSubType 控制灵动岛位置。17/18 的取值属于实验性；如果灵动岛与状态栏重叠，请使用自定义 subtype。")
        }
    }

    // MARK: 高级

    private var advancedSection: some View {
        Section {
            NavigationLink {
                VersionSpoofView()
            } label: {
                HStack {
                    Text("伪装 iOS 版本")
                    Spacer()
                    Text(store.overrides["CacheExtra.ProductVersion"]?.displayText ?? "关闭")
                        .foregroundStyle(.secondary)
                }
            }
            toggleRow("Apple 智能", key: "AppleIntelligence")
            toggleRow("Siri AI（美国地区）", key: "SiriAI-US")
            NavigationLink {
                AISpoofView()
            } label: {
                HStack {
                    Text("AI 设备伪装")
                    Spacer()
                    Text(store.overrides["CacheExtra.ProductType"]?.displayText ?? "原始")
                        .foregroundStyle(.secondary)
                }
            }
            toggleRow("iPadOS 模式（实验性）", key: "iPadOSMode")
            toggleRow("安全研究设备", key: "SecurityResearchDevice")
            toggleRow("商店演示模式", key: "RetailDemoMode")
        } header: {
            Text("高级")
        } footer: {
            Text("高级调整风险很高。iPadOS 模式会修改 CacheData。伪装 AI/Siri 可能导致面容 ID 失效。商店演示模式和安全研究设备会更改设备标识。请保留原始备份。")
        }
    }

    // MARK: 自定义键

    private var customKeySection: some View {
        Section {
            if customKeys.isEmpty {
                Text("暂无自定义键，点右上角 + 添加")
                    .foregroundStyle(.secondary)
            }
            ForEach(customKeys, id: \.self) { key in
                Button {
                    editingKey = key
                } label: {
                    HStack {
                        Text(key).foregroundStyle(.primary).lineLimit(1)
                        Spacer()
                        Text(store.overrides[key]?.displayText ?? "")
                            .foregroundStyle(.secondary)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("删除", role: .destructive) { store.set(key, nil) }
                }
            }
        } header: {
            Text("自定义键")
        } footer: {
            Text("点按某个键进行编辑；左滑删除。仅在点按“应用”后才会尝试写入。")
        }
    }

    // MARK: 应用（预留写入入口）

    private func attemptApply() {
        let count = store.overrides.count
        applyMessage = """
        已准备 \(count) 项修改。

        写入依赖设备对应的权限/漏洞环境：本 App 本身不自带越狱、提权逻辑，当前环境无法把修改写入系统 MobileGestalt。

        修改已保存在 App 的工作副本中，可在“恢复”页导出备份，留待有条件的旧系统设备测试时使用。高版本 iOS 无权限时读取也会失败，工具不保证一定可以修改。
        """
        showApplyAlert = true
    }
}

struct EditingKey: Identifiable { var id: String { name }; let name: String }

// MARK: - 键编辑器

struct KeyEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var keyName: String
    @State private var typeIndex: Int
    @State private var boolValue: Bool
    @State private var textValue: String
    let isNew: Bool
    let onSave: (String, OverrideValue) -> Void

    init(keyName: String, value: OverrideValue, isNew: Bool, onSave: @escaping (String, OverrideValue) -> Void) {
        _keyName = State(initialValue: keyName)
        self.isNew = isNew
        self.onSave = onSave
        switch value {
        case .bool(let b): _typeIndex = State(initialValue: 0); _boolValue = State(initialValue: b); _textValue = State(initialValue: "")
        case .int(let i): _typeIndex = State(initialValue: 1); _boolValue = State(initialValue: false); _textValue = State(initialValue: "\(i)")
        case .string(let s): _typeIndex = State(initialValue: 2); _boolValue = State(initialValue: false); _textValue = State(initialValue: s)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("键名") {
                    TextField("例如 ArtworkDeviceSubType", text: $keyName)
                        .autocorrectionDisabled()
                        .disabled(!isNew)
                }
                Section("值") {
                    Picker("类型", selection: $typeIndex) {
                        Text("布尔").tag(0)
                        Text("整数").tag(1)
                        Text("字符串").tag(2)
                    }
                    .pickerStyle(.segmented)
                    if typeIndex == 0 {
                        Toggle("开启", isOn: $boolValue)
                    } else {
                        TextField("值", text: $textValue)
                            .autocorrectionDisabled()
                            .keyboardType(typeIndex == 1 ? .numbersAndPunctuation : .default)
                    }
                }
            }
            .navigationTitle(isNew ? "添加键" : "编辑键")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let v: OverrideValue
                        switch typeIndex {
                        case 0: v = .bool(boolValue)
                        case 1: v = .int(Int(textValue) ?? 0)
                        default: v = .string(textValue)
                        }
                        if !keyName.isEmpty { onSave(keyName, v) }
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - 子类型 / 伪装选择页

struct SubtypePickerView: View {
    @EnvironmentObject var store: OverrideStore
    @State private var customText = ""

    private let options: [(Int, String)] = [
        (2556, "iPhone 14 Pro 系列"),
        (2796, "iPhone 14 Pro Max"),
        (2622, "iPhone 16 系列"),
        (2868, "iPhone 17 / 18 系列（实验性）")
    ]

    var body: some View {
        List {
            Section {
                Button {
                    store.set("CacheExtra.ArtworkDeviceSubType", nil)
                } label: {
                    HStack {
                        Text("原始 (0)")
                        Spacer()
                        if store.overrides["CacheExtra.ArtworkDeviceSubType"] == nil {
                            Image(systemName: "checkmark").foregroundStyle(.blue)
                        }
                    }
                }
                ForEach(options, id: \.0) { value, label in
                    Button {
                        store.set("CacheExtra.ArtworkDeviceSubType", .int(value))
                    } label: {
                        HStack {
                            Text("\(value) · \(label)")
                            Spacer()
                            if case .int(let cur) = store.overrides["CacheExtra.ArtworkDeviceSubType"], cur == value {
                                Image(systemName: "checkmark").foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
            Section("自定义 subtype") {
                HStack {
                    TextField("输入整数值", text: $customText)
                        .keyboardType(.numberPad)
                    Button("使用") {
                        if let v = Int(customText) {
                            store.set("CacheExtra.ArtworkDeviceSubType", .int(v))
                        }
                    }
                }
            }
        }
        .navigationTitle("机型 / 位置")
    }
}

struct VersionSpoofView: View {
    @EnvironmentObject var store: OverrideStore
    private let options = ["18.0", "26.0", "27.0"]

    var body: some View {
        List {
            Button {
                store.set("CacheExtra.ProductVersion", nil)
            } label: {
                HStack {
                    Text("关闭")
                    Spacer()
                    if store.overrides["CacheExtra.ProductVersion"] == nil {
                        Image(systemName: "checkmark").foregroundStyle(.blue)
                    }
                }
            }
            ForEach(options, id: \.self) { v in
                Button {
                    store.set("CacheExtra.ProductVersion", .string(v))
                } label: {
                    HStack {
                        Text("iOS \(v)")
                        Spacer()
                        if case .string(let cur) = store.overrides["CacheExtra.ProductVersion"], cur == v {
                            Image(systemName: "checkmark").foregroundStyle(.blue)
                        }
                    }
                }
            }
        }
        .navigationTitle("伪装 iOS 版本")
    }
}

struct AISpoofView: View {
    @EnvironmentObject var store: OverrideStore
    private let options: [(String, String)] = [
        ("iPhone17,1", "iPhone 16 Pro"),
        ("iPhone17,2", "iPhone 16 Pro Max"),
        ("iPhone18,1", "iPhone 17 Pro"),
        ("iPhone18,2", "iPhone 17 Pro Max")
    ]

    var body: some View {
        List {
            Button {
                store.set("CacheExtra.ProductType", nil)
            } label: {
                HStack {
                    Text("原始")
                    Spacer()
                    if store.overrides["CacheExtra.ProductType"] == nil {
                        Image(systemName: "checkmark").foregroundStyle(.blue)
                    }
                }
            }
            ForEach(options, id: \.0) { value, label in
                Button {
                    store.set("CacheExtra.ProductType", .string(value))
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(label)
                            Text(value).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if case .string(let cur) = store.overrides["CacheExtra.ProductType"], cur == value {
                            Image(systemName: "checkmark").foregroundStyle(.blue)
                        }
                    }
                }
            }
        }
        .navigationTitle("AI 设备伪装")
    }
}

// MARK: - 全部键值（读取 / 搜索 / 复制 / 导出）

struct KeyBrowserView: View {
    @EnvironmentObject var model: GestaltViewModel
    @State private var query = ""
    @State private var copiedKey: String? = nil

    private var filtered: [(GestaltKeyInfo, GestaltValue)] {
        if query.isEmpty { return model.rows }
        let q = query.lowercased()
        return model.rows.filter { $0.0.key.lowercased().contains(q) || $0.0.note.contains(query) }
    }

    var body: some View {
        List {
            if !model.loaded {
                ProgressView("读取中…")
            }
            ForEach(filtered, id: \.0.key) { info, value in
                NavigationLink {
                    KeyDetailView(info: info, value: value)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(info.key)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                        Text(value.displayText)
                            .font(.caption)
                            .foregroundStyle(value.succeeded ? Color.secondary : Color.red)
                            .lineLimit(1)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button {
                        UIPasteboard.general.string = "\(info.key) = \(value.displayText)"
                        copiedKey = info.key
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .tint(.blue)
                }
            }
        }
        .navigationTitle("全部键值")
        .searchable(text: $query, prompt: "搜索键名")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: GestaltReader.exportText(model.rows)) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.reload() } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .overlay(alignment: .bottom) {
            if let copiedKey {
                Text("已复制 \(copiedKey)")
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 12)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            if self.copiedKey == copiedKey { self.copiedKey = nil }
                        }
                    }
            }
        }
    }
}

struct KeyDetailView: View {
    let info: GestaltKeyInfo
    let value: GestaltValue
    @State private var copied = false

    var body: some View {
        List {
            Section("键名") {
                Text(info.key).font(.body.monospaced())
                Text(info.note).font(.caption).foregroundStyle(.secondary)
            }
            Section("当前值") {
                Text(value.displayText)
                    .foregroundStyle(value.succeeded ? Color.primary : Color.red)
            }
            Section {
                Button {
                    UIPasteboard.general.string = "\(info.key) = \(value.displayText)"
                    copied = true
                } label: {
                    Label(copied ? "已复制" : "复制键值", systemImage: "doc.on.doc")
                }
            }
            if !value.succeeded {
                Section {
                    Text("读取失败通常意味着当前系统版本没有给普通 App 读取该键的权限，或该键在本机不存在。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("键详情")
        .navigationBarTitleDisplayMode(.inline)
    }
}
