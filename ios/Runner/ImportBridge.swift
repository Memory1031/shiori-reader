import Flutter
import UIKit
import UniformTypeIdentifiers

final class ImportBridge: NSObject, FlutterStreamHandler, UIDocumentPickerDelegate {
  weak var host: UIViewController?
  private let worker = DispatchQueue(label: "dev.shiori.reader.import", qos: .userInitiated)
  private var sink: FlutterEventSink?
  private var pickerResult: FlutterResult?
  private var pickerRequest: UUID?
  private weak var activePicker: UIDocumentPickerViewController?
  private var cancellation = ImportCancellation()
  private var copying = false
  private var deferredError: String?
  private var deferredCompletion: [String: Any]?
  private let inboxes = AppImportInboxes()
  init(messenger: FlutterBinaryMessenger) {
    super.init()
    FlutterMethodChannel(name: "dev.shiori.reader/import", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        self?.handle(call, result)
      }
    FlutterEventChannel(name: "dev.shiori.reader/import_events", binaryMessenger: messenger)
      .setStreamHandler(self)
  }
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    if let error = deferredError {
      events(["error": error])
      deferredError = nil
    }
    events(deferredCompletion ?? [:])
    deferredCompletion = nil
    return nil
  }
  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
  private func report(_ error: String) {
    if sink == nil { deferredError = error } else { sink?(["error": error]) }
  }
  func resumed() { sink?([:]) }
  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "pick":
      guard pickerResult == nil && !copying else {
        result(FlutterError(code: "busy", message: nil, details: nil))
        return
      }
      pickerResult = result
      let request = UUID()
      pickerRequest = request
      worker.async {
        var issue: ImportIssue?
        do { if try !self.inboxes.pending().isEmpty { issue = .busy } }
        catch { issue = (error as? ImportIssue) ?? .storage }
        DispatchQueue.main.async {
          guard self.pickerRequest == request else { return }
          if let issue = issue {
            self.completePicker(issue.rawValue)
            return
          }
          let picker = Self.makePicker()
          picker.delegate = self
          self.activePicker = picker
          var presenter = self.host
          while let next = presenter?.presentedViewController { presenter = next }
          guard let presenter = presenter else {
            self.completePicker("unreadable")
            return
          }
          presenter.present(picker, animated: true)
        }
      }
    case "cancel":
      cancellation.cancel()
      if let pending = pickerResult, !copying {
        pickerResult = nil
        pickerRequest = nil
        activePicker = nil
        host?.dismiss(animated: true)
        pending(nil)
      }
      worker.async { DispatchQueue.main.async { result(nil) } }
    case "pending", "ack":
      worker.async {
        do {
          let value: Any?
          if call.method == "pending" {
            value = try self.inboxes.pendingForApp()
          } else {
            try self.inboxes.acknowledge((call.arguments as? [String: Any])?["id"] as? String ?? "")
            value = nil
          }
          DispatchQueue.main.async { result(value) }
        } catch {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: (error as? ImportIssue)?.rawValue ?? "storage", message: nil, details: nil))
          }
        }
      }
    default: result(FlutterMethodNotImplemented)
    }
  }
  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard controller === activePicker else { return }
    completePicker(nil)
  }
  static func makePicker() -> UIDocumentPickerViewController {
    let picker = UIDocumentPickerViewController(
      forOpeningContentTypes: [.plainText, UTType(filenameExtension: "epub") ?? .data], asCopy: false)
    picker.allowsMultipleSelection = true
    return picker
  }
  private func completePicker(_ issue: String?) {
    let result = pickerResult
    pickerResult = nil
    pickerRequest = nil
    activePicker = nil
    result?(issue.map { FlutterError(code: $0, message: nil, details: nil) })
  }
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL])
  {
    guard controller === activePicker, pickerResult != nil else { return }
    activePicker = nil
    receive(urls, picked: true)
  }
  func receive(_ urls: [URL]) {
    receive(urls, picked: false)
  }
  private func receive(_ urls: [URL], picked: Bool) {
    guard !copying && (picked || pickerResult == nil) else {
      if picked {
        let result = pickerResult
        pickerResult = nil
        pickerRequest = nil
        result?(FlutterError(code: "busy", message: nil, details: nil))
      } else {
        report("busy")
      }
      return
    }
    do { try ImportLimits.production.checkCount(urls.count) }
    catch {
      let issue = (error as? ImportIssue)?.rawValue ?? "unreadable"
      if picked { completePicker(issue) } else { report(issue) }
      return
    }
    copying = true
    cancellation = ImportCancellation()
    let token = cancellation
    sink?(["bytes": 0])
    worker.async {
      var issue: String?
      var completion: [String: Any] = ["done": true]
      do {
        let summary = try self.inboxes.receive(urls, opened: !picked, cancellation: token) { count in
          DispatchQueue.main.async { self.sink?(["bytes": count]) }
        }
        if summary.skipped > 0 {
          completion["skipped"] = summary.skipped
          completion["added"] = summary.ids.count
        }
      } catch { issue = (error as? ImportIssue)?.rawValue ?? "unreadable" }
      DispatchQueue.main.async {
        self.copying = false
        if picked {
          self.completePicker(issue)
        } else if let issue = issue {
          self.report(issue)
        }
        if let sink = self.sink { sink(completion) }
        else if completion["skipped"] != nil { self.deferredCompletion = completion }
      }
    }
  }
}

