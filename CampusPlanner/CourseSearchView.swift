import SwiftUI

// 전공 / 교양 필터 (기타는 뺌)
enum CourseCategoryFilter: String, CaseIterable, Identifiable {
    case all = "전체"
    case major = "전공"
    case general = "교양"

    var id: String { rawValue }
}

struct CourseSearchView: View {

    @State private var query: String = ""
    @State private var allCourses: [CourseMaster] = []

    @State private var selectedCategoryFilter: CourseCategoryFilter = .all
    @State private var selectedDepartment: String = "전체"
    @State private var selectedYear: String = "전체"
    @State private var selectedGyoyangCategory: String = "전체"   // 교양 카테고리 필터

    let onSelect: ((CourseMaster) -> Void)?

    init(onSelect: ((CourseMaster) -> Void)? = nil) {
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                filterBar

                if filteredCourses.isEmpty {
                    ContentUnavailableView(
                        "검색 결과가 없어요",
                        systemImage: "magnifyingglass",
                        description: Text("과목명, 교수명, 학과, 학년으로 검색해보세요.")
                    )
                    .padding(.top, 40)
                } else {
                    List {
                        ForEach(filteredCourses) { course in
                            let displayYear = normalizeYear(course.year)
                            let displayDept = primaryDepartment(for: course)

                            Button {
                                onSelect?(course)
                                if onSelect == nil {
                                    print("선택된 과목:", course.name)
                                }
                            } label: {
                                CourseSearchRow(
                                    course: course,
                                    displayYear: displayYear,
                                    displayDepartment: displayDept
                                )
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("과목 검색")
        }
        .onAppear {
            if allCourses.isEmpty {
                allCourses = CourseMasterLoader.load()
            }
        }
    }

    // MARK: - 검색 바

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")

            TextField("과목명, 교수명, 학과, 학년 검색", text: $query)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
            }
        }
        .padding(10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    // MARK: - 필터 바 (카테고리 + 교양카테고리 + 학년 + 학과)

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // 1) 전공/교양/전체 필터
                ForEach(CourseCategoryFilter.allCases) { filter in
                    Button {
                        selectedCategoryFilter = filter
                    } label: {
                        Text(filter.rawValue)
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                selectedCategoryFilter == filter
                                ? Color.accentColor.opacity(0.2)
                                : Color.clear
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 999)
                                    .stroke(
                                        selectedCategoryFilter == filter
                                        ? Color.accentColor
                                        : Color.secondary.opacity(0.4),
                                        lineWidth: 1
                                    )
                            )
                            .clipShape(Capsule())
                    }
                }

