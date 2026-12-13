// The Live Activity of artboard 10: today's leave time on the Lock Screen and in the Dynamic
// Island (compact: the ring and the leave time; minimal: the ring; expanded: the time left, the
// ring, the headline and «یادداشت خروج»). Past the leave time it counts the overtime up.
//
// The app starts, updates and ends it (`LiveDay` in AppDelegate.swift) from the lines it writes for
// the widgets; nothing here calls the core or sends anything.

import ActivityKit
import SwiftUI
import WidgetKit

/// Keep in step with the type of the same name in AppDelegate.swift, field for field: the system
/// matches the app's activity and this extension's view by the type's name.
struct ShenavarActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// The moment the day's deficit reaches zero, seconds since 1970.
    var leaveEpoch: Double
    var leaveAt: String
    var headline: String
    var entryLine: String
    var worked: String
    var of: String
    var progress: Int
    var progressLabel: String
    var overtime: Bool
    /// «یادداشت خروج» only where the app can note it (no system punch yet, an arrival noted).
    var canNoteOut: Bool
  }
}

extension ShenavarActivityAttributes.ContentState {
  var leaveDate: Date { Date(timeIntervalSince1970: leaveEpoch) }
}

/// Before the leave time, the time left; after it, the overtime since.
struct ActivityClock: View {
  let state: ShenavarActivityAttributes.ContentState
  var body: some View {
    let leave = state.leaveDate
    if leave > Date() {
      Text(timerInterval: Date()...leave, countsDown: true).monospacedDigit()
    } else {
      Text(timerInterval: leave...leave.addingTimeInterval(12 * 3600), countsDown: false).monospacedDigit()
    }
  }
}

struct LeaveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: ShenavarActivityAttributes.self) { context in
      LockActivityView(state: context.state)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "fa_IR"))
        .activityBackgroundTint(Color(.systemBackground).opacity(0.6))
        .widgetURL(Lines.read().url("today"))
    } dynamicIsland: { context in
      let s = context.state
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 2) {
            Text(s.leaveDate > Date() ? "مانده" : "اضافه‌کار").font(.vazir(12)).foregroundStyle(.secondary)
            ActivityClock(state: s).font(.vazir(22, .bold))
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          Ring(progress: s.progress, overtime: s.overtime, width: 6).frame(width: 44, height: 44)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            Text(s.leaveDate > Date() ? s.headline : "از ساعت \(s.leaveAt) می‌توانی بروی")
              .font(.vazir(14, .bold))
              .lineLimit(1)
            Spacer()
            if s.canNoteOut {
              Link(destination: Lines.read().url("note_out")) {
                Text("یادداشت خروج")
                  .font(.vazir(13, .bold))
                  .foregroundStyle(.white)
                  .padding(.horizontal, 12)
                  .frame(height: 30)
                  .background(Capsule().fill(Color.blue))
              }
            }
          }
        }
      } compactLeading: {
        Ring(progress: s.progress, overtime: s.overtime, width: 3).frame(width: 18, height: 18)
      } compactTrailing: {
        Text(s.leaveAt).font(.vazir(13, .bold))
      } minimal: {
        Ring(progress: s.progress, overtime: s.overtime, width: 3).frame(width: 18, height: 18)
      }
      .widgetURL(Lines.read().url("today"))
      .keylineTint(.blue)
    }
  }
}

/// The Lock Screen's banner: the headline, the clock, the day's share, the entry and the button.
struct LockActivityView: View {
  let state: ShenavarActivityAttributes.ContentState
  var body: some View {
    let before = state.leaveDate > Date()
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("Shenavar").font(.vazir(13, .bold)).foregroundStyle(.secondary)
        Spacer()
        HStack(spacing: 0) {
          ActivityClock(state: state)
          Text(before ? " مانده" : " اضافه‌کار")
        }
        .font(.vazir(13, .bold))
        .foregroundStyle(before ? Color.blue : Color.green)
      }
      Text(before ? state.headline : "از ساعت \(state.leaveAt) می‌توانی بروی")
        .font(.vazir(18, .bold))
        .lineLimit(1)
      ProgressView(value: Double(min(max(state.progress, 0), 100)), total: 100)
        .tint(state.overtime ? .green : .blue)
        .accessibilityLabel(state.progressLabel)
      HStack {
        Text("\(state.entryLine) · \(state.worked) \(state.of)").font(.vazir(12)).foregroundStyle(.secondary)
        Spacer()
        if state.canNoteOut {
          Link(destination: Lines.read().url("note_out")) {
            Text("یادداشت خروج")
              .font(.vazir(13, .bold))
              .foregroundStyle(.white)
              .padding(.horizontal, 12)
              .frame(height: 30)
              .background(Capsule().fill(Color.blue))
          }
        }
      }
    }
    .padding(16)
  }
}
