// A completed "how are you" reply should yield to the next draft.
let reactions: [CharacterState] = [.curious, .excited, .embarrassed, .concerned, .hyperfocused, .happy, .cute, .hearts, .confused, .angry, .shocked, .error, .alert]
let active: [CharacterState] = [.idle, .thinking, .speaking, .sleeping, .quiet, .listening, .humming, .refusal]
for state in reactions + active {
    precondition(state.resetsForTyping == reactions.contains(state), state.rawValue)
}
for state in [CharacterState.curious, .excited, .embarrassed, .concerned, .hyperfocused] {
    precondition(CharacterState.requestedExpression(in: "Look \(state.rawValue)!") == state)
    precondition(CharacterState.requestedExpression(in: "Show me your \(state.rawValue) face") == state)
    precondition(CharacterState.requestedExpression(in: "Patient has a \(state.rawValue) face") == nil)
}
precondition(CharacterState.requestedExpression(in: "ready face") == .idle)
precondition(CharacterState.requestedExpression(in: "look really excited") == .excited)
print("21 typing and 17 expression checks passed")
