@main
struct PulseChecks {
    static func main() {
        for input in [" Hey, Pulse! ", "What’s your name?", "Who are you?"] {
            precondition(Pulse.casualReply(to: input)?.contains("Pulse") == true)
        }
        for input in ["Thanks!", "Tell me a dad joke.", "Tell me a joke", "Tell me a pun", "Please tell me a joke", "Tell me a joke, please."] {
            precondition(Pulse.casualReply(to: input)?.isEmpty == false)
        }
        for input in ["", "pulse 82", "Hi Pulse, start a note", "No jokes about medication", "add task buy joke book", "check my note"] {
            precondition(Pulse.casualReply(to: input) == nil)
        }
        precondition(Pulse.voice.contains("You are Pulse") && Pulse.voice.contains("No jokes"))
        print("16 Pulse checks passed")
    }
}
