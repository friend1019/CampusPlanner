import SwiftUI
import UIKit

struct TimetableView: View {

    // MARK: - State

    @State private var myCourses: [Course]

    @State private var showingSearch = false              // 과목 검색 시트
    @State private var pendingCourseMaster: CourseMaster? // 선택한 과목
    @State private var pendingSlots: [ParsedCourseSlot] = []

    @State private var showAddConfirm = false             // "추가할까요?" 알림
    @State private var showConflictAlert = false          // "동일한 시간대..." 알림
    @State private var conflictMessage: String = ""       // 충돌 메시지 내용

    private let storageKey = "timetableCourses"

    // MARK: - Init

    init() {
        if let data = UserDefaults.standard.data(forKey: "timetableCourses"),
           let decoded = try? JSONDecoder().decode([Course].self, from: data) {
            _myCourses = State(initialValue: decoded)
        } else {
            _myCourses = State(initialValue: [])
        }
    }
    
    private func saveCourses() {
        if let data = try? JSONEncoder().encode(myCourses) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    // MARK: - 시간표 범위 (9:00 ~ 18:00)

    private let startHour = 9
    private let endHour = 18          // 18:00까지

    /// 시간 라벨용 (9,10,...,17)
    private var hours: [Int] {
        Array(startHour..<endHour)
    }

    /// 하루 전체 분 수 (9시~18시 → 9 * 60 = 540분)
    private var totalMinutesInDay: Int {
        (endHour - startHour) * 60
    }

    /// 기본 월~목 + 실제로 강의가 있는 금/토/일만 추가
    private var visibleDays: [DayOfWeek] {
        var base: [DayOfWeek] = [.monday, .tuesday, .wednesday, .thursday]
        let extras: [DayOfWeek] = [.friday, .saturday, .sunday]

        let usedExtras = extras.filter { extraDay in
            timetableCourses.contains(where: { $0.day == extraDay })
        }

        base.append(contentsOf: usedExtras)
        return base
    }

    /// 중복 블록을 제외한 학점 합계
    private var totalCredits: Int {
        var seenKeys = Set<String>()
        var total = 0

        for course in myCourses {
            let key = course.masterId ?? "\(course.name)|\(course.professor)"
            if seenKeys.contains(key) { continue }
            seenKeys.insert(key)
            total += course.credit ?? 0
        }

        return total
    }

    /// 사이버 강의만 추려낸 목록 (강의실이 URL/온라인 등인 경우)
    private var cyberCourses: [Course] {
        myCourses.filter { isCyberCourse($0) }
    }

    /// 사이버 강의가 아닌 목록 (시간표 그리드에 표시)
    private var timetableCourses: [Course] {
        myCourses.filter { !isCyberCourse($0) }
    }

    /// 시간표 영역 높이(스크롤 시에도 충분히 보이도록 최소값 설정)
    private var timetableHeight: CGFloat {
        let screenHeight = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .compactMap { $0.screen.bounds.height }
            .first ?? 800
        return max(screenHeight * 0.5, 500)   // 약 30% 축소
    }

    private func isCyberCourse(_ course: Course) -> Bool {
        let roomLower = course.room.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if roomLower.hasPrefix("http://") || roomLower.hasPrefix("https://") {
            return true
        }
        if roomLower == "cyber" || roomLower.contains("온라인") || roomLower.contains("사이버") {
            return true
        }

        let nameLower = course.name.lowercased()
        let cyberKeywords = [
            "ocu", "컨소시엄", "이러닝", "대전 충남", "대전충남",
            "지역사회와봉사", "지역 사회와 봉사", "차세대디스플레이"
        ]
        if cyberKeywords.contains(where: { nameLower.contains($0) }) {
            return true
        }

        return false
    }

    private var creditSummary: some View {
        HStack {
            Text("총 \(totalCredits)학점")
                .font(.subheadline)
                .bold()
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 8)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Group {
                if myCourses.isEmpty {
                    ContentUnavailableView(
                        "등록된 강의가 없어요",
                        systemImage: "calendar",
                        description: Text("오른쪽 위 + 버튼을 눌러 시간표에 강의를 추가해보세요.")
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            creditSummary

                            GeometryReader { geo in
                                // 가로 계산
                                let timeColumnWidth: CGFloat = 40
                                let rawTotalWidth = geo.size.width - timeColumnWidth - 16
                                let totalWidth = max(rawTotalWidth, 0)
                                let columnCount = max(visibleDays.count, 1)
                                let dayColumnWidth = totalWidth / CGFloat(columnCount)

                            // 세로 계산: "1분당 높이"로 처리
                            let headerHeight: CGFloat = 32
                            let verticalPadding: CGFloat = 16   // 상하 패딩 합
                            let rawAvailableHeight = geo.size.height - headerHeight - verticalPadding
                            let availableHeight = max(rawAvailableHeight, 0)

                            // 🔥 핵심: 1분이 차지하는 pt
                            let minuteHeight = max(
                                availableHeight / CGFloat(totalMinutesInDay),
                                0.2    // 너무 작아지는 것만 방지
                            )

                                HStack(alignment: .top, spacing: 0) {
                                    timeColumn(minuteHeight: minuteHeight)

                                    HStack(alignment: .top, spacing: 0) {
                                        ForEach(visibleDays) { day in
                                            dayColumn(
                                                for: day,
                                                columnWidth: dayColumnWidth,
                                                minuteHeight: minuteHeight,
                                                headerHeight: headerHeight
                                            )
                                        }
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.top, 8)
                            }
                            .frame(height: timetableHeight)

                            if !cyberCourses.isEmpty {
                                cyberSection
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .navigationTitle("시간표")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSearch = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
        }
        // MARK: - 과목 검색 시트
        .sheet(isPresented: $showingSearch) {
            NavigationStack {
                CourseSearchView { master in
                    showingSearch = false

                    // time 정보 없는 강의는 자동추가 불가
                    guard let rawTime = master.time, !rawTime.isEmpty else {
                        conflictMessage = "이 과목은 시간 정보가 없어 자동으로 추가할 수 없습니다."
                        showConflictAlert = true
                        return
                    }

                    let slots = parseCourseTimeString(rawTime)

                    guard !slots.isEmpty else {
                        conflictMessage = "이 과목의 시간 정보를 해석할 수 없어 자동으로 추가할 수 없습니다."
                        showConflictAlert = true
                        return
                    }

                    pendingCourseMaster = master
                    pendingSlots = slots
                    showAddConfirm = true
                }
            }
        }
        // MARK: - "추가할까요?" 알럿
        .alert("시간표에 추가할까요?", isPresented: $showAddConfirm) {
            Button("취소", role: .cancel) {
                pendingCourseMaster = nil
                pendingSlots = []
            }
            Button("추가") {
                handleConfirmAdd()
            }
        } message: {
            Text(confirmMessage())
        }
        // MARK: - 충돌 알럿
        .alert(conflictMessage, isPresented: $showConflictAlert) {
            Button("확인", role: .cancel) {}
        }
        .onAppear {
            sortCourses()
        }
    }

    // MARK: - 추가 확정 처리

    private func handleConfirmAdd() {
        guard let master = pendingCourseMaster else { return }
        let slots = pendingSlots

        var addedAny = false
        var conflictCount = 0

        for slot in slots {
            let newCourse = makeCourse(from: master, slot: slot)
            if hasConflict(with: newCourse) {
                conflictCount += 1
            } else {
                myCourses.append(newCourse)
                addedAny = true
            }
        }

        if addedAny {
            sortCourses()
            saveCourses()
        }

        // 대기 상태 초기화
        pendingCourseMaster = nil
        pendingSlots = []

        if conflictCount > 0 {
            conflictMessage = "동일한 시간대에 과목이 있습니다."
            showConflictAlert = true
        }
    }

    /// 기존 과목들과 시간 겹치는지 확인
    private func hasConflict(with candidate: Course) -> Bool {
        if isCyberCourse(candidate) { return false }
        return myCourses.contains { existing in
            if isCyberCourse(existing) { return false }
            guard existing.day == candidate.day else { return false }
            let start = max(existing.startMinutes, candidate.startMinutes)
            let end = min(existing.endMinutes, candidate.endMinutes)
            return start < end       // true면 겹침
        }
    }

    /// CourseMaster + 파싱된 시간 슬롯 → 실제 Course로 변환
    private func makeCourse(from master: CourseMaster, slot: ParsedCourseSlot) -> Course {
        Course(
            id: UUID(),
            name: master.name,
            professor: master.professor,
            day: slot.day,
            startMinutes: slot.startMinutes,
            endMinutes: slot.endMinutes,
            room: master.room ?? "",
            category: master.category,
            credit: master.credit,
            masterId: master.id
        )
    }

    // 강의 정렬 (요일 → 시작시간)
    private func sortCourses() {
        myCourses.sort { lhs, rhs in
            if lhs.day.rawValue == rhs.day.rawValue {
                return lhs.startMinutes < rhs.startMinutes
            } else {
                return lhs.day.rawValue < rhs.day.rawValue
            }
        }
    }

    // MARK: - 왼쪽 시간 컬럼

    private func timeColumn(minuteHeight: CGFloat) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            // 요일 헤더 높이 맞추기용 빈 공간
            Text("")
                .frame(height: 32)

            ForEach(hours, id: \.self) { hour in
                Text(String(format: "%02d:00", hour))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(height: minuteHeight * 60, alignment: .topTrailing)
            }
        }
        .frame(width: 40)
    }

    // MARK: - 요일 컬럼 하나

    private func dayColumn(
        for day: DayOfWeek,
        columnWidth: CGFloat,
        minuteHeight: CGFloat,
        headerHeight: CGFloat
    ) -> some View {
        let coursesForDay = timetableCourses.filter { $0.day == day }

        return VStack(spacing: 0) {
            // 요일 헤더
            Text(day.shortKorean)
                .font(.headline)
                .frame(height: headerHeight)

            ZStack(alignment: .top) {
                // 시간 격자 (1시간 단위)
                VStack(spacing: 0) {
                    ForEach(hours, id: \.self) { _ in
                        Rectangle()
                            .strokeBorder(Color.gray.opacity(0.2), lineWidth: 0.5)
                            .frame(height: minuteHeight * 60)
                    }
                }

                // 강의 블록들
                ForEach(coursesForDay, id: \.id) { course in
                    let offsetY = offset(for: course, minuteHeight: minuteHeight)
                    let height = blockHeight(for: course, minuteHeight: minuteHeight)

                    CourseBlock(course: course, fixedHeight: height)
                        .padding(.horizontal, 2)
                        .offset(y: offsetY)
                }
            }
        }
        .frame(width: columnWidth)
    }

    // MARK: - 위치/높이 계산 (1분 기준)

    private func offset(for course: Course, minuteHeight: CGFloat) -> CGFloat {
        let baseMinutes = startHour * 60
        let diffMinutes = max(course.startMinutes - baseMinutes, 0)
        return CGFloat(diffMinutes) * minuteHeight
    }

    private func blockHeight(for course: Course, minuteHeight: CGFloat) -> CGFloat {
        let duration = max(course.endMinutes - course.startMinutes, 30) // 최소 30분
        return CGFloat(duration) * minuteHeight
    }

    private var cyberSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("사이버 강의")
                .font(.headline)
                .padding(.horizontal, 12)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(cyberCourses, id: \.id) { course in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(course.name)
                            .font(.subheadline)
                            .bold()
                        if !course.professor.isEmpty {
                            Text(course.professor)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack(spacing: 6) {
                            Text(course.category.rawValue)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color(.systemGray5))
                                .clipShape(Capsule())
                            if let credit = course.credit {
                                Text("\(credit)학점")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .padding(.horizontal, 8)
    }

    // MARK: - 확인 알럿 텍스트

    private func confirmMessage() -> String {
        guard let course = pendingCourseMaster else { return "" }
        guard !pendingSlots.isEmpty else { return course.name }

        func periodRange(for slot: ParsedCourseSlot) -> (Int, Int) {
            let baseMinutes = 9 * 60
            let startP = (slot.startMinutes - baseMinutes) / 30
            let endExclusive = (slot.endMinutes - baseMinutes) / 30
            let lastP = max(startP, endExclusive - 1)
            return (startP, lastP)
        }

        let parts = pendingSlots.map { slot -> String in
            let (startP, endP) = periodRange(for: slot)
            let dayName = slot.day.shortKorean
            if startP == endP {
                return "\(dayName) \(startP)교시"
            } else {
                return "\(dayName) \(startP)-\(endP)교시"
            }
        }

        return "\(course.name)\n" + parts.joined(separator: ", ")
    }
}

// MARK: - 강의 블록 (색깔 포함)

struct CourseBlock: View {
    let course: Course
    let fixedHeight: CGFloat?

    init(course: Course, fixedHeight: CGFloat? = nil) {
        self.course = course
        self.fixedHeight = fixedHeight
    }

    private var color: Color {
        let palette: [Color] = [
            .blue, .green, .orange, .purple, .pink, .teal, .indigo, .mint
        ]
        let index = abs(course.name.hashValue) % palette.count
        return palette[index].opacity(0.85)
    }

    private var displayRoom: String? {
        let trimmed = course.room.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lower = trimmed.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return nil
        }
        return trimmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(course.name)
                .font(.caption)
                .bold()
                .lineLimit(1)
            if let room = displayRoom {
                Text(room)
                    .font(.caption2)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(course.category.rawValue)
                .font(.caption2)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.15))
                .clipShape(Capsule())
        }
        .padding(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: fixedHeight, alignment: .top)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    NavigationStack {
        TimetableView()
    }
}
