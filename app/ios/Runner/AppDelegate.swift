import AuthenticationServices
import Flutter
import UIKit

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
    SignInWindow.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "SignInWindow")!)
  }
}

/// Opens Google's sign-in page in Apple's own sign-in window, and gives back the address it ends on.
/// Sumbeam never sees what the person types there. Used by lib/server/outside_page_phone.dart.
class SignInWindow: NSObject, FlutterPlugin, ASWebAuthenticationPresentationContextProviding {
  private var session: ASWebAuthenticationSession?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "app.sumbeam/sign-in", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(SignInWindow(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "open", let asked = call.arguments as? [String: String],
      let address = URL(string: asked["address"] ?? ""), let scheme = asked["scheme"]
    else { return result(FlutterMethodNotImplemented) }
    session?.cancel()
    session = ASWebAuthenticationSession(url: address, callbackURLScheme: scheme) { [weak self] back, problem in
      self?.session = nil
      if let back { return result(back.absoluteString) }
      // Closing the window is no problem: Sumbeam just stays where it was.
      if (problem as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return result(nil) }
      result(FlutterError(code: "failed", message: problem?.localizedDescription, details: nil))
    }
    session?.presentationContextProvider = self
    session?.start()
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
      .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
  }
}
