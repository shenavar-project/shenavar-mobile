// The widgets of artboard 11: small «امروز», medium «امروز», small «تراز», and the Lock Screen's
// circular and rectangular ones; plus the Live Activity (ShenavarActivity.swift).
//
// They draw only what the app last wrote into the app group (`WidgetLines` in AppDelegate.swift:
// the core's figures, already formatted with Persian digits). They never call the core and never
// send anything; a tap opens the app (shenavar://…), and «یادداشت خروج» opens it and the app notes
// the departure locally. The extension's deployment target is iOS 16.1 (README.md).
//
// They wear the app's skin (`WidgetLines.saveScene`, «ابزارک‌ها با سبک»): the scene the app painted
// behind them and the skin's colors on them, where the system shows a widget's own background.

import SwiftUI
import UIKit
import WidgetKit

@main
struct ShenavarWidgetsBundle: WidgetBundle {
  var body: some Widget {
    TodaySmallWidget()
    TodayMediumWidget()
    BalanceWidget()
    LockScreenWidget()
    LeaveActivityWidget()
  }
}

// MARK: The lines

/// What the app wrote. Text is shown as it is; numbers only place the ring and the countdown.
struct Lines {
  var signedIn = false
  var updated = Date.distantPast
  var headline = ""
  var leaveAt = ""
  var leaveDate: Date?
  var entryLine = ""
  var leaveLine = ""
  var worked = "—"
  var of = ""
  var progress = 0
  var progressLabel = ""
  var overtime = false
  var balance = "—"
  var balanceLine = ""
  var balanceTone = "even"
  var periodLabel = "تراز دوره"
  var catchUp = ""
  var problemsText = ""
  /// «یادداشت خروج» only where the app can note it (no system punch yet, an arrival noted).
  var canNoteOut = false
  /// This week, Saturday first: one status code a day (`ok`, `deficit`, `core`, `leave`, `holiday`,
  /// `remote`, `missing`, `today`, `future`, `off`), today's index, and what VoiceOver says for it.
  var week: [String] = []
  var weekToday = -1
  var weekLabel = ""
  /// This install's token (`LaunchToken` in AppDelegate.swift): the app takes a link's action only with it.
  var token = ""
  /// Whether the signing gave this extension an app group: without one it can never see the app's lines.
  var shared = true

  /// The link that opens the app on `action` (`today`, `balance`, `note_out`).
  func url(_ action: String) -> URL { URL(string: "shenavar://\(action)?t=\(token)")! }

  static func read() -> Lines {
    let d = AppGroup.defaults
    var l = Lines()
    l.shared = d != nil
    l.token = d?.string(forKey: "launch_token") ?? ""
    guard let v = d?.dictionary(forKey: "widget") else { return l }
    func s(_ k: String) -> String { v[k] as? String ?? "" }
    func n(_ k: String) -> Double { (v[k] as? NSNumber)?.doubleValue ?? 0 }
    l.signedIn = v["signed_in"] as? Bool ?? false
    l.updated = Date(timeIntervalSince1970: n("updated") / 1000)
    l.headline = s("headline")
    l.leaveAt = s("leave_at")
    let epoch = n("leave_epoch")
    l.leaveDate = epoch > 0 ? Date(timeIntervalSince1970: epoch / 1000) : nil
    l.entryLine = s("entry_line")
    l.leaveLine = s("leave_line")
    l.worked = s("worked")
    l.of = s("of")
    l.progress = Int(n("progress"))
    l.progressLabel = s("progress_label")
    l.overtime = v["overtime"] as? Bool ?? false
    l.balance = s("balance")
    l.balanceLine = s("balance_line")
    l.balanceTone = s("balance_tone")
    l.periodLabel = s("period_label")
    l.catchUp = s("catch_up")
    l.problemsText = s("problems_text")
    l.canNoteOut = v["can_note_out"] as? Bool ?? false
    l.week = s("week").split(separator: ",").map(String.init)
    l.weekToday = Int(n("week_today"))
    l.weekLabel = s("week_label")
    return l
  }

  /// Written today: from yesterday it would show a finished day as today.
  func fresh(at date: Date) -> Bool { Calendar.current.isDate(updated, inSameDayAs: date) }