                // 2) (교양일 때만) 교양 카테고리 필터
                if selectedCategoryFilter == .general, gyoyangCategories.count > 1 {
                    Menu {
                        Picker("교양 카테고리", selection: $selectedGyoyangCategory) {
                            ForEach(gyoyangCategories, id: \.self) { cat in
                                Text(cat).tag(cat)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "square.grid.2x2")
                            Text(selectedGyoyangCategory == "전체" ? "교양 전체" : selectedGyoyangCategory)
                                .font(.caption)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray6))
                        .clipShape(Capsule())
                    }
                }

                // 3) 학년 필터
                if years.count > 1 {
                    Menu {
                        Picker("학년", selection: $selectedYear) {
                            ForEach(years, id: \.self) { y in
                                Text(y).tag(y)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "graduationcap")
                            Text(selectedYear == "전체" ? "전체 학년" : selectedYear)
                                .font(.caption)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray6))
                        .clipShape(Capsule())
                    }
                }

                // 4) 학과 필터
                if departments.count > 1 {
                    Menu {
                        Picker("학과", selection: $selectedDepartment) {
                            ForEach(departments, id: \.self) { dept in
                                Text(dept).tag(dept)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                            Text(selectedDepartment == "전체" ? "학과 전체" : selectedDepartment)
                                .font(.caption)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray6))
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }

    // MARK: - 학과 / 학년 / 교양카테고리 목록

    // 학과 목록 (정규화 + 중복 제거)
    private var departments: [String] {
        let rawDeptStrings = allCourses.compactMap { $0.department }

        let tokens: [String] = rawDeptStrings.flatMap { deptStr in
            deptStr
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        }

        let normalized: [String] = tokens.compactMap { token in
            normalizeDepartmentName(token)
        }

        let unique = Array(Set(normalized)).sorted()
        return ["전체"] + unique
    }

    // 학년 목록 (공통 / 전학년 / 1~4학년만 포함)
    private var years: [String] {
        let ys = allCourses.compactMap { course in
            normalizeYear(course.year)
        }

        let unique = Array(Set(ys)).sorted { a, b in
            yearOrder(a) < yearOrder(b)
        }

        return ["전체"] + unique
    }

    // 교양 카테고리 목록 (교양 과목만, 빈값 제외)
    private var gyoyangCategories: [String] {
        let cats = allCourses
            .filter { $0.category == .general }
            .compactMap { $0.gyoyangCategory?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let unique = Array(Set(cats)).sorted()
        return ["전체"] + unique
    }

    // 표시용 학과(첫 학과만 정규화해서 사용)
    private func primaryDepartment(for course: CourseMaster) -> String? {
        guard let rawDept = course.department, !rawDept.isEmpty else { return nil }

        let firstToken = rawDept
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .first ?? ""

        return normalizeDepartmentName(firstToken) ?? firstToken
    }

    // "간호학과 지정과목", "간호학과(간호학전공)" → "간호학과" 로 정규화
    private func normalizeDepartmentName(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }

        if let parenRange = s.range(of: "(") {
            s = String(s[..<parenRange.lowerBound])
        }

        if let range = s.range(of: "학과") {
            s = String(s[..<range.upperBound])
        } else if let range = s.range(of: "학부") {
            s = String(s[..<range.upperBound])
        }

        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }

        guard s.contains("학과") || s.contains("학부") else {
            return nil
        }

        return s
    }

    /// "1영역", "1학년(무슨)", "전학년" 등을 필터용 학년 레이블로 정규화
    private func normalizeYear(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }

        if raw.contains("공통") {
            return "공통"
        }
        if raw.contains("전학년") {
            return "전학년"
        }

        if raw.contains("1학년") || raw == "1" {
            return "1학년"
        }
        if raw.contains("2학년") || raw == "2" {
            return "2학년"
        }
        if raw.contains("3학년") || raw == "3" {
            return "3학년"
        }
        if raw.contains("4학년") || raw == "4" {
            return "4학년"
        }

        // 1영역, 2영역, 3영역, 4영역 등은 학년이 아님
        return nil
    }

    /// 학년 정렬 순서
    private func yearOrder(_ y: String) -> Int {
        switch y {
        case "공통": return 0
        case "전학년": return 1
        case "1학년": return 2
        case "2학년": return 3
        case "3학년": return 4
        case "4학년": return 5
        default: return 99
        }
    }

    // MARK: - 필터링 로직

    private var filteredCourses: [CourseMaster] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        return allCourses.filter { course in
            // 1) 텍스트 검색
            let matchText: Bool
            if lower.isEmpty {
                matchText = true
            } else {
                matchText = course.searchableText.contains(lower)
            }

            // 2) 카테고리 필터
            let matchCategory: Bool
            switch selectedCategoryFilter {
            case .all:
                matchCategory = true
            case .major:
                matchCategory = course.category == .major
            case .general:
                matchCategory = course.category == .general
            }

            // 3) 학년 필터
            let matchYear: Bool
            if selectedYear == "전체" {
                matchYear = true
            } else {
                let normalized = normalizeYear(course.year)
                matchYear = normalized == selectedYear
            }

            // 4) 학과 필터
            let matchDept: Bool
            if selectedDepartment == "전체" {
                matchDept = true
            } else {
                let rawDept = course.department ?? ""
                let deptTokens: [String] = rawDept
                    .split(separator: ",")
                    .compactMap { token in
                        normalizeDepartmentName(String(token))
                    }

                matchDept = deptTokens.contains(selectedDepartment)
            }

            // 5) 교양 카테고리 필터 (교양 선택 시에만 적용)
            let matchGyoyang: Bool
            if selectedCategoryFilter != .general || selectedGyoyangCategory == "전체" {
                matchGyoyang = true
            } else {
                let cat = course.gyoyangCategory?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                matchGyoyang = cat == selectedGyoyangCategory
            }

            return matchText && matchCategory && matchYear && matchDept && matchGyoyang
        }
    }
}

// MARK: - 리스트 한 줄 (과목명 + 학년/학점/학과)

struct CourseSearchRow: View {
    let course: CourseMaster
    let displayYear: String?
    let displayDepartment: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // 1줄: 과목명
            Text(course.name)
                .font(.headline)

            // 2줄: 학년 · 학점 · 시간 · 학과
            HStack(spacing: 8) {
                if let year = displayYear {
                    Text(year)
                }

                if let credit = course.credit {
                    Text("\(credit)학점")
                }

                if let timeText = course.time, !timeText.isEmpty {
                    Text("· \(timeText)")
                }

                if let dept = displayDepartment {
                    Text("· \(dept)")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            // 3줄: 교수 + 전공/교양 뱃지 (필요하면)
            HStack {
                if !course.professor.isEmpty {
                    Text(course.professor)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(course.category.rawValue)
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.thinMaterial)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        CourseSearchView(onSelect: nil)
    }
}
