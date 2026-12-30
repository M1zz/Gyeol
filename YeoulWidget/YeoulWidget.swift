//
//  YeoulWidget.swift
//
//  홈 · 잠금 화면에 마지막 순간과 그 뒤로 흐른 날을 띄운다. 무료. 누르면 그 순간이 든 타임라인을 연다.
//  앱이 앱 그룹에 적어 둔 WidgetMoment 만 읽는다.
//

import SwiftUI
import WidgetKit

struct MomentEntry: TimelineEntry {
    let date: Date
    let moment: WidgetMoment?
}

struct MomentProvider: TimelineProvider {
    /// 위젯 고르기 화면에 보일 예시.
    private var sample: WidgetMoment {
        WidgetMoment(title: String(localized: "처음 바다에 간 날"), date: .now.addingTimeInterval(-128 * 86_400),
                     timeline: "", colorHex: "3A5BA0")
    }

    func placeholder(in context: Context) -> MomentEntry { MomentEntry(date: .now, moment: sample) }

    func getSnapshot(in context: Context, completion: @escaping (MomentEntry) -> Void) {
        completion(MomentEntry(date: .now, moment: WidgetMoment.load() ?? (context.isPreview ? sample : nil)))
    }

    /// 날이 바뀌면 숫자가 하나 는다. 이레치를 미리 준다.
    func getTimeline(in context: Context, completion: @escaping (Timeline<MomentEntry>) -> Void) {
        let moment = WidgetMoment.load(), today = AppLocale.calendar.startOfDay(for: .now)
        let days = (0..<7).compactMap { AppLocale.calendar.date(byAdding: .day, value: $0, to: today) }
        completion(Timeline(entries: days.map { MomentEntry(date: $0, moment: moment) }, policy: .atEnd))
    }
}

struct MomentWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MomentEntry

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(.background, for: .widget)
            .widgetURL(entry.moment == nil ? nil : WidgetMoment.url)
    }

    @ViewBuilder private var content: some View {
        if let moment = entry.moment {
            VStack(alignment: .leading, spacing: isAccessory ? 0 : 4) {
                if !isAccessory {
                    Text(moment.timeline.isEmpty ? String(localized: "마지막 순간") : moment.timeline)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.adaptive(hex: moment.colorHex))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                Text(DurationLabel.days(from: moment.date, to: entry.date))
                    .font(isAccessory ? .headline : .system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .widgetAccentable()
                Text(moment.title)
                    .font(.body)
                    .foregroundStyle(isAccessory ? .primary : .secondary)
                    // 잠금 화면 칸은 두 줄 높이라, 숫자 아래 제목은 한 줄만.
                    .lineLimit(isAccessory ? 1 : 2)
                    .privacySensitive()
            }
            .accessibilityElement(children: .combine)
        } else {
            Text("아직 순간이 없어요")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var isAccessory: Bool {
        #if os(iOS)
        family == .accessoryRectangular
        #else
        false
        #endif
    }
}

@main
struct YeoulWidget: Widget {
    private var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .accessoryRectangular]
        #else
        [.systemSmall, .systemMedium]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YeoulWidget", provider: MomentProvider()) { entry in
            MomentWidgetView(entry: entry)
                .environment(\.locale, AppLocale.locale)
        }
        .configurationDisplayName("마지막 순간")
        .description("마지막으로 남긴 순간에서 며칠이 흘렀는지 봐요.")
        .supportedFamilies(families)
    }
}
