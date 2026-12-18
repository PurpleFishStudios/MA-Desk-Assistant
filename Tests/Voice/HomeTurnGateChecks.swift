// swiftc MADeskAssistant/{DeskAudioSession,HomeSpeech}.swift Tests/Voice/HomeTurnGateChecks.swift -o /tmp/ma-gate && /tmp/ma-gate
@main
struct HomeTurnGateChecks {
    static func main() {
        let gate = HomeTurnGate(threshold: -42)
        precondition(!gate.accepts(-55, duration: 0.1))
        precondition(gate.accepts(-31, duration: 0.1))
        precondition(gate.accepts(-54, duration: 0.1))
        for _ in 1...7 { _ = gate.accepts(-60, duration: 0.1) }
        precondition(!gate.accepts(-55, duration: 0.1))
        precondition(gate.accepts(-32, duration: 0.1))
        precondition(!HomeTurnGate(threshold: -25).accepts(-32, duration: 0.1))
        print("6 gate checks passed")
    }
}
