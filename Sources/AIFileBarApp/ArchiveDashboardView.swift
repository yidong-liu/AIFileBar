import SwiftUI

struct ArchiveDashboardView: View {
    @EnvironmentObject private var store: FileWatchStore

    private var records: [ArchiveRecord] {
        store.filteredArchivedFiles
    }

    private var sourceBuckets: [(key: String, value: Int)] {
        Dictionary(grouping: records, by: { $0.file.sourceName })
            .mapValues(\.count)
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
    }

    private var reasonBuckets: [(key: String, value: Int)] {
        Dictionary(grouping: records, by: { $0.reason })
            .map { bucket in
                let title = store.tr(bucket.key.reasonTextChinese, bucket.key.reasonTextEnglish)
                return (title, bucket.value.count)
            }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
    }

    private var typeBuckets: [(key: String, value: Int)] {
        let grouped = Dictionary(grouping: records) { record -> String in
            if record.file.isImage {
                return store.tr("图片", "Image")
            }
            if record.file.isText {
                return store.tr("文本", "Text")
            }
            let ext = URL(fileURLWithPath: record.file.path).pathExtension
            return ext.isEmpty ? store.tr("其他", "Other") : "." + ext.lowercased()
        }

        return grouped.mapValues(\.count)
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
    }

    private var dayBuckets: [(key: String, value: Int)] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: store.isEnglish ? "en_US" : "zh_CN")
        formatter.dateFormat = "MM-dd"

        return Dictionary(grouping: records) { formatter.string(from: $0.archivedAt) }
            .mapValues(\.count)
            .sorted { lhs, rhs in lhs.key < rhs.key }
            .suffix(7)
            .map { $0 }
    }

    private var modifiedCount: Int {
        records.filter { $0.file.isModified }.count
    }

    private var totalSizeText: String {
        ByteCountFormatter.string(fromByteCount: records.reduce(0) { $0 + $1.file.fileSize }, countStyle: .file)
    }

    private var todayArchivedCount: Int {
        let calendar = Calendar.current
        return records.filter { calendar.isDateInToday($0.archivedAt) }.count
    }

    private var textFileCount: Int {
        records.filter { $0.file.isText }.count
    }

    private var imageFileCount: Int {
        records.filter { $0.file.isImage }.count
    }

    private var modifiedRateText: String {
        guard !records.isEmpty else { return "0%" }
        let ratio = Double(modifiedCount) / Double(records.count)
        return "\(Int((ratio * 100).rounded()))%"
    }

    private var averageSizeText: String {
        guard !records.isEmpty else { return "0 KB" }
        let average = Int64(records.reduce(0) { $0 + $1.file.fileSize } / Int64(records.count))
        return ByteCountFormatter.string(fromByteCount: average, countStyle: .file)
    }

    private var topSourceText: String {
        sourceBuckets.first?.key ?? store.tr("暂无", "None")
    }

    private var peakDayText: String {
        guard let peak = dayBuckets.max(by: { lhs, rhs in lhs.value < rhs.value }) else {
            return store.tr("暂无", "None")
        }
        return "\(peak.key) / \(peak.value)"
    }

    private var reportHighlights: [ReportHighlight] {
        [
            ReportHighlight(
                title: store.tr("今日沉淀", "Today Added"),
                value: "\(todayArchivedCount)",
                subtitle: store.tr("今天从实时监听切入数据池的文件", "Files moved from live listening into the data pool today"),
                tone: .warm
            ),
            ReportHighlight(
                title: store.tr("修改率", "Modified Rate"),
                value: modifiedRateText,
                subtitle: store.tr("归档文件中带 AI 修改痕迹的占比", "Share of archived files with AI modification traces"),
                tone: .accent
            ),
            ReportHighlight(
                title: store.tr("主来源", "Top Source"),
                value: topSourceText,
                subtitle: store.tr("目前进入数据池最多的事件来源", "Source contributing the most files into the data pool"),
                tone: .neutral
            ),
            ReportHighlight(
                title: store.tr("平均体积", "Avg Size"),
                value: averageSizeText,
                subtitle: store.tr("当前筛选范围内单文件平均大小", "Average file size inside the current filtered range"),
                tone: .cool
            )
        ]
    }

    private var reportNarrative: [String] {
        guard !records.isEmpty else {
            return store.isEnglish
                ? ["No data pool entries yet. Files will appear here after you stop listening to them from Files or Timeline."]
                : ["当前还没有进入数据池的文件。你在文件页或时间线页执行“停止监听”后，这里就会开始生成报告。"]
        }

        return [
            store.tr(
                "当前共沉淀 \(records.count) 个文件，其中今天新增 \(todayArchivedCount) 个，说明数据池已经开始形成可追踪的历史样本。",
                "The data pool currently contains \(records.count) files, including \(todayArchivedCount) added today, which means the archive is already building a traceable history."
            ),
            store.tr(
                "其中 \(modifiedCount) 个文件带有 AI 修改痕迹，修改率约为 \(modifiedRateText)，可用来判断 AI 输出是否真正落到了文件层。",
                "\(modifiedCount) files contain AI modification traces, for a modified rate of about \(modifiedRateText), which helps show whether AI output actually landed in files."
            ),
            store.tr(
                "主来源是 \(topSourceText)，高峰日期为 \(peakDayText)。这两个指标适合快速观察最近的工作流重心和活跃波峰。",
                "The top source is \(topSourceText), and the peak day is \(peakDayText). Together they help reveal the current workflow center of gravity and recent activity spikes."
            )
        ]
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 18) {
                headerSection
                reportHeroSection
                overviewCards
                reportSummaryPanel
                chartGrid
                insightsPanel
                recentArchivePanel
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.visible)
        .onAppear {
            AppDebugLogger.info("archive_dashboard_appear records=\(records.count) sourceBuckets=\(sourceBuckets.count) reasonBuckets=\(reasonBuckets.count) typeBuckets=\(typeBuckets.count) dayBuckets=\(dayBuckets.count)")
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.tr("数据报告", "Data Report"))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text(store.tr("所有从“文件 / 时间线”放弃监听的文件，都会在这里自动沉淀成数据池，并转成一页可读的报告视图。", "Every file abandoned from Files or Timeline is automatically deposited into the data pool here and turned into a readable report view."))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 8) {
                    reportTag(store.tr("数据池", "Data Pool"), systemImage: "tray.full.fill")
                    reportTag(store.tr("自动汇总", "Auto Report"), systemImage: "chart.bar.doc.horizontal")
                }
            }

            if !store.dashboardSearchQuery.isEmpty {
                Text(store.tr("当前报告已经叠加搜索词过滤，因此所有数字都只反映当前搜索范围。", "The report is currently filtered by the active search query, so every metric reflects only the current search scope."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reportPanelBackground(alignment: .topLeading))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var reportHeroSection: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text(store.tr("从实时监听到报告沉淀", "From Live Listening to Report Layer"))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text(store.tr("你在“文件”或“时间线”里点击停止监听后，文件不会消失，而是切换成数据资产，继续留在这个页里做统计、趋势和归因分析。", "When you stop listening from Files or Timeline, the file does not vanish. It turns into a data asset and remains here for statistics, trend reading, and attribution analysis."))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    capsuleMetric(title: store.tr("文本", "Text"), value: "\(textFileCount)")
                    capsuleMetric(title: store.tr("图片", "Image"), value: "\(imageFileCount)")
                    capsuleMetric(title: store.tr("总容量", "Total Size"), value: totalSizeText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 10) {
                Text(store.tr("流转规则", "Flow Rule"))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)

                flowRow(index: "01", text: store.tr("事件流采集文件", "Collect files from the event stream"))
                flowRow(index: "02", text: store.tr("实时页中查看和筛选", "Inspect and filter in live views"))
                flowRow(index: "03", text: store.tr("放弃监听后沉淀到数据页", "Deposit into Data after abandoning listening"))
            }
            .frame(width: 300, alignment: .leading)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reportPanelBackground(alignment: .bottomTrailing))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var overviewCards: some View {
        let columns = [GridItem(.adaptive(minimum: 220), spacing: 12)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
            ForEach(reportHighlights) { item in
                reportHighlightCard(item)
            }
        }
    }

    private var reportSummaryPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.tr("报告摘要", "Report Summary"))
                .font(.system(size: 18, weight: .bold, design: .rounded))

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(reportNarrative.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 12) {
                        Text(String(format: "%02d", index + 1))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(reportAccent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(reportAccent.opacity(0.12))
                            .clipShape(Capsule())
                        Text(item)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reportPanelBackground(alignment: .center))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var chartGrid: some View {
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
            chartPanel(
                title: store.tr("来源分布", "Source Distribution"),
                subtitle: store.tr("哪些 AI 通道把文件送进了数据池", "Which AI channels sent files into the data pool"),
                items: sourceBuckets,
                accent: reportAccent,
                style: .donut
            )
            chartPanel(
                title: store.tr("沉淀原因", "Deposit Reasons"),
                subtitle: store.tr("文件为什么退出实时监听，进入长期统计层", "Why files left live listening and entered the long-term analytics layer"),
                items: reasonBuckets,
                accent: reportWarm,
                style: .rose
            )
            chartPanel(
                title: store.tr("文件类型", "File Types"),
                subtitle: store.tr("当前数据池里都沉淀了什么内容类型", "What kinds of content have been collected into the data pool"),
                items: typeBuckets,
                accent: reportCool,
                style: .bar
            )
            chartPanel(
                title: store.tr("近 7 天走势", "Last 7 Days"),
                subtitle: store.tr("每天有多少文件进入数据池", "How many files entered the data pool each day"),
                items: dayBuckets,
                accent: reportNeutral,
                style: .line
            )
        }
    }

    private var insightsPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.tr("关键洞察", "Key Insights"))
                .font(.system(size: 18, weight: .bold, design: .rounded))

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(store.archiveInsights.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(index + 1).padding(toLength: 2, withPad: "0", startingAt: 0))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(reportWarm)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(reportWarm.opacity(0.12))
                            .clipShape(Capsule())
                        Text(item)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reportPanelBackground(alignment: .leading))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppThemeColors.panelStroke, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var recentArchivePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.tr("最近进入数据池", "Recent Deposits"))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text(store.tr("这里保留最近一批已经退出实时监听的文件，用来承接报告里的结论。", "This list keeps the latest files that left live listening, grounding the report with concrete examples."))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                reportTag(store.tr("最近 8 条", "Latest 8"), systemImage: "clock.arrow.circlepath")
            }

            if records.isEmpty {
                Text(store.tr("还没有归档记录。你可以先在文件页或时间线页执行“停止监听”。", "No archive records yet. Stop listening to files from the files or timeline page to populate this report."))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(records.prefix(8))) { record in
                        archiveRow(record)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reportPanelBackground(alignment: .trailing))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppThemeColors.panelStroke, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func reportHighlightCard(_ item: ReportHighlight) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            Text(item.value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(item.tone.color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(item.subtitle)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                reportPanelBackground(alignment: .topLeading)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(item.tone.color.opacity(0.08))
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(item.tone.color.opacity(0.18), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func chartPanel(title: String, subtitle: String, items: [(key: String, value: Int)], accent: Color, style: EChartStyle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if items.isEmpty {
                Text(store.tr("暂无数据", "No data yet"))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            } else {
                EChartsView(optionJSON: chartOptionJSON(items: items, accent: accent, style: style), minHeight: 280)
                    .frame(minHeight: 280)
                    .onAppear {
                        AppDebugLogger.info("chart_panel_render title=\(title) items=\(items.count) style=\(style.debugName)")
                    }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(Array(items.prefix(8)), id: \.key) { item in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(accent.opacity(0.82))
                                .frame(width: 8, height: 8)
                            Text(item.key)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text("\(item.value)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(AppThemeColors.softFill)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(reportPanelBackground(alignment: .topTrailing))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppThemeColors.panelStroke, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func archiveRow(_ record: ArchiveRecord) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(record.file.isModified ? reportWarm : reportCool)
                .frame(width: 10, height: 10)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    Text(record.file.fileName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    Text(store.tr(record.reasonTextChinese, record.reasonTextEnglish))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(reportAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(reportAccent.opacity(0.12))
                        .clipShape(Capsule())
                    if record.file.isModified {
                        Text(store.tr("已修改", "Modified"))
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(reportWarm)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(reportWarm.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Text(record.archivedTimeText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Text(record.file.path)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    archiveMetaTag(record.file.sourceName)
                    archiveMetaTag(record.archivedDayText)
                    archiveMetaTag(record.file.sizeText)
                    archiveMetaTag(record.file.folderName)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(AppThemeColors.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppThemeColors.panelStroke.opacity(0.7), lineWidth: 1)
        )
    }

    private func flowRow(index: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(index)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(reportAccent)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(reportAccent.opacity(0.12))
                .clipShape(Capsule())
            Text(text)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func capsuleMetric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppThemeColors.elevated.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func reportTag(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(AppThemeColors.elevated.opacity(0.92))
            .clipShape(Capsule())
    }

    private func archiveMetaTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(AppThemeColors.softFill)
            .clipShape(Capsule())
    }

    private func reportPanelBackground(alignment: UnitPoint) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(AppThemeColors.panel)
            LinearGradient(
                colors: [
                    reportAccent.opacity(0.12),
                    reportWarm.opacity(0.08),
                    Color.clear
                ],
                startPoint: alignment,
                endPoint: .bottomTrailing
            )
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.18))
        }
    }

    private var reportAccent: Color { Color(nsColor: .systemBlue) }
    private var reportWarm: Color { Color(nsColor: .systemOrange) }
    private var reportCool: Color { Color(nsColor: .systemTeal) }
    private var reportNeutral: Color { Color(nsColor: .systemPink) }

    private func chartOptionJSON(items: [(key: String, value: Int)], accent: Color, style: EChartStyle) -> String {
        let names = items.map(\.key)
        let values = items.map(\.value)
        let accentHex = accent.echartHex
        let palette = [
            accentHex,
            style.secondaryHex,
            "#5AC8FA",
            "#FFCC00",
            "#34C759",
            "#AF52DE",
            "#FF3B30",
            "#64D2FF"
        ]

        let option: [String: Any]
        switch style {
        case .donut:
            option = [
                "backgroundColor": "transparent",
                "color": palette,
                "tooltip": ["trigger": "item"],
                "legend": ["show": false],
                "series": [[
                    "type": "pie",
                    "radius": ["46%", "72%"],
                    "center": ["50%", "50%"],
                    "avoidLabelOverlap": true,
                    "label": ["show": true, "formatter": "{b}: {c}", "color": "#D1D5DB", "fontSize": 11],
                    "itemStyle": ["borderRadius": 10, "borderColor": "rgba(15,23,42,0.16)", "borderWidth": 2],
                    "data": items.map { ["name": $0.key, "value": $0.value] }
                ]]
            ]
        case .rose:
            option = [
                "backgroundColor": "transparent",
                "color": palette,
                "tooltip": ["trigger": "item"],
                "legend": ["show": false],
                "series": [[
                    "type": "pie",
                    "roseType": "radius",
                    "radius": ["22%", "76%"],
                    "center": ["50%", "52%"],
                    "label": ["show": true, "formatter": "{b}", "color": "#D1D5DB", "fontSize": 11],
                    "itemStyle": ["borderRadius": 8],
                    "data": items.map { ["name": $0.key, "value": $0.value] }
                ]]
            ]
        case .bar:
            option = [
                "backgroundColor": "transparent",
                "color": [accentHex],
                "tooltip": ["trigger": "axis", "axisPointer": ["type": "shadow"]],
                "grid": ["left": 8, "right": 8, "top": 18, "bottom": 12, "containLabel": true],
                "xAxis": [[
                    "type": "category",
                    "data": names,
                    "axisLabel": ["color": "#9CA3AF", "interval": 0, "rotate": names.count > 4 ? 18 : 0],
                    "axisLine": ["lineStyle": ["color": "rgba(148,163,184,0.25)"]]
                ]],
                "yAxis": [[
                    "type": "value",
                    "splitLine": ["lineStyle": ["color": "rgba(148,163,184,0.12)"]],
                    "axisLabel": ["color": "#9CA3AF"]
                ]],
                "series": [[
                    "type": "bar",
                    "data": values,
                    "barMaxWidth": 34,
                    "itemStyle": ["borderRadius": [8, 8, 0, 0]],
                    "showBackground": true,
                    "backgroundStyle": ["color": "rgba(148,163,184,0.08)"]
                ]]
            ]
        case .line:
            option = [
                "backgroundColor": "transparent",
                "color": [accentHex],
                "tooltip": ["trigger": "axis"],
                "grid": ["left": 8, "right": 8, "top": 18, "bottom": 12, "containLabel": true],
                "xAxis": [[
                    "type": "category",
                    "boundaryGap": false,
                    "data": names,
                    "axisLabel": ["color": "#9CA3AF"],
                    "axisLine": ["lineStyle": ["color": "rgba(148,163,184,0.25)"]]
                ]],
                "yAxis": [[
                    "type": "value",
                    "splitLine": ["lineStyle": ["color": "rgba(148,163,184,0.12)"]],
                    "axisLabel": ["color": "#9CA3AF"]
                ]],
                "series": [[
                    "type": "line",
                    "smooth": true,
                    "symbol": "circle",
                    "symbolSize": 8,
                    "lineStyle": ["width": 4],
                    "areaStyle": ["color": [
                        "type": "linear",
                        "x": 0,
                        "y": 0,
                        "x2": 0,
                        "y2": 1,
                        "colorStops": [
                            ["offset": 0, "color": accentHex],
                            ["offset": 1, "color": "rgba(255,255,255,0.02)"]
                        ]
                    ]],
                    "data": values
                ]]
            ]
        }

        guard let data = try? JSONSerialization.data(withJSONObject: option, options: []),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }
}

private extension EChartStyle {
    var debugName: String {
        switch self {
        case .donut:
            return "donut"
        case .bar:
            return "bar"
        case .line:
            return "line"
        case .rose:
            return "rose"
        }
    }
}

private struct ReportHighlight: Identifiable {
    enum Tone {
        case accent
        case warm
        case cool
        case neutral

        var color: Color {
            switch self {
            case .accent:
                return Color(nsColor: .systemBlue)
            case .warm:
                return Color(nsColor: .systemOrange)
            case .cool:
                return Color(nsColor: .systemTeal)
            case .neutral:
                return Color(nsColor: .systemPink)
            }
        }
    }

    let id = UUID()
    let title: String
    let value: String
    let subtitle: String
    let tone: Tone
}

private enum EChartStyle {
    case donut
    case rose
    case bar
    case line

    var secondaryHex: String {
        switch self {
        case .donut:
            return "#30B0C7"
        case .rose:
            return "#FF9F0A"
        case .bar:
            return "#64D2FF"
        case .line:
            return "#FF6482"
        }
    }
}

private extension Color {
    var echartHex: String {
        let value = NSColor(self).usingColorSpace(.deviceRGB) ?? .systemBlue
        let red = Int((value.redComponent * 255).rounded())
        let green = Int((value.greenComponent * 255).rounded())
        let blue = Int((value.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", red, green, blue)
    }
}
