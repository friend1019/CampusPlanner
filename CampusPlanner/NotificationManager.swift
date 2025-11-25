import Foundation
import UserNotifications

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    private override init() {}

    private let center = UNUserNotificationCenter.current()
    private let calendar = Calendar(identifier: .gregorian)

    func configure() {
        center.delegate = self
    }

    // 알림 권한 요청(처음 1회 뜸)
    @MainActor
    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    /// 강의 5분 전 알림(매주 반복)
    @MainActor
    func scheduleCourseReminder(_ course: Course, minutesBefore: Int = 5) async {
        // 사이버 강의는 보통 알림 필요 없으면 여기서 제외해도 됨 (원하면 제거)
        // if course.room.lowercased().contains("온라인") { return }

        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return }

        let id = notificationId(for: course)

        // 시작 시간(DateComponents) 만들기
        let startHour = max(course.startMinutes, 0) / 60
        let startMinute = max(course.startMinutes, 0) % 60

        guard let weekday = weekdayInt(for: course.day) else { return }

        // "오늘 이후 가장 가까운 강의 시작" Date 만들기
        var startComps = DateComponents()
        startComps.weekday = weekday
        startComps.hour = startHour
        startComps.minute = startMinute

        guard let nextStart = calendar.nextDate(
            after: Date(),
            matching: startComps,
            matchingPolicy: .nextTimePreservingSmallerComponents
        ) else { return }

        // 5분 전
        guard let fireDate = calendar.date(byAdding: .minute, value: -minutesBefore, to: nextStart) else { return }
        let fire = calendar.dateComponents([.weekday, .hour, .minute], from: fireDate)

        let content = UNMutableNotificationContent()
        content.title = course.name
        content.body = "\(timeString(minutes: course.startMinutes)) 시작 · \(roomPretty(course.room))"
        content.sound = .default
        // iOS 15+ (가능하면 더 잘 울리게)
        if #available(iOS 15.0, *) {
            content.interruptionLevel = .timeSensitive
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: fire, repeats: true)

        // 같은 강의 알림이 이미 있으면 교체
        center.removePendingNotificationRequests(withIdentifiers: [id])

        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        do {
            try await center.add(req)
        } catch {
            // 필요하면 print(error)
        }
    }

    func cancelCourseReminder(_ course: Course) {
        center.removePendingNotificationRequests(withIdentifiers: [notificationId(for: course)])
    }

    /// 전체 재설정(시간표 수정/삭제 후 한번에 정리할 때)
    @MainActor
    func rescheduleAll(courses: [Course], minutesBefore: Int = 5) async {
        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return }

        // 먼저 다 지우고
        let ids = courses.map { notificationId(for: $0) }
        center.removePendingNotificationRequests(withIdentifiers: ids)

        // 다시 등록
        for c in courses {
            await scheduleCourseReminder(c, minutesBefore: minutesBefore)
        }
    }

    // MARK: - Helpers

    private func notificationId(for course: Course) -> String {
        "course_reminder_\(course.id.uuidString)"
    }

    /// DayOfWeek -> iOS weekday (1=일 ... 7=토)
    private func weekdayInt(for day: DayOfWeek) -> Int? {
        switch day {
        case .sunday: return 1
        case .monday: return 2
        case .tuesday: return 3
        case .wednesday: return 4
        case .thursday: return 5
        case .friday: return 6
        case .saturday: return 7
        }
    }

    private func timeString(minutes: Int) -> String {
        let h = max(minutes, 0) / 60
        let m = max(minutes, 0) % 60
        return String(format: "%02d:%02d", h, m)
    }

    /// "태안 강의동(본관) 213" -> "태안 강의동(본관) 2층 13호" (대충 요런 느낌)
    private func roomPretty(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "강의실 정보 없음" }

        // 문자열에서 숫자 덩어리 추출(마지막 숫자 덩어리를 호수로 가정)
        let digitGroups = trimmed.split(whereSeparator: { !$0.isNumber }).map(String.init)
        guard let lastDigits = digitGroups.last, let roomNum = Int(lastDigits), roomNum >= 100 else {
            return trimmed
        }

        let floor = roomNum / 100
        let room = roomNum % 100

        // 건물명: 마지막 숫자 덩어리 제거(깔끔하게)
        let building = trimmed.replacingOccurrences(of: lastDigits, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let roomText = "\(floor)층 \(String(format: "%02d", room))호"
        return building.isEmpty ? roomText : "\(building) \(roomText)"
    }

    // (선택) 앱이 켜져 있을 때도 배너로 보이게
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    // MARK: - Debug helper

    #if DEBUG
    @MainActor
    func scheduleDebugNotification(after seconds: TimeInterval = 5) async {
        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return }

        let id = "debug_notification"
        center.removePendingNotificationRequests(withIdentifiers: [id])

        let content = UNMutableNotificationContent()
        content.title = "알림 테스트"
        content.body = "시뮬레이터/기기 알림이 정상인지 확인하세요."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        _ = try? await center.add(req)
    }
    #endif
}
