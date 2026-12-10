import Testing

@testable import OutloudKit

struct HesitationFilterTests {
    @Test(arguments: [
        (
            "So, um, I just wanted to let you know that the meeting is, uh, tomorrow at 3.",
            "So, I just wanted to let you know that the meeting is, tomorrow at 3."
        ),
        ("Uh, no, scratch that, at 4 o'clock.", "No, scratch that, at 4 o'clock."),
        ("Well, erm, I wanted to say something.", "Well, I wanted to say something."),
        ("That is good, hm.", "That is good."),
        ("Um. Hello.", "Hello."),
        ("Well, uhm, maybe.", "Well, maybe."),
        ("Er, no, scratch that.", "No, scratch that."),
        ("so um the meeting is at three", "so the meeting is at three"),
    ])
    func removesHesitationSoundsAndTheirCommas(input: String, expected: String) {
        #expect(HesitationFilter.apply(to: input) == expected)
    }

    @Test func keepsFillersThatCanCarryMeaning() {
        let text = "I like it, you know, it is basically fine, oh yeah, and also cheap."
        #expect(HesitationFilter.apply(to: text) == text)
    }

    @Test func keepsAlsoAtTheStartOfASentence() {
        let text = "I bought the milk. Also, I picked up the parcel from the post office."
        #expect(HesitationFilter.apply(to: text) == text)
    }

    @Test func keepsWordsThatOnlyStartLikeASound() {
        let text = "The umbrella and the ermine arrive at eight, no, at nine."
        #expect(HesitationFilter.apply(to: text) == text)
    }
}
