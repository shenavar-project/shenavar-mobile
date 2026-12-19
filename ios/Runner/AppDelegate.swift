import AVFoundation
import CoreMotion
import Flutter
import LocalAuthentication
import Security
import UIKit
import UserNotifications
import WidgetKit

#if canImport(ActivityKit)
  import ActivityKit
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // The leave-time reminders show as banners while the app is open too, and a tap opens Today.
    UNUserNotificationCenter.current().delegate = ShenavarPlatform.shared
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShenavarPlatform") {
      ShenavarPlatform.register(with: registrar)
    }
  }
}

/// What only iOS can give the core and the widgets, on the channel `shenavar/platform` (the same
/// methods as Android's `MainActivity`):
/// - `info`: the app's private folder and the device key (`DeviceKey`);
/// - `widget`: the lines the widgets show, into the app group (`WidgetLines`), and the Live Activity;
/// - `launch`: what a widget's or a notification's tap asked for (`today`, `balance`, `note_out`), once,
///   or `pair:<link>` for a `shenavar://pair` link (the camera read the desktop's QR code; the app
///   asks before using it, so it needs no token);
/// - `schedule`: the leave-time reminders, replacing the last ones;
/// - `notify_permission`: asks to notify; true if allowed;
/// - `share_report`: the problem report's zip in the share sheet, with its subject and body;
/// - `sideloaded`: this copy was installed by sideloading (Sideloadly, AltStore): it carries a
///   provisioning profile, which App Store and TestFlight copies don't; only those hear of a new version;
/// - `open_url`: this app's release page in the browser (no other address);
/// - from here to Dart, `shake`: the phone was shaken while the app was in front («گزارش مشکل»).
///
/// The Home Screen quick actions (`publishShortcuts`) are set by the app itself, so no other app can
/// define them; each opens the app with its launch action.
final class ShenavarPlatform: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate,
  UNUserNotificationCenterDelegate
{
  static let shared = ShenavarPlatform()
  private var channel: FlutterMethodChannel?
  private var pending: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let ch = FlutterMethodChannel(name: "shenavar/platform", binaryMessenger: registrar.messenger())
    shared.channel = ch
    registrar.addMethodCallDelegate(shared, channel: ch)
    registrar.addSceneDelegate(shared)
    Self.publishShortcuts()
    shared.startShake()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "info":
      result(["dir": Self.appDir(), "key": DeviceKey.get(), "device": UIDevice.current.name])
    // The app group the widgets read, for the problem report ("" when the signing gave none).
    case "widget_group":
      result(AppGroup.id ?? "")
    case "widget":
      let v = (call.arguments as? [String: Any]) ?? [:]
      WidgetLines.save(v)
      LiveDay.update(v)
      result(nil)
    case "widget_scene":
      // The skin's scenes and colors for the widgets (`Store.publishWidgetScene`).
      let v = (call.arguments as? [String: Any]) ?? [:]
      DispatchQueue.global(qos: .utility).async {
        let ok = WidgetLines.saveScene(v)
        DispatchQueue.main.async { result(ok) }
      }
    case "launch":
      result(pending)
      pending = nil
    case "schedule":
      Self.schedule((call.arguments as? [[String: Any]]) ?? [])
      result(nil)
    case "play_sound":
      Self.play((call.arguments as? [String: Any])?["id"] as? String ?? "")
      result(nil)
    case "share_report":
      result(Self.shareReport((call.arguments as? [String: Any]) ?? [:]))
    // «آیکون برنامه»: the skin's icon (an alternate `AppIcon-<skin>` set, `make icons`). iOS confirms each
    // change with its own message; the app asks once, when «ظاهر» closes or the switch is flipped.
    case "icons_supported":
      result(UIApplication.shared.supportsAlternateIcons)
    case "icon":
      result(UIApplication.shared.alternateIconName.map { String($0.dropFirst("AppIcon-".count)) } ?? "default")
    case "set_icon":
      let id = (call.arguments as? [String: Any])?["id"] as? String ?? "default"
      let name: String? = id == "default" ? nil : "AppIcon-\(id)"
      guard UIApplication.shared.supportsAlternateIcons, UIApplication.shared.alternateIconName != name else {
        result(true)
        return
      }
      UIApplication.shared.setAlternateIconName(name) { error in
        DispatchQueue.main.async { result(error == nil) }
      }
    // «قفل برنامه»: the phone's own lock (Face ID, Touch ID or the passcode).
    case "can_lock":
      result(LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil))
    case "unlock":
      LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "باز کردن شناور") { ok, _ in
        DispatchQueue.main.async { result(ok) }
      }
    case "notify_permission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
        DispatchQueue.main.async { result(ok) }
      }
    // The update notice: a sideloaded copy hears of a new version and opens its release page.
    case "sideloaded":
      result(Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision") != nil)
    case "open_url":
      let link = (call.arguments as? [String: Any])?["url"] as? String ?? ""
      guard link.hasPrefix("https://github.com/shenavar-project/shenavar-mobile/"), let url = URL(string: link)
      else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { ok in
        DispatchQueue.main.async { result(ok) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Library/Application Support, which updates and backups keep (the core's data and its
  /// encrypted password file; the password itself never leaves the core).
  private static func appDir() -> String {
    let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url.path
  }

  // MARK: Widget and notification taps

  /// `shenavar://today`, `shenavar://balance`, `shenavar://note_out` (the widgets' links). Any app or
  /// page can open the scheme, so an action is taken only with this install's token (`LaunchToken`);
  /// without it the app just opens.
  private func open(_ url: URL?) -> Bool {
    guard let action = LaunchToken.action(from: url) else { return false }
    deliver(action)
    return true
  }

  private func deliver(_ action: String) {
    pending = action
    channel?.invokeMethod("launch", arguments: action)
  }

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    // A cold start from a quick action or a widget: the store asks for it with `launch` once ready.
    if let type = connectionOptions?.shortcutItem?.type, Self.quickActions.contains(type) {
      pending = type
      return true
    }
    guard let action = LaunchToken.action(from: connectionOptions?.urlContexts.first?.url) else { return false }
    pending = action
    return true
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    open(URLContexts.first?.url)
  }

  func windowScene(
    _ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) -> Bool {
    let ok = Self.quickActions.contains(shortcutItem.type)
    if ok { deliver(shortcutItem.type) }
    completionHandler(ok)
    return ok
  }

  func sceneDidBecomeActive(_ scene: UIScene) { startShake() }
  func sceneWillResignActive(_ scene: UIScene) { motion.stopAccelerometerUpdates() }

  // MARK: Quick actions

  static let quickActions: Set<String> = ["note_in", "note_out", "calendar", "balance"]

  /// The icon's long-press menu: note the arrival or the departure now, the calendar, the balance.
  private static func publishShortcuts() {
    func item(_ type: String, _ title: String, _ symbol: String) -> UIApplicationShortcutItem {
      UIApplicationShortcutItem(
        type: type, localizedTitle: title, localizedSubtitle: nil,
        icon: UIApplicationShortcutIcon(systemImageName: symbol), userInfo: nil)
    }
    UIApplication.shared.shortcutItems = [
      item("note_in", "یادداشت ورود", "figure.walk.arrival"),
      item("note_out", "یادداشت خروج", "figure.walk.departure"),
      item("calendar", "تقویم", "calendar"),
      item("balance", "تراز", "chart.bar.fill"),
    ]
  }

  // MARK: Shake

  private let motion = CMMotionManager()
  private var lastPeak: TimeInterval = 0
  private var lastShake: TimeInterval = 0
  private var above = false

  /// A shake, from iOS's own gesture (`UIWindow.motionEnded` below) or the accelerometer: «گزارش
  /// مشکل» once, then quiet for 2 s, so the two never open it twice.
  func shaken() {
    let now = Date().timeIntervalSince1970
    guard now - lastShake > 2 else { return }
    lastShake = now
    lastPeak = 0
    channel?.invokeMethod("shake", arguments: nil)
  }

  /// The fallback to iOS's gesture: two jolts over 2.5 g within 0.8 s. Raw acceleration needs no
  /// permission; iOS stops the updates while the app is in the background.
  private func startShake() {
    guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
    motion.accelerometerUpdateInterval = 1.0 / 50
    motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
      guard let self, let a = data?.acceleration else { return }
      // A peak counts when it rises over 2.5 g after dropping under 1.8 g: one long push is one peak,
      // a shake (back and forth) is two.
      let g = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
      if g < 1.8 { self.above = false }
      guard g > 2.5, !self.above else { return }
      self.above = true
      let now = Date().timeIntervalSince1970
      let twice = now - self.lastPeak < 0.8
      self.lastPeak = now
      if twice { self.shaken() }
    }
  }

  // MARK: Problem report

  /// The report's zip through the share sheet (mail, Telegram, …); the subject goes to mail apps.
  private static func shareReport(_ a: [String: Any]) -> Bool {
    guard let path = a["path"] as? String, FileManager.default.fileExists(atPath: path),
      let window = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene }).flatMap({ $0.windows }).first(where: { $0.isKeyWindow }),
      var top = window.rootViewController
    else { return false }
    while let shown = top.presentedViewController { top = shown }
    let items: [Any] = [(a["body"] as? String) ?? "", URL(fileURLWithPath: path)]
    let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
    sheet.setValue((a["subject"] as? String) ?? "", forKey: "subject")
    if let pop = sheet.popoverPresentationController {
      pop.sourceView = top.view
      pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
      pop.permittedArrowDirections = []
    }
    top.present(sheet, animated: true)
    return true
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    deliver("today")
    completionHandler()
  }

  // MARK: Sounds

  /// The built-in sounds («صدای اعلان»), from the app's assets (`assets/sounds`, the desktop's
  /// `sound` crate).
  static let sounds: Set<String> = ["punch", "coin", "alert", "secret", "powerup", "lotus"]
  private static var player: AVAudioPlayer?

  private static func asset(_ id: String) -> URL? {
    guard sounds.contains(id) else { return nil }
    let key = FlutterDartProject.lookupKey(forAsset: "assets/sounds/\(id).wav")
    return Bundle.main.path(forResource: key, ofType: nil).map { URL(fileURLWithPath: $0) }
  }

  /// A notification sound has to be in the bundle or in Library/Sounds: copied there once.
  private static func notificationSound(_ id: String) -> UNNotificationSound? {
    if id == "silent" { return nil }
    let pick = sounds.contains(id) ? id : "punch"
    guard let src = asset(pick) else { return .default }
    let lib = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Sounds", isDirectory: true)
    let name = "shenavar-\(pick).wav"
    let dst = lib.appendingPathComponent(name)
    if !FileManager.default.fileExists(atPath: dst.path) {
      try? FileManager.default.createDirectory(at: lib, withIntermediateDirectories: true)
      try? FileManager.default.copyItem(at: src, to: dst)
    }
    return UNNotificationSound(named: UNNotificationSoundName(name))
  }

  /// A sound once (picking one in «اعلان‌ها»), mixed with other audio, quiet in silent mode.
  private static func play(_ id: String) {
    guard let url = asset(id) else { return }
    try? AVAudioSession.sharedInstance().setCategory(.ambient)
    player = try? AVAudioPlayer(contentsOf: url)
    player?.play()
  }

  // MARK: Reminders

  /// At the leave time and the heads-up before it (`Store.scheduleReminders`); they only tell.
  private static func schedule(_ items: [[String: Any]]) {
    let c = UNUserNotificationCenter.current()
    c.removePendingNotificationRequests(withIdentifiers: ["leave-1", "leave-2"])
    let now = Date().timeIntervalSince1970
    for it in items {
      guard let id = (it["id"] as? NSNumber)?.intValue, let at = (it["at"] as? NSNumber)?.doubleValue
      else { continue }
      let wait = at / 1000 - now
      if wait < 1 { continue }
      let content = UNMutableNotificationContent()
      content.title = it["title"] as? String ?? ""
      content.body = it["body"] as? String ?? ""
      content.sound = Self.notificationSound(it["sound"] as? String ?? "punch")
      content.threadIdentifier = "leave"
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
      c.add(UNNotificationRequest(identifier: "leave-\(id)", content: content, trigger: trigger))
    }
  }
}

