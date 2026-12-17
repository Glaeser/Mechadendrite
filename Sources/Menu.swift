import SwiftUI
import ServiceManagement

struct CommandsMenu: View {
    @ObservedObject var model: Inspector
    @Environment(\.openWindow) var openWindow
    func showPanel() {
        openWindow(id:"main")
        NSApp.activate(ignoringOtherApps:true)
    }
    var body: some View {
        Text(model.enabled ? "Mechadendrite aktiv" : "Mechadendrite pausiert")
        Button(model.enabled ? "Pausieren" : "Aktivieren") {
            model.toggle(!model.enabled)
            if !model.warning.isEmpty { showPanel() }
        }.disabled(model.roles.isEmpty)
        Button("Einstellungen öffnen …",action:showPanel).keyboardShortcut(",")
        Divider()
        Button("Mechadendrite beenden") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

final class Login: ObservableObject {
    @Published var status = SMAppService.mainApp.status
    @Published var failure = ""
    func refresh() { status = SMAppService.mainApp.status }
    func change(_ on:Bool) {
        failure = ""
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch { failure = error.localizedDescription }
        refresh()
    }
}
struct LoginControl: View {
    @ObservedObject var login: Login
    var body: some View {
        Toggle("Bei der Anmeldung starten",isOn:Binding(get:{
            login.status == .enabled || login.status == .requiresApproval
        },set:login.change)).toggleStyle(.switch)
        if login.status == .requiresApproval {
            Button("In Anmeldeobjekten erlauben …") { SMAppService.openSystemSettingsLoginItems() }
        }
        if !login.failure.isEmpty { Text(login.failure).foregroundStyle(.orange).fixedSize(horizontal:false, vertical:true) }
    }
}
