import AppKit
import ServiceManagement
import SwiftUI

/// macOS is the source of truth, including changes made in System Settings.
@MainActor final class LoginItem: ObservableObject {
    private let service = SMAppService.mainApp
    @Published private(set) var status = SMAppService.mainApp.status
    @Published private(set) var failure: String?

    var enabled: Bool { status == .enabled }
    var needsApproval: Bool { status == .requiresApproval }

    func refresh() {
        status = service.status
        if enabled { failure = nil }
    }

    func setEnabled(_ value: Bool) {
        refresh()
        failure = nil
        guard value != enabled else { return }
        if value && needsApproval {
            SMAppService.openSystemSettingsLoginItems()
            return
        }
        do {
            if value { try service.register() }
            else { try service.unregister() }
        } catch {
            failure = error.localizedDescription
        }
        refresh()
    }

    static var summary: String {
        switch SMAppService.mainApp.status {
        case .enabled: return "enabled"
        case .notRegistered: return "not registered"
        case .requiresApproval: return "requires approval"
        case .notFound: return "not found"
        @unknown default: return "unknown"
        }
    }
}

struct LoginPreference: View {
    @ObservedObject var login: LoginItem
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Launch at login", isOn: Binding(get: { login.enabled }, set: { login.setEnabled($0) }))
            if login.needsApproval {
                Button("Allow Lumaform in Login Items…") {
                    SMAppService.openSystemSettingsLoginItems()
                }.buttonStyle(.link)
            } else if let error = login.failure {
                Text(error).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Start in the menu bar and resume the last applied wallpaper. Choose Show Lumaform to open the editor.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }.onAppear { login.refresh() }
    }
}
