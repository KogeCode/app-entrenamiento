import Flutter
import UIKit
import HealthKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "entrenamiento/steps", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler(StepReader().handle)
  }
}

private final class StepReader {
  private lazy var store = HKHealthStore()
  private let account = "stepSync.account"

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    let defaults = UserDefaults.standard
    let uid = args?["uid"] as? String
    switch call.method {
    case "enabled":
      result(defaults.string(forKey: account) == uid)
      return
    case "setEnabled":
      if args?["enabled"] as? Bool == true {
        defaults.set(uid, forKey: account)
      } else if defaults.string(forKey: account) == uid {
        defaults.removeObject(forKey: account)
      }
      result(nil)
      return
    default: break
    }
    guard HKHealthStore.isHealthDataAvailable(),
          let steps = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
      result(FlutterError(code: "unavailable", message: nil, details: nil))
      return
    }
    switch call.method {
    case "authorize":
      // El éxito solo confirma que se mostró la solicitud. Salud no revela
      // si la persona denegó el permiso de lectura.
      store.requestAuthorization(toShare: [], read: [steps]) { success, _ in
        DispatchQueue.main.async { result(success) }
      }
    case "read":
      guard let start = args?["start"] as? NSNumber, let end = args?["end"] as? NSNumber else {
        result(FlutterError(code: "interval", message: nil, details: nil))
        return
      }
      let interval = HKQuery.predicateForSamples(
        withStart: Date(timeIntervalSince1970: start.doubleValue / 1000),
        end: Date(timeIntervalSince1970: end.doubleValue / 1000), options: .strictStartDate)
      let query = HKStatisticsQuery(quantityType: steps, quantitySamplePredicate: interval,
                                    options: .cumulativeSum) { _, stats, error in
        DispatchQueue.main.async {
          if let error = error as? HKError, error.code == .errorNoData {
            result(nil)
          } else if error != nil {
            result(FlutterError(code: "read", message: nil, details: nil))
          } else {
            result(stats?.sumQuantity().map { Int($0.doubleValue(for: .count()).rounded()) })
          }
        }
      }
      store.execute(query)
    default: result(FlutterMethodNotImplemented)
    }
  }
}
