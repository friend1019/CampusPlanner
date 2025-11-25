import SwiftUI

struct DdayListView: View {

    @State private var tasks: [Task]
    @State private var showingAddForm = false

    private let storageKey = "ddayTasks"

    init() {
        if let data = UserDefaults.standard.data(forKey: "ddayTasks") {
            let decoded = try? JSONDecoder().decode([Task].self, from: data)
            _tasks = State(initialValue: decoded ?? Task.sample)
        } else {
            _tasks = State(initialValue: Task.sample)
        }
    }

    private func saveTasks() {
        if let data = try? JSONEncoder().encode(tasks) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if tasks.isEmpty {
                    ContentUnavailableView(
                        "등록된 일정이 없어요",
                        systemImage: "calendar.badge.plus",
                        description: Text("오른쪽 위 + 버튼을 눌러 과제나 시험을 추가해보세요.")
                    )
                } else {
                    List {
                        ForEach(tasks) { task in
                            TaskRow(task: task)
                        }
                        .onDelete(perform: deleteTask)
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("D-Day 일정")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddForm = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showingAddForm) {
                NavigationStack {
                    TaskFormView { newTask in
                        tasks.append(newTask)
                        tasks.sort { $0.dueDate < $1.dueDate }
                        saveTasks()
                    }
                }
            }
        }
    }

    private func deleteTask(at offsets: IndexSet) {
        tasks.remove(atOffsets: offsets)
        saveTasks()
    }
}

struct TaskRow: View {
    let task: Task

    // ✅ 한국어 날짜 + 요일 (예: 2025년 11월 25일 (화))
    private static let koDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy년 M월 d일 (E)"
        return f
    }()

    private var dueDateKoreanWithWeekday: String {
        Self.koDateFormatter.string(from: task.dueDate)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.headline)

                Text(task.courseName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(task.type.rawValue)
                    .font(.caption)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.thinMaterial)
                    .clipShape(Capsule())
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(task.ddayString())
                    .font(.title3)
                    .bold()

                Text(dueDateKoreanWithWeekday)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        DdayListView()
    }
}
