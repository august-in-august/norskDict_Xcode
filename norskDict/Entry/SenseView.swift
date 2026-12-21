import SwiftUI

/// Renders one numbered sense, its EN/中文 translations (per the show/hide toggles), its
/// examples, an optional cross-reference link, and any nested sub-senses (recursively, though
/// the real data only nests one level deep: senses numbered "1.1" under sense "1").
struct SenseRowView: View {
    var sense: SenseRow
    var numberWidth: CGFloat = 28
    var onOpenCrossReference: (String) -> Void
    /// Called with a word long-pressed inside an example sentence, and that word's frame.
    var onLookupWord: (String, CGRect) -> Void = { _, _ in }

    @Environment(\.appTheme) private var theme
    @Environment(\.textScale) private var textScale
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            Text(sense.n)
                .font(.system(size: 17 * textScale, weight: .bold))
                .foregroundStyle(theme.tint)
                .frame(width: numberWidth, alignment: .leading)
                .monospacedDigit()

            VStack(alignment: .leading, spacing: 4) {
                if !sense.def.isEmpty {
                    // Per-word long-press lookup; wraps fully, speaker button flows inline after the last word.
                    WordFlowText(
                        text: sense.def, fontSize: 17 * textScale, isItalic: false, onLongPressWord: onLookupWord
                    ) {
                        speakButton(for: sense.def)
                    }
                }
                if settings.showEnglish, !sense.en.isEmpty {
                    translationLine(label: "EN", text: sense.en)
                }
                if settings.showChinese, !sense.zh.isEmpty {
                    translationLine(label: "中", text: sense.zh)
                }
                ForEach(sense.examples) { exampleView($0) }

                if let xref = sense.crossReference {
                    Button { onOpenCrossReference(xref) } label: {
                        HStack(spacing: 4) {
                            Text("\(settings.strings.see): ") + Text(xref).underline()
                            Image(systemName: "arrow.right").font(.system(size: 11, weight: .semibold))
                        }
                        .font(.system(size: 15 * textScale))
                        .foregroundStyle(theme.tint)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }

                ForEach(sense.subsenses) { sub in
                    SenseRowView(sense: sub, numberWidth: 34, onOpenCrossReference: onOpenCrossReference, onLookupWord: onLookupWord)
                        .padding(.top, 10)
                }
            }
        }
    }

    /// Small inline speaker that reads Norwegian text aloud; hidden when no nb-NO voice is installed.
    @ViewBuilder
    private func speakButton(for text: String) -> some View {
        if Pronouncer.isVoiceAvailable {
            Button {
                Pronouncer.shared.speak(text, rate: settings.speechRate, voiceIdentifier: settings.speechVoiceIdentifier)
            } label: {
                Image(systemName: "speaker.wave.2")
                    .font(.system(size: 13 * textScale, weight: .semibold))
                    .foregroundStyle(theme.tint)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pronounce")
        }
    }

    private func translationLine(label: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(theme.ink3)
                .frame(width: 24, alignment: .leading)
            Text(text).font(.system(size: 15 * textScale)).foregroundStyle(theme.ink2)
        }
    }

    private func exampleView(_ example: ExampleRow) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            // Per-word long-press lookup; the speaker button flows inline after the last word.
            WordFlowText(
                text: example.text, fontSize: 16 * textScale, onLongPressWord: onLookupWord
            ) {
                speakButton(for: example.text)
            }
            if settings.showEnglish, !example.en.isEmpty {
                Text(example.en).font(.system(size: 14 * textScale)).foregroundStyle(theme.ink2)
            }
            if settings.showChinese, !example.zh.isEmpty {
                Text(example.zh).font(.system(size: 14 * textScale)).foregroundStyle(theme.ink2)
            }
        }
        .padding(.top, 10)
    }
}
