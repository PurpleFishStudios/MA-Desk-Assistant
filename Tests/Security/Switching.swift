let seed = CommandLine.arguments[1] == "seed"
if seed {
    DeskProfile.save([DeskProfile(id: "alpha", displayName: "Alpha"), DeskProfile(id: "beta", displayName: "Beta")])
    fixture.set(true, forKey: "deskReadReplies")
    let m = AssistantViewModel()
    precondition(!m.readReplies)
    m.readReplies = true
    m.tasks = [DeskTask(title: "Fictional A")]
    m.selectedUser = "Beta"
    precondition(!m.readReplies && m.tasks.isEmpty)
    m.tasks = [DeskTask(title: "Fictional B")]
    m.selectedUser = "Alpha"
    m.renameActiveProfile(to: "Alpha renamed")
    precondition(m.readReplies && m.activeProfileID == "alpha")
    try fixture.save()
} else {
    let m = AssistantViewModel()
    precondition(m.readReplies && m.tasks.map(\.title) == ["Fictional A"])
    var history = HomeChatThreads()
    let id = UUID(), owner = m.activeProfileID
    precondition(m.acceptsReply(for: owner, request: id, current: id))
    m.commandText = "Fictional draft"
    m.responseText = "Fictional answer"
    m.selectedUser = "Beta"
    precondition(!m.readReplies && m.tasks.map(\.title) == ["Fictional B"])
    precondition(m.commandText.isEmpty && m.responseText == AssistantViewModel.welcomeMessage)
    history.append(user: "fictional", reply: "stopped", profileID: owner, stopped: true)
    // Deliver the earlier completion after the switch, and again after cancellation.
    if m.acceptsReply(for: owner, request: id, current: id) {
        history.append(user: "late", reply: "A", profileID: m.activeProfileID)
    }
    precondition(history.turns(for: "beta").isEmpty && history.turns(for: owner).count == 1)
    m.selectedUser = "Alpha renamed"
    precondition(!m.acceptsReply(for: owner, request: id, current: nil))
    precondition(!m.acceptsReply(for: owner, request: id, current: UUID()))
    precondition(m.readReplies)
    m.addProfile(named: "Gamma")
    precondition(!m.readReplies && m.tasks.isEmpty)
    precondition(fixture.bool(forKey: "deskReadReplies"))
    print("PASS persisted voice, tasks, rename, switch, stopped and stale replies, silent new profile")
}
if !seed {
    let m = AssistantViewModel()
    m.profiles.append(DeskProfile(id: "alpha", displayName: "Duplicate"))
    let before = m.activeProfileID
    m.selectedUser = "Duplicate"
    guard m.activeProfileID == before && !m.readReplies else {
        print("FAIL ambiguous ID inherited another profile’s spoken replies")
        exit(1)
    }
    m.profiles[m.profiles.count - 1].id = " ALPHA "
    m.selectedUser = "Duplicate"
    precondition(m.activeProfileID == before && !m.readReplies)
    let count = m.profiles.count
    m.removeProfile(m.profiles.last!)
    precondition(m.profiles.count == count)
    print("PASS ambiguous owner cannot be selected or removed")
}