/// iOS's own shake, the one "shake to undo" uses (report 1405/09/21: shaking the iPhone didn't open
/// «گزارش مشکل»; the accelerometer's 2.5 g asks for a harder shake than an iPhone user gives). The
/// event climbs the responder chain to the window whatever has the focus, as React Native's developer
/// menu catches it.
extension UIWindow {
  open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
    if motion == .motionShake { ShenavarPlatform.shared.shaken() }
    super.motionEnded(motion, with: event)
  }
}

/// The passphrase of the core's encrypted password file: 32 random bytes in the Keychain, this
/// device only, readable after the first unlock. A copy of the app's files elsewhere can't open the
/// password file; if the item is gone (a new phone), a new one is made and the user signs in again.
enum DeviceKey {
  private static let base: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "ir.shenavar.shenavar.device",
    kSecAttrAccount as String: "device",
  ]

  static func get() -> String {
    var query = base
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    if SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
      let data = out as? Data, let key = String(data: data, encoding: .utf8), key.count == 64
    {
      return key
    }
    var bytes = [UInt8](repeating: 0, count: 32)
    _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
    let key = bytes.map { String(format: "%02x", $0) }.joined()
    SecItemDelete(base as CFDictionary)
    var add = base
    add[kSecValueData as String] = Data(key.utf8)
    add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(add as CFDictionary, nil)
    return key
  }
}

