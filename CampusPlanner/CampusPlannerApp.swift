//
//  CampusPlannerApp.swift
//  CampusPlanner
//
//  Created by 최지인 on 11/21/25.
//

import SwiftUI
import UserNotifications

@main
struct CampusPlannerApp: App {
    var body: some Scene {
        WindowGroup {
            MainView()
                .task {
                    NotificationManager.shared.configure()
                }
        }
    }
}
