import SwiftUI

// 한 과목 안에서의 “시간 슬롯” 입력용
struct TimeSlotInput: Identifiable {
    let id = UUID()
    var day: DayOfWeek
    var startTime: Date
    var endTime: Date
}

struct CourseFormView: View {
    @Environment(\.dismiss) private var dismiss

    let existingCourses: [Course]
    let selectedCourse: CourseMaster?        // 🔹 검색에서 고른 과목 정보
    let onSave: ([Course]) -> Void

    // ⬇️ 이 세 줄은 “초기값 없이” 선언해두고, init에서 채울 거야
    @State private var name: String
    @State private var professor: String
    @State private var category: CourseCategory
    @State private var room: String = ""

    // 시간 슬롯들 (최소 1개)
    @State private var slots: [TimeSlotInput] = [
        TimeSlotInput(
            day: .monday,
            startTime: Calendar.current.date(
                bySettingHour: 9, minute: 0, second: 0, of: Date()
            ) ?? Date(),
            endTime: Calendar.current.date(
                bySettingHour: 10, minute: 0, second: 0, of: Date()
            ) ?? Date()
        )
    ]

    // 겹침 경고용
    @State private var showOverlapAlert = false
    @State private var overlapMessage = ""

    // 자주 쓰는 요일 배열
    private let weekdays: [DayOfWeek] = [.monday, .tuesday, .wednesday, .thursday, .friday]
    
    init(
        existingCourses: [Course],
        selectedCourse: CourseMaster? = nil,
        onSave: @escaping ([Course]) -> Void
    ) {
        self.existingCourses = existingCourses
        self.selectedCourse = selectedCourse
        self.onSave = onSave

        if let master = selectedCourse {
            // 🔹 검색에서 과목을 골랐다면 → 그 정보로 미리 채워주기
            _name = State(initialValue: master.name)
            _professor = State(initialValue: master.professor)
            _category = State(initialValue: master.category)
        } else {
            // 🔹 직접 입력해서 추가하는 경우(검색 없이) → 기본값
            _name = State(initialValue: "")
            _professor = State(initialValue: "")
            _category = State(initialValue: .major)
        }
    }

    var body: some View {
        Form {
            courseInfoSection
            timeSlotsSection
        }
        .navigationTitle("강의 추가")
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
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .alert("시간이 겹치는 강의가 있어요", isPresented: $showOverlapAlert) {
            Button("확인", role: .cancel) { }
        } message: {
            Text(overlapMessage)
        }
    }

    // MARK: - 섹션 분리해서 컴파일러 부담 줄이기

    private var courseInfoSection: some View {
        Section("강의 정보") {
            TextField("과목명", text: $name)
            TextField("담당 교수", text: $professor)
            TextField("강의실", text: $room)

            Picker("구분", selection: $category) {
                ForEach(CourseCategory.allCases) { c in
                    Text(c.rawValue).tag(c)
                }
            }
        }
    }

    private var timeSlotsSection: some View {
        Section("시간") {
            ForEach(Array(slots.indices), id: \.self) { index in
                SlotRowView(
                    index: index,
                    slot: $slots[index],
                    canDelete: slots.count > 1,
                    weekdays: weekdays
                ) {
                    slots.remove(at: index)
                }
            }

            Button {
                addTimeSlot()
            } label: {
                Label("시간 추가", systemImage: "plus.circle")
            }
        }
    }

    // MARK: - 슬롯 추가

    private func addTimeSlot() {
        if let last = slots.last {
            let cal = Calendar.current
            // 마지막 슬롯 기준 1시간 뒤 기본값
            let newStart = cal.date(byAdding: .hour, value: 1, to: last.startTime) ?? last.startTime
            let newEnd = cal.date(byAdding: .hour, value: 1, to: last.endTime) ?? last.endTime

            slots.append(
                TimeSlotInput(
                    day: last.day,
                    startTime: newStart,
                    endTime: newEnd
                )
            )
        }
    }