/// The app group the app and its widgets share. Signed as built it is `group.ir.shenavar.shenavar`; a
/// sideloading tool may register it under a name of its own (with the team's id added) that only the
/// provisioning profile it signed with knows (report 1405/09/21: under Sideloadly the widgets said
/// «وارد شناور شو» while signed in, since each target wrote and read a group it hadn't been granted).
/// Both targets pick the same way: the built name if the phone grants it, else the first group
/// granted that starts with it, else the first one granted. Keep in step with ios/ShenavarWidgets/ShenavarWidgets.swift.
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

/// The widgets' lines, in the app group both targets share (`AppGroup`). Without one (a signing that
/// gave none) they go to the app's own defaults, the widgets see nothing and say so.
enum WidgetLines {
  static func save(_ v: [String: Any]) {
    let d = AppGroup.defaults ?? .standard
    _ = LaunchToken.value
    d.set(v.filter { !($0.value is NSNull) }, forKey: "widget")
    WidgetCenter.shared.reloadAllTimelines()
  }

  /// The skin the widgets wear: its four scenes in the group's `scene/` folder and its colors in
  /// `widget_look`; for the default skin, neither (the plain look). False when there is no group
  /// to write to (the widgets couldn't read it).
  static func saveScene(_ v: [String: Any]) -> Bool {
    guard let id = AppGroup.id, let d = AppGroup.defaults,
      let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    else { return false }
    let dir = root.appendingPathComponent("scene", isDirectory: true)
    let skin = v["skin"] as? String ?? "default"
    if skin == "default" {
      try? FileManager.default.removeItem(at: dir)
      d.removeObject(forKey: "widget_look")
    } else {
      do {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for k in ["small_light", "small_dark", "wide_light", "wide_dark"] {
          guard let data = (v[k] as? FlutterStandardTypedData)?.data else { return false }
          try data.write(to: dir.appendingPathComponent("\(k).png"), options: .atomic)
        }
      } catch {
        return false
      }
      // Colors come as numbers (an ARGB past 2³¹ as a 64-bit one): kept as they are.
      d.set(["skin": skin, "light": v["light"] ?? [:], "dark": v["dark"] ?? [:]], forKey: "widget_look")
    }
    WidgetCenter.shared.reloadAllTimelines()
    return true
  }
}

