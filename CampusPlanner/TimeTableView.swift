import SwiftUI
import UIKit

struct TimetableView: View {

    // MARK: - State

    @State private var myCourses: [Course]

    @State private var showingSearch = false
    @State private var pendingCourseMaster: CourseMaster?
    @State private var pendingSlots: [ParsedCourseSlot] = []

    @State private var showAddConfirm = false
    @State private var showConflictAlert = false
    @State private var conflictMessage: String = ""

    private let storageKey = "timetableCourses"

    // MARK: - "컴팩트" 고정 설정

    private let verticalScale: CGFloat = 0.95
    private let nameLineLimit: Int = 2
    private let minBlockHeight: CGFloat = 44

    enum DayPage: String, CaseIterable, Identifiable {
        case core = "월~목"
        case extra = "추가"
        var id: String { rawValue }
    }

    @State private var dayPage: DayPage = .core

    // MARK: - Init

    init() {
        if let data = UserDefaults.standard.data(forKey: "timetableCourses") {
            let decoded = try? JSONDecoder().decode([Course].self, from: data)
            _myCourses = State(initialValue: decoded ?? [])
        } else {
            _myCourses = State(initialValue: [])
        }
    }

    private func saveCourses() {
        if let data = try? JSONEncoder().encode(myCourses) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    // MARK: - 시간표 범위

    private let startHour = 9
    private let endHour = 18

    private var hours: [Int] { Array(startHour..<endHour) }
    private var totalMinutesInDay: Int { (endHour - startHour) * 60 }

    // MARK: - 파생 데이터

    private var coreDays: [DayOfWeek] { [.monday, .tuesday, .wednesday, .thursday] }
    private var extraCandidates: [DayOfWeek] { [.friday, .saturday, .sunday] }

    private var usedExtraDays: [DayOfWeek] {
        extraCandidates.filter { d in
            timetableCourses.contains(where: { $0.day == d })
        }
    }

    private var daysToShow: [DayOfWeek] {
        if usedExtraDays.isEmpty { return coreDays }
        return dayPage == .core ? coreDays : usedExtraDays
    }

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

    private var cyberCourses: [Course] { myCourses.filter { isCyberCourse($0) } }
    private var timetableCourses: [Course] { myCourses.filter { !isCyberCourse($0) } }

    private var baseTimetableHeight: CGFloat {
        let screenHeight = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .compactMap { $0.screen.bounds.height }
            .first ?? 800
        return max(screenHeight * 0.55, 520)
    }

    private var timetableHeight: CGFloat { baseTimetableHeight * verticalScale }

    // MARK: - Cyber 판별

    private func isCyberCourse(_ course: Course) -> Bool {
        let roomLower = course.room.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if roomLower.hasPrefix("http://") || roomLower.hasPrefix("https://") { return true }
        if roomLower == "cyber" || roomLower.contains("온라인") || roomLower.contains("사이버") { return true }

        let nameLower = course.name.lowercased()
        let cyberKeywords = [
            "ocu", "컨소시엄", "이러닝", "대전 충남", "대전충남",
            "지역사회와봉사", "지역 사회와 봉사", "차세대디스플레이"
        ]
        return cyberKeywords.contains(where: { nameLower.contains($0) })
    }

    // MARK: - 상단 요약 카드

    private var summaryCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "graduationcap.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 2) {
                Text("총 \(totalCredits)학점")
                    .font(.headline.weight(.semibold))
                Text("등록 \(myCourses.count)개 · 사이버 \(cyberCourses.count)개")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 12)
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
                            summaryCard
                            timetableCard
                            if !cyberCourses.isEmpty { cyberCard }
                        }
                        .padding(.vertical, 12)
                    }
                }
            }
            .navigationTitle("시간표")
            // ✅ toolbar 한 덩어리로 정리 (+ 버튼 + 디버그 테스트 버튼)
            .toolbar {
                #if DEBUG
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        warningHaptic()
                        _Concurrency.Task {
                            await NotificationManager.shared.scheduleDebugNotification(after: 5)
                        }
                    } label: {
                        Label("테스트 알림", systemImage: "bell.badge.fill")
                    }
                }
                #endif

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        lightHaptic()
                        showingSearch = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("강의 추가")
                }
            }
        }
        .sheet(isPresented: $showingSearch) {
            NavigationStack {
                CourseSearchView { master in
                    showingSearch = false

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
                .navigationTitle("과목 추가")
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .alert("시간표에 추가할까요?", isPresented: $showAddConfirm) {
            Button("취소", role: .cancel) {
                pendingCourseMaster = nil
                pendingSlots = []
            }
            Button("추가") { handleConfirmAdd() }
        } message: {
            Text(confirmMessage())
        }
        .alert(conflictMessage, isPresented: $showConflictAlert) {
            Button("확인", role: .cancel) {}
        }
        .onAppear {
            sortCourses()
            _Concurrency.Task {
                await NotificationManager.shared.rescheduleAll(courses: timetableCourses)
            }
        }
        .onChange(of: usedExtraDays.isEmpty) { _, isEmpty in
            if isEmpty { dayPage = .core }
        }
    }

    // MARK: - 시간표 카드(가로 스크롤 없음)

    private var timetableCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("주간 시간표")
                    .font(.headline.weight(.semibold))
                Spacer()
                Text("컴팩트")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(.thinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.secondary.opacity(0.14), lineWidth: 1))
                    .foregroundStyle(.secondary)
            }

            if !usedExtraDays.isEmpty {
                Picker("요일", selection: $dayPage) {
                    Text("월~목").tag(DayPage.core)
                    Text(extraSegmentTitle()).tag(DayPage.extra)
                }
                .pickerStyle(.segmented)
            }

            GeometryReader { geo in
                let timeColumnWidth: CGFloat = 38
                let count = max(daysToShow.count, 1)

                let totalWidth = max(geo.size.width - timeColumnWidth - 16, 0)
                let dayColumnWidth = totalWidth / CGFloat(count)

                let headerHeight: CGFloat = 34
                let verticalPadding: CGFloat = 16
                let availableHeight = max(geo.size.height - headerHeight - verticalPadding, 0)

                let baseMinuteHeight = max(availableHeight / CGFloat(totalMinutesInDay), 0.22)
                let minuteHeight = baseMinuteHeight * verticalScale

                HStack(alignment: .top, spacing: 0) {
                    timeColumn(minuteHeight: minuteHeight, headerHeight: headerHeight, width: timeColumnWidth)

                    HStack(alignment: .top, spacing: 0) {
                        ForEach(daysToShow) { day in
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
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 12)
    }

    private func extraSegmentTitle() -> String {
        let label = usedExtraDays.map { $0.shortKorean }.joined(separator: "·")
        return label.isEmpty ? "추가" : "추가(\(label))"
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
            successHaptic()
            _Concurrency.Task {
                await NotificationManager.shared.rescheduleAll(courses: timetableCourses)
            }
        }

        pendingCourseMaster = nil
        pendingSlots = []

        if conflictCount > 0 {
            conflictMessage = "동일한 시간대에 과목이 있습니다."
            showConflictAlert = true
            warningHaptic()
        }
    }

    private func hasConflict(with candidate: Course) -> Bool {
        if isCyberCourse(candidate) { return false }
        return myCourses.contains { existing in
            if isCyberCourse(existing) { return false }
            guard existing.day == candidate.day else { return false }
            let start = max(existing.startMinutes, candidate.startMinutes)
            let end = min(existing.endMinutes, candidate.endMinutes)
            return start < end
        }
    }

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

    private func sortCourses() {
        myCourses.sort { lhs, rhs in
            if lhs.day.rawValue == rhs.day.rawValue {
                return lhs.startMinutes < rhs.startMinutes
            } else {
                return lhs.day.rawValue < rhs.day.rawValue
            }
        }
    }

    // MARK: - 시간 컬럼

    private func timeColumn(minuteHeight: CGFloat, headerHeight: CGFloat, width: CGFloat) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text("").frame(height: headerHeight)

            ForEach(hours, id: \.self) { hour in
                Text(String(format: "%02d", hour))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(height: minuteHeight * 60, alignment: .topTrailing)
                    .padding(.trailing, 3)
            }
        }
        .frame(width: width)
    }

    // MARK: - 요일 컬럼

    private func dayColumn(
        for day: DayOfWeek,
        columnWidth: CGFloat,
        minuteHeight: CGFloat,
        headerHeight: CGFloat
    ) -> some View {
        let coursesForDay = timetableCourses.filter { $0.day == day }

        return VStack(spacing: 0) {
            Text(day.shortKorean)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: headerHeight)

            ZStack(alignment: .top) {
                gridBackground(minuteHeight: minuteHeight)

                ForEach(coursesForDay, id: \.id) { course in
                    let offsetY = offset(for: course, minuteHeight: minuteHeight)
                    let height = blockHeight(for: course, minuteHeight: minuteHeight)

                    CourseBlockIOS(
                        course: course,
                        fixedHeight: height,
                        nameLineLimit: nameLineLimit
                    )
                    .padding(.horizontal, 3)
                    .offset(y: offsetY)
                    .contextMenu {
                        Button(role: .destructive) {
                            warningHaptic()
                            removeCourse(course)
                        } label: {
                            Label("삭제", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .frame(width: columnWidth)
    }

    private func gridBackground(minuteHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(hours, id: \.self) { _ in
                Rectangle()
                    .fill(Color.clear)
                    .overlay(
                        Rectangle()
                            .strokeBorder(Color.secondary.opacity(0.18), lineWidth: 0.6)
                    )
                    .frame(height: minuteHeight * 60)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 위치/높이 계산

    private func offset(for course: Course, minuteHeight: CGFloat) -> CGFloat {
        let baseMinutes = startHour * 60
        let diffMinutes = max(course.startMinutes - baseMinutes, 0)
        return CGFloat(diffMinutes) * minuteHeight
    }

    private func blockHeight(for course: Course, minuteHeight: CGFloat) -> CGFloat {
        let duration = max(course.endMinutes - course.startMinutes, 30)
        let natural = CGFloat(duration) * minuteHeight
        return max(natural, minBlockHeight)
    }

    // MARK: - 사이버 카드

    private var cyberCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("사이버 강의")
                    .font(.headline.weight(.semibold))
                Spacer()
                Text("\(cyberCourses.count)개")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 10) {
                ForEach(cyberCourses, id: \.id) { course in
                    CyberCourseRow(course: course) {
                        warningHaptic()
                        removeCourse(course)
                    }
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 12)
    }

    private func removeCourse(_ course: Course) {
        myCourses.removeAll { $0.id == course.id }
        saveCourses()
        sortCourses()
        _Concurrency.Task {
            await NotificationManager.shared.rescheduleAll(courses: timetableCourses)
        }
    }

    // MARK: - 확인 메시지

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
            return startP == endP ? "\(dayName) \(startP)교시" : "\(dayName) \(startP)-\(endP)교시"
        }

        return "\(course.name)\n" + parts.joined(separator: ", ")
    }

    // MARK: - Haptics

    private func lightHaptic() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    private func successHaptic() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    private func warningHaptic() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

// MARK: - 강의 블록

struct CourseBlockIOS: View {
    let course: Course
    let fixedHeight: CGFloat?
    let nameLineLimit: Int

    init(course: Course, fixedHeight: CGFloat? = nil, nameLineLimit: Int = 2) {
        self.course = course
        self.fixedHeight = fixedHeight
        self.nameLineLimit = nameLineLimit
    }

    private var accent: Color {
        let palette: [Color] = [.mint, .teal, .blue, .indigo, .purple, .pink, .orange, .green]
        let index = abs(course.name.hashValue) % palette.count
        return palette[index]
    }

    private var displayRoom: String? {
        let trimmed = course.room.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") { return nil }
        return trimmed
    }

    private func splitRoom(_ room: String) -> (building: String, roomNumber: String?) {
        let trimmed = room.trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = trimmed.split(separator: " ").map { String($0) }

        if let idx = tokens.lastIndex(where: { $0.rangeOfCharacter(from: .decimalDigits) != nil }) {
            let roomToken = tokens[idx]
            let buildingTokens = tokens.prefix(upTo: idx)

            var building = buildingTokens.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            var number = roomToken

            if building.isEmpty, let range = roomToken.rangeOfCharacter(from: .decimalDigits) {
                building = String(roomToken[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                number = String(roomToken[range.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            }

            if building.isEmpty { building = trimmed }
            return (building, number.isEmpty ? nil : number)
        }

        return (trimmed, nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 7, height: 7)

                Text(course.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(nameLineLimit)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }

            if let room = displayRoom {
                let parts = splitRoom(room)
                VStack(alignment: .leading, spacing: 0) {
                    Text(parts.building)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if let number = parts.roomNumber {
                        Text(number)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Text(course.category.rawValue)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(accent.opacity(0.16), in: Capsule())
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: fixedHeight, alignment: .top)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.22))
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.thinMaterial)
                    .opacity(0.22)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(accent.opacity(0.30), lineWidth: 1)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.10), radius: 10, x: 0, y: 6)
    }
}

// MARK: - 사이버 강의 Row

struct CyberCourseRow: View {
    let course: Course
    let onDelete: () -> Void

    private var accent: Color {
        let palette: [Color] = [.mint, .teal, .blue, .indigo, .purple, .pink, .orange, .green]
        let index = abs(course.name.hashValue) % palette.count
        return palette[index]
    }

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(accent.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(accent.opacity(0.22), lineWidth: 1)
                )
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(accent)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(course.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                if !course.professor.isEmpty {
                    Text(course.professor)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text(course.category.rawValue)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.thinMaterial, in: Capsule())

                    if let credit = course.credit {
                        Text("\(credit)학점")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            Button(role: .destructive) { onDelete() } label: {
                Image(systemName: "trash")
                    .font(.system(size: 16, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .tint(.red)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        )
    }
}

#Preview {
    NavigationStack { TimetableView() }
}
