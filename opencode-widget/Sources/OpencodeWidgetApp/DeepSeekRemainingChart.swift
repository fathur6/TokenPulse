import SwiftUI
import Charts
#if canImport(OpencodeWidgetShared)
import OpencodeWidgetShared
#endif

struct CombinedConsumptionPoint: Identifiable, Equatable {
    let hour: Date
    let tokens: Int64
    let y: Double

    var id: Date { hour }
}

struct RemainingQuotaChartPoint: Identifiable, Equatable {
    let series: String
    let hour: Date
    let y: Double

    var id: String { "\(series)-\(hour.timeIntervalSince1970)" }
}

struct RemainingQuotaChartProjection: Equatable {
    let deepseekSeriesColor: String
    let openAISeriesColor: String
    let deepseekPoints: [RemainingQuotaChartPoint]
    let openAIPoints: [RemainingQuotaChartPoint]
    let kilangPoints: [RemainingQuotaChartPoint]
    let consumption: [CombinedConsumptionPoint]
    let xDomain: ClosedRange<Date>
    let plotYDomain: ClosedRange<Double>
    let usdAxisMax: Double
    let percentAxisMax: Double

    var balanceAxisTicks: [Double] {
        let target = max(1, usdAxisMax / 3)
        let magnitude = pow(10.0, floor(log10(target)))
        let step = [1.0, 2.0, 5.0, 10.0].map { $0 * magnitude }.first { $0 >= target } ?? 10 * magnitude
        return stride(from: 0.0, through: usdAxisMax, by: step).map { $0 / usdAxisMax }
    }

    private static let deepseekSeriesKey = "DeepSeek"
    private static let openAISeriesKey = "OpenAI"

    init(
        deepseekSnapshots: [DeepSeekBalanceSnapshot],
        openAISnapshots: [OpenAIQuotaSnapshot],
        hourlyUsage: [HourlyUsageBucket] = [],
        kilangSamples: [KilangAPISample] = [],
        xDomain: ClosedRange<Date>
    ) {
        deepseekSeriesColor = "blue"
        openAISeriesColor = "green"

        let usdToMYR = DeepSeekBalanceHistory.usdToMYR
        let deepseekMaximum = deepseekSnapshots.map { $0.remainingRM / usdToMYR }.max() ?? 0
        let visibleKilang = kilangSamples.filter { xDomain.contains($0.hour) }
        let kilangMaximum = visibleKilang.map { KilangAPIQuota.ringgit($0.effectiveCredits) }.max() ?? 0
        // The shared axis aligns nominal amounts from both providers.
        let usdAxisMax = max(1, deepseekMaximum, kilangMaximum) * 1.1
        let percentAxisMax = 100.0

        deepseekPoints = deepseekSnapshots.map {
            RemainingQuotaChartPoint(series: Self.deepseekSeriesKey, hour: $0.hour, y: ($0.remainingRM / usdToMYR) / usdAxisMax)
        }
        openAIPoints = openAISnapshots.map {
            RemainingQuotaChartPoint(series: Self.openAISeriesKey, hour: $0.hour, y: $0.remainingPercent / percentAxisMax)
        }

        kilangPoints = visibleKilang.map {
            RemainingQuotaChartPoint(series: "KilangAPI", hour: $0.hour,
                                     y: KilangAPIQuota.ringgit($0.effectiveCredits) / usdAxisMax)
        }

        let combinedTokens = hourlyUsage.map {
            max(Int64(0), $0.deepseekInputTokens) + max(Int64(0), $0.openAIInputTokens)
        }
        let maximumCombinedTokens = combinedTokens.max() ?? 0
        let consumptionScale = maximumCombinedTokens > 0
            ? Double(maximumCombinedTokens) * 3
            : 1
        consumption = zip(hourlyUsage, combinedTokens).map { bucket, tokens in
            CombinedConsumptionPoint(
                hour: bucket.hour,
                tokens: tokens,
                y: Double(tokens) / consumptionScale
            )
        }
        self.xDomain = xDomain
        self.plotYDomain = 0...1
        self.usdAxisMax = usdAxisMax
        self.percentAxisMax = percentAxisMax
    }
}

