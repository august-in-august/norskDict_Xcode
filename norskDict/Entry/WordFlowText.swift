import SwiftUI

/// An example sentence rendered as one small `Text` per word in a wrapping layout, so each word
/// can be long-pressed to look it up. An optional trailing view (the speaker button) flows inline
/// after the last word, matching how the sentence looked as a single `Text`.
///
/// Performance notes: words are split once in `init` (no work in `body`), nothing touches the
/// database until a long-press fires, and the gesture is `onLongPressGesture` (not a drag), so it
/// doesn't compete with the surrounding `ScrollView`.
struct WordFlowText<Trailing: View>: View {
    private struct Word: Identifiable {
        let id: Int
        /// As displayed, punctuation included ("fellesskap,").
        let display: String
        /// Punctuation stripped, for the dictionary lookup ("fellesskap"); nil if nothing to look up.
        let lookup: String?
    }

    private let words: [Word]
    private let fontSize: CGFloat
    private let isItalic: Bool
    private let weight: Font.Weight
    private let onLongPressWord: (String, CGRect) -> Void
    private let trailing: Trailing

    init(
        text: String, fontSize: CGFloat, isItalic: Bool = true, weight: Font.Weight = .regular,
        onLongPressWord: @escaping (String, CGRect) -> Void,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.fontSize = fontSize
        self.isItalic = isItalic
        self.weight = weight
        self.onLongPressWord = onLongPressWord
        self.trailing = trailing()
        self.words = text.split(whereSeparator: \.isWhitespace).enumerated().map { index, piece in
            let display = String(piece)
            let core = display.trimmingCharacters(in: .letters.inverted)
            return Word(id: index, display: display, lookup: core.isEmpty ? nil : core)
        }
    }

    var body: some View {
        WordFlowLayout(horizontalSpacing: fontSize * 0.28, verticalSpacing: 2) {
            ForEach(words) { word in
                WordView(display: word.display, fontSize: fontSize, isItalic: isItalic, weight: weight) { frame in
                    if let lookup = word.lookup { onLongPressWord(lookup, frame) }
                }
            }
            trailing
        }
    }
}

/// One word. Highlights briefly while pressed so the user sees which word the long-press hit.
private struct WordView: View {
    var display: String
    var fontSize: CGFloat
    var isItalic: Bool
    var weight: Font.Weight
    var onLongPress: (CGRect) -> Void

    @Environment(\.appTheme) private var theme
    @State private var isPressed = false

    var body: some View {
        Text(display)
            .italic(isItalic)
            .font(.system(size: fontSize, weight: weight))
            .foregroundStyle(isPressed ? theme.tint : theme.ink)
            .contentShape(Rectangle())
            // The frame is read from the proxy only when the press fires, so there's no
            // per-scroll geometry tracking across the hundreds of words in an entry.
            .overlay {
                GeometryReader { proxy in
                    Color.clear
                        .contentShape(Rectangle())
                        .onLongPressGesture(minimumDuration: 0.4, pressing: { isPressed = $0 }) {
                            onLongPress(proxy.frame(in: .named(wordPopupCoordinateSpace)))
                        }
                }
            }
    }
}

/// Left-aligned wrapping layout: places children left to right, starting a new row when the next
/// child would overflow the proposed width. Children in a row are vertically centered.
private struct WordFlowLayout: Layout {
    var horizontalSpacing: CGFloat
    var verticalSpacing: CGFloat

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(for subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let added = current.indices.isEmpty ? size.width : horizontalSpacing + size.width
            if !current.indices.isEmpty, current.width + added > maxWidth {
                rows.append(current)
                current = Row()
                current.indices = [index]
                current.width = size.width
                current.height = size.height
            } else {
                current.indices.append(index)
                current.width += added
                current.height = max(current.height, size.height)
            }
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = rows(for: subviews, maxWidth: maxWidth)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + verticalSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, maxWidth: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + horizontalSpacing
            }
            y += row.height + verticalSpacing
        }
    }
}
