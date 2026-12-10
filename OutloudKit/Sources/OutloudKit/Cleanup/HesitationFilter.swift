import Foundation

/// Removes hesitation sounds before the transcript reaches the cleanup model.
///
/// Only sounds that are never English words — "uh", "um", "er", "hmm" — are removed here, with
/// the commas the transcription set around them. Fillers that can carry meaning ("like",
/// "you know", "also", "oh") are left to the model, which sees the context. The sounds are
/// the filled pauses of Switchboard's annotation guide ("uh", "um") and their common spellings.
public enum HesitationFilter {
    static let sounds: Set<String> = [
        "uh", "uhh", "uhm", "um", "umm", "er", "erm", "hmm", "hm", "mm", "mhm",
    ]

    public static func apply(to text: String) -> String {
        var kept: [String] = []
        var capitalizeNext = false
        for token in text.split(separator: " ", omittingEmptySubsequences: true) {
            let word = token.trimmingCharacters(in: .punctuationCharacters).lowercased()
            let startsSentence = kept.last.map(endsSentence) ?? true
            guard sounds.contains(word) else {
                if capitalizeNext, let first = token.first, first.isLowercase {
                    kept.append(first.uppercased() + token.dropFirst())
                } else {
                    kept.append(String(token))
                }
                capitalizeNext = false
                continue
            }
            if startsSentence {
                // Drop the comma that set the filler off: "… so eine., also da" → "… so eine. Da"
                if let previous = kept.popLast() {
                    kept.append(previous.trimmingCharacters(in: [","]))
                }
                capitalizeNext = true
            } else if let last = token.last, ".!?".contains(last), let previous = kept.popLast() {
                // Keep a sentence end the sound carried, e.g. "… um."
                kept.append(previous.trimmingCharacters(in: [","]) + String(last))
                capitalizeNext = true
            }
        }
        var result = kept.joined(separator: " ")
        while result.contains(", ,") { result = result.replacingOccurrences(of: ", ,", with: ",") }
        result = result.replacingOccurrences(of: ",,", with: ",")
        for mark in [".", "?", "!"] {
            result = result.replacingOccurrences(of: ",\(mark)", with: mark)
        }
        if result.hasPrefix(",") { result.removeFirst() }
        return result.trimmingCharacters(in: .whitespaces)
    }

    /// Whether a word ends a sentence, also where the transcription set a comma after the mark.
    private static func endsSentence(_ word: String) -> Bool {
        word.trimmingCharacters(in: [","]).last.map { ".!?".contains($0) } ?? false
    }
}
