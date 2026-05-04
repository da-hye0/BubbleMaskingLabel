//
//  MaskingLabel.swift
//  MaskingLabel
//
//  Created by daye on 2/12/26.
//

import UIKit

/// A UILabel subclass that masks text with animated bubble particles.
/// Tap to reveal the hidden text with an explosion animation.
///
/// Usage:
/// ```swift
/// let label = MaskingLabel(textColor: .black)
/// label.numberOfLines = 0
/// label.text = "Hidden message"
/// ```
///
/// - Important: Do not set `textColor` directly. Pass it through the initializer.
public final class MaskingLabel: UILabel {

    public let originalTextColor: UIColor
    public var tuning = TuningSet()

    private(set) public var originalText: String?
    private(set) public var isMasked = true
    /// Called when the label is revealed by tap.
    public var onReveal: (() -> Void)?
    private let bubbleContainer = UIView()
    private let touchLayer = UIView()
    private var bubbles: [CAShapeLayer] = []
    private var lastTouchPoint: CGPoint?
    private var bubbleTimer: Timer?
    private var cachedPositions: [CGPoint] = []
    private var lastLayoutSize: CGSize = .zero

    // MARK: - Text Overrides

    override public var text: String? {
        didSet {
            originalText = text

            if let text = text {
                let paragraphStyle = NSMutableParagraphStyle()
                paragraphStyle.lineSpacing = tuning.lineSpacing
                paragraphStyle.lineBreakMode = .byWordWrapping
                paragraphStyle.lineBreakStrategy = .hangulWordPriority

                let color = isMasked ? UIColor.clear : originalTextColor
                let attributedText = NSAttributedString(
                    string: text,
                    attributes: [
                        .font: font ?? UIFont.systemFont(ofSize: 17),
                        .paragraphStyle: paragraphStyle,
                        .foregroundColor: color,
                        .kern: tuning.kern
                    ]
                )
                super.attributedText = attributedText
            } else {
                super.text = nil
            }

            if isMasked {
                showBubbles()
            }
        }
    }

    override public var attributedText: NSAttributedString? {
        didSet {
            originalText = attributedText?.string
            lineBreakMode = .byWordWrapping
        }
    }

    // MARK: - Init

    required init?(coder: NSCoder) {
        self.originalTextColor = .label
        super.init(coder: coder)
        setup()
    }

    public init(frame: CGRect = .zero, textColor: UIColor) {
        self.originalTextColor = textColor
        super.init(frame: frame)
        setup()
    }

    deinit {
        bubbleTimer?.invalidate()
    }

    private func setup() {
        isUserInteractionEnabled = true
        clipsToBounds = false
        textColor = .clear

        bubbleContainer.backgroundColor = .clear
        bubbleContainer.isUserInteractionEnabled = false
        addSubview(bubbleContainer)

        touchLayer.backgroundColor = .clear
        touchLayer.isUserInteractionEnabled = true
        addSubview(touchLayer)

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        touchLayer.addGestureRecognizer(tapGesture)
    }

    // MARK: - Layout

    override public func layoutSubviews() {
        super.layoutSubviews()
        bubbleContainer.frame = bounds
        touchLayer.frame = bounds

        if isMasked && originalText != nil && bounds.size != lastLayoutSize {
            lastLayoutSize = bounds.size
            bubbles.forEach { $0.removeFromSuperlayer() }
            bubbles.removeAll()
            recalculateBubblePositions()
        }
    }

