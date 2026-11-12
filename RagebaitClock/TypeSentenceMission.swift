//
//  TypeSentenceMission.swift
//  RagebaitClock
//
//  A wake-up mission: type a random ~30-word sentence exactly. Words light up
//  green as they're typed correctly; a wrong word turns red and blocks
//  progress until it's fixed. It's CASE SENSITIVE (some words are capitalized
//  on purpose to catch you out); only punctuation is ignored. Autocorrect is
//  off and pasting is blocked, so the only way through is actually typing.
//

import SwiftUI

struct TypeSentenceMission: View {
    let onComplete: () -> Void

    @State private var sentence = TypeSentenceMission.sentences.randomElement() ?? TypeSentenceMission.sentences[0]
    @State private var typed = ""
    @State private var showPasteWarning = false
    @State private var hadError = false
    @State private var mistakes = 0
    @State private var finished = false
    @FocusState private var isFocused: Bool

    /// Any single change bigger than this is treated as a paste and undone.
    /// (Big enough to allow swipe-typing a long word.)
    private let pasteThreshold = 14

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("\(correctWordCount) of \(targetWords.count) words")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(CrazyTheme.secondaryText)

                progressBar

                Text(sentenceText)
                    .font(.title3.weight(.medium))
                    .lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(CrazyTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                TextField(
                    "",
                    text: $typed,
                    prompt: Text("Start typing here…").foregroundStyle(CrazyTheme.secondaryText),
                    axis: .vertical
                )
                .font(.title3)
                .foregroundStyle(CrazyTheme.text)
                .tint(CrazyTheme.alarmRed)
                .lineLimit(3...6)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .focused($isFocused)
                .disabled(finished)
                .padding(16)
                .background(CrazyTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            hasError ? CrazyTheme.alarmRed : CrazyTheme.secondaryText.opacity(0.3),
                            lineWidth: hasError ? 2 : 1
                        )
                )

