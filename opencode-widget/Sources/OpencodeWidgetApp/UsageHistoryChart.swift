import SwiftUI
import Charts
#if canImport(OpencodeWidgetShared)
import OpencodeWidgetShared
#endif

enum UsageChartProvider: String, CaseIterable, Equatable, Sendable {
    case openAI = "OpenAI"
    case deepseek = "DeepSeek"
    case kilangAPI = "KilangAPI"
}

struct UsageHistoryChartPoint: Identifiable, Equatable, Sendable {
    var id: String { "\(provider.rawValue)-\(hour.timeIntervalSince1970)" }
    let provider: UsageChartProvider
    let hour: Date
    /// Real observed token count; used by accessibility and tests.
    let tokens: Double
    /// Value used for the plotted height. DeepSeek plots on the visible
    /// leading y-axis; OpenAI is rescaled onto its own hidden auto-max y2-axis.
    let plotTokens: Double
}

struct UsageHistoryChartSeries: Equatable, Sendable {
    let provider: UsageChartProvider
    let colorName: String
    let points: [UsageHistoryChartPoint]
}

struct UsageHistoryChartProjection: Equatable, Sendable {
    let series: [UsageHistoryChartSeries]
    /// Visible leading y-axis domain, describing the DeepSeek token scale.
    let yDomain: ClosedRange<Double>
    let xDomain: ClosedRange<Date>
    /// Auto-max of each provider, exposed for the secondary axis and tests.
    let deepseekMaxTokens: Double
    let openAIMaxTokens: Double
    let kilangMaxTokens: Double
    /// Tick positions shared by the leading DeepSeek axis and the trailing OpenAI axis.
    let axisTicks: [Double]
    /// True when the two providers need separate scales, so the trailing axis is
    /// shown. Equal maxima would only repeat the leading labels.
    let showsOpenAIScale: Bool

    init(buckets: [HourlyUsageBucket], xDomain: ClosedRange<Date>, showsKilangAPI: Bool = false) {
        func finite(_ value: Double) -> Double {
            value.isFinite ? max(0, value) : 0
        }
        // Plot the real observations. Smoothing used to move peaks away from the
        // hour that actually produced them, which made the chart unreadable as data.
        let openAITokens = buckets.map { finite(Double($0.openAIInputTokens)) }
        let deepseekTokens = buckets.map { finite(Double($0.deepseekInputTokens)) }

        // Each provider keeps its own zero-based auto-max so a small series stays
        // legible: DeepSeek drives the leading axis, OpenAI is normalised onto its
        // own maximum and drawn on the trailing axis, which is now labelled.
        let deepseekMax = max(1, deepseekTokens.max() ?? 0)
        let openAIMax = max(1, openAITokens.max() ?? 0)
        deepseekMaxTokens = deepseekMax
        openAIMaxTokens = openAIMax
        showsOpenAIScale = abs(openAIMax - deepseekMax) > deepseekMax * 0.02

        let openAI = zip(buckets, openAITokens).map { bucket, tokens in
            UsageHistoryChartPoint(
                provider: .openAI,
                hour: bucket.hour,
                tokens: tokens,
                plotTokens: tokens / openAIMax * deepseekMax
            )
        }
        let deepseek = zip(buckets, deepseekTokens).map { bucket, tokens in
            UsageHistoryChartPoint(provider: .deepseek, hour: bucket.hour, tokens: tokens, plotTokens: tokens)
        }
        var plotted = [
            UsageHistoryChartSeries(provider: .openAI, colorName: "green", points: openAI),
            UsageHistoryChartSeries(provider: .deepseek, colorName: "blue", points: deepseek)
        ]
        let samples = showsKilangAPI ? buckets.filter { xDomain.contains($0.hour) && $0.kilangAPIInputTokens != nil } : []
        let kilangMax = max(1, Double(samples.compactMap(\.kilangAPIInputTokens).max() ?? 0))
        kilangMaxTokens = kilangMax
        if !samples.isEmpty {
            let points = samples.compactMap { bucket -> UsageHistoryChartPoint? in
                guard let input = bucket.kilangAPIInputTokens else { return nil }
                let tokens = finite(Double(input))
                return UsageHistoryChartPoint(provider: .kilangAPI, hour: bucket.hour,
                                              tokens: tokens, plotTokens: tokens / kilangMax * deepseekMax)
            }
            plotted.append(UsageHistoryChartSeries(provider: .kilangAPI, colorName: "orange", points: points))
        }
        series = plotted
        yDomain = 0...(deepseekMax * 1.1)
        self.xDomain = xDomain
        axisTicks = [0, deepseekMax / 2, deepseekMax]
    }

    var hasKilangPoints: Bool { series.contains { $0.provider == .kilangAPI } }

    func kilangTokens(atPlotValue value: Double) -> Double {
        value / deepseekMaxTokens * kilangMaxTokens
    }

    /// OpenAI token count represented by a position on the plotted scale, so the
    /// trailing axis can label the same gridlines as the leading one.
    func openAITokens(atPlotValue value: Double) -> Double {
        guard deepseekMaxTokens > 0 else { return 0 }
        return value / deepseekMaxTokens * openAIMaxTokens
    }
}

struct UsageHistoryChart: View {
    let buckets: [HourlyUsageBucket]
    let xDomain: ClosedRange<Date>
    var showsExpandHint = false
    var showsKilangAPI = false

