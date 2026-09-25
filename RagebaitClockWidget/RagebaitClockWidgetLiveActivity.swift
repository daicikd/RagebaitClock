//
//  RagebaitClockWidgetLiveActivity.swift
//  RagebaitClockWidget
//
//  The Live Activity that renders RagebaitClock's AlarmKit alarms and timers in
//  the Dynamic Island, on the Lock Screen, and in StandBy. Timers show a live
//  countdown; crazy-mode alarms nudge the user to open the app.
//

import ActivityKit
import AlarmKit
import SwiftUI
import WidgetKit

private typealias RagebaitAlarmContext = ActivityViewContext<AlarmAttributes<RagebaitAlarmMetadata>>

struct RagebaitClockWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<RagebaitAlarmMetadata>.self) { context in
            AlarmLockScreenView(context: context)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: icon(context))
                        .font(.title2)
                        .foregroundStyle(tint(context))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    trailing(context)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(title(context))
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if isCrazy(context) {
                        Text("Open RagebaitClock to solve the puzzle")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: icon(context))
                    .foregroundStyle(tint(context))
            } compactTrailing: {
                trailing(context)
            } minimal: {
                Image(systemName: icon(context))
                    .foregroundStyle(tint(context))
            }
        }
    }

    @ViewBuilder
    private func trailing(_ context: RagebaitAlarmContext) -> some View {
        if let countdown = countdown(context) {
            Text(timerInterval: countdown.startDate...countdown.fireDate, countsDown: true)
                .monospacedDigit()
                .font(.caption)
                .frame(maxWidth: 56)
                .multilineTextAlignment(.trailing)
        } else {
            Text(status(context))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func isCrazy(_ context: RagebaitAlarmContext) -> Bool {
        context.attributes.metadata?.isCrazyMode == true
    }

    private func isTimer(_ context: RagebaitAlarmContext) -> Bool {
        context.attributes.metadata?.isTimer == true
    }

    private func icon(_ context: RagebaitAlarmContext) -> String {
        if isTimer(context) { return "timer" }
        return isCrazy(context) ? "bolt.fill" : "alarm.fill"
    }

    private func tint(_ context: RagebaitAlarmContext) -> Color {
        isCrazy(context) ? .orange : .cyan
    }

    private func title(_ context: RagebaitAlarmContext) -> LocalizedStringResource {
        context.attributes.presentation.alert.title
    }

    private func status(_ context: RagebaitAlarmContext) -> String {
        switch context.state.mode {
        case .alert: "Now"
        case .countdown: "Soon"
        case .paused: "Paused"
        @unknown default: ""
        }
    }

    private func countdown(_ context: RagebaitAlarmContext) -> AlarmPresentationState.Mode.Countdown? {
        if case .countdown(let value) = context.state.mode { return value }
        return nil
    }
}

/// The Lock Screen / banner presentation.
private struct AlarmLockScreenView: View {
    let context: RagebaitAlarmContext

    private var isCrazy: Bool { context.attributes.metadata?.isCrazyMode == true }
    private var isTimer: Bool { context.attributes.metadata?.isTimer == true }

    private var icon: String {
        if isTimer { return "timer" }
        return isCrazy ? "bolt.fill" : "alarm.fill"
    }

    private var countdown: AlarmPresentationState.Mode.Countdown? {
        if case .countdown(let value) = context.state.mode { return value }
        return nil
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(isCrazy ? .orange : .cyan)

            VStack(alignment: .leading, spacing: 2) {
                Text(context.attributes.presentation.alert.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                if isCrazy {
                    Text("Open the app to stop it")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            Spacer()

            if let countdown {
                Text(timerInterval: countdown.startDate...countdown.fireDate, countsDown: true)
                    .font(.title2.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(maxWidth: 90)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding()
        .activityBackgroundTint(.black.opacity(0.35))
    }
}
