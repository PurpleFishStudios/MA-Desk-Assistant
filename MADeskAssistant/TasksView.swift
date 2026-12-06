import SwiftUI

struct TasksView: View {
    @Bindable var assistant: AssistantViewModel
    @State private var newTaskTitle = ""
    @State private var isSelectingTasks = false
    @State private var selectedTaskIDs = Set<UUID>()
    @State private var pendingTaskDeletionIDs = Set<UUID>()
    @State private var showTaskDeleteConfirmation = false

    private var incompleteTasks: [DeskTask] {
        assistant.tasks.filter { !$0.isComplete }
    }

    private var completedTasks: [DeskTask] {
        assistant.tasks.filter { $0.isComplete }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            addTaskBar
            taskSelectionControls
            taskList
        }
        .deskColumn(maxWidth: 820)
        .frame(maxHeight: .infinity, alignment: .top)
        .navigationTitle("Tasks")
        .confirmationDialog(
            "Permanently delete \(pendingTaskDeletionIDs.count) task\(pendingTaskDeletionIDs.count == 1 ? "" : "s")?",
            isPresented: $showTaskDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete \(pendingTaskDeletionIDs.count) Task\(pendingTaskDeletionIDs.count == 1 ? "" : "s")", role: .destructive) {
                deletePendingTasks()
            }
            Button("Cancel", role: .cancel) {
                pendingTaskDeletionIDs.removeAll()
            }
        } message: {
            Text("This cannot be undone. Both active and completed tasks can be deleted.")
        }
    }

    private var header: some View {
        DeskScreenHeader(
            title: "Task Workspace",
            subtitle: "\(incompleteTasks.count) task\(incompleteTasks.count == 1 ? "" : "s") remaining",
            systemImage: "checklist"
        )
    }

    // MARK: Add bar (Figma: glass input capsule with the action inside)

    private var canAddTask: Bool {
        !newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var addTaskBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle")
                .font(.system(size: 18))
                .foregroundStyle(DeskTheme.accent)
                .accessibilityHidden(true)

            TextField("Add a new task", text: $newTaskTitle)
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .onSubmit { addTask() }

            Button {
                addTask()
            } label: {
                Label("Add Task", systemImage: "plus")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(canAddTask ? Color.black.opacity(0.8) : .white.opacity(0.45))
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(canAddTask ? DeskTheme.accent : DeskTheme.raisedFill, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canAddTask)
        }
        .padding(.leading, 16)
        .padding(.trailing, 7)
        .frame(height: 46)
        .background(DeskTheme.cardFill, in: Capsule())
        .overlay(Capsule().strokeBorder(DeskTheme.cardStroke))
    }

    // MARK: Selection controls (glass capsule buttons)

    private var taskSelectionControls: some View {
        // Wraps onto a second line on iPhone while selecting several tasks.
        DeskWrapStack(spacing: 10) {
            Button(isSelectingTasks ? "Done Selecting" : "Select Multiple") {
                isSelectingTasks.toggle()
                if !isSelectingTasks { selectedTaskIDs.removeAll() }
            }
            .buttonStyle(DeskCapsuleButtonStyle())
            .disabled(assistant.tasks.isEmpty)

            if isSelectingTasks {
                Button("Select All") {
                    selectedTaskIDs = Set(assistant.tasks.map(\.id))
                }
                .buttonStyle(DeskCapsuleButtonStyle())

                Button("Delete Selected (\(selectedTaskIDs.count))", role: .destructive) {
                    requestTaskDeletion(selectedTaskIDs)
                }
                .buttonStyle(DeskCapsuleButtonStyle(tint: DeskTheme.warning))
                .disabled(selectedTaskIDs.isEmpty)
            }
        }
    }

    // MARK: List (glass rows on a clear list, so swipe and context menus keep working)

    private var taskList: some View {
        // Section titles are drawn as ordinary clear rows (not List section
        // headers), so macOS does not paint a gray band behind them.
        List {
            sectionHeader("To Do", count: incompleteTasks.count)
            if incompleteTasks.isEmpty {
                emptyRow("No unfinished tasks. Nice work.")
            } else {
                ForEach(incompleteTasks) { task in
                    taskRow(task)
                }
            }

            // Completed only appears once something is completed.
            if !completedTasks.isEmpty {
                sectionHeader("Completed", count: completedTasks.count)
                    .padding(.top, 10)
                ForEach(completedTasks) { task in
                    taskRow(task)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 44)
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text("\(count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DeskTheme.accent)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(DeskTheme.selectedFill, in: Capsule())
            Spacer()
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 0))
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background(DeskTheme.cardFill.opacity(0.6), in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
    }

    private func taskRow(_ task: DeskTask) -> some View {
        let isSelected = selectedTaskIDs.contains(task.id)
        let shape = RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)

        return HStack(spacing: 12) {
            if isSelectingTasks {
                Button {
                    toggleSelection(for: task.id)
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18))
                        .foregroundStyle(isSelected ? DeskTheme.accent : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Select \(task.title) for deletion")
            }

            Button {
                if isSelectingTasks {
                    toggleSelection(for: task.id)
                } else {
                    assistant.toggleTask(task)
                }
            } label: {
                HStack(spacing: 12) {
                    // While selecting, only the selection circle is shown.
                    if !isSelectingTasks {
                        Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 18))
                            .foregroundStyle(task.isComplete ? .green : DeskTheme.accent.opacity(0.8))
                    }
                    Text(task.title)
                        .strikethrough(task.isComplete)
                        .foregroundStyle(task.isComplete ? .secondary : .primary)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Delete Task", role: .destructive) {
                    requestTaskDeletion([task.id])
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(isSelected ? DeskTheme.selectedFill : DeskTheme.cardFill, in: shape)
        .overlay(shape.strokeBorder(isSelected ? DeskTheme.accent.opacity(0.6) : DeskTheme.cardStroke))
        .opacity(task.isComplete ? 0.75 : 1)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", role: .destructive) {
                requestTaskDeletion([task.id])
            }
        }
    }

    private func addTask() {
        let trimmedTitle = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        assistant.tasks.append(DeskTask(title: trimmedTitle))
        assistant.saveTasks()
        assistant.responseText = "Added task: \(trimmedTitle)."
        assistant.characterState = .happy
        newTaskTitle = ""
    }

    private func toggleSelection(for id: UUID) {
        if !selectedTaskIDs.insert(id).inserted {
            selectedTaskIDs.remove(id)
        }
    }

    private func requestTaskDeletion(_ ids: Set<UUID>) {
        let existingIDs = Set(assistant.tasks.map(\.id))
        let matchingIDs = ids.intersection(existingIDs)
        guard !matchingIDs.isEmpty else { return }
        pendingTaskDeletionIDs = matchingIDs
        showTaskDeleteConfirmation = true
    }

    private func deletePendingTasks() {
        let ids = pendingTaskDeletionIDs
        guard !ids.isEmpty else { return }
        assistant.tasks.removeAll { ids.contains($0.id) }
        assistant.saveTasks()
        selectedTaskIDs.subtract(ids)
        pendingTaskDeletionIDs.removeAll()
        assistant.responseText = "Deleted \(ids.count) task\(ids.count == 1 ? "" : "s")."
        assistant.characterState = .idle
        if assistant.tasks.isEmpty {
            isSelectingTasks = false
            selectedTaskIDs.removeAll()
        }
    }
}

#Preview {
    TasksView(assistant: AssistantViewModel())
        .deskScreen()
        .preferredColorScheme(.dark)
}