  /// The artboard's figures, for the widget gallery.
  static let sample: Lines = {
    var l = Lines()
    l.signedIn = true
    l.updated = Date()
    l.headline = "ساعت ۱۷:۲۰ می‌توانی بروی"
    l.leaveAt = "۱۷:۲۰"
    l.leaveDate = Date().addingTimeInterval(3 * 3600 + 8 * 60)
    l.entryLine = "ورود ۸:۲۰"
    l.leaveLine = "ساعت رفتن ۱۷:۲۰"
    l.worked = "۵:۵۲"
    l.of = "از ۹:۰۰"
    l.progress = 65
    l.progressLabel = "۶۵ درصد از روز"
    l.balance = "−۴:۳۰"
    l.balanceLine = "تراز دوره −۴:۳۰"
    l.balanceTone = "deficit"
    l.periodLabel = "تراز مهر"
    l.catchUp = "روزی ۳۰ دقیقه بیشتر"
    l.problemsText = "۴ روز مشکل‌دار"
    l.week = ["ok", "deficit", "leave", "today", "remote", "off", "off"]
    l.weekToday = 3
    l.weekLabel = "این هفته: ۱ روز کامل، ۱ روز کسری، ۱ روز مرخصی"
    return l
  }()
}

/// The app group the app and its widgets share. Signed as built it is `group.ir.shenavar.shenavar`; a
/// sideloading tool may register it under a name of its own (with the team's id added) that only the
/// provisioning profile it signed with knows (report 1405/09/21: under Sideloadly the widgets said
/// «وارد شناور شو» while signed in, since each target wrote and read a group it hadn't been granted).
/// Both targets pick the same way: the built name if the phone grants it, else the first group
/// granted that starts with it, else the first one granted. Keep in step with ios/Runner/AppDelegate.swift.
enum AppGroup {
  static let built = "group.ir.shenavar.shenavar"

  static let id: String? = {
    let fm = FileManager.default
    func granted(_ g: String) -> Bool { fm.containerURL(forSecurityApplicationGroupIdentifier: g) != nil }
    if granted(built) { return built }
    var names = (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String]) ?? []
    names += profileGroups()
    let ok = names.filter(granted)
    return ok.first { $0.hasPrefix(built) } ?? ok.first
  }()

  /// The shared defaults; nil when the signing gave no group at all.
  static var defaults: UserDefaults? { id.flatMap { UserDefaults(suiteName: $0) } }

  /// The groups in the profile this bundle was signed with (`embedded.mobileprovision`, a signed
  /// plist; App Store and TestFlight installs have none, and the built name is granted there).
  private static func profileGroups() -> [String] {
    guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
      let data = try? Data(contentsOf: url),
      let start = data.range(of: Data("<?xml".utf8)),
      let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
      let plist = try? PropertyListSerialization.propertyList(
        from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
      let entitlements = plist["Entitlements"] as? [String: Any]
    else { return [] }
    return entitlements["com.apple.security.application-groups"] as? [String] ?? []
  }
}

struct Entry: TimelineEntry {
  let date: Date
  let lines: Lines
}

/// Now, and the leave time (the countdown ends there); a new timeline after midnight, when the
/// day's lines go stale until the app is opened.
struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: Date(), lines: .sample) }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(Entry(date: Date(), lines: context.isPreview ? .sample : Lines.read()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let now = Date()
    let l = Lines.read()
    var entries = [Entry(date: now, lines: l)]
    if let leave = l.leaveDate, leave > now { entries.append(Entry(date: leave, lines: l)) }
    let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
    completion(Timeline(entries: entries, policy: .after(midnight)))
  }
}

// MARK: The skin

/// The colors the app sent for its skin, in one mode (`widgetLook` in lib/theme/widget_scenes.dart).
struct Ink {
  let label, accent, track, button, onButton, deficit, overtime: Color
  /// Light ink on a dark scene: the week's status colors are the dark mode's.
  let light: Bool
  /// Inside the ring, over the scene, so the worked time reads whatever is behind it.
  let veil: Color

