import XCTest

/// Synthetic host -> system open or ShareExtension -> production Runner on an isolated simulator.
final class IntakeUITests: XCTestCase {
  func testSystemOpenTxtOnColdAndWarmLaunch() throws {
    guard #available(iOS 16.4, *) else { throw XCTSkip("XCTest URL launch requires iOS 16.4") }
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "dev.shiori.reader")
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    if app.state != .notRunning { app.terminate() }
    for index in 1...2 {
      let name = "synthetic-open-\(index).txt"
      let url = folder.appendingPathComponent(name)
      try Data("Open-in fixture \(index).".utf8).write(to: url)
      app.open(url)
      XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
      let review = app.buttons.matching(NSPredicate(format: "label == '查看' OR label == 'Review'")).firstMatch
      if review.waitForExistence(timeout: 5) { review.tap() }
      let file = app.staticTexts[name]
      XCTAssertTrue(file.waitForExistence(timeout: 5), app.debugDescription)
      let start = app.buttons.matching(NSPredicate(format: "label == '导入' OR label == 'Import'")).firstMatch
      XCTAssertTrue(start.exists, "One system open should produce one pending file")
      start.tap()
      let done = app.buttons.matching(NSPredicate(format: "label == '完成' OR label == 'Done'")).firstMatch
      XCTAssertTrue(done.waitForExistence(timeout: 15), app.debugDescription)
      done.tap()
    }
  }

  func testContinuousShareThenOneConfirmation() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "dev.shiori.reader")
    let fixture = XCUIApplication()
    // This probe is for an isolated simulator. Clean only the three synthetic
    // receipts left by an interrupted run, through the application's own UI.
    app.activate()
    let previousReview = app.buttons.matching(NSPredicate(format: "label == '查看' OR label == 'Review'")).firstMatch
    if previousReview.waitForExistence(timeout: 3) { previousReview.tap() }
    let synthetic = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'synthetic-share-'"))
    if synthetic.count > 0 {
      XCTAssertEqual(synthetic.count, 3)
      let prepared = app.staticTexts.matching(NSPredicate(format: "label == '准备导入 3 本书' OR label == 'Ready to import 3 books'")).firstMatch
      if prepared.exists {
        discardFiles(in: app)
      } else {
        XCTAssertTrue(addedThree(in: app).exists,
                      "Refuse to discard an unexpected inbox")
        app.buttons.matching(NSPredicate(format: "label == '完成' OR label == 'Done'")).firstMatch.tap()
      }
    }
    app.terminate()
    fixture.launch()
    for index in 1...3 {
      fixture.buttons["Share TXT"].tap()
      let target = fixture.descendants(matching: .any).matching(identifier: "Shiori").firstMatch
      if !target.waitForExistence(timeout: 5) || !target.isHittable {
        let more = fixture.descendants(matching: .any)
          .matching(NSPredicate(format: "label == '更多' OR label == 'More'")).firstMatch
        if more.exists { more.tap() }
      }
      XCTAssertTrue(target.waitForExistence(timeout: 5), fixture.debugDescription)
      let icon = target.images["activityImageView"]
      if icon.isHittable { icon.tap() } else { target.tap() }
      let received = fixture.staticTexts["share-received"]
      XCTAssertTrue(received.waitForExistence(timeout: 15), fixture.debugDescription)
      XCTAssertTrue(["已保存 1 个文件", "Saved 1 file"].contains(received.label))
      let total = fixture.staticTexts["share-pending-total"]
      if index == 1 {
        XCTAssertFalse(total.exists)
      } else {
        XCTAssertTrue(total.exists, fixture.debugDescription)
        XCTAssertTrue(total.label.contains("\(index)"))
      }
      if index == 3 {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "system-share-extension-third-receive"
        screenshot.lifetime = .keepAlways
        add(screenshot)
      }
      fixture.buttons["share-action"].tap()
      XCTAssertTrue(fixture.buttons["Share TXT"].waitForExistence(timeout: 5))
      XCTAssertNotEqual(app.state, .runningForeground)
    }
    app.activate()
    let pending = app.staticTexts.matching(NSPredicate(format: "label == '3 个文件待导入' OR label == '3 files awaiting import'")).firstMatch
    XCTAssertTrue(pending.waitForExistence(timeout: 15), app.debugDescription)
    let review = app.buttons.matching(NSPredicate(format: "label == '查看' OR label == 'Review'")).firstMatch
    review.tap()
    let importAll = app.buttons.matching(NSPredicate(format: "label == '导入全部' OR label == 'Import all'")).firstMatch
    XCTAssertTrue(importAll.waitForExistence(timeout: 5), app.debugDescription)
    importAll.tap()
    XCTAssertTrue(addedThree(in: app).waitForExistence(timeout: 20), app.debugDescription)
  }
  func testMultipleAttachmentsAfterSuccessAndPickerCancellation() {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "dev.shiori.reader")
    let fixture = XCUIApplication()
    fixture.launch()
    fixture.buttons["Share multiple"].tap()
    let shiori = fixture.descendants(matching: .any).matching(identifier: "Shiori").firstMatch
    XCTAssertTrue(shiori.waitForExistence(timeout: 5), fixture.debugDescription)
    shiori.tap()
    let received = fixture.staticTexts["share-received"]
    XCTAssertTrue(received.waitForExistence(timeout: 15), fixture.debugDescription)
    XCTAssertTrue(["已保存 2 个文件", "Saved 2 files"].contains(received.label))
    fixture.buttons["share-action"].tap()
    app.activate()
    let review = app.buttons.matching(NSPredicate(format: "label == '查看' OR label == 'Review'")).firstMatch
    if review.waitForExistence(timeout: 3) { review.tap() }
    let ready = app.staticTexts.matching(NSPredicate(format: "label == '准备导入 2 本书' OR label == 'Ready to import 2 books'")).firstMatch
    XCTAssertTrue(ready.waitForExistence(timeout: 10), app.debugDescription)
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'share-fixture.epub'")).firstMatch.exists)
    discardFiles(in: app)
    app.buttons.matching(NSPredicate(format: "label == '更多' OR label == 'More'")).firstMatch.tap()
    let importEntry = app.buttons.matching(NSPredicate(format: "label == '导入书籍' OR label == 'Import book'")).firstMatch
    XCTAssertTrue(importEntry.waitForExistence(timeout: 5), app.debugDescription)
    importEntry.tap()
    app.buttons.matching(NSPredicate(format: "label == '选择文件' OR label == 'Choose file'")).firstMatch.tap()
    XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
    let cancel = app.navigationBars.buttons.matching(NSPredicate(format: "label == '取消' OR label == 'Cancel' OR label == '关闭'")).firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 5), app.debugDescription)
    cancel.tap()
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == '选择文件' OR label == 'Choose file'")).firstMatch.waitForExistence(timeout: 5))
  }

  private func addedThree(in app: XCUIApplication) -> XCUIElement {
    app.staticTexts.matching(NSPredicate(format: "label == '新增 3 本' OR label == '3 added'")).firstMatch
  }

  private func discardFiles(in app: XCUIApplication) {
    let discard = app.buttons.matching(NSPredicate(format: "label == '放弃文件' OR label == 'Discard files'")).firstMatch
    discard.tap()
    let confirmation = app.staticTexts.matching(NSPredicate(format: "label == '放弃待导入文件？' OR label == 'Discard pending files?'")).firstMatch
    XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
    discard.tap()
  }
}
