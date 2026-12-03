import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var imageExportBridge: ImageExportBridge?
  fileprivate private(set) var importBridge: ImportBridge?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    FlutterMethodChannel(name: "dev.shiori.reader/app", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        if call.method == "availableStorage" {
          guard let path = call.arguments as? String else { result(nil); return }
          DispatchQueue.global(qos: .utility).async {
            let values = try? URL(fileURLWithPath: path)
              .resourceValues(forKeys: [.volumeAvailableCapacityKey])
            let bytes = values?.volumeAvailableCapacity
            DispatchQueue.main.async { result(bytes) }
          }
        } else if call.method == "info" {
          result([
            "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            "build": Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0
          ])
        } else if call.method == "openRelease" {
          guard let value = call.arguments as? String,
            let url = URL(string: value),
            let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
            parts.scheme == "https", parts.host == "github.com",
            parts.user == nil, parts.password == nil, parts.port == nil,
            parts.query == nil, parts.fragment == nil,
            (parts.path == "/Memory1031/shiori-reader" ||
              parts.path.hasPrefix("/Memory1031/shiori-reader/releases/"))
          else {
            result(false)
            return
          }
          UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    imageExportBridge = ImageExportBridge(messenger: messenger)
    importBridge = ImportBridge(messenger: messenger)
  }

  fileprivate func attachHost(_ host: UIViewController?) {
    imageExportBridge?.host = host
    importBridge?.host = host
  }
}

final class SceneDelegate: FlutterSceneDelegate {
  private var app: AppDelegate? { UIApplication.shared.delegate as? AppDelegate }

  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: options)
    app?.attachHost(window?.rootViewController)
    receiveFiles(options.urlContexts)
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: contexts)
    receiveFiles(contexts)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    app?.importBridge?.resumed()
  }

  private func receiveFiles(_ contexts: Set<UIOpenURLContext>) {
    let urls = contexts.map(\.url).filter(\.isFileURL)
    if !urls.isEmpty { app?.importBridge?.receive(urls) }
  }
}