/// Runner alone may fall back; the extension must retain the shared-only inbox.
final class AppImportInboxes {
  private let sharedDirectory: () throws -> URL?
  private let privateDirectory: () throws -> URL
  private let limits: ImportLimits
  private var openedIDs = Set<String>()
  private var newShares = Set<String>()

  // A picker preflight must not mark extension deliveries as seen. Only the
  // Runner scan records opaque IDs, never paths or names. Keep new hints
  // throughout this launch so a superseded scan cannot lose them.
  func pendingForApp(defaults: UserDefaults = .standard) throws -> [[String: Any]] {
    let key = "shiori.seenSharedImports"
    let shared = try sharedDirectory()
    var rows = try receipts(at: privateDirectory(), source: "private")
    if let shared = shared {
      let incoming = try receipts(at: shared, source: "shared")
      let ids = Set(incoming.compactMap { row in
        row["fromExtension"] as? Bool == true ? row["id"] as? String : nil
      })
      let seen = Set(defaults.stringArray(forKey: key) ?? [])
      newShares.formIntersection(ids)
      newShares.formUnion(ids.subtracting(seen))
      if seen != ids { defaults.set(Array(ids), forKey: key) }
      rows += incoming
    }
    return rows.map { receipt in
      var value = receipt
      value.removeValue(forKey: "fromExtension")
      let id = value["id"] as! String
      if openedIDs.contains(id) { value["origin"] = "open" }
      else if newShares.contains(id) { value["origin"] = "extension" }
      return value
    }
  }

  init(sharedDirectory: @escaping () throws -> URL? = ImportInbox.sharedDirectory,
       privateDirectory: @escaping () throws -> URL = {
         try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                     appropriateFor: nil, create: true)
           .appendingPathComponent("ImportInbox", isDirectory: true)
       }, limits: ImportLimits = .production) {
    self.sharedDirectory = sharedDirectory
    self.privateDirectory = privateDirectory
    self.limits = limits
  }

  func pending() throws -> [[String: Any]] {
    let shared = try sharedDirectory()
    // A fixed order and source-qualified IDs survive restarts and permission changes.
    var result = try receipts(at: privateDirectory(), source: "private")
    if let shared = shared { result += try receipts(at: shared, source: "shared") }
    return result
  }

  private func receipts(at directory: URL, source: String) throws -> [[String: Any]] {
    try ImportInbox(directory: directory, limits: limits).pending().map { receipt in
      var value = receipt
      value["id"] = source + ":" + (receipt["id"] as! String)
      return value
    }
  }

  @discardableResult
  func receive(_ urls: [URL], opened: Bool = false, cancellation: ImportCancellation,
               progress: (Int64) -> Void) throws -> ImportReceiptSummary {
    do {
      let shared = try sharedDirectory()
      let directory = try shared ?? privateDirectory()
      let summary = try ImportInbox(directory: directory, limits: limits)
        .stage(urls, cancellation: cancellation, progress: progress)
      if opened {
        let prefix = shared == nil ? "private:" : "shared:"
        openedIDs.formUnion(summary.ids.map { prefix + $0 })
      }
      return summary
    } catch { throw (error as? ImportIssue) ?? ImportIssue.storage }
  }

  func acknowledge(_ id: String) throws {
    let directory: URL
    let rawID: String
    if id.hasPrefix("private:") {
      directory = try privateDirectory()
      rawID = String(id.dropFirst(8))
    } else {
      guard let shared = try sharedDirectory() else { throw ImportIssue.storage }
      directory = shared
      // Legacy unqualified receipts belonged to the shared inbox only.
      rawID = id.hasPrefix("shared:") ? String(id.dropFirst(7)) : id
    }
    try ImportInbox(directory: directory, limits: limits).acknowledge(rawID)
    openedIDs.remove(id)
    newShares.remove(id)
  }
}