/// A random token per install, in the app group: the widgets put it in their links
/// (`shenavar://note_out?t=…`), and an action comes only with it.
enum LaunchToken {
  static var value: String {
    let d = AppGroup.defaults ?? .standard
    if let t = d.string(forKey: "launch_token"), t.count == 32 { return t }
    var bytes = [UInt8](repeating: 0, count: 16)
    _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
    let t = bytes.map { String(format: "%02x", $0) }.joined()
    d.set(t, forKey: "launch_token")
    return t
  }

  static func action(from url: URL?) -> String? {
    guard let url, url.scheme == "shenavar", let action = url.host, !action.isEmpty else { return nil }
    // The desktop's QR code read by the camera: the app asks before signing in with it.
    if action == "pair" { return "pair:" + url.absoluteString }
    let t = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "t" }?.value
    return t == value ? action : nil
  }
}

#if canImport(ActivityKit)
  /// The Live Activity of artboard 10: today's leave time on the Lock Screen and in the Dynamic
  /// Island. Keep in step with `ios/ShenavarWidgets/ShenavarActivity.swift` (the same type, field for
  /// field: the system matches the two by name).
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
#endif

/// Starts, updates or ends the Live Activity from the lines the app just wrote. It runs only while
/// today has a leave time; the user turns Live Activities off in the system's Settings, not here.
enum LiveDay {
  static func update(_ v: [String: Any]) {
    #if canImport(ActivityKit)
      if #available(iOS 16.2, *) { apply(v) }
    #endif
  }

  #if canImport(ActivityKit)
    @available(iOS 16.2, *)
    private static func apply(_ v: [String: Any]) {
      let epoch = ((v["leave_epoch"] as? NSNumber)?.doubleValue ?? 0) / 1000
      let signedIn = (v["signed_in"] as? Bool) ?? false
      let running = Activity<ShenavarActivityAttributes>.activities
      guard signedIn, epoch > 0 else {
        for a in running { Task { await a.end(nil, dismissalPolicy: .immediate) } }
        return
      }
      let state = ShenavarActivityAttributes.ContentState(
        leaveEpoch: epoch,
        leaveAt: v["leave_at"] as? String ?? "",
        headline: v["headline"] as? String ?? "",
        entryLine: v["entry_line"] as? String ?? "",
        worked: v["worked"] as? String ?? "",
        of: v["of"] as? String ?? "",
        progress: (v["progress"] as? NSNumber)?.intValue ?? 0,
        progressLabel: v["progress_label"] as? String ?? "",
        overtime: (v["overtime"] as? Bool) ?? false,
        canNoteOut: (v["can_note_out"] as? Bool) ?? false
      )
      // Stale at midnight: tomorrow it would show a finished day as today.
      let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
      let content = ActivityContent(state: state, staleDate: midnight)
      if let a = running.first {
        Task { await a.update(content) }
      } else if ActivityAuthorizationInfo().areActivitiesEnabled {
        _ = try? Activity.request(attributes: ShenavarActivityAttributes(), content: content, pushType: nil)
      }
    }
  #endif
}
