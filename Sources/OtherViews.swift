import SwiftUI
import UniformTypeIdentifiers

// MARK: - PosterBoard 标签页

struct PosterBoardView: View {
    @State private var packs: [TendiesPack] = []
    @State private var showImporter = false
    @State private var showResetConfirm = false
    @State private var notice: String? = nil

    var body: some View {
        NavigationStack {
            List {
                Section("操作") {
                    Button("全部应用") {
                        notice = "将描述符文件夹写入系统 PosterBoard 需要具备权限的环境。本 App 不自带提权逻辑，已导入的包目前只保存在 App 资料库中。"
                    }
                    Button("导入 .tendies") { showImporter = true }
                    NavigationLink("浏览壁纸") { PackBrowserView(packs: packs) }
                    Button("重置 PosterBoard", role: .destructive) { showResetConfirm = true }
                    Button("打开 PosterBoard") {
                        notice = "打开系统 PosterBoard 编辑器需要具备权限的环境，本 App 无法直接拉起。"
                    }
                    Button("注销") {
                        notice = "注销（重启 SpringBoard）需要具备权限的环境才能执行，本 App 无法直接注销。"
                    }
                }
                Section {
                    if packs.isEmpty {
                        Text("尚未导入任何包")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(packs) { pack in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(pack.id).lineLimit(1)
                            Text(formatBytes(pack.size)).font(.caption).foregroundStyle(.secondary)
                        }
                        .swipeActions(edge: .trailing) {
                            Button("删除", role: .destructive) {
                                PosterBoardManager.remove(pack)
                                packs = PosterBoardManager.list()
                            }
                        }
                    }
                } header: {
                    Text("已导入的包")
                } footer: {
                    Text("最多导入 5 个包。超过 15 个并不明智。应用时会将描述符文件夹写入 PosterBoard；用“重置”可将其删除。")
                }
            }
            .navigationTitle("PosterBoard")
            .onAppear { packs = PosterBoardManager.list() }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [UTType(filenameExtension: "tendies") ?? .item],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    for url in urls { _ = PosterBoardManager.importPack(from: url) }
                    packs = PosterBoardManager.list()
                }
            }
            .alert("重置 PosterBoard？", isPresented: $showResetConfirm) {
                Button("取消", role: .cancel) {}
                Button("重置", role: .destructive) {
                    PosterBoardManager.removeAll()
                    packs = []
                }
            } message: {
                Text("将删除本 App 资料库中全部已导入的 .tendies 包。")
            }
            .alert("提示", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("知道了", role: .cancel) {}
            } message: { Text(notice ?? "") }
        }
    }
}

struct PackBrowserView: View {
    let packs: [TendiesPack]
    var body: some View {
        List {
            if packs.isEmpty {
                Text("暂无已导入的包").foregroundStyle(.secondary)
            }
            ForEach(packs) { pack in
                HStack {
                    Image(systemName: "photo.stack")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(pack.id).lineLimit(1)
                        Text(formatBytes(pack.size)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("浏览壁纸")
    }
}

// MARK: - 恢复标签页

struct RestoreView: View {
    @EnvironmentObject var store: OverrideStore
    @EnvironmentObject var model: GestaltViewModel
    @State private var backups: [GestaltBackup] = []
    @State private var showImporter = false
    @State private var message: String? = nil

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        if !model.loaded { model.reload() }
                        if let b = BackupManager.makeBackup(rows: model.rows, overrides: store.overrides) {
                            backups = BackupManager.list()
                            message = "已备份（\(formatBytes(b.size))）。备份包含当前读取到的键值快照与待应用的修改。"
                        } else {
                            message = "备份失败，请重试。"
                        }
                    } label: {
                        Label("备份当前 MobileGestalt", systemImage: "plus.circle.fill")
                    }
                    Button {
                        showImporter = true
                    } label: {
                        Label("导入备份", systemImage: "square.and.arrow.down")
                    }
                } footer: {
                    Text("导入只会将文件加入备份库，不会立即写入。每次写入前也会自动备份原始 plist。")
                }

                Section("本机备份") {
                    if backups.isEmpty {
                        Text("暂无备份").foregroundStyle(.secondary)
                    }
                    ForEach(backups) { backup in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(backup.date.formatted(date: .long, time: .shortened))
                                    .lineLimit(1)
                                Text(formatBytes(backup.size))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            ShareLink(item: backup.url) {
                                Image(systemName: "square.and.arrow.up")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.blue)
                            Button("恢复") {
                                if let ov = BackupManager.overrides(in: backup) {
                                    store.overrides = ov
                                    message = "已将该备份的修改载入为工作副本（\(ov.count) 项）。点按 MobileGestalt 页的“应用”才会尝试写入系统。"
                                } else {
                                    message = "这份备份里没有可载入的修改记录。"
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        .swipeActions(edge: .trailing) {
                            Button("删除", role: .destructive) {
                                try? FileManager.default.removeItem(at: backup.url)
                                backups = BackupManager.list()
                            }
                        }
                    }
                }
            }
            .navigationTitle("恢复")
            .onAppear { backups = BackupManager.list() }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [.propertyList, .item],
                          allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first {
                    if BackupManager.importBackup(from: url) {
                        backups = BackupManager.list()
                        message = "已导入备份库，不会立即写入。"
                    } else {
                        message = "导入失败，请确认文件是备份 plist。"
                    }
                }
            }
            .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("知道了", role: .cancel) {}
            } message: { Text(message ?? "") }
        }
    }
}

