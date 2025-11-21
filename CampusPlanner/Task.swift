import Foundation

// 과제/시험 종류
enum TaskType: String, CaseIterable, Identifiable, Codable {   // ← Codable 추가
    case assignment = "과제"
    case exam = "시험"
    case presentation = "발표"
    case etc = "기타"
    
    var id: String { rawValue }
}

// D-Day에 들어갈 일정 한 개
struct Task: Identifiable, Codable {   // ← Codable 추가
    let id: UUID
    var title: String       // 과제/시험 이름
    var courseName: String  // 과목명
    var type: TaskType
    var dueDate: Date       // 마감/시험 날짜/시간
    var note: String?       // 메모 (선택)
    
    init(
        id: UUID = UUID(),
        title: String,
        courseName: String,
        type: TaskType,
        dueDate: Date,
        note: String? = nil
    ) {
        self.id = id
        self.title = title
        self.courseName = courseName
        self.type = type
        self.dueDate = dueDate
        self.note = note
    }
    /// 오늘 기준 D-Day 문자열
    func ddayString(from baseDate: Date = .now) -> String {
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: baseDate)
        let startOfDue = cal.startOfDay(for: dueDate)
        
        let diff = cal.dateComponents([.day], from: startOfToday, to: startOfDue).day ?? 0
        
        switch diff {
        case 0:
            return "D-Day"
        case let d where d > 0:
            return "D-\(d)"
        default:
            return "D+\(abs(diff))"
        }
    }
}

extension Task {
    /// 앱 테스트용 더미 데이터
    static var sample: [Task] {
        let cal = Calendar.current
        let today = Date()
        
        return [
            Task(
                title: "운영체제 과제 2",
                courseName: "운영체제",
                type: .assignment,
                dueDate: cal.date(byAdding: .day, value: 2, to: today)!
            ),
            Task(
                title: "데이터베이스 시험",
                courseName: "데이터베이스",
                type: .exam,
                dueDate: cal.date(byAdding: .day, value: 7, to: today)!
            ),
            Task(
                title: "팀플 발표",
                courseName: "항공소프트웨어공학",
                type: .presentation,
                dueDate: cal.date(byAdding: .day, value: -1, to: today)! // 어제
            )
        ].sorted { $0.dueDate < $1.dueDate }
    }
}
