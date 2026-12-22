import Foundation
import UIKit
import XCTest

@testable import Runner

final class AppImportInboxesTests: XCTestCase {
  private var directory: URL!
  private var shared: URL { directory.appendingPathComponent("shared") }
  private var local: URL { directory.appendingPathComponent("private") }
  private let fm = FileManager.default
  private var available = true
  private func receiver() -> AppImportInboxes {
    AppImportInboxes(sharedDirectory: { self.available ? self.shared : nil },
                     privateDirectory: { self.local })
  }
  override func setUpWithError() throws {
    directory = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    available = true
  }
  override func tearDownWithError() throws { try fm.removeItem(at: directory) }
  private func input(_ name: String) throws -> URL {
    let url = directory.appendingPathComponent(name)
    try Data(name.utf8).write(to: url)
    return url
  }
  private func receive(_ name: String) throws {
    try receiver().receive([input(name)], cancellation: ImportCancellation()) { _ in }
  }
  private func inbox(_ url: URL) throws -> ImportInbox { try ImportInbox(directory: url) }

  func testOpenAndExtensionDeliveryHintsSurviveRescansButNotRelaunch() throws {
    let suite = "ImportTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let runner = receiver()
    try runner.receive([input("old.txt")], cancellation: ImportCancellation()) { _ in }
    try runner.receive([input("open.epub")], opened: true, cancellation: ImportCancellation()) { _ in }
    let batch = try inbox(shared).beginBatch(expectedCount: 1, cancellation: ImportCancellation())
    try batch.append(url: input("share.txt"), fromExtension: true)
    try batch.commit()
    _ = try runner.pending()  // Picker preflight cannot consume the hint.
    for _ in 0..<2 {
      let rows = try runner.pendingForApp(defaults: defaults)
      XCTAssertEqual(rows.compactMap { $0["origin"] as? String }, ["open", "extension"])
    }
    let reopened = try receiver().pendingForApp(defaults: defaults)
    XCTAssertEqual(reopened.count, 3)
    XCTAssertTrue(reopened.allSatisfy { $0["origin"] == nil })
  }

  func testAltStoreUsesAuthorizedRemappedImportGroup() throws {
    let group = "group.dev.shiori.reader.import"
    let remapped = group + ".EXAMPLETEAM"
    let info: [String: Any] = [
      "ShioriImportGroup": group, "ALTAppGroups": ["group.other", remapped],
    ]
    XCTAssertEqual(try ImportInbox.sharedDirectory(info: info) { $0 == remapped ? self.shared : nil },
                   shared.appendingPathComponent("ImportInbox", isDirectory: true))
  }

  func testConfiguredGroupTakesPriorityAndUnavailableGroupsDoNotResolve() throws {
    let group = "group.dev.shiori.reader.import"
    let remapped = group + ".EXAMPLETEAM"
    let info: [String: Any] = [
      "ShioriImportGroup": group, "ALTAppGroups": ["group.other", remapped],
    ]
    XCTAssertEqual(try ImportInbox.sharedDirectory(info: info) { $0 == group ? self.shared : self.local },
                   shared.appendingPathComponent("ImportInbox", isDirectory: true))
    XCTAssertNil(try ImportInbox.sharedDirectory(info: info) { $0 == "group.other" ? self.local : nil })
    var ambiguous = info
    ambiguous["ALTAppGroups"] = [remapped, group + ".OTHERTEAM"]
    XCTAssertNil(try ImportInbox.sharedDirectory(info: ambiguous) { $0 == group ? nil : self.local })
  }

  func testSharedAvailableAndUnavailableUseTheirOwnInbox() throws {
    try receive("shared.epub")
    XCTAssertEqual(try inbox(shared).pending().count, 1)
    XCTAssertTrue(try inbox(local).pending().isEmpty)
    available = false
    try receive("local.txt")
    XCTAssertEqual(try receiver().pending().map { $0["name"] as! String }, ["local.txt"])
    XCTAssertEqual(try inbox(shared).pending().count, 1)
    available = true
    XCTAssertEqual(try receiver().pending().map { $0["name"] as! String }, ["local.txt", "shared.epub"])
  }

