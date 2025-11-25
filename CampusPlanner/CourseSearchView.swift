import SwiftUI
import UIKit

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
    @State private var selectedGyoyangCategory: String = "전체"
    @State private var detailCourse: CourseMaster? = nil

    let onSelect: ((CourseMaster) -> Void)?

    init(onSelect: ((CourseMaster) -> Void)? = nil) {
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            Group {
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

                            CourseSearchRow(
                                course: course,
                                displayYear: displayYear,
                                displayDepartment: displayDept
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                softHaptic()
                                detailCourse = course
                            }
                            .contextMenu {
                                if let onSelect = onSelect {
                                    Button {
                                        softHaptic()
                                        onSelect(course)
                                    } label: {
                                        Label("추가", systemImage: "plus")
                                    }
                                }
                                Button {
                                    softHaptic()
                                    detailCourse = course
                                } label: {
                                    Label("상세", systemImage: "doc.text.magnifyingglass")
                                }
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                if let onSelect = onSelect {
                                    Button {
                                        softHaptic()
                                        onSelect(course)
                                    } label: {
                                        Label("추가", systemImage: "plus")
                                    }
                                    .tint(.mint)
                                }
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button {
                                    softHaptic()
                                    detailCourse = course
                                } label: {
                                    Label("상세", systemImage: "doc.text.magnifyingglass")
                                }
                                .tint(.indigo)

                                if let onSelect = onSelect {
                                    Button {
                                        softHaptic()
                                        onSelect(course)
                                    } label: {
                                        Label("추가", systemImage: "plus")
                                    }
                                    .tint(.mint)
                                }
                            }
                            .listRowSeparator(.visible)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("과목 검색")
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "과목명, 교수명, 학과, 학년"
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .safeAreaInset(edge: .top, spacing: 0) {
                filterHeader
            }
        }
        .onAppear {
            if allCourses.isEmpty {
                allCourses = CourseMasterLoader.load()
            }
        }
        .onChange(of: selectedCategoryFilter) { _, newValue in
            // 교양이 아니면 교양카테고리 필터는 항상 전체로 리셋(UX 깔끔)
            if newValue != .general {
                selectedGyoyangCategory = "전체"
            }
        }
        .sheet(item: $detailCourse) { course in
            CourseDetailView(
                course: course,
                displayYear: normalizeYear(course.year),
                displayDepartment: primaryDepartment(for: course)
            )
        }
    }

    // MARK: - iOS 스타일 필터 헤더(세그먼트 + 칩)

    private var filterHeader: some View {
        VStack(spacing: 10) {
            Picker("구분", selection: $selectedCategoryFilter) {
                ForEach(CourseCategoryFilter.allCases) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.segmented)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {

                    if selectedCategoryFilter == .general, gyoyangCategories.count > 1 {
                        Menu {
                            Picker("교양 카테고리", selection: $selectedGyoyangCategory) {
                                ForEach(gyoyangCategories, id: \.self) { cat in
                                    Text(cat).tag(cat)
                                }
                            }
                        } label: {
                            filterChipLabel(
                                systemImage: "square.grid.2x2",
                                title: selectedGyoyangCategory == "전체" ? "교양 전체" : selectedGyoyangCategory
                            )
                        }
                    }

                    if years.count > 1 {
                        Menu {
                            Picker("학년", selection: $selectedYear) {
                                ForEach(years, id: \.self) { y in
                                    Text(y).tag(y)
                                }
                            }
                        } label: {
                            filterChipLabel(
                                systemImage: "graduationcap",
                                title: selectedYear == "전체" ? "전체 학년" : selectedYear
                            )
                        }
                    }

                    if departments.count > 1 {
                        Menu {
                            Picker("학과", selection: $selectedDepartment) {
                                ForEach(departments, id: \.self) { dept in
                                    Text(dept).tag(dept)
                                }
                            }
                        } label: {
                            filterChipLabel(
                                systemImage: "line.3.horizontal.decrease.circle",
                                title: selectedDepartment == "전체" ? "학과 전체" : selectedDepartment
                            )
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 2)
            }
        }
        .padding(.horizontal)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
        .overlay(Divider(), alignment: .bottom)
    }

    @ViewBuilder
    private func filterChipLabel(systemImage: String, title: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(.thinMaterial, in: Capsule())
            .overlay(
                Capsule().stroke(Color.secondary.opacity(0.18), lineWidth: 1)
            )
    }

    private func softHaptic() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    // MARK: - 학과 / 학년 / 교양카테고리 목록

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

    private var years: [String] {
        let ys = allCourses.compactMap { course in
            normalizeYear(course.year)
        }

        let unique = Array(Set(ys)).sorted { a, b in
            yearOrder(a) < yearOrder(b)
        }

        return ["전체"] + unique
    }

    private var gyoyangCategories: [String] {
        let cats = allCourses
            .filter { $0.category == .general }
            .compactMap { $0.gyoyangCategory?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let unique = Array(Set(cats)).sorted()
        return ["전체"] + unique
    }

    private func primaryDepartment(for course: CourseMaster) -> String? {
        guard let rawDept = course.department, !rawDept.isEmpty else { return nil }

        let firstToken = rawDept
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .first ?? ""

        return normalizeDepartmentName(firstToken) ?? firstToken
    }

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

        guard s.contains("학과") || s.contains("학부") else { return nil }
        return s
    }

    private func normalizeYear(_ raw: String?) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }

        if raw.contains("공통") { return "공통" }
        if raw.contains("전학년") { return "전학년" }
        if raw.contains("1학년") || raw == "1" { return "1학년" }
        if raw.contains("2학년") || raw == "2" { return "2학년" }
        if raw.contains("3학년") || raw == "3" { return "3학년" }
        if raw.contains("4학년") || raw == "4" { return "4학년" }

        return nil
    }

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
            let matchText: Bool = lower.isEmpty ? true : course.searchableText.contains(lower)

            // 2) 카테고리 필터
            let matchCategory: Bool
            switch selectedCategoryFilter {
            case .all: matchCategory = true
            case .major: matchCategory = course.category == .major
            case .general: matchCategory = course.category == .general
            }

            // 3) 학년 필터
            let matchYear: Bool
            if selectedYear == "전체" {
                matchYear = true
            } else {
                matchYear = normalizeYear(course.year) == selectedYear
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

            // 5) 교양 카테고리 필터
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

// MARK: - 리스트 한 줄

struct CourseSearchRow: View {
    let course: CourseMaster
    let displayYear: String?
    let displayDepartment: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(course.name)
                    .font(.headline)
                    .lineLimit(1)

                Spacer()

                Text(course.category.rawValue)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.thinMaterial, in: Capsule())
            }

            HStack(spacing: 6) {
                if let year = displayYear {
                    Label(year, systemImage: "person.text.rectangle")
                        .labelStyle(.titleOnly)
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
            .lineLimit(1)

            if !course.professor.isEmpty {
                Label(course.professor, systemImage: "person.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleOnly)
            }
        }
        .padding(.vertical, 6)
    }
}

// MARK: - 과목 상세 보기

private func infoRow(label: String, value: String?) -> some View {
    guard let value = value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        return AnyView(EmptyView())
    }
    return AnyView(
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .leading)
            Text(value)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 3)
    )
}

struct CourseDetailView: View {
    let course: CourseMaster
    let displayYear: String?
    let displayDepartment: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(course.name)
                            .font(.title3.weight(.bold))

                        if !course.professor.isEmpty {
                            Text(course.professor)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        HStack(spacing: 8) {
                            Text(course.category.rawValue)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color(.systemGray5), in: Capsule())

                            if let credit = course.credit {
                                Text("\(credit)학점")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if let y = displayYear {
                                Text(y)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if let d = displayDepartment {
                                Text(d)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("정보") {
                    infoRow(label: "교시", value: course.time)
                    infoRow(label: "강의실", value: course.room)
                    infoRow(label: "학과", value: course.department)
                    infoRow(label: "학년", value: course.year)
                    infoRow(label: "구분", value: course.generalType)
                    infoRow(label: "교양분류", value: course.gyoyangCategory)
                    infoRow(label: "과목 ID", value: course.id)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("과목 상세")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    CourseSearchView(onSelect: nil)
}
