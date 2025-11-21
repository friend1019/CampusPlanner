import Foundation

// 요일
enum DayOfWeek: Int, CaseIterable, Identifiable, Codable {   // ← Codable
    case monday = 1
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday
    case sunday

    var id: Int { rawValue }

    var shortKorean: String {
        switch self {
        case .monday: return "월"
        case .tuesday: return "화"
        case .wednesday: return "수"
        case .thursday: return "목"
        case .friday: return "금"
        case .saturday: return "토"
        case .sunday: return "일"
        }
    }
}

// 전공 / 교양 구분
enum CourseCategory: String, CaseIterable, Identifiable, Codable {   // ← Codable
    case major = "전공"
    case general = "교양"
    case other = "기타"

    var id: String { rawValue }
}

// 한 개의 강의(시간표 칸 1개)
struct Course: Identifiable, Codable {
    let id: UUID
    var name: String          // 과목명
    var professor: String
    var day: DayOfWeek        // 요일
    var startMinutes: Int     // 하루 기준 분 단위 (예: 9:00 → 540)
    var endMinutes: Int
    var room: String
    var category: CourseCategory
    
    init(
        id: UUID = UUID(),
        name: String,
        professor: String,
        day: DayOfWeek,
        startMinutes: Int,
        endMinutes: Int,
        room: String,
        category: CourseCategory
    ) {
        self.id = id
        self.name = name
        self.professor = professor
        self.day = day
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.room = room
        self.category = category
    }
    
    /// "09:00 ~ 10:15" 형태 문자열
    var timeRangeString: String {
        "\(minutesToTime(startMinutes)) ~ \(minutesToTime(endMinutes))"
    }
    
    private func minutesToTime(_ m: Int) -> String {
        let h = m / 60
        let min = m % 60
        return String(format: "%02d:%02d", h, min)
    }
}

extension Course {
    /// 앱 테스트용 내 시간표 예시
    static var sampleMyCourses: [Course] {
        [
            Course(
                name: "운영체제",
                professor: "홍길동",
                day: .monday,
                startMinutes: 9 * 60,
                endMinutes: 10 * 60 + 15,
                room: "공대 302",
                category: .major
            ),
            Course(
                name: "자료구조",
                professor: "김교수",
                day: .wednesday,
                startMinutes: 13 * 60,
                endMinutes: 14 * 60 + 15,
                room: "공대 201",
                category: .major
            ),
            Course(
                name: "글쓰기",
                professor: "이교수",
                day: .tuesday,
                startMinutes: 15 * 60,
                endMinutes: 16 * 60 + 15,
                room: "인문관 101",
                category: .general
            )
        ]
            .sorted { lhs, rhs in
                if lhs.day.rawValue == rhs.day.rawValue {
                    return lhs.startMinutes < rhs.startMinutes
                } else {
                    return lhs.day.rawValue < rhs.day.rawValue
                }
            }
    }
}
