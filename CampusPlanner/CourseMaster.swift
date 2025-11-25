import Foundation

/// 엑셀/JSON에서 로드한 전공/교양 과목 정보
struct CourseMaster: Identifiable, Codable {
    let id: String
    let name: String
    let professor: String
    let category: CourseCategory        // .major / .general / .other

    let department: String?
    let year: String?
    let credit: Int?

    let generalType: String?           // 교양필수 / 교양선택
    let gyoyangCategory: String?       // 공통교양 / 1영역(...) / 본교사이버강좌 ...

    let room: String?                  // 🔹 "강의실"
    let time: String?                  // 🔹 "요일 및 교시" (예: "화1, 2, 3")

    var searchableText: String {
        [
            name,
            professor,
            department ?? "",
            year ?? "",
            generalType ?? "",
            gyoyangCategory ?? "",
            time ?? ""
        ]
        .joined(separator: " ")
        .lowercased()
    }
}


/// 전공 + 교양 JSON을 모두 읽어오는 로더
enum CourseMasterLoader {

    /// 개별 JSON 파일 하나 로드
    private static func loadFile(named name: String) -> [CourseMaster] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            print("\(name).json 파일을 찾을 수 없습니다.")
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([CourseMaster].self, from: data)
            print("\(name).json 로드 성공, 개수: \(decoded.count)")
            return decoded
        } catch {
            print("\(name).json 디코딩 실패:", error)
            return []
        }
    }

    /// 전공 + 교양 JSON 합쳐서 중복 제거한 배열 반환
    static func load() -> [CourseMaster] {
        var result: [CourseMaster] = []

        // 전공용 JSON (파일 이름에 맞게 수정 필요하면 여기)
        result += loadFile(named: "courses_master")

        // 교양용 JSON
        result += loadFile(named: "courses_gyoyang")

        // id 기준 중복 제거
        var seen = Set<String>()
        let unique = result.filter { course in
            if seen.contains(course.id) {
                return false
            } else {
                seen.insert(course.id)
                return true
            }
        }

        print("최종 과목 개수(전공+교양): \(unique.count)")
        return unique
    }
}