  func testRestoredPermissionRetainsPrivateReceiptAndAcknowledgesOnlyItsSource() throws {
    available = false
    try receive("private.txt")
    let first = try receiver().pending()[0]
    available = true
    try receive("shared.txt")
    // Force equal raw IDs across stores: the qualified identities must remain distinct.
    let sharedItem = try inbox(shared).pending()[0]
    let metadata = URL(fileURLWithPath: sharedItem["path"] as! String)
      .deletingLastPathComponent().appendingPathComponent("receipt.json")
    var value = try JSONSerialization.jsonObject(with: Data(contentsOf: metadata)) as! [String: Any]
    value["id"] = String((first["id"] as! String).dropFirst(8))
    try JSONSerialization.data(withJSONObject: value).write(to: metadata)
    let both = try receiver().pending()
    XCTAssertEqual(Set(both.map { $0["id"] as! String }).count, 2)
    XCTAssertEqual(both[0]["id"] as? String, first["id"] as? String)
    XCTAssertEqual(both[0]["path"] as? String, first["path"] as? String)
    try receiver().acknowledge(first["id"] as! String)
    try receiver().acknowledge(first["id"] as! String)
    XCTAssertTrue(try inbox(local).pending().isEmpty)
    XCTAssertEqual(try inbox(shared).pending().count, 1)
    available = false
    XCTAssertThrowsError(try receiver().acknowledge(both[1]["id"] as! String))
    available = true
    XCTAssertEqual(try receiver().pending().count, 1)
    try receiver().acknowledge(both[1]["id"] as! String)
    XCTAssertTrue(try receiver().pending().isEmpty)
  }

  func testCancelRepeatedScanAndRestartRecoveryPreservePublishedFiles() throws {
    available = false
    try receive("saved.txt")
    let original = try receiver().pending()
    let token = ImportCancellation()
    token.cancel()
    XCTAssertThrowsError(try receiver().receive([input("cancelled.txt")], cancellation: token) { _ in }) {
      XCTAssertEqual($0 as? ImportIssue, .cancelled)
    }
    let working = local.appendingPathComponent("working")
    try fm.createDirectory(at: working, withIntermediateDirectories: false)
    try Data([1]).write(to: working.appendingPathComponent("unfinished"))
    for _ in 0..<2 {
      XCTAssertEqual(try receiver().pending()[0]["id"] as? String, original[0]["id"] as? String)
      XCTAssertEqual(try receiver().pending()[0]["path"] as? String, original[0]["path"] as? String)
    }
    XCTAssertFalse(fm.fileExists(atPath: working.path))
    XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: original[0]["path"] as! String)), Data("saved.txt".utf8))
  }

  func testSharedBusyCorruptionAndStorageErrorsNeverFallBack() throws {
    try receive("saved.txt")
    let held = try inbox(shared).beginBatch(expectedCount: 1, cancellation: ImportCancellation())
    XCTAssertThrowsError(try receive("busy.txt")) { XCTAssertEqual($0 as? ImportIssue, .busy) }
    try held.abort()
    let receipt = try inbox(shared).pending()[0]
    let payload = URL(fileURLWithPath: receipt["path"] as! String)
    try Data().write(to: payload)
    XCTAssertThrowsError(try receiver().pending()) { XCTAssertEqual($0 as? ImportIssue, .storage) }
    XCTAssertThrowsError(try receive("corrupt.txt")) { XCTAssertEqual($0 as? ImportIssue, .storage) }
    XCTAssertTrue(try inbox(local).pending().isEmpty)
    let bad = directory.appendingPathComponent("file-not-directory")
    try Data([1]).write(to: bad)
    let broken = AppImportInboxes(sharedDirectory: { bad }, privateDirectory: { self.local })
    XCTAssertThrowsError(try broken.receive([input("storage.txt")], cancellation: ImportCancellation()) { _ in }) {
      XCTAssertEqual($0 as? ImportIssue, .storage)
    }
    let configurationError = AppImportInboxes(sharedDirectory: { throw ImportIssue.storage },
                                             privateDirectory: { XCTFail("Must not fall back"); return self.local })
    XCTAssertThrowsError(try configurationError.receive([input("config.txt")], cancellation: ImportCancellation()) { _ in })
    XCTAssertTrue(try inbox(local).pending().isEmpty)
  }

  func testPrivateDamageIsNotHiddenAfterSharedPermissionReturns() throws {
    available = false
    try receive("private.txt")
    let receipt = try receiver().pending()[0]
    try Data().write(to: URL(fileURLWithPath: receipt["path"] as! String))
    available = true
    XCTAssertThrowsError(try receiver().pending()) { XCTAssertEqual($0 as? ImportIssue, .storage) }
  }

  func testLegacyUnqualifiedAcknowledgementStillTargetsSharedOnly() throws {
    try receive("shared.txt")
    let rawID = try inbox(shared).pending()[0]["id"] as! String
    available = false
    try receive("private.txt")
    available = true
    try receiver().acknowledge(rawID)
    XCTAssertTrue(try inbox(shared).pending().isEmpty)
    XCTAssertEqual(try inbox(local).pending().count, 1)
  }
}

