// From the repository root, run the production state rules without SwiftUI or the song parser.
// { sed -n '/^enum CharacterState:/,/^    static func requestedExpression/{ /static func requestedExpression/d; p; }' MADeskAssistant/ContentView.swift; echo '}'; cat Tests/Voice/TypingFace.swift; } | swift -
// A completed "how are you" reply should yield to the next draft.
let reactions: [CharacterState] = [.happy, .cute, .hearts, .confused, .angry, .shocked, .error, .alert]
let active: [CharacterState] = [.idle, .thinking, .speaking, .sleeping, .quiet, .listening, .humming, .refusal]
for state in reactions + active {
    precondition(state.resetsForTyping == reactions.contains(state), state.rawValue)
}
print("16 typing face checks passed")