  init?(_ m: [String: Any]?) {
    func c(_ k: String) -> Color? {
      guard let n = (m?[k] as? NSNumber)?.int64Value else { return nil }
      let u = UInt32(truncatingIfNeeded: n)
      return Color(
        .sRGB, red: Double((u >> 16) & 0xFF) / 255, green: Double((u >> 8) & 0xFF) / 255,
        blue: Double(u & 0xFF) / 255, opacity: Double(u >> 24) / 255)
    }
    guard let label = c("label"), let accent = c("accent"), let track = c("track"), let button = c("button"),
      let onButton = c("on_button"), let deficit = c("deficit"), let overtime = c("overtime")
    else { return nil }
    self.label = label
    self.accent = accent
    self.track = track
    self.button = button
    self.onButton = onButton
    self.deficit = deficit
    self.overtime = overtime
    light = m?["light"] as? Bool ?? false
    veil = c("veil") ?? .clear
  }
}

/// The skin the app sent, if it isn't the default: its colors and its scenes in the app group.
struct Look {
  let light: Ink
  let dark: Ink
  let dir: URL

  static func read() -> Look? {
    guard let id = AppGroup.id, let d = AppGroup.defaults, let v = d.dictionary(forKey: "widget_look"),
      let light = Ink(v["light"] as? [String: Any]), let dark = Ink(v["dark"] as? [String: Any]),
      let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    else { return nil }
    return Look(light: light, dark: dark, dir: root.appendingPathComponent("scene", isDirectory: true))
  }

  func ink(dark: Bool) -> Ink { dark ? self.dark : light }

  func scene(wide: Bool, dark: Bool) -> UIImage? {
    UIImage(contentsOfFile: dir.appendingPathComponent("\(wide ? "wide" : "small")_\(dark ? "dark" : "light").png").path)
  }
}

private struct InkKey: EnvironmentKey {
  static let defaultValue: Ink? = nil
}

extension EnvironmentValues {
  /// The skin's colors, where the widget wears it; nil for the plain look.
  var widgetInk: Ink? {
    get { self[InkKey.self] }
    set { self[InkKey.self] = newValue }
  }
}

/// The scene, filling the widget from its bottom left (where the ground and the props are), as on Android.
struct SceneImage: View {
  let image: UIImage
  var body: some View {
    Color.clear.overlay(alignment: .bottomLeading) {
      Image(uiImage: image).resizable().scaledToFill()
    }
    .clipped()
    .environment(\.layoutDirection, .leftToRight)
  }
}

/// The skin on a widget: the ink everywhere (the text's foreground, so `.secondary` follows it), the
/// scene behind; the plain look when the app sent none.
struct Skinned: ViewModifier {
  /// Which scene: the medium widget's wide one or the small's square one.
  let wide: Bool
  @Environment(\.colorScheme) private var scheme

  func body(content: Content) -> some View {
    let look = Look.read()
    let dark = scheme == .dark
    if #available(iOSApplicationExtension 17.0, *) {
      content.modifier(Skinned17(look: look, wide: wide))
    } else {
      let ink = look?.ink(dark: dark)
      let image = look?.scene(wide: wide, dark: dark)
      content
        .modifier(Inked(ink: image == nil ? nil : ink))
        .padding()
        .background {
          if let image { SceneImage(image: image) } else { Color(.secondarySystemGroupedBackground) }
        }
    }
  }
}

/// iOS 17: only where the system shows the widget's background. In StandBy, on a tinted Home Screen
/// or in the accented look the system's own colors stay.
@available(iOSApplicationExtension 17.0, *)
struct Skinned17: ViewModifier {
  let look: Look?
  let wide: Bool
  @Environment(\.colorScheme) private var scheme
  @Environment(\.showsWidgetContainerBackground) private var shows
  @Environment(\.widgetRenderingMode) private var mode

  func body(content: Content) -> some View {
    let dark = scheme == .dark
    let image = look?.scene(wide: wide, dark: dark)
    let worn = shows && mode == .fullColor && image != nil
    content
      .modifier(Inked(ink: worn ? look?.ink(dark: dark) : nil))
      .containerBackground(for: .widget) {
        if worn, let image { SceneImage(image: image) } else { Color(.secondarySystemGroupedBackground) }
      }
  }
}

