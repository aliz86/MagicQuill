//
//  MagicQuillApp.swift
//  MagicQuillApp
//
//  An intelligent interactive image editing iOS app
//  Based on MagicQuill (CVPR 2025)
//

import SwiftUI

@main
struct MagicQuillApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
        }
    }
}
