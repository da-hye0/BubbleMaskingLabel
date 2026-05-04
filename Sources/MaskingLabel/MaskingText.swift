//
//  MaskingText.swift
//  MaskingLabel
//
//  Created by daye on 5/4/26.
//

import SwiftUI

/// SwiftUI wrapper for MaskingLabel.
///
/// ```swift
/// @State private var isMasked = true
///
/// MaskingText("Hidden message", isMasked: $isMasked, textColor: .label)
///
/// Button("Toggle") { isMasked.toggle() }
/// ```
@available(iOS 15.0, *)
public struct MaskingText: UIViewRepresentable {

    private let text: String
    private let textColor: UIColor
    private let font: UIFont
    private let tuning: MaskingLabel.TuningSet
    private let numberOfLines: Int
    @Binding private var isMasked: Bool

    public init(
        _ text: String,
        isMasked: Binding<Bool> = .constant(true),
        textColor: UIColor = .label,
        font: UIFont = .systemFont(ofSize: 17),
        numberOfLines: Int = 0,
        tuning: MaskingLabel.TuningSet = .init()
    ) {
        self.text = text
        self._isMasked = isMasked
        self.textColor = textColor
        self.font = font
        self.numberOfLines = numberOfLines
        self.tuning = tuning
    }

    public func makeUIView(context: Context) -> MaskingLabel {
        let label = MaskingLabel(textColor: textColor)
        label.tuning = tuning
        label.numberOfLines = numberOfLines
        label.font = font
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultHigh, for: .vertical)
        label.text = text
        label.onReveal = { [self] in
            self.isMasked = false
        }
        return label
    }

    public func updateUIView(_ label: MaskingLabel, context: Context) {
        if label.originalText != text {
            label.font = font
            label.text = text
        }
        // Ensure proper width for multi-line height calculation
        let width = label.bounds.width
        if width > 0 {
            label.preferredMaxLayoutWidth = width
        }
        if isMasked && !label.isMasked {
            label.mask()
        } else if !isMasked && label.isMasked {
            label.reveal()
        }
    }
}