                Text(statusMessage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.never)
        .onChange(of: typed) { old, new in
            handleChange(from: old, to: new)
        }
        .sensoryFeedback(.error, trigger: mistakes)
        .sensoryFeedback(.success, trigger: finished)
        .task {
            // Give the full-screen cover a moment to settle, then pop the keyboard.
            try? await Task.sleep(for: .milliseconds(450))
            isFocused = true
        }
    }

    // MARK: - Pieces

    private var progressBar: some View {
        let fraction = targetWords.isEmpty ? 0 : CGFloat(correctWordCount) / CGFloat(targetWords.count)
        return Capsule()
            .fill(CrazyTheme.secondaryText.opacity(0.2))
            .frame(height: 8)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(CrazyTheme.success)
                        .frame(width: geo.size.width * fraction)
                        .animation(.snappy, value: fraction)
                }
            }
            .frame(maxWidth: 320)
    }

    /// The target sentence, colored word by word.
    private var sentenceText: AttributedString {
        var result = AttributedString()
        let states = wordStates
        for (index, word) in targetWords.enumerated() {
            var part = AttributedString(word)
            switch states[index] {
            case .correct:
                part.foregroundColor = CrazyTheme.success
            case .wrong:
                part.foregroundColor = CrazyTheme.alarmRed
                part.underlineStyle = Text.LineStyle.single
                part.font = Font.title3.weight(.heavy)
            case .current:
                part.foregroundColor = CrazyTheme.text
                part.underlineStyle = Text.LineStyle.single
                part.font = Font.title3.weight(.heavy)
            case .pending:
                part.foregroundColor = CrazyTheme.secondaryText
            }
            result.append(part)
            if index < targetWords.count - 1 {
                result.append(AttributedString(" "))
            }
        }
        return result
    }

    private var statusMessage: String {
        if finished { return "Perfect. You're awake." }
        if showPasteWarning { return "No pasting. Type it yourself." }
        if typedWords.count > targetWords.count { return "Too many words. Delete the extra ones." }
        if hasError { return "Fix the red word to keep going." }
        if typed.isEmpty { return "Capital letters count. Punctuation doesn't." }
        return "Keep going…"
    }

    private var statusColor: Color {
        if finished { return CrazyTheme.success }
        if showPasteWarning || hasError || typedWords.count > targetWords.count { return CrazyTheme.alarmRed }
        return CrazyTheme.secondaryText
    }

    // MARK: - Matching

    private enum WordState { case correct, wrong, current, pending }

    private var targetWords: [String] {
        sentence.split(separator: " ").map(String.init)
    }

    private var normalizedTargets: [String] {
        targetWords.map { Self.normalize($0) }
    }

    private var typedWords: [String] {
        Self.normalize(typed).split(separator: " ").map(String.init)
    }

    private var wordStates: [WordState] {
        let targets = normalizedTargets
        let words = typedWords
        let endsWithSpace = typed.last?.isWhitespace ?? false
        // Words followed by a space are "finished"; the last one may still be in progress.
        let completed = endsWithSpace ? words.count : max(words.count - 1, 0)

        return targets.indices.map { index in
            if index < completed {
                return index < words.count && words[index] == targets[index] ? .correct : .wrong
            }
            if index == completed {
                if !endsWithSpace, index < words.count {
                    return targets[index].hasPrefix(words[index]) ? .current : .wrong
                }
                return .current
            }
            return .pending
        }
    }

    private var hasError: Bool {
        wordStates.contains(.wrong)
    }

    private var correctWordCount: Int {
        if isComplete { return targetWords.count }
        return wordStates.filter { $0 == .correct }.count
    }

    private var isComplete: Bool {
        typedWords == normalizedTargets
    }

    private func handleChange(from old: String, to new: String) {
        guard !finished else { return }

        // Block pasting: a sudden jump of many characters at once.
        if new.count - old.count > pasteThreshold {
            typed = old
            showPasteWarning = true
            mistakes += 1
            return
        }
        showPasteWarning = false

        // Buzz once each time a new mistake appears.
        let errorNow = hasError
        if errorNow && !hadError { mistakes += 1 }
        hadError = errorNow

        if isComplete {
            finished = true
            isFocused = false
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                onComplete()
            }
        }
    }

    /// Drops punctuation (straight or curly quotes, commas…) and collapses
    /// spaces, so only the words are compared. Letter case is KEPT, so
    /// "Coffee" and "coffee" are different words.
    nonisolated static func normalize(_ text: String) -> String {
        var result = ""
        for scalar in text.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                result.unicodeScalars.append(scalar)
            } else if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                result.append(" ")
            }
        }
        return result.split(separator: " ").joined(separator: " ")
    }

    // MARK: - Sentence bank

    /// Wake-up themed, roughly 30 words each. Some words are capitalized on
    /// purpose to test that the user is reading carefully. Add more freely.
    static let sentences: [String] = [
        "Good morning, sleepyhead. The Sun has been up for a while now, so stretch your arms, drink a big glass of water and get ready for a really great day ahead.",
        "Every morning is a fresh start, and I promise that the snooze button has never once helped anyone in the world become the person they really want to be someday.",
        "Somewhere in Paris a baker is pulling warm bread out of the oven right now, and somewhere in your kitchen a cup of Coffee is waiting for you to get up.",
        "Your future self is begging you to stand up, open the curtains and let the Morning light in, because Today is not going to wait for you to feel ready.",
        "Champions like Serena Williams did not hit snooze every single day. They got up early, trained hard and won one small battle at a time, and you can too.",
        "Monday is a brand new chance to be on time for work, to eat a real breakfast and to make your Future Self proud of the choices you made this morning.",
        "A sleepy brain types slowly and makes silly mistakes, but an Awake brain can finish this whole sentence, capital letters included, in well under one minute flat.",
        "If you can type this entire sentence without a single mistake, then I am fairly sure that you are definitely Awake enough to put both feet on the floor now.",
        "The best part of waking up early on a Saturday is having extra time for pancakes, music and quiet thoughts before the rest of the world gets loud and busy.",
        "Put both feet on the floor, take three deep breaths and remember exactly why you set this alarm last night, because Yesterday you had a very good reason for it.",
        "Somewhere a dog named Max is waiting for his walk, a plant on the window needs water, and your whole day is waiting for you to finally show up for it.",
        "Morning light tells your body that it is time to wake up, so open a window or step outside on the balcony as soon as you finish typing this sentence.",
        "Big goals are built in the quiet early hours while everyone else in New York is still asleep and hitting the snooze button again and again and again.",
        "This alarm will keep ringing until every single word is correct, Capitals included, so focus your eyes, slow down a little and keep typing very carefully until the end.",
        "Nobody has ever said that they regret getting up on time, but plenty of people at the Office regret being late for something important that they could not get back.",
        "Wake up, wash your face with cold water, brush your teeth and get dressed, because I have a strong feeling that Today is going to be a really good one.",
        "The early bird catches the worm, but the second mouse gets the cheese, so this Friday try to be both clever and early, and you will win the whole day.",
        "A glass of cold water, ten deep breaths and a short walk around the room can turn a sleepy Tuesday morning into a sharp, focused and productive one in minutes.",
        "Last night You promised yourself that you would wake up on time and start strong, so right now is the moment to keep that promise and get out of bed.",
        "Typing this long sentence is still much easier than explaining to your Boss on Wednesday morning exactly why you were late to the big meeting again this week.",
    ]
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        TypeSentenceMission {}
    }
    .preferredColorScheme(.dark)
}
