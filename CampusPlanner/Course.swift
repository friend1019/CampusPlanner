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

extension DayOfWeek {
    /// "월", "화", "수" 같은 한 글자로 초기화
    init?(koreanShort: Character) {
        switch koreanShort {
        case "월": self = .monday
        case "화": self = .tuesday
        case "수": self = .wednesday
        case "목": self = .thursday
        case "금": self = .friday
        case "토": self = .saturday
        case "일": self = .sunday
        default:
            return nil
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
    var credit: Int?
    var masterId: String?
    
    init(
        id: UUID = UUID(),
        name: String,
        professor: String,
        day: DayOfWeek,
        startMinutes: Int,
        endMinutes: Int,
        room: String,
        category: CourseCategory,
        credit: Int? = nil,
        masterId: String? = nil
    ) {
        self.id = id
        self.name = name
        self.professor = professor
        self.day = day
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.room = room
        self.category = category
        self.credit = credit
        self.masterId = masterId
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

/// 한 과목의 "요일 및 교시"를 분 단위 시간으로 바꾼 결과
struct ParsedCourseSlot {
    let day: DayOfWeek
    let startMinutes: Int
    let endMinutes: Int
}

/// "화1, 2, 3 목4, 5" 같은 문자열을
/// [ParsedCourseSlot]으로 변환
///
///  - "화1, 2, 3"   → 화요일 1~3교시 하나의 긴 블록
///  - "수9, 10, 11, 12, 13, 14" → 수요일 9~14교시 하나의 긴 블록
///  - "화1, 2 목4, 5" → 화요일 블록 1개, 목요일 블록 1개
func parseCourseTimeString(_ raw: String) -> [ParsedCourseSlot] {
    // 공백 제거해서 "수9,10,11,12,13,14" 형태로 압축
    let compact = raw.filter { !$0.isWhitespace }

    var slots: [ParsedCourseSlot] = []
    var currentDay: DayOfWeek? = nil
    var buffer = ""   // 현재 요일에 대한 "1,2,3" 같은 교시 문자열

    for ch in compact {
        if "월화수목금토일".contains(ch) {
            // 이전 day + buffer 처리
            if let day = currentDay, !buffer.isEmpty {
                slots.append(contentsOf: parsePeriods(buffer, for: day))
            }
            // 새로운 요일 시작
            currentDay = DayOfWeek(koreanShort: ch)
            buffer = ""
        } else {
            buffer.append(ch)
        }
    }

    // 마지막 day + buffer 처리
    if let day = currentDay, !buffer.isEmpty {
        slots.append(contentsOf: parsePeriods(buffer, for: day))
    }

    // 🔹 같은 요일의 30분짜리 조각들을 연속 구간별로 합쳐서 긴 블록으로
    return mergeSlots(slots)
}

/// "1,2,3" 혹은 "1-3,5" 같은 교시 문자열을
/// 주어진 요일 DayOfWeek 기준으로 여러 Slot으로 변환
private func parsePeriods(_ periodString: String, for day: DayOfWeek) -> [ParsedCourseSlot] {
    // "1,2,3" / "1-3,5" / "1~3" 같은 케이스 대응
    let cleaned = periodString
        .replacingOccurrences(of: "교시", with: "")
        .replacingOccurrences(of: "시", with: "")

    let parts = cleaned.split(separator: ",")
    var result: [ParsedCourseSlot] = []

    for partSub in parts {
        let part = partSub.trimmingCharacters(in: .whitespaces)
        if part.isEmpty { continue }

        if part.contains("-") || part.contains("~") {
            // 예: "1-3" / "9~12"
            let separators = CharacterSet(charactersIn: "-~")
            let nums = part
                .components(separatedBy: separators)
                .compactMap { Int($0) }
                .sorted()

            if let first = nums.first, let last = nums.last {
                let start = minutesFromPeriod(first)
                let end = minutesFromPeriod(last + 1)   // 끝 교시 다음 교시 시작
                result.append(ParsedCourseSlot(day: day, startMinutes: start, endMinutes: end))
            }
        } else if let n = Int(part) {
            // 단일 교시 "9" → 9~10교시(30분)로 처리
            let start = minutesFromPeriod(n)
            let end = minutesFromPeriod(n + 1)
            result.append(ParsedCourseSlot(day: day, startMinutes: start, endMinutes: end))
        }
    }

    return result
}

/// 같은 요일의 30분짜리 slot들을
/// 연속된 구간 단위로 합쳐서 긴 블록으로 만든다.
private func mergeSlots(_ slots: [ParsedCourseSlot]) -> [ParsedCourseSlot] {
    // 요일 → 시작시간 순으로 정렬
    let sorted = slots.sorted { lhs, rhs in
        if lhs.day.rawValue == rhs.day.rawValue {
            return lhs.startMinutes < rhs.startMinutes
        } else {
            return lhs.day.rawValue < rhs.day.rawValue
        }
    }

    var merged: [ParsedCourseSlot] = []

    for slot in sorted {
        if var last = merged.last,
           last.day == slot.day,
           // 바로 이어지거나(==) 살짝 겹치는 경우(>)까지 하나로 합침
           last.endMinutes >= slot.startMinutes {

            last = ParsedCourseSlot(
                day: last.day,
                startMinutes: last.startMinutes,
                endMinutes: max(last.endMinutes, slot.endMinutes)
            )
            merged[merged.count - 1] = last
        } else {
            merged.append(slot)
        }
    }

    return merged
}

/// 1교시 → 09:30, 2교시 → 10:00 … 의 시작 시간을 "분"으로 변환
///
///  - 1교시: 09:30  (540 + 30)
///  - 2교시: 10:00  (540 + 60)
///  - ...
///  - 9교시: 13:30  (540 + 270)
private func minutesFromPeriod(_ period: Int) -> Int {
    let baseHour = 9   // 9시 기준
    return baseHour * 60 + period * 30
}
