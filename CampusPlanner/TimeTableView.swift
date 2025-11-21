import SwiftUI

struct TimetableView: View {


    @State private var myCourses: [Course]
    @State private var showingAddForm = false

    private let storageKey = "timetableCourses"

    init() {
        if let data = UserDefaults.standard.data(forKey: "timetableCourses"),
           let decoded = try? JSONDecoder().decode([Course].self, from: data) {
            _myCourses = State(initialValue: decoded)
        } else {
            _myCourses = State(initialValue: Course.sampleMyCourses)
        }
    }
    
    private func saveCourses() {
        if let data = try? JSONEncoder().encode(myCourses) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    // 시간표 범위
    private let startHour = 9
    private let endHour = 18

    private var hours: [Int] {
        Array(startHour...endHour)
    }

    /// 기본 월~목 + 실제로 강의가 있는 금/토/일만 추가
    private var visibleDays: [DayOfWeek] {
        var base: [DayOfWeek] = [.monday, .tuesday, .wednesday, .thursday]
        let extras: [DayOfWeek] = [.friday, .saturday, .sunday]

        let usedExtras = extras.filter { extraDay in
            myCourses.contains(where: { $0.day == extraDay })
        }

        base.append(contentsOf: usedExtras)
        return base
    }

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
                    GeometryReader { geo in
                        // 가로 계산
                        let timeColumnWidth: CGFloat = 40
                        let totalWidth = geo.size.width - timeColumnWidth - 16  // 좌우 패딩 감안
                        let columnCount = max(visibleDays.count, 1)
                        let dayColumnWidth = totalWidth / CGFloat(columnCount)

                        // 세로 계산 (전체 높이를 시간 수로 나눔)
                        let totalHours = CGFloat(hours.count)
                        let availableHeight = geo.size.height - 16 - 32 // 위 여백 + 요일 헤더 대략
                        let rowHeight = max(availableHeight / totalHours, 24)

                        HStack(alignment: .top, spacing: 0) {
                            timeColumn(rowHeight: rowHeight)

                            HStack(alignment: .top, spacing: 0) {
                                ForEach(visibleDays) { day in
                                    dayColumn(
                                        for: day,
                                        columnWidth: dayColumnWidth,
                                        rowHeight: rowHeight
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.top, 8)
                    }
                }
            }
            .navigationTitle("시간표")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddForm = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddForm) {
            NavigationStack {
                CourseFormView(existingCourses: myCourses) { newCourses in
                    myCourses.append(contentsOf: newCourses)
                    sortCourses()
                    saveCourses()
                }
            }
        }
        .onAppear {
            sortCourses()
        }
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

    private func timeColumn(rowHeight: CGFloat) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            // 요일 헤더 높이 맞추기용 빈 공간
            Text("")
                .frame(height: 32)

            ForEach(hours, id: \.self) { hour in
                Text(String(format: "%02d:00", hour))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(height: rowHeight, alignment: .topTrailing)
            }
        }
        .frame(width: 40)
    }

    // MARK: - 요일 컬럼 하나

    private func dayColumn(
        for day: DayOfWeek,
        columnWidth: CGFloat,
        rowHeight: CGFloat
    ) -> some View {
        let coursesForDay = myCourses.filter { $0.day == day }

        return VStack(spacing: 0) {
            // 요일 헤더
            Text(day.shortKorean)
                .font(.headline)
                .frame(height: 32)

            ZStack(alignment: .top) {
                // 시간 격자 배경
                VStack(spacing: 0) {
                    ForEach(hours, id: \.self) { _ in
                        Rectangle()
                            .strokeBorder(Color.gray.opacity(0.2), lineWidth: 0.5)
                            .frame(height: rowHeight)
                    }
                }

                // 강의 블록들
                ForEach(coursesForDay) { course in
                    let offsetY = offset(for: course, rowHeight: rowHeight)
                    let height = blockHeight(for: course, rowHeight: rowHeight)

                    CourseBlock(course: course)
                        .frame(height: height)
                        .padding(.horizontal, 2)
                        .padding(.top, offsetY)
                }
            }
        }
        .frame(width: columnWidth)
    }

    // MARK: - 위치/높이 계산

    private func offset(for course: Course, rowHeight: CGFloat) -> CGFloat {
        let baseMinutes = startHour * 60
        let diffMinutes = max(course.startMinutes - baseMinutes, 0)
        return CGFloat(diffMinutes) / 60.0 * rowHeight
    }

    private func blockHeight(for course: Course, rowHeight: CGFloat) -> CGFloat {
        let duration = max(course.endMinutes - course.startMinutes, 30) // 최소 30분
        return CGFloat(duration) / 60.0 * rowHeight
    }
}

// MARK: - 강의 블록 (색깔 포함)

struct CourseBlock: View {
    let course: Course

    private var color: Color {
        // 과목마다 고정 색 되도록 이름 해시 → 팔레트
        let palette: [Color] = [
            .blue, .green, .orange, .purple, .pink, .teal, .indigo, .mint
        ]
        let index = abs(course.name.hashValue) % palette.count
        return palette[index].opacity(0.85)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(course.name)
                .font(.caption)
                .bold()
                .lineLimit(1)
            Text(course.room)
                .font(.caption2)
                .lineLimit(1)
            Text(course.timeRangeString)
                .font(.caption2)
                .lineLimit(1)
        }
        .padding(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    NavigationStack {
        TimetableView()
    }
}
