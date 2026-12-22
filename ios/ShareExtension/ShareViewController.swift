import UIKit
import UniformTypeIdentifiers

/// Native collection only: the host closes this request; Runner imports later.
final class ShareViewController: UIViewController {
  enum State {
    case idle
    case receiving(index: Int, count: Int)
    case received(ImportReceiptSummary)
    case cancelling
    case failed(ImportIssue)
    case terminated
  }

  private enum Palette {
    static let paper = dynamic(light: 0xFAF8F4, dark: 0x1B181C)
    static let surfaceSubtle = dynamic(light: 0xF4F1ED, dark: 0x252126)
    static let ink = dynamic(light: 0x302C2B, dark: 0xEEE7EB)
    static let secondary = dynamic(light: 0x70686B, dark: 0xBEB3BA)
    static let separator = dynamic(light: 0xDED8D5, dark: 0x454047)
    static let accent = dynamic(light: 0x52756B, dark: 0x96CEC0)
    static let accentFill = dynamic(light: 0xDCE9DE, dark: 0x96CEC0)
    static let accentFillText = dynamic(light: 0x302C2B, dark: 0x1B181C)
    static let error = dynamic(light: 0xB5443C, dark: 0xEA9B95)

    static let accentTint = UIColor { trait in
      accent.resolvedColor(with: trait).withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.16 : 0.11)
    }
    static let errorTint = UIColor { trait in
      error.resolvedColor(with: trait).withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.16 : 0.10)
    }
    static let tagFill = UIColor { trait in
      separator.resolvedColor(with: trait).withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.45 : 0.40)
    }
    static let rowSeparator = UIColor { trait in
      separator.resolvedColor(with: trait).withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.65 : 0.55)
    }
    static let progressTrack = UIColor { trait in
      separator.resolvedColor(with: trait).withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.55 : 0.50)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
      UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) }
    }

    private static func hex(_ value: UInt32) -> UIColor {
      UIColor(
        red: CGFloat((value >> 16) & 0xFF) / 255.0,
        green: CGFloat((value >> 8) & 0xFF) / 255.0,
        blue: CGFloat(value & 0xFF) / 255.0,
        alpha: 1.0
      )
    }
  }

  private enum ButtonStyle {
    case primary
    case secondary
  }

  private(set) var state = State.idle
  // Narrow injection seams for native state/lifecycle tests and previews.
  var makeReceiver: () -> ImportBatchReceiving = { ImportProviderBatch() }
  var inputProviders: [ImportFileProvider]?
  var requestCompletion: (() -> Void)?

  private var batch: ImportBatchReceiving?
  private var names: [String] = []
  private var lastAnnouncement: String?

  private let statusBadge = UIView()
  private let statusIcon = UIImageView()
  private let spinner = UIActivityIndicatorView(style: .medium)
  private let heading = UILabel()
  private let detail = UILabel()

  private let progressRow = UIStackView()
  private let progressTrack = UIView()
  private let progressFill = UIView()
  private var progressFillWidth: NSLayoutConstraint?
  private let progressLabel = UILabel()

  private let fileListCard = UIView()
  private let fileListStack = UIStackView()

  private let queueRow = UIStackView()
  private let queueLabel = UILabel()

  private let button = UIButton(type: .system)

  private func text(_ key: String) -> String {
    NSLocalizedString(key, bundle: Bundle(for: ShareViewController.self), comment: "")
  }

  private func countText(_ key: String, _ count: Int) -> String {
    count == 1 ? text(key + "_one") : String(format: text(key), count)
  }

  private func scaledFont(size: CGFloat, weight: UIFont.Weight, style: UIFont.TextStyle) -> UIFont {
    let base = UIFont.systemFont(ofSize: size, weight: weight)
    return UIFontMetrics(forTextStyle: style).scaledFont(for: base)
  }

  private func configureLabel(_ label: UILabel, font: UIFont, color: UIColor) {
    label.font = font
    label.adjustsFontForContentSizeCategory = true
    label.numberOfLines = 0
    label.textColor = color
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = Palette.paper

    let brandRow = makeBrandRow()
    let statusRow = makeStatusRow()
    setupProgressRow()
    setupFileListCard()
    setupQueueRow()
    setupActionButton()

    let content = UIStackView(arrangedSubviews: [
      brandRow,
      statusRow,
      progressRow,
      fileListCard,
      queueRow,
    ])
    content.axis = .vertical
    content.spacing = 16
    content.setCustomSpacing(24, after: brandRow)
    content.setCustomSpacing(16, after: statusRow)
    content.setCustomSpacing(12, after: fileListCard)

    let scroll = UIScrollView()
    scroll.alwaysBounceVertical = false
    scroll.showsVerticalScrollIndicator = false
    scroll.addSubview(content)
    view.addSubview(scroll)
    view.addSubview(button)

    for child in [scroll, content, button] {
      child.translatesAutoresizingMaskIntoConstraints = false
    }

    NSLayoutConstraint.activate([
      scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
      scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
      scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
      scroll.bottomAnchor.constraint(equalTo: button.topAnchor, constant: -16),

      content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
      content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
      content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
      content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
      content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),

      button.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
      button.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
      button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 50),
    ])

    display(state)
  }

  private func makeBrandRow() -> UIStackView {
    let iconConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
    let mark = UIImageView(image: UIImage(systemName: "bookmark.fill", withConfiguration: iconConfig))
    mark.tintColor = Palette.accent
    mark.contentMode = .scaleAspectFit
    mark.isAccessibilityElement = false
    mark.setContentHuggingPriority(.required, for: .horizontal)

    let brand = UILabel()
    configureLabel(brand, font: scaledFont(size: 14, weight: .semibold, style: .subheadline), color: Palette.secondary)
    brand.text = text("brand_name")

    let row = UIStackView(arrangedSubviews: [mark, brand])
    row.axis = .horizontal
    row.alignment = .center
    row.spacing = 6
    return row
  }

  private func makeStatusRow() -> UIStackView {
    statusBadge.translatesAutoresizingMaskIntoConstraints = false
    statusBadge.layer.cornerRadius = 20
    statusBadge.backgroundColor = Palette.accentTint
    NSLayoutConstraint.activate([
      statusBadge.widthAnchor.constraint(equalToConstant: 40),
      statusBadge.heightAnchor.constraint(equalToConstant: 40),
    ])

    statusIcon.translatesAutoresizingMaskIntoConstraints = false
    statusIcon.contentMode = .scaleAspectFit
    statusIcon.isAccessibilityElement = false
    statusBadge.addSubview(statusIcon)

    spinner.translatesAutoresizingMaskIntoConstraints = false
    spinner.color = Palette.accent
    spinner.hidesWhenStopped = true
    statusBadge.addSubview(spinner)

    NSLayoutConstraint.activate([
      statusIcon.centerXAnchor.constraint(equalTo: statusBadge.centerXAnchor),
      statusIcon.centerYAnchor.constraint(equalTo: statusBadge.centerYAnchor),
      spinner.centerXAnchor.constraint(equalTo: statusBadge.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: statusBadge.centerYAnchor),
    ])

    configureLabel(heading, font: scaledFont(size: 20, weight: .semibold, style: .title3), color: Palette.ink)
    heading.accessibilityTraits.insert(.header)

    configureLabel(detail, font: scaledFont(size: 14, weight: .regular, style: .subheadline), color: Palette.secondary)

    let textStack = UIStackView(arrangedSubviews: [heading, detail])
    textStack.axis = .vertical
    textStack.spacing = 4

    let row = UIStackView(arrangedSubviews: [statusBadge, textStack])
    row.axis = .horizontal
    row.alignment = .top
    row.spacing = 14
    return row
  }

  private func setupProgressRow() {
    progressTrack.translatesAutoresizingMaskIntoConstraints = false
    progressTrack.backgroundColor = Palette.progressTrack
    progressTrack.layer.cornerRadius = 2
    progressTrack.clipsToBounds = true
    progressTrack.heightAnchor.constraint(equalToConstant: 4).isActive = true

    progressFill.translatesAutoresizingMaskIntoConstraints = false
    progressFill.backgroundColor = Palette.accent
    progressFill.layer.cornerRadius = 2
    progressTrack.addSubview(progressFill)

    let widthConstraint = progressFill.widthAnchor.constraint(equalTo: progressTrack.widthAnchor, multiplier: 0.001)
    progressFillWidth = widthConstraint
    NSLayoutConstraint.activate([
      progressFill.leadingAnchor.constraint(equalTo: progressTrack.leadingAnchor),
      progressFill.topAnchor.constraint(equalTo: progressTrack.topAnchor),
      progressFill.bottomAnchor.constraint(equalTo: progressTrack.bottomAnchor),
      widthConstraint,
    ])

    let digitFont = UIFontMetrics(forTextStyle: .caption1).scaledFont(
      for: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    )
    configureLabel(progressLabel, font: digitFont, color: Palette.secondary)
    progressLabel.setContentHuggingPriority(.required, for: .horizontal)
    progressLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

    progressRow.axis = .horizontal
    progressRow.alignment = .center
    progressRow.spacing = 12
    progressRow.addArrangedSubview(progressTrack)
    progressRow.addArrangedSubview(progressLabel)
    progressRow.isHidden = true
  }

  private func setupFileListCard() {
    fileListCard.backgroundColor = Palette.surfaceSubtle
    fileListCard.layer.cornerRadius = 12
    fileListCard.clipsToBounds = true

    fileListStack.translatesAutoresizingMaskIntoConstraints = false
    fileListStack.axis = .vertical
    fileListStack.spacing = 0
    fileListCard.addSubview(fileListStack)

    NSLayoutConstraint.activate([
      fileListStack.topAnchor.constraint(equalTo: fileListCard.topAnchor),
      fileListStack.bottomAnchor.constraint(equalTo: fileListCard.bottomAnchor),
      fileListStack.leadingAnchor.constraint(equalTo: fileListCard.leadingAnchor),
      fileListStack.trailingAnchor.constraint(equalTo: fileListCard.trailingAnchor),
    ])
  }

  private func setupQueueRow() {
    let iconConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .regular)
    let icon = UIImageView(image: UIImage(systemName: "tray", withConfiguration: iconConfig))
    icon.tintColor = Palette.secondary
    icon.contentMode = .scaleAspectFit
    icon.isAccessibilityElement = false
    icon.setContentHuggingPriority(.required, for: .horizontal)

    configureLabel(queueLabel, font: scaledFont(size: 13, weight: .regular, style: .footnote), color: Palette.secondary)
    queueLabel.accessibilityIdentifier = "share-pending-total"

    queueRow.axis = .horizontal
    queueRow.alignment = .center
    queueRow.spacing = 6
    queueRow.addArrangedSubview(icon)
    queueRow.addArrangedSubview(queueLabel)
    queueRow.isHidden = true
  }

  private func setupActionButton() {
    button.accessibilityIdentifier = "share-action"
    button.addTarget(self, action: #selector(close), for: .touchUpInside)
    applyButton(title: text("done"), style: .primary, enabled: true)
  }

  private func applyButton(title: String, style: ButtonStyle, enabled: Bool) {
    var config = UIButton.Configuration.filled()
    config.cornerStyle = .fixed
    config.background.cornerRadius = 12
    config.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)

    var attributes = AttributeContainer()
    attributes.font = scaledFont(size: 15, weight: .semibold, style: .headline)
    config.attributedTitle = AttributedString(title, attributes: attributes)

    switch style {
    case .primary:
      config.baseBackgroundColor = Palette.accentFill
      config.baseForegroundColor = Palette.accentFillText
      config.background.strokeWidth = 0
    case .secondary:
      config.baseBackgroundColor = Palette.paper
      config.baseForegroundColor = Palette.ink
      config.background.strokeColor = Palette.separator
      config.background.strokeWidth = 1
    }

    button.configuration = config
    button.isEnabled = enabled
  }

  private func setProgress(index: Int, count: Int) {
    let safeCount = max(count, 1)
    let clampedIndex = min(max(index, 1), safeCount)
    let ratio = CGFloat(clampedIndex) / CGFloat(safeCount)
    progressLabel.text = String(format: text("receiving_progress"), clampedIndex, safeCount)

    if let existing = progressFillWidth {
      existing.isActive = false
    }
    let next = progressFill.widthAnchor.constraint(equalTo: progressTrack.widthAnchor, multiplier: max(ratio, 0.04))
    next.isActive = true
    progressFillWidth = next

    let duration: TimeInterval = UIAccessibility.isReduceMotionEnabled ? 0 : 0.18
    if duration > 0 && view.window != nil {
      UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseOut]) {
        self.progressTrack.layoutIfNeeded()
      }
    } else {
      progressTrack.layoutIfNeeded()
    }
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard case .idle = state else { return }
    let providers: [ImportFileProvider] = inputProviders ??
      (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
    names = providers.enumerated().map { index, provider in
      provider.suggestedName ?? String(format: text("unnamed_file"), index + 1)
    }
    display(.receiving(index: 1, count: providers.count))
    let receiver = makeReceiver()
    batch = receiver
    receiver.start(providers, progress: { [weak self] index, count in
      DispatchQueue.main.async {
        guard let self = self, case .receiving = self.state else { return }
        self.display(.receiving(index: index, count: count))
      }
    }, completion: { [weak self] outcome in
      DispatchQueue.main.async {
        guard let self = self else { return }
        switch self.state {
        case .receiving, .cancelling: break
        default: return
        }
        self.batch = nil
        switch outcome {
        case .success(let summary):
          // Publication wins over a late cancel; show what actually happened.
          self.display(.received(summary))
        case .failure(.cancelled):
          self.terminate()
        case .failure(let issue):
          self.display(.failed(issue))
        }
      }
    })
  }

  /// State rendering is also used by the native preview; it never starts IO.
  func display(_ next: State) {
    if case .terminated = state { return }
    state = next
    guard isViewLoaded else { return }

    progressRow.isHidden = true
    queueRow.isHidden = true
    statusIcon.isHidden = true
    heading.accessibilityIdentifier = nil
    spinner.stopAnimating()

    var shownNames = names

    switch next {
    case .idle:
      statusBadge.backgroundColor = Palette.accentTint
      spinner.startAnimating()
      heading.text = text("receiving")
      detail.text = text("receive_help")
      applyButton(title: text("cancel"), style: .secondary, enabled: true)

    case .receiving(let index, let count):
      statusBadge.backgroundColor = Palette.accentTint
      spinner.startAnimating()
      heading.text = count > 0 ? countText("receiving_count", count) : text("receiving")
      detail.text = text("receive_help")
      if count > 1 {
        progressRow.isHidden = false
        setProgress(index: index, count: count)
      }
      applyButton(title: text("cancel"), style: .secondary, enabled: true)

    case .received(let summary):
      let symbol = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
      statusBadge.backgroundColor = Palette.accentTint
      let duplicateOnly = summary.names.isEmpty
      statusIcon.image = UIImage(systemName: duplicateOnly ? "tray" : "checkmark", withConfiguration: symbol)
      statusIcon.tintColor = Palette.accent
      statusIcon.isHidden = false

      heading.text = duplicateOnly
        ? countText("already_pending", summary.skipped)
        : countText("received_count", summary.names.count)
      heading.accessibilityIdentifier = "share-received"
      detail.text = !duplicateOnly && summary.skipped > 0
        ? countText("skipped_count", summary.skipped)
        : text("received_help")
      if !duplicateOnly { shownNames = summary.names }

      if !duplicateOnly && summary.pendingCount > summary.names.count {
        queueLabel.text = String(format: text("pending_count"), summary.pendingCount)
        queueRow.isHidden = false
      }
      applyButton(title: text("done"), style: .primary, enabled: true)

    case .cancelling:
      statusBadge.backgroundColor = Palette.surfaceSubtle
      spinner.startAnimating()
      heading.text = text("cancelling")
      detail.text = text("cancelling_help")
      applyButton(title: text("cancelling"), style: .secondary, enabled: false)

    case .failed(let issue):
      let symbol = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
      statusBadge.backgroundColor = Palette.errorTint
      statusIcon.image = UIImage(systemName: "exclamationmark", withConfiguration: symbol)
      statusIcon.tintColor = Palette.error
      statusIcon.isHidden = false

      heading.text = text(issue == .inboxFull ? "inbox_full_title" : "error_title")
      detail.text = text(issue.rawValue)
      shownNames = []
      applyButton(title: text("close"), style: .primary, enabled: true)

    case .terminated:
      return
    }

    detail.isHidden = (detail.text ?? "").isEmpty
    showFiles(shownNames)

    // Announce phase transitions only, not per-file starts or byte callbacks.
    if let title = heading.text, title != lastAnnouncement {
      lastAnnouncement = title
      UIAccessibility.post(notification: .announcement, argument: title)
    }
  }

  private func showFiles(_ names: [String]) {
    fileListStack.arrangedSubviews.forEach {
      fileListStack.removeArrangedSubview($0)
      $0.removeFromSuperview()
    }
    fileListCard.isHidden = names.isEmpty
    guard !names.isEmpty else { return }

    let maxVisible = 5
    let visible = Array(names.prefix(maxVisible))

    for (index, name) in visible.enumerated() {
      if index > 0 {
        fileListStack.addArrangedSubview(makeSeparator(inset: 44))
      }
      fileListStack.addArrangedSubview(makeFileRow(name: name))
    }

    if names.count > maxVisible {
      fileListStack.addArrangedSubview(makeSeparator(inset: 44))
      fileListStack.addArrangedSubview(makeOverflowRow(remaining: Array(names.dropFirst(maxVisible))))
    }
  }

  private func makeFileRow(name: String) -> UIView {
    let ext = (name as NSString).pathExtension.uppercased()
    let isEpub = ext == "EPUB"
    let isTxt = ext == "TXT"
    let symbolName = isEpub ? "book.closed" : (isTxt ? "doc.text" : "doc")

    let iconConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)
    let icon = UIImageView(image: UIImage(systemName: symbolName, withConfiguration: iconConfig))
    icon.tintColor = (isEpub || isTxt) ? Palette.accent : Palette.secondary
    icon.contentMode = .scaleAspectFit
    icon.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      icon.widthAnchor.constraint(equalToConstant: 18),
      icon.heightAnchor.constraint(equalToConstant: 18),
    ])

    let title = UILabel()
    configureLabel(title, font: scaledFont(size: 14, weight: .regular, style: .body), color: Palette.ink)
    title.text = name
    title.lineBreakMode = .byTruncatingMiddle
    title.numberOfLines = 2
    title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

    let kindText = (isEpub || isTxt) ? ext : text("file_type")
    let badge = UIView()
    badge.backgroundColor = Palette.tagFill
    badge.layer.cornerRadius = 4
    badge.translatesAutoresizingMaskIntoConstraints = false

    let badgeLabel = UILabel()
    configureLabel(badgeLabel, font: scaledFont(size: 11, weight: .medium, style: .caption2), color: Palette.secondary)
    badgeLabel.text = kindText
    badgeLabel.numberOfLines = 1
    badgeLabel.translatesAutoresizingMaskIntoConstraints = false
    badgeLabel.setContentHuggingPriority(.required, for: .horizontal)
    badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    badge.addSubview(badgeLabel)

    NSLayoutConstraint.activate([
      badgeLabel.topAnchor.constraint(equalTo: badge.topAnchor, constant: 2),
      badgeLabel.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -2),
      badgeLabel.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 6),
      badgeLabel.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -6),
    ])

    let row = UIStackView(arrangedSubviews: [icon, title, badge])
    row.axis = .horizontal
    row.alignment = .center
    row.spacing = 12
    row.isLayoutMarginsRelativeArrangement = true
    row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
    row.isAccessibilityElement = true
    row.accessibilityLabel = name + ", " + kindText
    return row
  }

  private func makeOverflowRow(remaining: [String]) -> UIView {
    let label = UILabel()
    configureLabel(label, font: scaledFont(size: 13, weight: .regular, style: .footnote), color: Palette.secondary)
    label.text = countText("more_files", remaining.count)

    let container = UIStackView(arrangedSubviews: [label])
    container.axis = .horizontal
    container.isLayoutMarginsRelativeArrangement = true
    container.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 10, leading: 44, bottom: 10, trailing: 14)
    container.isAccessibilityElement = true
    container.accessibilityLabel = (label.text ?? "") + ": " + remaining.joined(separator: ", ")
    return container
  }

  private func makeSeparator(inset: CGFloat) -> UIView {
    let wrapper = UIView()
    let line = UIView()
    line.translatesAutoresizingMaskIntoConstraints = false
    line.backgroundColor = Palette.rowSeparator
    wrapper.addSubview(line)
    NSLayoutConstraint.activate([
      line.heightAnchor.constraint(equalToConstant: 0.5),
      line.topAnchor.constraint(equalTo: wrapper.topAnchor),
      line.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
      line.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: inset),
      line.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
    ])
    return wrapper
  }

  @objc func close() {
    switch state {
    case .receiving:
      display(.cancelling)
      batch?.cancel()
    case .cancelling, .terminated:
      break
    case .idle, .received, .failed:
      terminate()
    }
  }

  private func terminate() {
    if case .terminated = state { return }
    state = .terminated
    button.isEnabled = false
    if let completion = requestCompletion {
      completion()
    } else {
      extensionContext?.completeRequest(returningItems: nil)
    }
  }

  deinit {
    batch?.cancel()
  }
}
