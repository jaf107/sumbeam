import AuthenticationServices
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Opens as a computer, with the menu on the left. Smaller than the minimum, the pages would not fit.
    self.setContentSize(NSSize(width: 1280, height: 820))
    self.contentMinSize = NSSize(width: 400, height: 600)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    SignInWindow.register(with: flutterViewController.registrar(forPlugin: "SignInWindow"))

    super.awakeFromNib()
  }
}

/// Opens Google's sign-in page in Apple's own sign-in window, and gives back the address it ends on.
/// Sumbeam never sees what the person types there. The same as the iPhone's, in ios/Runner/AppDelegate.swift.
/// Used by lib/server/outside_page_phone.dart.
class SignInWindow: NSObject, FlutterPlugin, ASWebAuthenticationPresentationContextProviding {
  private var session: ASWebAuthenticationSession?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "app.sumbeam/sign-in", binaryMessenger: registrar.messenger)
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
    NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first ?? ASPresentationAnchor()
  }
}