/// The ink on the content; light ink gets a faint shadow, for a bright flake behind a letter.
struct Inked: ViewModifier {
  let ink: Ink?
  func body(content: Content) -> some View {
    if let ink {
      content
        .foregroundStyle(ink.label)
        .environment(\.widgetInk, ink)
        .shadow(color: .black.opacity(ink.light ? 0.28 : 0), radius: 1, y: 0.5)
    } else {
      content
    }
  }
}

// MARK: Pieces

extension Font {
  /// Vazirmatn when the extension carries it (README.md), the system's font otherwise.
  static func vazir(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    let name = weight == .bold ? "Vazirmatn-Bold" : "Vazirmatn-Regular"
    return .custom(name, size: size).weight(weight)
  }
}

/// The day's ring: the worked share of the required day in blue; a full day with overtime, green.
struct Ring: View {
  let progress: Int
  let overtime: Bool
  var width: CGFloat = 9
  @Environment(\.widgetInk) private var ink
  var body: some View {
    ZStack {
      if let ink { Circle().fill(ink.veil).padding(width / 2) }
      Circle().stroke(ink?.track ?? Color.secondary.opacity(0.18), lineWidth: width)
      Circle()
        .trim(from: 0, to: CGFloat(min(max(progress, 0), 100)) / 100)
        .stroke(
          overtime ? (ink?.overtime ?? Color.green) : (ink?.accent ?? Color.blue),
          style: StrokeStyle(lineWidth: width, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }
  }
}

/// The time left to the leave time, counting down by itself.
struct Left: View {
  let until: Date
  var body: some View {
    Text(timerInterval: Date()...max(until, Date()), countsDown: true)
      .monospacedDigit()
  }
}

extension View {
  /// RTL Persian with Persian digits in the timers, on the artboards' cell color (white, #1C1C1E), or
  /// in the skin ([scene]: the small widgets' square scene or the medium's wide one; the Lock Screen
  /// has none).
  func shenavar(scene: Bool? = nil) -> some View {
    let v = self
      .environment(\.layoutDirection, .rightToLeft)
      .environment(\.locale, Locale(identifier: "fa_IR"))
    if let wide = scene { return AnyView(v.modifier(Skinned(wide: wide))) }
    if #available(iOSApplicationExtension 17.0, *) {
      return AnyView(v.containerBackground(Color(.secondarySystemGroupedBackground), for: .widget))
    }
    return AnyView(v.padding().background(Color(.secondarySystemGroupedBackground)))
  }
}

/// Signed out, lines from another day, or no app group to read them from (then saying "sign in"
/// would be wrong: the app is signed in, its lines just can't reach here).
struct Waiting: View {
  let signedIn: Bool
  var shared = true
  @Environment(\.widgetInk) private var ink
  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: shared ? "clock" : "exclamationmark.triangle")
        .font(.title2)
        .foregroundStyle(shared ? (ink?.accent ?? Color.blue) : (ink?.deficit ?? Color.orange))
      Text(
        !shared
          ? "\u{200F}ویجت به داده‌های شناور دسترسی ندارد"
          : signedIn ? "\u{200F}شناور را باز کن تا امروز را ببینی" : "وارد شناور شو"
      )
      .font(.vazir(13, .bold))
      .multilineTextAlignment(.center)
    }
  }
}

// MARK: Small «امروز»

struct TodaySmallWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "today-small", provider: Provider()) { e in
      TodaySmallView(e: e).shenavar(scene: false).widgetURL(e.lines.url("today"))
    }
    .configurationDisplayName("امروز")
    .description("کارکرد امروز و ساعت رفتن")
    .supportedFamilies([.systemSmall])
  }
}

