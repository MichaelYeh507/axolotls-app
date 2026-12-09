//
//  AxolotlsApp.swift
//  Axolotls
//
//  Created by Anabella Arzate on 11/3/26.
//


import SwiftUI
import FirebaseCore
import FirebaseAppCheck


class AppDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
    #if DEBUG
    // Gemini prompts (Firebase AI Logic) only answer apps that pass App Check.
    // Debug builds print a token in the Xcode console ("App Check debug token: '…'");
    // add it in Firebase console → App Check → Apps → ⋮ → Manage debug tokens. See the README.
    AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
    #endif
    FirebaseApp.configure()
    #if DEBUG
    // Verbose Firebase logs while developing; Release builds keep the default level.
    FirebaseConfiguration.shared.setLoggerLevel(.debug)
    #endif

    return true
  }
}
 
@main
struct AxolotlsApp: App {
    @StateObject private var session: AppSession
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
 
    init() {
        // StateObject builds AppSession lazily, after AppDelegate has run FirebaseApp.configure().
        _session = StateObject(wrappedValue: AppSession())
    }
 
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
        }
    }
}
 