struct RemainingQuotaChart: View {
    let deepseekSnapshots: [DeepSeekBalanceSnapshot]
    let openAISnapshots: [OpenAIQuotaSnapshot]
    let hourlyUsage: [HourlyUsageBucket]
    let xDomain: ClosedRange<Date>
    var showsExpandHint = false
    var kilangSamples: [KilangAPISample] = []

    private var projection: RemainingQuotaChartProjection {
        RemainingQuotaChartProjection(
            deepseekSnapshots: deepseekSnapshots,
            openAISnapshots: openAISnapshots,
            hourlyUsage: hourlyUsage,
            kilangSamples: kilangSamples,
            xDomain: xDomain
        )
    }

    func usdLabel(_ plotY: Double, axisMax: Double) -> String {
        "$" + (plotY * axisMax).formatted(.number.notation(.compactName).precision(.fractionLength(0)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    quotaTitle
                    Spacer(minLength: 4)
                    quotaLegend
                    expandHint
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        quotaTitle
                        Spacer()
                        expandHint
                    }
                    quotaLegend
                }
            }

            if deepseekSnapshots.isEmpty && openAISnapshots.isEmpty && projection.kilangPoints.isEmpty {
                Text("Unavailable")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(height: 92, alignment: .leading)
            } else {
                Chart {
                    ForEach(projection.consumption) { point in
                        BarMark(
                            x: .value("Hour", point.hour),
                            yStart: .value("Zero", 0),
                            yEnd: .value("Combined input tokens", point.y)
                        )
                        .foregroundStyle(.gray)
                    }

                    ForEach(projection.deepseekPoints) { point in
                        LineMark(
                            x: .value("Hour", point.hour),
                            y: .value("Remaining", point.y),
                            series: .value("Series", point.series)
                        )
                        .foregroundStyle(by: .value("Series", point.series))
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    }

                    ForEach(projection.openAIPoints) { point in
                        LineMark(
                            x: .value("Hour", point.hour),
                            y: .value("Remaining", point.y),
                            series: .value("Series", point.series)
                        )
                        .foregroundStyle(by: .value("Series", point.series))
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    }

                    KilangQuotaMarks(points: projection.kilangPoints)
                }
                .chartForegroundStyleScale([
                    "DeepSeek": Color.blue,
                    "OpenAI": Color.green,
                    "KilangAPI": Color.orange
                ])
                .chartLegend(.hidden)
                .chartXScale(domain: projection.xDomain)
                .chartYScale(domain: projection.plotYDomain)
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
                    AxisMarks(position: .leading, values: projection.balanceAxisTicks) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(.secondary.opacity(0.15))
                        AxisValueLabel {
                            if let plotY = value.as(Double.self) {
                                Text(usdLabel(plotY, axisMax: projection.usdAxisMax))
                                    .font(.system(size: 8, design: .monospaced))
                            }
                        }
                    }
                }
                .frame(height: 92)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.primary.opacity(0.06))
        .cornerRadius(6)
    }

    private var quotaTitle: some View {
        Text("Quota").font(.caption).foregroundStyle(.secondary).fixedSize()
    }

    private var quotaLegend: some View {
        HStack(spacing: 5) {
            legend(name: "DeepSeek", color: .blue)
            legend(name: "OpenAI", color: .green)
            if !kilangSamples.isEmpty { legend(name: "KilangAPI", color: .orange) }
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
            Text(name).font(.system(size: 7, design: .monospaced)).foregroundStyle(.secondary).fixedSize()
        }
    }

    private func showsMonth(for date: Date) -> Bool {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: projection.xDomain.lowerBound)
        let firstVisibleDay = startOfDay < projection.xDomain.lowerBound
            ? calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
            : startOfDay
        return calendar.isDate(date, inSameDayAs: firstVisibleDay)
            || calendar.component(.day, from: date) == 1
    }
}

struct KilangQuotaMarks: ChartContent {
    let points: [RemainingQuotaChartPoint]

    var body: some ChartContent {
        ForEach(points) { point in
            if points.count > 1 {
                LineMark(x: .value("Hour", point.hour), y: .value("Remaining", point.y),
                         series: .value("Series", point.series))
                    .foregroundStyle(by: .value("Series", point.series))
                    .interpolationMethod(.linear)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            } else {
                PointMark(x: .value("Hour", point.hour), y: .value("Remaining", point.y))
                    .symbol { KilangSampleDash() }
            }
        }
    }
}