struct TodaySmallView: View {
  let e: Entry
  var body: some View {
    let l = e.lines
    if !l.signedIn || !l.fresh(at: e.date) {
      Waiting(signedIn: l.signedIn, shared: l.shared)
    } else {
      VStack(spacing: 6) {
        ZStack {
          Ring(progress: l.progress, overtime: l.overtime)
          VStack(spacing: 0) {
            Text(l.worked).font(.vazir(20, .bold))
            Text(l.of).font(.vazir(11)).foregroundStyle(.secondary)
          }
        }
        .frame(width: 92, height: 92)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(l.progressLabel)
        Text(l.leaveLine).font(.vazir(13, .bold)).lineLimit(1).minimumScaleFactor(0.8)
      }
    }
  }
}

// MARK: Medium «امروز»

struct TodayMediumWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "today-medium", provider: Provider()) { e in
      TodayMediumView(e: e).shenavar(scene: true).widgetURL(e.lines.url("today"))
    }
    .configurationDisplayName("امروز، با یادداشت خروج")
    .description("ساعت رفتن، زمان مانده و تراز دوره")
    .supportedFamilies([.systemMedium])
  }
}

struct TodayMediumView: View {
  let e: Entry
  @Environment(\.widgetInk) private var ink
  var body: some View {
    let l = e.lines
    if !l.signedIn || !l.fresh(at: e.date) {
      Waiting(signedIn: l.signedIn, shared: l.shared)
    } else {
      HStack(spacing: 14) {
        VStack(alignment: .leading, spacing: 3) {
          Text(l.headline).font(.vazir(17, .bold)).lineLimit(2)
          HStack(spacing: 0) {
            Text(l.entryLine)
            if let leave = l.leaveDate, leave > e.date {
              Text(" · ")
              Left(until: leave)
              Text(" مانده")
            }
          }
          .font(.vazir(13))
          .foregroundStyle(.secondary)
          Text(l.balanceLine).font(.vazir(13, .bold)).padding(.top, 2)
          if l.week.count == 7 {
            Week(codes: l.week, today: l.weekToday, label: l.weekLabel).padding(.top, 4)
          }
        }
        Spacer(minLength: 0)
        VStack(spacing: 8) {
          ZStack {
            Ring(progress: l.progress, overtime: l.overtime, width: 7)
            Text(l.worked).font(.vazir(14, .bold))
          }
          .frame(width: 62, height: 62)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(l.progressLabel)
          if l.canNoteOut {
            Link(destination: l.url("note_out")) {
              Text("یادداشت خروج")
                .font(.vazir(13, .bold))
                .foregroundStyle(ink?.onButton ?? .white)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(Capsule().fill(ink?.button ?? Color.blue))
            }
          }
        }
      }
    }
  }
}

/// This week as seven icons, Saturday first (on the right, in a right-to-left widget): the day's
/// status as a filled symbol in its color, a dashed ring for a missing punch, a dot for a day to
/// come, a faint one for the weekend; today ringed in the accent. No day names.
struct Week: View {
  let codes: [String]
  let today: Int
  let label: String
  /// Smaller in the small widget, where seven 16 pt icons don't fit.
  var size: CGFloat = 16
  @Environment(\.widgetInk) private var ink
  @Environment(\.colorScheme) private var scheme
  var body: some View {
    HStack(spacing: size * 0.42) {
      ForEach(Array(codes.enumerated()), id: \.offset) { i, code in
        icon(code)
          .frame(width: size, height: size)
          .overlay {
            if i == today && code != "today" {
              Circle().stroke(ink?.accent ?? Color.accentColor, lineWidth: 1.5).frame(width: size + 5, height: size + 5)
            }
          }
      }
    }
    .environment(\.layoutDirection, .rightToLeft)
    // The status colors are the app's, never the skin's: light ink (a dark scene) takes their dark mode's.
    .environment(\.colorScheme, ink.map { $0.light ? ColorScheme.dark : ColorScheme.light } ?? scheme)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
  }