final class RunnerTests: XCTestCase {
  private var directory: URL!
  private var inbox: ImportInbox!
  private let limits = ImportLimits(maxFiles: 4, maxFileBytes: 128 * 1024, maxBatchBytes: 256 * 1024)
  private let fm = FileManager.default
  override func setUpWithError() throws {
    directory = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    inbox = try ImportInbox(directory: directory.appendingPathComponent("inbox"), limits: limits)
  }
  override func tearDownWithError() throws { try fm.removeItem(at: directory) }
  private var inputIndex = 0
  private func input(_ name: String? = nil, bytes: Int = 3) throws -> URL {
    let url = directory.appendingPathComponent(name ?? "book-\(inputIndex).txt")
    try Data(repeating: UInt8(65 + inputIndex), count: bytes).write(to: url)
    inputIndex += 1
    return url
  }
  private func stage(_ urls: [URL]) throws {
    try inbox.stage(urls, cancellation: ImportCancellation()) { _ in }
  }
  private func issue(_ expected: ImportIssue, file: StaticString = #filePath, line: UInt = #line,
                     _ body: () throws -> Void) {
    XCTAssertThrowsError(try body(), file: file, line: line) {
      XCTAssertEqual($0 as? ImportIssue, expected, file: file, line: line)
    }
  }
  private func exists(_ name: String) -> Bool {
    fm.fileExists(atPath: inbox.root.appendingPathComponent(name).path)
  }
  private func unpublished(file: StaticString = #filePath, line: UInt = #line) throws {
    XCTAssertFalse(exists("working"), file: file, line: line)
    XCTAssertFalse(exists("pending"), file: file, line: line)
    XCTAssertTrue(try inbox.pending().isEmpty, file: file, line: line)
  }
  private func session(_ count: Int = 3, cancellation: ImportCancellation = ImportCancellation()) throws -> ImportInbox.Session {
    try inbox.beginBatch(expectedCount: count, cancellation: cancellation)
  }
  private func ids() throws -> [String] { try inbox.pending().map { $0["id"] as! String } }
  private func itemDirectories() throws -> [URL] {
    try inbox.pending().map { URL(fileURLWithPath: $0["path"] as! String).deletingLastPathComponent() }
  }
  private func changeReceipt(_ index: Int = 0, _ edit: (inout [String: Any]) -> Void) throws {
    let url = try itemDirectories()[index].appendingPathComponent("receipt.json")
    var value = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    edit(&value)
    try JSONSerialization.data(withJSONObject: value).write(to: url)
  }
  private func corrupted() throws {
    issue(.storage) { _ = try inbox.pending() }
    issue(.storage) { _ = try session(1) }
    issue(.storage) { try inbox.acknowledge("anything") }
    XCTAssertTrue(exists("batches"))
  }
  private func legacy() throws {
    let pending = inbox.root.appendingPathComponent("pending")
    try fm.createDirectory(at: pending, withIntermediateDirectories: false)
    try Data([65]).write(to: pending.appendingPathComponent("payload"))
    try JSONSerialization.data(withJSONObject: ["id": "legacy-id", "name": "legacy.txt", "size": 1])
      .write(to: pending.appendingPathComponent("receipt.json"))
  }