// MARK: - 设置标签页

struct SettingsView: View {
    @EnvironmentObject var model: GestaltViewModel

    private var systemVersion: String {
        ProcessInfo.processInfo.operatingSystemVersionString
    }

    private var machine: String {
        var info = utsname()
        uname(&info)
        let mirror = Mirror(reflecting: info.machine)
        return mirror.children.reduce(into: "") { acc, child in
            if let v = child.value as? Int8, v != 0 { acc.append(Character(UnicodeScalar(UInt8(v)))) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("读取状态") {
                    HStack {
                        Text("libMobileGestalt")
                        Spacer()
                        Text(GestaltReader.libraryAvailable ? "已加载" : "加载失败")
                            .foregroundStyle(GestaltReader.libraryAvailable ? .green : .red)
                    }
                    HStack {
                        Text("成功读取")
                        Spacer()
                        Text(model.loaded ? "\(model.successCount) / \(model.rows.count) 个键" : "尚未读取")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("本机系统")
                        Spacer()
                        Text(systemVersion).foregroundStyle(.secondary).lineLimit(1)
                    }
                    HStack {
                        Text("硬件型号")
                        Spacer()
                        Text(machine).foregroundStyle(.secondary)
                    }
                    Button("重新读取") { model.reload() }
                }

                Section("工具") {
                    ShareLink(item: GestaltReader.exportText(model.rows)) {
                        Label("导出全部键值为文本", systemImage: "square.and.arrow.up")
                    }
                    NavigationLink {
                        DocView()
                    } label: {
                        Label("使用说明", systemImage: "doc.text")
                    }
                }

                Section {
                    Text("高版本 iOS 无权限时只会读取失败，这是系统限制。工具不保证一定可以修改；写入依赖设备对应的权限/漏洞，App 本身不自带越狱、提权逻辑。仅供有条件的旧系统设备测试。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("重要提示")
                }

                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text("1.0").foregroundStyle(.secondary)
                    }
                    Text("MobileGestalt 查看工具：读取常见键值、浏览搜索、导出文本，并提供调整项的工作副本编辑与备份/恢复。所有修改仅在“应用”时才尝试写入。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .onAppear { if !model.loaded { model.reload() } }
        }
    }
}

struct DocView: View {
    var body: some View {
        ScrollView {
            Text(docText)
                .font(.body)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("使用说明")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var docText: String {
        """
        MobileGestalt 查看工具 · 使用说明

        一、读取
        本工具通过系统 libMobileGestalt 的 MGCopyAnswer 读取常见键值（如 ArtworkDeviceSubType、ProductType、ProductVersion 等），在「MobileGestalt → 全部键值」中列表展示，支持搜索键名、点按查看详情、左滑复制，并可导出全部列表为文本。

        二、调整与写入
        「调整」「灵动岛」「高级」里的所有开关，以及自定义键，修改的都只是 App 内的“工作副本”，点按「应用」后才会尝试写入。

        重要：写入依赖设备对应的权限/漏洞，App 本身不自带越狱、提权逻辑。在没有相应环境的新系统上，应用会提示无法写入，修改只保留在工作副本与备份里。

        三、备份与恢复
        首次修改前会自动备份原始状态到 Documents/OriginalGestalt.plist。「恢复」页可手动备份当前状态、导入外部备份、把某份备份载入为工作副本。导入备份不会立即写入。

        四、PosterBoard
        可导入 .tendies 包到 App 资料库并浏览管理；把描述符真正写入系统 PosterBoard 同样需要具备权限的环境。

        五、提示
        高版本 iOS 无权限时只会读取失败，工具不保证一定可以修改，仅供有条件的旧系统设备测试。使用不当可能导致功能损坏或设备变砖，请务必保留原始备份。
        """
    }
}