  @ViewBuilder func icon(_ code: String) -> some View {
    switch code {
    case "ok": Image(systemName: "checkmark.circle.fill").resizable().foregroundStyle(.white, .green)
    case "deficit": Image(systemName: "arrow.down.circle.fill").resizable().foregroundStyle(.white, .orange)
    case "core": Image(systemName: "exclamationmark.circle.fill").resizable().foregroundStyle(.white, .red)
    case "leave": Image(systemName: "moon.circle.fill").resizable().foregroundStyle(.black.opacity(0.8), .yellow)
    case "holiday": Image(systemName: "star.circle.fill").resizable().foregroundStyle(.white, .purple)
    case "remote": Image(systemName: "house.circle.fill").resizable().foregroundStyle(.white, .teal)
    case "missing": Image(systemName: "circle.dashed").resizable().foregroundStyle(.gray)
    case "today":
      Circle().stroke(ink?.accent ?? Color.accentColor, lineWidth: 2)
        .overlay(Circle().fill(ink?.accent ?? Color.accentColor).frame(width: 5, height: 5))
    case "off": Circle().fill(Color.secondary.opacity(0.25)).frame(width: 5, height: 5)
    default: Circle().fill(Color.gray.opacity(0.6)).frame(width: 5, height: 5)
    }
  }
}

// MARK: Small «تراز»

struct BalanceWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "balance", provider: Provider()) { e in
      BalanceView(e: e).shenavar(scene: false).widgetURL(e.lines.url("balance"))
    }
    .configurationDisplayName("تراز دوره")
    .description("تراز دوره و روزهای مشکل‌دار")
    .supportedFamilies([.systemSmall])
  }
}

struct BalanceView: View {
  let e: Entry
  @Environment(\.widgetInk) private var ink
  var body: some View {
    let l = e.lines
    if !l.signedIn {
      Waiting(signedIn: false, shared: l.shared)
    } else {
      VStack(alignment: .leading, spacing: 4) {
        Text(l.periodLabel).font(.vazir(13)).foregroundStyle(.secondary)
        Text(l.balance)
          .font(.vazir(30, .bold))
          .foregroundStyle(
            l.balanceTone == "deficit"
              ? (ink?.deficit ?? Color.orange)
              : (l.balanceTone == "overtime" ? (ink?.overtime ?? Color.green) : (ink?.label ?? Color.primary)))
          .environment(\.layoutDirection, .leftToRight)
        // A period's balance stays true after the day it was read; the catch-up is today's.
        Text(l.fresh(at: e.date) ? l.catchUp : "\u{200F}شناور را باز کن تا امروز را ببینی")
          .font(.vazir(12))
          .foregroundStyle(.secondary)
          .lineLimit(2)
        Text(l.problemsText).font(.vazir(12, .bold)).foregroundStyle(ink?.deficit ?? Color.orange).padding(.top, 2)
        if l.week.count == 7 && l.fresh(at: e.date) {
          Week(codes: l.week, today: l.weekToday, label: l.weekLabel, size: 12).padding(.top, 4)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

// MARK: Lock Screen

struct LockScreenWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "lock", provider: Provider()) { e in
      LockView(e: e).shenavar().widgetURL(e.lines.url("today"))
    }
    .configurationDisplayName("ساعت رفتن")
    .description("ساعت رفتن امروز روی صفحه قفل")
    .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
  }
}

struct LockView: View {
  @Environment(\.widgetFamily) var family
  let e: Entry
  var body: some View {
    let l = e.lines
    let ok = l.signedIn && l.fresh(at: e.date)
    switch family {
    case .accessoryCircular:
      Gauge(value: Double(ok ? l.progress : 0), in: 0...100) {
        Text("رفتن")
      } currentValueLabel: {
        Text(ok ? l.leaveAt : "—").font(.vazir(12, .bold))
      }
      .gaugeStyle(.accessoryCircularCapacity)
      .accessibilityLabel(ok ? "ساعت رفتن \(l.leaveAt)، \(l.progressLabel)" : "Shenavar")
    case .accessoryInline:
      Text(ok ? l.leaveLine : "Shenavar")
    default:
      VStack(alignment: .leading, spacing: 1) {
        Text(ok ? l.leaveLine : "Shenavar").font(.vazir(15, .bold))
        if ok, let leave = l.leaveDate, leave > e.date {
          HStack(spacing: 0) {
            Left(until: leave)
            Text(" مانده · \(l.balanceLine)")
          }
          .font(.vazir(12))
        } else {
          Text(ok ? l.balanceLine : "\u{200F}شناور را باز کن").font(.vazir(12))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