    private var projection: UsageHistoryChartProjection {
        UsageHistoryChartProjection(buckets: buckets, xDomain: xDomain, showsKilangAPI: showsKilangAPI)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    usageTitle
                    Spacer(minLength: 4)
                    usageLegend
                    expandHint
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        usageTitle
                        Spacer()
                        expandHint
                    }
                    usageLegend
                }
            }

            Chart(projection.series, id: \.provider) { series in
                ForEach(series.points) { point in
                    if series.provider == .kilangAPI {
                        KilangUsageMark(point: point, connectsSamples: series.points.count > 1)
                    } else {
                        LineMark(
                            x: .value("Hour", point.hour),
                            y: .value("Input tokens", point.plotTokens),
                            series: .value("Provider", series.provider.rawValue)
                        )
                        .foregroundStyle(by: .value("Provider", series.provider.rawValue))
                        .interpolationMethod(.linear)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                        .accessibilityLabel("\(series.provider.rawValue), \(point.hour.formatted(date: .abbreviated, time: .shortened))")
                        .accessibilityValue("\(Int(point.tokens.rounded()).formatted(.number.notation(.compactName))) input tokens")
                    }
                }
            }
            .chartForegroundStyleScale([
                UsageChartProvider.openAI.rawValue: Color.green,
                UsageChartProvider.deepseek.rawValue: Color.blue,
                UsageChartProvider.kilangAPI.rawValue: Color.orange
            ])
            .chartLegend(.hidden)
            .chartXScale(domain: projection.xDomain)
            .chartYScale(domain: projection.yDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.secondary.opacity(0.15))
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            VStack(spacing: 1) {
                                Text(date.formatted(.dateTime.day()))
                                    .font(.system(size: 7, design: .monospaced))
                                Text(showsMonth(for: date) ? date.formatted(.dateTime.month(.abbreviated)) : " ")
                                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                            }
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: projection.axisTicks) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.secondary.opacity(0.15))
                    AxisValueLabel {
                        if let tokens = value.as(Double.self) {
                            Text(tokens.formatted(.number.notation(.compactName).precision(.fractionLength(0))))
                                .font(.system(size: 8, design: .monospaced))
                                .foregroundStyle(Color.blue)
                        }
                    }
                }
                if projection.showsOpenAIScale || projection.hasKilangPoints {
                    AxisMarks(position: .trailing, values: projection.axisTicks) { value in
                        AxisValueLabel {
                            if let plot = value.as(Double.self) {
                                UsageTrailingAxisLabel(projection: projection, plot: plot, size: 8)
                            }
                        }
                    }
                }
            }
            .frame(height: 92)
            if showsKilangAPI && !projection.hasKilangPoints {
                Text("No KilangAPI tokens recorded in this period")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.primary.opacity(0.06))
        .cornerRadius(6)
    }

    private var usageTitle: some View {
        Text("Usage").font(.caption).foregroundStyle(.secondary).fixedSize()
    }

    private var usageLegend: some View {
        HStack(spacing: 5) {
            legend(name: "DeepSeek", color: .blue)
            legend(name: "OpenAI", color: .green)
            if showsKilangAPI { legend(name: "KilangAPI", color: .orange) }
        }
        .fixedSize()
    }

    @ViewBuilder private var expandHint: some View {
        if showsExpandHint {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }

    private func legend(name: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(name).font(.system(size: 7, design: .monospaced)).foregroundStyle(.secondary)
        }
    }

    private func showsMonth(for date: Date) -> Bool {
        let calendar = Calendar.current
        let domainStart = projection.xDomain.lowerBound
        let startOfDay = calendar.startOfDay(for: domainStart)
        let firstVisibleDay = startOfDay < domainStart
            ? calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
            : startOfDay
        return calendar.isDate(date, inSameDayAs: firstVisibleDay)
            || calendar.component(.day, from: date) == 1
    }
}

struct KilangUsageMark: ChartContent {
    let point: UsageHistoryChartPoint
    let connectsSamples: Bool

    var body: some ChartContent {
        if connectsSamples {
            LineMark(
                x: .value("Hour", point.hour),
                y: .value("Input tokens", point.plotTokens),
                series: .value("Provider", point.provider.rawValue)
            )
            .foregroundStyle(by: .value("Provider", point.provider.rawValue))
            .interpolationMethod(.linear)
            .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .accessibilityLabel(label)
            .accessibilityValue(value)
        } else {
            PointMark(x: .value("Hour", point.hour), y: .value("Input tokens", point.plotTokens))
                .symbol { KilangSampleDash() }
                .accessibilityLabel(label)
                .accessibilityValue(value)
        }
    }

    private var label: String {
        "KilangAPI, \(point.hour.formatted(date: .abbreviated, time: .shortened))"
    }

    private var value: String {
        "\(point.tokens.formatted(.number.precision(.fractionLength(0)))) input tokens"
    }
}

struct KilangSampleDash: View {
    var body: some View {
        Capsule().fill(Color.orange).frame(width: 8, height: 2)
    }
}

struct UsageTrailingAxisLabel: View {
    let projection: UsageHistoryChartProjection
    let plot: Double
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if projection.showsOpenAIScale {
                tick(projection.openAITokens(atPlotValue: plot), color: .green)
            }
            if projection.hasKilangPoints {
                tick(projection.kilangTokens(atPlotValue: plot), color: .orange)
            }
        }
        .font(.system(size: size, design: .monospaced))
    }

    private func tick(_ value: Double, color: Color) -> some View {
        Text(value.formatted(.number.notation(.compactName).precision(.fractionLength(0))))
            .foregroundStyle(color)
    }
}
