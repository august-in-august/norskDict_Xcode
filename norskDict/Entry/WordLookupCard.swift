import SwiftUI

/// Name of the coordinate space `EntryView` publishes so a pressed word can report where it sits
/// relative to the popup overlay.
let wordPopupCoordinateSpace = "entryRoot"

/// What the lookup popup shows for one long-pressed word.
struct WordPopup: Identifiable {
    let id = UUID()
    /// The word as pressed, punctuation stripped.
    var word: String
    /// The word's on-screen frame in `wordPopupCoordinateSpace`.
    var anchor: CGRect
    /// The dictionary match, or nil when the word has no entry.
    var exact: ArticleSummary?
    /// Up to a few similar headwords (always shown, as suggestions when `exact` is nil).
    var similar: [ArticleSummary]
}

/// A floating card, like the long-press menu on a home-screen icon, anchored above or below the
/// pressed word depending on where there's room. Tapping a row opens that entry; tapping outside
/// the card (or the Cancel row, shown only when there's room) closes it.
struct WordPopupOverlay: View {
    var popup: WordPopup
    var onSelect: (ArticleSummary) -> Void
    var onDismiss: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.textScale) private var textScale
    @Environment(AppSettings.self) private var settings

    private let cardWidth: CGFloat = 280
    private let edgeMargin: CGFloat = 12
    private let gap: CGFloat = 8
    // Rough heights, used only to decide above/below and whether Cancel fits.
    private let rowHeight: CGFloat = 54
    private let headerHeight: CGFloat = 30
    private let cancelHeight: CGFloat = 46

    private var estimatedHeight: CGFloat {
        var height = rowHeight  // the exact / "No entry" row
        if !popup.similar.isEmpty { height += headerHeight + rowHeight * CGFloat(popup.similar.count) }
        return height
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(cardWidth, geo.size.width - edgeMargin * 2)
            let x = min(max(popup.anchor.midX - width / 2, edgeMargin), geo.size.width - width - edgeMargin)
            let spaceBelow = geo.size.height - popup.anchor.maxY - gap - edgeMargin
            let spaceAbove = popup.anchor.minY - gap - edgeMargin
            let placeBelow = spaceBelow >= estimatedHeight || spaceBelow >= spaceAbove
            let room = placeBelow ? spaceBelow : spaceAbove
            let showCancel = room >= estimatedHeight + cancelHeight

            ZStack {
                // Tap-away area.
                Color.clear.contentShape(Rectangle()).onTapGesture { onDismiss() }

                card(showCancel: showCancel)
                    .frame(width: width)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: placeBelow ? .topLeading : .bottomLeading)
                    .padding(.leading, x)
                    .padding(
                        placeBelow ? .top : .bottom,
                        placeBelow ? popup.anchor.maxY + gap : geo.size.height - popup.anchor.minY + gap
                    )
                    .transition(.scale(scale: 0.9, anchor: placeBelow ? .top : .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - Card

    private func card(showCancel: Bool) -> some View {
        VStack(spacing: 0) {
            if let exact = popup.exact {
                articleRow(exact, showsPressedWord: true)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "questionmark.circle").foregroundStyle(theme.ink3)
                    Text(popup.word).font(.system(size: 17 * textScale, weight: .semibold)).foregroundStyle(theme.ink)
                    Text("· \(settings.strings.noEntry)").font(.system(size: 15 * textScale)).foregroundStyle(theme.ink2)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

            if !popup.similar.isEmpty {
                Divider()
                Text(settings.strings.similar)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 2)
                ForEach(popup.similar) { article in
                    articleRow(article, showsPressedWord: false)
                }
            }

            if showCancel {
                Divider()
                Button(action: onDismiss) {
                    Text(settings.strings.cancel)
                        .font(.system(size: 16 * textScale, weight: .medium))
                        .foregroundStyle(theme.tint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.sep, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.22), radius: 18, y: 6)
    }

    private func articleRow(_ article: ArticleSummary, showsPressedWord: Bool) -> some View {
        Button { onSelect(article) } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(article.headword).font(.system(size: 17 * textScale, weight: .semibold)).foregroundStyle(theme.ink)
                    Text(Labels.partOfSpeech(article.pos, ui: settings.uiLanguage))
                        .font(.system(size: 12)).foregroundStyle(theme.ink3)
                    if showsPressedWord, popup.word.lowercased() != article.headword.lowercased() {
                        Text("← \(popup.word)").font(.system(size: 13)).foregroundStyle(theme.ink3)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.ink3)
                }
                if let gloss = glossLine(article) {
                    Text(gloss).font(.system(size: 14 * textScale)).foregroundStyle(theme.ink2).lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func glossLine(_ article: ArticleSummary) -> String? {
        let parts = [settings.showEnglish ? article.glossEn : nil, settings.showChinese ? article.glossZh : nil]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }
}
