import SwiftUI

struct TaskFormView: View {

    @Environment(\.dismiss) private var dismiss

    // 상위에서 받아올 콜백
    let onSave: (Task) -> Void

    // 폼 입력값 상태
    @State private var title: String = ""
    @State private var courseName: String = ""
    @State private var type: TaskType = .assignment
    @State private var dueDate: Date = .now
    @State private var note: String = ""

    var body: some View {
        Form {
            Section("기본 정보") {
                TextField("과제/시험 이름", text: $title)
                TextField("과목명", text: $courseName)

                Picker("종류", selection: $type) {
                    ForEach(TaskType.allCases) { t in
                        Text(t.rawValue).tag(t)
                    }
                }

                DatePicker(
                    "마감/시험 날짜",
                    selection: $dueDate,
                    displayedComponents: [.date]
                )
            }

            Section("메모") {
                TextField("메모 (선택)", text: $note, axis: .vertical)
            }
        }
        .navigationTitle("일정 추가")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("취소") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("저장") {
                    save()
                }
                .disabled(title.isEmpty || courseName.isEmpty)
            }
        }
    }

    private func save() {
        let newTask = Task(
            title: title,
            courseName: courseName,
            type: type,
            dueDate: dueDate,
            note: note.isEmpty ? nil : note
        )

        onSave(newTask)
        dismiss()
    }
}

#Preview {
    NavigationStack {
        TaskFormView { _ in }
    }
}