  func testDeduplicatesAcrossBatchesAndWithinBatchBeforeChargingCapacity() throws {
    let a = try input("a.txt"), b = try input("b.txt")
    let renamed = directory.appendingPathComponent("renamed.txt")
    try fm.copyItem(at: a, to: renamed)
    try stage([a])
    let before = try ids()
    inbox = try ImportInbox(directory: inbox.root, limits: limits)
    let result = try inbox.stage([renamed, b, b, input("c.txt")], cancellation: ImportCancellation()) { _ in }
    XCTAssertEqual(result.names, ["b.txt", "c.txt"])
    XCTAssertEqual(result.skipped, 2)
    XCTAssertEqual(result.pendingCount, 3)
    XCTAssertEqual(try ids(), before + result.ids)
    let all = try inbox.stage([a, renamed], cancellation: ImportCancellation()) { _ in }
    XCTAssertTrue(all.ids.isEmpty)
    XCTAssertEqual(all.skipped, 2)
    XCTAssertEqual(all.pendingCount, 3)
    XCTAssertFalse(exists("working"))
    XCTAssertEqual(try fm.contentsOfDirectory(atPath: inbox.root.appendingPathComponent("batches").path).count, 2)
    try inbox.acknowledge(before[0])
    try stage([renamed])
    XCTAssertEqual(try ids().count, 3)
  }

  func testLegacyDuplicateIsNotRepublishedAndFailureKeepsOldReceipt() throws {
    try legacy()
    let same = try input("renamed.txt", bytes: 1)
    try stage([same])
    XCTAssertEqual(try ids(), ["legacy-id"])
    XCTAssertFalse(exists("sequence"))
    issue(.unreadable) {
      try stage([same, input("new.txt"), directory.appendingPathComponent("missing.txt")])
    }
    XCTAssertEqual(try ids(), ["legacy-id"])
  }