    private func recalculateBubblePositions() {
        guard let originalText = originalText else { return }

        // Use the exact same attributedText that UILabel renders
        let attrString: NSMutableAttributedString
        if let existing = self.attributedText, existing.length > 0 {
            attrString = NSMutableAttributedString(attributedString: existing)
        } else {
            let para = NSMutableParagraphStyle()
            para.lineSpacing = tuning.lineSpacing
            para.lineBreakMode = .byWordWrapping
            para.lineBreakStrategy = .hangulWordPriority
            attrString = NSMutableAttributedString(
                string: originalText,
                attributes: [.font: font ?? UIFont.systemFont(ofSize: 17), .kern: tuning.kern, .paragraphStyle: para]
            )
        }

        let textStorage = NSTextStorage(attributedString: attrString)
        let layoutManager = NSLayoutManager()
        let textContainer = NSTextContainer(size: CGSize(width: bounds.width, height: .greatestFiniteMagnitude))
        textContainer.lineFragmentPadding = 0
        textContainer.lineBreakMode = lineBreakMode
        textContainer.maximumNumberOfLines = numberOfLines

        layoutManager.addTextContainer(textContainer)
        textStorage.addLayoutManager(layoutManager)
        layoutManager.ensureLayout(for: textContainer)

        // Calculate vertical offset: UILabel centers text vertically
        let textHeight = layoutManager.usedRect(for: textContainer).height
        let yOffset = max(0, (bounds.height - textHeight) / 2)

        var positions: [CGPoint] = []
        for i in 0..<originalText.count {
            let character = originalText[originalText.index(originalText.startIndex, offsetBy: i)]
            if character.isWhitespace || character.isNewline { continue }

            let glyphIndex = layoutManager.glyphIndexForCharacter(at: i)
            guard glyphIndex < layoutManager.numberOfGlyphs else { continue }

            let glyphRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyphIndex, length: 1), in: textContainer)
            positions.append(CGPoint(x: glyphRect.midX, y: glyphRect.midY + yOffset))
        }

        startBubbleGeneration(at: positions, characterCount: positions.count)
    }

    // MARK: - Tap

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        guard isMasked else { return }

        if let style = tuning.hapticStyle {
            let haptic = UIImpactFeedbackGenerator(style: style)
            haptic.prepare()
            haptic.impactOccurred()
        }

        lastTouchPoint = gesture.location(in: self)
        isMasked = false
        bubbleTimer?.invalidate()
        bubbleTimer = nil
        onReveal?()

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.explodeBubbles()

            if let currentText = self.attributedText {
                let mutableAttr = NSMutableAttributedString(attributedString: currentText)
                mutableAttr.addAttribute(.foregroundColor, value: self.originalTextColor, range: NSRange(location: 0, length: mutableAttr.length))

                DispatchQueue.main.asyncAfter(deadline: .now() + self.tuning.bubbleExplosionDuration * 0.3) {
                    UIView.transition(with: self, duration: 0.5, options: .transitionCrossDissolve) {
                        self.attributedText = mutableAttr
                    }
                }
            }
        }
    }

    // MARK: - Bubble Generation

    private func showBubbles() {
        bubbleContainer.isHidden = false
    }

    private func startBubbleGeneration(at positions: [CGPoint], characterCount: Int) {
        guard isMasked, characterCount > 0 else { return }

        bubbleTimer?.invalidate()
        cachedPositions = positions

        let timer = Timer(timeInterval: tuning.bubbleBatchInterval, repeats: true) { [weak self] _ in
            self?.generateBubbleBatch()
        }
        RunLoop.main.add(timer, forMode: .common)
        bubbleTimer = timer

        generateBubbleBatch()
    }

    private func generateBubbleBatch() {
        guard isMasked, !cachedPositions.isEmpty else {
            bubbleTimer?.invalidate()
            return
        }

        bubbles.removeAll { $0.superlayer == nil }

        let bubblesCount = Int(Double(cachedPositions.count) * tuning.bubblesPerCharacter)

        for _ in 0..<bubblesCount {
            let randomPosition = cachedPositions.randomElement() ?? .zero
            let offsetX = CGFloat.random(in: -tuning.bubbleStartOffsetXRange...tuning.bubbleStartOffsetXRange)
            let offsetY = CGFloat.random(in: -tuning.bubbleStartOffsetYRange...tuning.bubbleStartOffsetYRange)
            let position = CGPoint(x: randomPosition.x + offsetX, y: randomPosition.y + offsetY)

            let bubble = createBubble(at: position)
            bubbleContainer.layer.addSublayer(bubble)
            bubbles.append(bubble)
            animateBubble(bubble)
        }
    }

    private func createBubble(at position: CGPoint) -> CAShapeLayer {
        let size = CGFloat.random(in: 1...2)
        let bubble = CAShapeLayer()
        bubble.path = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: size, height: size)).cgPath
        let color = tuning.bubbleColor ?? originalTextColor.withAlphaComponent(0.6)
        bubble.fillColor = color.cgColor
        bubble.position = position
        return bubble
    }

    // MARK: - Bubble Animation

    private func animateBubble(_ bubble: CAShapeLayer) {
        let startPosition = bubble.position
        let duration = Double.random(in: tuning.bubbleAnimateMinDuration...tuning.bubbleAnimateMaxDuration)

        let randomAngle = CGFloat.random(in: 0...(2 * .pi))
        let randomDistance = CGFloat.random(in: tuning.minBubbleDistance...tuning.maxBubbleDistance)

        let newX = startPosition.x + cos(randomAngle) * randomDistance
        let newY = startPosition.y + sin(randomAngle) * randomDistance

        let moveAnimation = CABasicAnimation(keyPath: "position")
        moveAnimation.toValue = CGPoint(x: newX, y: newY)
        moveAnimation.duration = duration
        moveAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)

        let scaleAnimation = CABasicAnimation(keyPath: "transform.scale")
        scaleAnimation.fromValue = tuning.bubbleStartSize
        scaleAnimation.toValue = tuning.bubbleEndSize
        scaleAnimation.duration = duration
        scaleAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)

        let group = CAAnimationGroup()
        group.animations = [moveAnimation, scaleAnimation]
        group.duration = duration
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false

        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak bubble] in
            bubble?.removeFromSuperlayer()
        }
        bubble.add(group, forKey: "bubbleAnimation")
        CATransaction.commit()
    }

    // MARK: - Explosion

    private func explodeBubbles() {
        guard let touchPoint = lastTouchPoint else {
            hideBubbles()
            return
        }

        for bubble in bubbles {
            let bubblePosition = bubble.position
            let dx = bubblePosition.x - touchPoint.x
            let dy = bubblePosition.y - touchPoint.y
            let distance = sqrt(dx * dx + dy * dy)

            let speed: CGFloat = tuning.bubbleExplosionDistance
            let duration = tuning.bubbleExplosionDuration
            let targetX = bubblePosition.x + (dx / distance) * speed
            let targetY = bubblePosition.y + (dy / distance) * speed

            let moveAnimation = CABasicAnimation(keyPath: "position")
            moveAnimation.toValue = CGPoint(x: targetX, y: targetY)
            moveAnimation.duration = duration
            moveAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

            let fadeAnimation = CABasicAnimation(keyPath: "opacity")
            fadeAnimation.toValue = 0.0
            fadeAnimation.duration = duration
            fadeAnimation.timingFunction = CAMediaTimingFunction(name: .easeIn)

            let group = CAAnimationGroup()
            group.animations = [moveAnimation, fadeAnimation]
            group.duration = duration
            group.fillMode = .forwards
            group.isRemovedOnCompletion = false

            bubble.add(group, forKey: "explode")
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self = self, !self.isMasked else { return }
            self.bubbles.forEach { $0.removeFromSuperlayer() }
            self.bubbles.removeAll()
            self.bubbleContainer.isHidden = true
        }
    }

    private func hideBubbles() {
        bubbles.forEach { $0.removeAllAnimations(); $0.removeFromSuperlayer() }
        bubbles.removeAll()
        bubbleContainer.isHidden = true
    }

    // MARK: - Public API

    /// Programmatically unmask the label without requiring a tap.
    public func reveal(animated: Bool = true) {
        guard isMasked else { return }
        isMasked = false
        bubbleTimer?.invalidate()
        bubbleTimer = nil

        if animated {
            lastTouchPoint = CGPoint(x: bounds.midX, y: bounds.midY)
            explodeBubbles()
        } else {
            hideBubbles()
        }

        if let currentText = self.attributedText {
            let mutableAttr = NSMutableAttributedString(attributedString: currentText)
            mutableAttr.addAttribute(.foregroundColor, value: originalTextColor, range: NSRange(location: 0, length: mutableAttr.length))

            if animated {
                DispatchQueue.main.asyncAfter(deadline: .now() + tuning.bubbleExplosionDuration * 0.3) {
                    UIView.transition(with: self, duration: 0.5, options: .transitionCrossDissolve) {
                        self.attributedText = mutableAttr
                    }
                }
            } else {
                self.attributedText = mutableAttr
            }
        }
    }

    /// Reset the label back to masked state.
    public func mask() {
        isMasked = true
        bubbleContainer.isHidden = false

        if let currentText = self.attributedText {
            let mutableAttr = NSMutableAttributedString(attributedString: currentText)
            mutableAttr.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: 0, length: mutableAttr.length))
            super.attributedText = mutableAttr
        }

        bubbles.forEach { $0.removeFromSuperlayer() }
        bubbles.removeAll()
        lastLayoutSize = bounds.size
        recalculateBubblePositions()
    }
}

// MARK: - TuningSet

extension MaskingLabel {
    /// Configuration for bubble animation parameters.
    public struct TuningSet {
        // Text Style
        public var lineSpacing: CGFloat = 1.26
        public var kern: CGFloat = 1.0

        // Generation
        public var bubblesPerCharacter: Double = 1.0
        public var bubbleBatchInterval: TimeInterval = 0.08
        public var bubbleStartOffsetXRange: CGFloat = 6
        public var bubbleStartOffsetYRange: CGFloat = 4

        // Movement
        public var bubbleAnimateMinDuration: Double = 1.0
        public var bubbleAnimateMaxDuration: Double = 1.0
        public var minBubbleDistance: CGFloat = 7
        public var maxBubbleDistance: CGFloat = 12
        public var bubbleStartSize: Double = 1.3
        public var bubbleEndSize: Double = 0.3

        // Explosion
        public var bubbleExplosionDistance: CGFloat = 20
        public var bubbleExplosionDuration: Double = 0.8

        // Haptic
        public var hapticStyle: UIImpactFeedbackGenerator.FeedbackStyle? = .medium

        /// Bubble fill color. If nil, uses `originalTextColor` with 0.6 alpha.
        public var bubbleColor: UIColor?

        public init() {}
    }
}