    // MARK: - 저장 로직 (30분 단위 + 겹침 체크)

    private func save() {
        let cal = Calendar.current

        struct SlotNorm {
            var day: DayOfWeek
            var start: Int    // 분
            var end: Int
        }

        // 1) 슬롯들을 “요일 + 분단위(30분 단위로 반올림)”로 정규화
        var normalized: [SlotNorm] = []

        for slot in slots {
            let start = toRounded30Minutes(cal, date: slot.startTime)
            var end = toRounded30Minutes(cal, date: slot.endTime)

            // 최소 30분 유지
            if end <= start {
                end = start + 30
            }

            normalized.append(SlotNorm(day: slot.day, start: start, end: end))
        }

        // 2) 같은 과목 안 슬롯끼리 겹치는지 체크
        for i in 0..<normalized.count {
            for j in (i + 1)..<normalized.count {
                let a = normalized[i]
                let b = normalized[j]
                if a.day == b.day && isOverlap(aStart: a.start, aEnd: a.end, bStart: b.start, bEnd: b.end) {
                    overlapMessage = "같은 과목 안에서 시간 \(i + 1)과 시간 \(j + 1)의 시간이 겹칩니다."
                    showOverlapAlert = true
                    return
                }
            }
        }

        // 3) 기존 시간표와 겹치는지 체크
        for slot in normalized {
            for course in existingCourses {
                if course.day == slot.day &&
                    isOverlap(
                        aStart: slot.start,
                        aEnd: slot.end,
                        bStart: course.startMinutes,
                        bEnd: course.endMinutes
                    ) {
                    overlapMessage = """
                    \(slot.day.shortKorean)요일 \(minutesToString(slot.start)) ~ \(minutesToString(slot.end)) 시간대에 이미 \(course.name)가 있습니다.
                    """
                    showOverlapAlert = true
                    return
                }
            }
        }

        // 4) 실제 Course 배열 생성
        let courses: [Course] = normalized.map { norm in
            Course(
                name: name,
                professor: professor,
                day: norm.day,
                startMinutes: norm.start,
                endMinutes: norm.end,
                room: room,
                category: category
            )
        }

        onSave(courses)
        dismiss()
    }

    // MARK: - Helper

    /// Date → 분 단위(30분 단위로 아래 방향 반올림)
    private func toRounded30Minutes(_ cal: Calendar, date: Date) -> Int {
        let comps = cal.dateComponents([.hour, .minute], from: date)
        let h = comps.hour ?? 0
        let m = comps.minute ?? 0
        let total = h * 60 + m
        let rounded = (total / 30) * 30   // 0~29 → 0, 30~59 → 30
        return rounded
    }

    /// [start, end) 구간 겹침 여부
    private func isOverlap(aStart: Int, aEnd: Int, bStart: Int, bEnd: Int) -> Bool {
        return aStart < bEnd && aEnd > bStart
    }

    /// "09:30" 형태 문자열
    private func minutesToString(_ m: Int) -> String {
        let h = m / 60
        let min = m % 60
        return String(format: "%02d:%02d", h, min)
    }
}

// MARK: - 슬롯 1줄 서브뷰

struct SlotRowView: View {
    let index: Int
    @Binding var slot: TimeSlotInput
    let canDelete: Bool
    let weekdays: [DayOfWeek]
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("시간 \(index + 1)")
                .font(.subheadline)
                .bold()

            Picker("요일", selection: $slot.day) {
                ForEach(weekdays) { d in
                    Text(d.shortKorean).tag(d)
                }
            }

            DatePicker(
                "시작 시간",
                selection: $slot.startTime,
                displayedComponents: .hourAndMinute
            )

            DatePicker(
                "끝 시간",
                selection: $slot.endTime,
                displayedComponents: .hourAndMinute
            )

            if canDelete {
                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Label("이 시간 삭제", systemImage: "trash")
                            .font(.caption)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        CourseFormView(existingCourses: []) { _ in }
    }
}