  func testContinuousBatchesReopenAndPartialAcknowledgement() throws {
    try stage([input("A.txt"), input("B.txt")])
    let old = try inbox.pending()
    try stage([input("C.txt")])
    inbox = try ImportInbox(directory: inbox.root, limits: limits)
    XCTAssertEqual(try inbox.pending().map { $0["name"] as! String }, ["A.txt", "B.txt", "C.txt"])
    XCTAssertEqual(try inbox.pending()[0]["path"] as? String, old[0]["path"] as? String)
    try inbox.acknowledge(old[0]["id"] as! String)
    try inbox.acknowledge(old[0]["id"] as! String)
    try stage([input("D.txt")])
    try inbox.acknowledge(old[1]["id"] as! String)
    XCTAssertEqual(try inbox.pending().map { $0["name"] as! String }, ["C.txt", "D.txt"])
  }
  func testGlobalCountAndBytesReleaseAfterAck() throws {
    let full = try input(bytes: Int(limits.maxFileBytes))
    try stage([full])
    try stage([input(bytes: Int(limits.maxFileBytes))])
    let before = try ids()
    let duplicate = try inbox.stage([full], cancellation: ImportCancellation()) { _ in }
    XCTAssertEqual(duplicate.skipped, 1)
    XCTAssertTrue(duplicate.ids.isEmpty)
    issue(.inboxFull) { try stage([input("extra.txt", bytes: 1)]) }
    XCTAssertEqual(try ids(), before)
    try inbox.acknowledge(before[0])
    try stage([input(), input(), input()])
    issue(.inboxFull) { try stage([input("one.txt")]) }
    XCTAssertEqual(try ids().count, 4)
  }
  func testFailedAndCancelledNextBatchPreserveOldBytes() throws {
    try stage([input("old.txt")])
    let before = try inbox.pending()
    let payload = URL(fileURLWithPath: before[0]["path"] as! String)
    let bytes = try Data(contentsOf: payload)
    issue(.unreadable) { try stage([input(), directory.appendingPathComponent("missing.txt")]) }
    let token = ImportCancellation()
    let next = try session(2, cancellation: token)
    try next.append(url: input())
    token.cancel()
    issue(.cancelled) { try next.append(url: input()) }
    XCTAssertEqual(try ids(), before.map { $0["id"] as! String })
    XCTAssertEqual(try Data(contentsOf: payload), bytes)
  }
  func testLegacyBatchPathsRemainValidBesideNewBatches() throws {
    try stage([input("old-A.txt"), input("old-B.txt")])
    let published = try itemDirectories()[0].deletingLastPathComponent()
    try fm.moveItem(at: published, to: inbox.root.appendingPathComponent("pending"))
    let oldPaths = try inbox.pending().map { $0["path"] as! String }
    try stage([input("new.txt")])
    inbox = try ImportInbox(directory: inbox.root, limits: limits)
    XCTAssertEqual(Array(try inbox.pending().map { $0["path"] as! String }.prefix(2)), oldPaths)
    try inbox.acknowledge(try ids()[0])
    XCTAssertEqual(try inbox.pending().map { $0["name"] as! String }, ["old-B.txt", "new.txt"])
  }
  func testActualGrowthBeyondDeclaredSizeRollsBackOnlyNewBatch() throws {
    let mib = 1024 * 1024
    inbox = try ImportInbox(directory: inbox.root,
      limits: ImportLimits(maxFiles: 4, maxFileBytes: Int64(8 * mib), maxBatchBytes: Int64(4 * mib)))
    try stage([input("old.txt", bytes: mib)])
    let before = try ids()
    let growing = try input("growing.txt", bytes: 2 * mib)
    var grew = false
    issue(.inboxFull) {
      try inbox.stage([growing], cancellation: ImportCancellation()) { _ in
        if !grew {
          grew = true
          let file = try! FileHandle(forWritingTo: growing)
          file.seekToEndOfFile()
          file.write(Data(repeating: 66, count: 2 * mib))
          file.closeFile()
        }
      }
    }
    XCTAssertTrue(grew)
    XCTAssertEqual(try ids(), before)
  }
  func testSequenceSurvivesEmptyQueueAndInterruptedReservation() throws {
    try stage([input()])
    let firstBatch = try itemDirectories()[0].deletingLastPathComponent().lastPathComponent
    try inbox.acknowledge(try ids()[0])
    try Data("17".utf8).write(to: inbox.root.appendingPathComponent("sequence"))
    try Data("18".utf8).write(to: inbox.root.appendingPathComponent("sequence-working"))
    try stage([input()])
    let nextBatch = try itemDirectories()[0].deletingLastPathComponent().lastPathComponent
    XCTAssertGreaterThan(nextBatch, firstBatch)
    XCTAssertTrue(nextBatch.hasSuffix("00018"))
  }
  func testDuplicateIdAcrossBatchesIsPreservedAsCorruption() throws {
    try stage([input()])
    try stage([input()])
    let first = try ids()[0]
    try changeReceipt(1) { $0["id"] = first }
    try corrupted()
  }
  func testLegacyReceiptsCountTowardsGlobalCapacity() throws {
    try legacy()
    try stage([input(), input(), input()])
    issue(.inboxFull) { try stage([input()]) }
    XCTAssertEqual(try ids().count, 4)
  }
  #if os(macOS)
  func testCrossProcessLockHeldUntilAbort() throws {
    let batch = try session(1)
    try batch.append(url: input())
    func childStatus() throws -> Int32 {
      let child = Process()
      child.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
      child.arguments = ["-c", "import fcntl,sys; f=open(sys.argv[1], 'r+');\ntry: fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)\nexcept BlockingIOError: sys.exit(0)\nsys.exit(1)", inbox.root.appendingPathComponent("lock").path]
      try child.run()
      child.waitUntilExit()
      return child.terminationStatus
    }
    XCTAssertEqual(try childStatus(), 0)
    try batch.abort()
    XCTAssertEqual(try childStatus(), 1)
  }
  #endif
  func testProductionConstantsAndPickerMultiSelection() {
    XCTAssertEqual(ImportLimits.production.maxFiles, 64)
    XCTAssertEqual(ImportLimits.production.maxFileBytes, 128 * 1024 * 1024)
    XCTAssertEqual(ImportLimits.production.maxBatchBytes, 512 * 1024 * 1024)
    XCTAssertTrue(ImportBridge.makePicker().allowsMultipleSelection)
  }
  func testEmptyPending() throws { XCTAssertTrue(try inbox.pending().isEmpty) }
  func testSingleWrapperPublishesNewSchemaAndSurvivesSourceRemoval() throws {
    let url = try input()
    try inbox.stage(url, cancellation: ImportCancellation()) { _ in }
    try fm.removeItem(at: url)
    let reopened = try ImportInbox(directory: inbox.root, limits: limits)
    let receipts = try reopened.pending()
    XCTAssertEqual(receipts.count, 1)
    let path = try XCTUnwrap(receipts.first?["path"] as? String)
    XCTAssertTrue(path.contains("/batches/batch-"))
    XCTAssertEqual(try Data(contentsOf: URL(fileURLWithPath: path)), Data([65, 65, 65]))
  }
  func testThreeItemsPreserveInputOrderAndDuplicateNames() throws {
    let same = try input("同名.epub")
    let batch = try session()
    try batch.append(url: same)
    try batch.append(url: input("a.txt"))
    try batch.append(url: input("other.epub"), displayName: "同名.epub")
    try batch.commit()
    XCTAssertEqual(try inbox.pending().map { $0["name"] as! String }, ["同名.epub", "a.txt", "同名.epub"])
    XCTAssertEqual(Set(try ids()).count, 3)
    XCTAssertEqual(try itemDirectories().map { String($0.lastPathComponent.prefix(10)) },
                   ["item-0000-", "item-0001-", "item-0002-"])
  }
  func testDisplayNameCannotDetermineDirectory() throws {
    let batch = try session(1)
    defer { try? batch.abort() }
    try batch.append(url: input(), displayName: "../../outside.txt")
    try batch.commit()
    XCTAssertEqual(try inbox.pending().first?["name"] as? String, "../../outside.txt")
    XCTAssertTrue(try itemDirectories()[0].path.hasPrefix(inbox.root.path + "/batches/batch-"))
  }
  func testProductionCount64AcceptedAnd65Rejected() throws {
    inbox = try ImportInbox(directory: inbox.root)
    let url = try input()
    issue(.batchLimit) { try stage(Array(repeating: url, count: 65)) }
    try unpublished()
    try stage((0..<64).map { _ in try input() })
    XCTAssertEqual(try inbox.pending().count, 64)
  }
  func testEmptyAndInjectedCountLimitsRejectBeforeWork() throws {
    issue(.unreadable) { try stage([]) }
    issue(.batchLimit) { _ = try session(5) }
    try unpublished()
  }
  func testActualPerFileLimitInAppend() throws {
    let batch = try session(1)
    defer { try? batch.abort() }
    issue(.tooLarge) { try batch.append(url: input(bytes: Int(limits.maxFileBytes) + 1)) }
    try unpublished()
  }
  func testActualBatchLimitAndExactBoundary() throws {
    let full = try input(bytes: Int(limits.maxFileBytes))
    issue(.batchLimit) { try stage([full, full, input("extra.txt", bytes: 1)]) }
    try unpublished()
    try stage([full, input(bytes: Int(limits.maxFileBytes))])
    XCTAssertEqual(try inbox.pending().reduce(Int64(0)) { $0 + ($1["size"] as! NSNumber).int64Value }, limits.maxBatchBytes)
  }
  func testDeclaredSizeEarlyReject() throws {
    issue(.tooLarge) { try stage([input(bytes: Int(limits.maxFileBytes) + 1)]) }
    try unpublished()
  }
  func testLaterMetadataFailurePrecedesAnyRead() throws {
    // Reading the first source would fail unreadable. Later unsupported metadata
    // wins, proving the entire metadata pass precedes any payload read.
    issue(.unsupported) {
      try stage([directory.appendingPathComponent("missing.txt"), input("bad.pdf")])
    }
    try unpublished()
  }
  func testNonFileURLAndEmptyFileDoNotPublish() throws {
    issue(.unsupported) { try stage([URL(string: "https://invalid.example/book.txt")!]) }
    issue(.unreadable) { try stage([input(bytes: 0)]) }
    try unpublished()
  }
  func testSecondReadFailureRollsBackFirst() throws {
    issue(.unreadable) { try stage([input(), directory.appendingPathComponent("missing.txt")]) }
    try unpublished()
  }
  func testCancellationBeforeBegin() throws {
    let token = ImportCancellation()
    token.cancel()
    issue(.cancelled) { _ = try session(1, cancellation: token) }
    try unpublished()
  }
  func testSecondAppendCancellationRollsBackFirst() throws {
    let token = ImportCancellation()
    let batch = try session(3, cancellation: token)
    defer { try? batch.abort() }
    try batch.append(url: input())
    token.cancel()
    issue(.cancelled) { try batch.append(url: input("second.txt")) }
    try unpublished()
  }
  func testAbortAfterTwoOfThreeIsIdempotent() throws {
    let batch = try session()
    try batch.append(url: input())
    try batch.append(url: input())
    try batch.abort()
    try batch.abort()
    try unpublished()
  }
  func testIncompleteCommitAborts() throws {
    let batch = try session()
    try batch.append(url: input())
    issue(.storage) { try batch.commit() }
    try unpublished()
  }
  func testCommitOnceAndPostCommitAbortKeepsPending() throws {
    let batch = try session(1)
    try batch.append(url: input())
    try batch.commit()
    let before = try ids()
    issue(.storage) { try batch.commit() }
    try batch.abort()
    XCTAssertEqual(try ids(), before)
  }
  func testExtraAppendAborts() throws {
    let batch = try session(1)
    try batch.append(url: input())
    issue(.batchLimit) { try batch.append(url: input()) }
    try unpublished()
  }
  func testCancelImmediatelyBeforeCommit() throws {
    let token = ImportCancellation()
    let batch = try session(1, cancellation: token)
    try batch.append(url: input())
    token.cancel()
    issue(.cancelled) { try batch.commit() }
    try unpublished()
  }
  func testAckMiddleUnknownTwiceAndLast() throws {
    try stage([input(), input(), input()])
    let before = try ids()
    try inbox.acknowledge("../../outside")
    XCTAssertEqual(try ids(), before)
    try inbox.acknowledge(before[1])
    try inbox.acknowledge(before[1])
    XCTAssertEqual(try ids(), [before[0], before[2]])
    try inbox.acknowledge(before[0])
    try inbox.acknowledge(before[2])
    try unpublished()
  }
  func testLegacyCoexistsWithNewBatchAndAck() throws {
    try legacy()
    XCTAssertEqual(try inbox.pending().first?["id"] as? String, "legacy-id")
    try stage([input()])
    try inbox.acknowledge("unknown")
    XCTAssertTrue(exists("pending/receipt.json"))
    try inbox.acknowledge("legacy-id")
    try inbox.acknowledge("legacy-id")
    XCTAssertEqual(try inbox.pending().count, 1)
  }
  func testRecoveryOfWorkingTrashAndEmptyPending() throws {
    for name in ["working", "pending", "ack-trash-\(UUID().uuidString)"] {
      let url = inbox.root.appendingPathComponent(name)
      try fm.createDirectory(at: url, withIntermediateDirectories: false)
      if name != "pending" { try Data([1]).write(to: url.appendingPathComponent("partial")) }
    }
    try unpublishedAfterRecovery()
  }
  private func unpublishedAfterRecovery() throws {
    XCTAssertTrue(try inbox.pending().isEmpty)
    try unpublished()
    XCTAssertEqual(try fm.contentsOfDirectory(atPath: inbox.root.path), ["lock"])
  }
  func testAckTrashCrashRecoveryKeepsOtherReceipts() throws {
    try stage([input(), input(), input()])
    let before = try ids()
    let item = try itemDirectories()[1]
    let trash = inbox.root.appendingPathComponent("ack-trash-\(UUID().uuidString)")
    try fm.moveItem(at: item, to: trash)
    try fm.removeItem(at: trash.appendingPathComponent("receipt.json"))
    XCTAssertEqual(try ids(), [before[0], before[2]])
    XCTAssertFalse(fm.fileExists(atPath: trash.path))
  }
  func testMalformedJSONIsPreserved() throws {
    try stage([input()])
    let file = try itemDirectories()[0].appendingPathComponent("receipt.json")
    try Data("broken".utf8).write(to: file)
    try corrupted()
    XCTAssertEqual(try String(contentsOf: file), "broken")
  }
  func testMissingPayloadIsPreserved() throws {
    try stage([input()])
    try fm.removeItem(at: itemDirectories()[0].appendingPathComponent("payload"))
    try corrupted()
  }
  func testDuplicateIdRejected() throws {
    try stage([input(), input()])
    let first = try ids()[0]
    try changeReceipt(1) { $0["id"] = first }
    try corrupted()
  }
  func testDuplicateOrderRejected() throws {
    try stage([input(), input()])
    try changeReceipt(1) { $0["order"] = 0 }
    try corrupted()
  }
  func testFractionalAndBooleanMetadataRejected() throws {
    for size in [1.5, true, "3"] as [Any] {
      try stage([input()])
      try changeReceipt { $0["size"] = size }
      try corrupted()
      try fm.removeItem(at: inbox.root.appendingPathComponent("batches")) // Test fixture reset only.
    }
  }
  func testInvalidOrderAndSizeMismatchRejected() throws {
    try stage([input()])
    try changeReceipt { $0["order"] = -1 }
    try corrupted()
  }
  func testPayloadLengthMustMatchReceipt() throws {
    try stage([input()])
    try changeReceipt { $0["size"] = 2 }
    try corrupted()
  }
  func testUnexpectedPublishedChildRejected() throws {
    try stage([input()])
    try Data([1]).write(to: try itemDirectories()[0].deletingLastPathComponent().appendingPathComponent("unexpected"))
    try corrupted()
  }
  func testPublishedSymlinkRejectedWithoutFollowingIt() throws {
    try stage([input()])
    let payload = try itemDirectories()[0].appendingPathComponent("payload")
    try fm.removeItem(at: payload)
    let outside = try input("outside.txt")
    let original = try Data(contentsOf: outside)
    try fm.createSymbolicLink(at: payload, withDestinationURL: outside)
    try corrupted()
    XCTAssertEqual(try Data(contentsOf: outside), original)
  }
  func testWorkingSymlinkCleanupOnlyUnlinks() throws {
    let outside = try input("outside.txt")
    try fm.createSymbolicLink(at: inbox.root.appendingPathComponent("working"), withDestinationURL: outside)
    XCTAssertTrue(try inbox.pending().isEmpty)
    XCTAssertTrue(fm.fileExists(atPath: outside.path))
  }
  func testCrossInstanceLockHeldUntilAbort() throws {
    let second = try ImportInbox(directory: inbox.root, limits: limits)
    let batch = try session()
    defer { try? batch.abort() }
    try batch.append(url: input())
    issue(.busy) { _ = try second.pending() }
    issue(.busy) { _ = try second.beginBatch(expectedCount: 1, cancellation: ImportCancellation()) }
    issue(.busy) { try second.acknowledge("none") }
    XCTAssertTrue(exists("working"))
    try batch.abort()
    XCTAssertTrue(try second.pending().isEmpty)
  }
  func testExistingBatchIsNeverOverwritten() throws {
    try stage([input(), input()])
    let before = try ids()
    try stage([input("new.txt")])
    XCTAssertEqual(Array(try ids().prefix(2)), before)
    XCTAssertEqual(try ids().count, 3)
  }
  func testOldAbortedSessionCannotRemoveNewWorking() throws {
    let old = try session(1)
    try old.abort()
    let current = try session(1)
    defer { try? current.abort() }
    try current.append(url: input())
    try old.abort()
    XCTAssertTrue(exists("working"))
    try current.commit()
    XCTAssertEqual(try inbox.pending().count, 1)
  }
  func testProgressIsMonotonicAndCancellationDuringCopyAborts() throws {
    inbox = try ImportInbox(directory: inbox.root,
      limits: ImportLimits(maxFiles: 3, maxFileBytes: 2 * 1024 * 1024, maxBatchBytes: 6 * 1024 * 1024))
    let url = try input(bytes: 2 * 1024 * 1024)
    var progress: [Int64] = []
    try inbox.stage([url, url, url], cancellation: ImportCancellation()) { progress.append($0) }
    XCTAssertEqual(progress, (1...6).map { Int64($0 * 1024 * 1024) })
    for id in try ids() { try inbox.acknowledge(id) }
    let token = ImportCancellation()
    issue(.cancelled) {
      try inbox.stage([url, url], cancellation: token) { _ in token.cancel() }
    }
    try unpublished()
  }
}
