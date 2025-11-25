import SwiftUI

struct MainView: View {
    var body: some View {
        TabView {
            TimetableView()
                .tabItem {
                    Label("시간표", systemImage: "calendar")
                }

            DdayListView()
                .tabItem {
                    Label("D-Day", systemImage: "hourglass")
                }

            CourseSearchView()
                .tabItem {
                    Label("검색", systemImage: "magnifyingglass")
                }
        }
    }
}

#Preview {
    MainView()
}
