import SwiftUI

struct DateTimeFilterBar: View {
    @EnvironmentObject private var store: FileWatchStore

    @State private var isDatePopoverPresented = false

    var body: some View {
        HStack(spacing: 10) {
            Picker(t("筛选条件", "Filter By"), selection: Binding(
                get: { store.timeFilter.field },
                set: { store.updateTimeFilterField($0) }
            )) {
                ForEach(TimeFilterField.allCases) { field in
                    Text(fieldTitle(field)).tag(field)
                }
            }
            .pickerStyle(.menu)

            filterSegment(title: "开始", value: startDateText, action: openDatePanel)
            filterSegment(title: "结束", value: endDateText, action: openDatePanel)

            Button(t("清除", "Clear")) {
                store.clearTimeFilter()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Text(store.timeFilterSummaryText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppThemeColors.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppThemeColors.panelStroke, lineWidth: 1)
        )
        .popover(isPresented: $isDatePopoverPresented, arrowEdge: .top) {
            datePopover
        }
    }

    private var startDateText: String {
        store.timeFilter.startDate.formatted(date: .abbreviated, time: .omitted)
    }

    private var endDateText: String {
        store.timeFilter.endDate.formatted(date: .abbreviated, time: .omitted)
    }

    private var datePopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(t("选择日期范围", "Select Date Range"))
                .font(.system(size: 16, weight: .bold, design: .rounded))

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t("开始日期", "Start Date"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    DatePicker(
                        t("开始日期", "Start Date"),
                        selection: Binding(
                            get: { store.timeFilter.startDate },
                            set: { store.updateTimeFilterStartDate($0) }
                        ),
                        displayedComponents: [.date]
                    )
                    .datePickerStyle(.graphical)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(t("结束日期", "End Date"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    DatePicker(
                        t("结束日期", "End Date"),
                        selection: Binding(
                            get: { store.timeFilter.endDate },
                            set: { store.updateTimeFilterEndDate($0) }
                        ),
                        displayedComponents: [.date]
                    )
                    .datePickerStyle(.graphical)
                }
            }

            HStack {
                Button(t("今天", "Today")) {
                    let now = Date()
                    store.updateTimeFilterStartDate(now)
                    store.updateTimeFilterEndDate(now)
                }
                .buttonStyle(.bordered)

                Spacer()

                Button(t("完成", "Done")) {
                    isDatePopoverPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(width: 560)
        .background(AppThemeColors.popoverBackground)
    }

    private func filterSegment(title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)

                Text(value)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppThemeColors.softFill)
            )
        }
        .buttonStyle(.plain)
    }

    private func openDatePanel() {
        if !store.timeFilter.isEnabled {
            store.updateTimeFilterEnabled(true)
        }
        isDatePopoverPresented = true
    }

    private func fieldTitle(_ field: TimeFilterField) -> String {
        switch field {
        case .referencedAt:
            return t("引用", "Referenced")
        case .modifiedAt:
            return t("修改", "Modified")
        }
    }

    private func t(_ chinese: String, _ english: String) -> String {
        store.tr(chinese, english)
    }
}
