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
    SaveFile.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "SaveFile")!)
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

/// Saves a file where the person picks, with the Files sheet. Used by lib/settings/save_file_phone.dart.
/// The file waits in a folder of its own in tmp, and is deleted when the sheet closes, because it may be a recovery key.
class SaveFile: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
  private var folder: URL?
  private var result: FlutterResult?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "app.sumbeam/save-file", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(SaveFile(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "save", let asked = call.arguments as? [String: String],
      let name = asked["name"], let text = asked["text"]
    else { return result(FlutterMethodNotImplemented) }
    finish(saved: false)
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let file = folder.appendingPathComponent(name)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try text.write(to: file, atomically: true, encoding: .utf8)
    } catch {
      try? FileManager.default.removeItem(at: folder)
      return result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
    }
    self.folder = folder
    self.result = result
    let sheet = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
    sheet.delegate = self
    var top = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
      .first(where: \.isKeyWindow)?.rootViewController
    while let shown = top?.presentedViewController { top = shown }
    guard let top else { return finish(saved: false) }
    top.present(sheet, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    finish(saved: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(saved: false)
  }

  private func finish(saved: Bool) {
    if let folder { try? FileManager.default.removeItem(at: folder) }
    folder = nil
    result?(saved)
    result = nil
  }
}
