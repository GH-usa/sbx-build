import SwiftUI

struct RootView: View {
    @StateObject private var store = SourceStore()
    @State private var showAdd = false
    @State private var newName = ""
    @State private var newURL = ""
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.sources) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.name).font(.headline)
                            Text(s.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .onDelete(perform: store.remove)
                } header: { Text("订阅源") }

                Section {
                    if store.isLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("正在拉取源...").foregroundStyle(.secondary)
                        }
                    }
                    if filtered.isEmpty && !store.isLoading {
                        Text(store.apps.isEmpty ? "点左上角刷新拉取源" : "没有匹配的应用")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(filtered) { app in
                        NavigationLink {
                            AppDetailView(app: app)
                        } label: {
                            AppRow(app: app)
                        }
                    }
                } header: { Text("应用 \(filtered.count)") }
            }
            .navigationTitle("SBX 源浏览器")
            .searchable(text: $query, prompt: "搜索应用")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await store.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(store.isLoading)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .refreshable { await store.refresh() }
            .task { if store.apps.isEmpty { await store.refresh() } }
            .alert("拉取失败", isPresented: Binding(
                get: { store.message != nil },
                set: { if !$0 { store.message = nil } }
            )) {
                Button("好", role: .cancel) { store.message = nil }
            } message: {
                Text(store.message ?? "")
            }
            .sheet(isPresented: $showAdd) { addSheet }
        }
    }

    var filtered: [AppEntry] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.apps }
        return store.apps.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.bundleIdentifier.localizedCaseInsensitiveContains(q)
        }
    }

    var addSheet: some View {
        NavigationStack {
            Form {
                Section("名称（留空自动取域名）") {
                    TextField("我的源", text: $newName)
                }
                Section("apps.json 地址") {
                    TextField("https://example.com/apps.json", text: $newURL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
            }
            .navigationTitle("添加源")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showAdd = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.add(name: newName, url: newURL)
                        newName = ""
                        newURL = ""
                        showAdd = false
                    }
                }
            }
        }
    }
}

struct AppIcon: View {
    let app: AppEntry
    let size: CGFloat

    var body: some View {
        Group {
            if let s = app.iconURL, let u = URL(string: s) {
                AsyncImage(url: u) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFill()
                    } else {
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    var fallback: some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .fill(Color.accentColor.opacity(0.15))
            .overlay(
                Text(String(app.name.prefix(1)))
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            )
    }
}

struct AppRow: View {
    let app: AppEntry

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(app: app, size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.name).font(.headline).lineLimit(1)
                Text(app.developerName ?? app.bundleIdentifier)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            if let v = app.latest {
                Text(v.displayVersion)
                    .font(.caption2)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 2)
    }
}

struct AppDetailView: View {
    let app: AppEntry
    @StateObject private var dl = Downloader()
    @State private var index = 0

    var versions: [VersionEntry] { app.allVersions }
    var current: VersionEntry? {
        guard !versions.isEmpty else { return nil }
        return versions.indices.contains(index) ? versions[index] : versions[0]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    AppIcon(app: app, size: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name).font(.title3.bold())
                        if let d = app.developerName {
                            Text(d).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                if versions.count > 1 {
                    Picker("版本", selection: $index) {
                        ForEach(Array(versions.enumerated()), id: \.offset) { i, v in
                            Text(v.displayVersion).tag(i)
                        }
                    }
                    .pickerStyle(.menu)
                }
                infoBox
                if let cur = current {
                    downloadSection(cur)
                }
                if let d = app.localizedDescription, !d.isEmpty {
                    Text(d).font(.callout)
                }
            }
            .padding()
        }
        .navigationTitle(app.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    var infoBox: some View {
        VStack(alignment: .leading, spacing: 6) {
            infoRow("Bundle ID", app.bundleIdentifier)
            if let d = app.developerName { infoRow("开发者", d) }
            if let v = current {
                if let m = v.minOSVersion { infoRow("最低系统", m) }
                if let s = v.size {
                    infoRow("大小", ByteCountFormatter.string(fromByteCount: s, countStyle: .file))
                }
                if let dt = v.date { infoRow("发布日期", dt) }
            }
        }
        .font(.footnote)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    func infoRow(_ k: String, _ v: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(k)
                .foregroundStyle(.secondary)
                .frame(width: 68, alignment: .leading)
            Text(v).textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }

    func downloadSection(_ v: VersionEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                let name = app.name + "-" + v.displayVersion + ".ipa"
                dl.start(v.downloadURL, fileName: name)
            } label: {
                Text("下载 IPA")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .disabled(dl.active || v.downloadURL.isEmpty)

            if dl.active {
                ProgressView(value: dl.progress)
                Text("\(Int(dl.progress * 100))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let u = dl.savedURL {
                ShareLink(item: u) {
                    Label("导出到文件", systemImage: "square.and.arrow.up")
                }
            }
            if let e = dl.errorText {
                Text(e).font(.caption).foregroundStyle(.red)
            }
        }
    }
}
