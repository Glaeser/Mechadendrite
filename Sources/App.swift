import SwiftUI

enum Action: String, Codable, CaseIterable {
    case native = "macOS", left = "Linksklick", right = "Rechtsklick", middle = "Mittelklick"
}
struct Profile: Codable, Equatable {
    var tap: [Action] = [.native,.right,.middle]
    var click: [Action] = [.native,.right,.middle]
}
struct Settings: Codable, Equatable {
    var mouse = Profile()
    var pad = Profile(tap: Array(repeating:.native,count:3), click:Array(repeating:.native,count:3))
    var valid: Bool { [mouse,pad].allSatisfy { $0.tap.count == 3 && $0.click.count == 3 } }
    static func load() -> Self {
        let current = UserDefaults.standard.data(forKey:"profiles.v2")
        guard let data = current ?? UserDefaults.standard.data(forKey:"profiles.v1"),
              let model = try? JSONDecoder().decode(Self.self, from:data), model.valid else { return Self() }
        return current == nil ? Settings(mouse:model.mouse) : model
    }
}
 @main struct Launcher {
    static func main() {
        if CommandLine.arguments.contains("--check") {
            var s = Settings()
            s.mouse.tap[1] = .left
            let copy = try! JSONDecoder().decode(Settings.self,from:JSONEncoder().encode(s))
            precondition(copy == s && copy.pad.tap[1] == .native && copy.mouse.click[1] == .right && copy.pad.click[2] == .native)
            runChecks()
            print("Profile OK", Inspector.shared.devices.map { $0.label })
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            return
        }
        Mechadendrite.main()
    }
}
struct Mechadendrite: App {
    var body: some Scene {
        Window("Mechadendrite", id:"main") { Editor() }.windowResizability(.contentSize)
    }
}
struct Editor: View {
    var settings: Settings { inspector.settings }
    var mouse: Bool { inspector.mouse }
    @ObservedObject private var inspector = Inspector.shared
    var body: some View {
        let profile = mouse ? $inspector.settings.mouse : $inspector.settings.pad
        VStack(alignment:.leading,spacing:18) {
            Label("Mechadendrite",systemImage:"hand.tap.fill").font(.title.bold()).foregroundStyle(.teal)
            Picker("Profil", selection:$inspector.mouse) {
                Text("Magic Mouse").tag(true)
                Text("Internes Trackpad").tag(false)
            }.pickerStyle(.segmented).labelsHidden()
            Grid(horizontalSpacing:16,verticalSpacing:12) {
                GridRow { Text("Finger"); Text("Tippen"); Text("Klicken") }.bold()
                ForEach(0..<3) { i in
                    GridRow {
                        Text(String(i+1))
                        menu(profile.tap[i])
                        menu(profile.click[i])
                    }
                }
            }
            Divider()
            Text(inspector.status).bold()
            ForEach(inspector.devices,id: \.key) { d in
                HStack {
                    Text(d.label)
                    Spacer()
                    Text("\(inspector.counts[d.key, default:0]) Kontakte").monospacedDigit()
                }
            }
            Text("0.2.3 · " + inspector.diagnostic).font(.callout).foregroundStyle(.secondary)
            TestSurface().frame(height:64)
            Toggle("Klickbelegung aktiv", isOn:Binding(get:{inspector.enabled},set:inspector.toggle))
                .toggleStyle(.switch).disabled(inspector.roles.isEmpty)
            if !inspector.warning.isEmpty {
                Text(inspector.warning).fixedSize(horizontal:false, vertical:true)
                Button("Bedienungshilfen öffnen") {
                    NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
            }
            Button("Profil auf macOS zurücksetzen") {
                profile.wrappedValue = Profile(tap:[.native,.native,.native], click:[.native,.native,.native])
            }
        }.padding(26).frame(width:530).tint(.teal)
        .onChange(of:settings) { _, value in
            inspector.sync()
            if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data,forKey:"profiles.v2") }
        }
    }
    func menu(_ value: Binding<Action>) -> some View {
        Picker("Aktion",selection:value) {
            ForEach(Action.allCases,id: \.self) { Text($0.rawValue).tag($0) }
        }.labelsHidden().frame(width:170)
    }
}

struct TestSurface: NSViewRepresentable {
    final class Receiver: NSView {
        var count = 0
        var message = "Hier tippen · Empfang testen"
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        func show(_ event:NSEvent, _ released:Bool) {
            if !released { count += 1 }
            let name = [0:"Linksklick",1:"Rechtsklick",2:"Mittelklick"][event.buttonNumber] ?? "Andere Taste"
            message = "#\(count) · \(name) empfangen · " + (released ? "losgelassen" : "gedrückt")
            needsDisplay = true
            setAccessibilityLabel(message)
        }
        override func mouseDown(with event:NSEvent) { show(event,false) }
        override func rightMouseDown(with event:NSEvent) { show(event,false) }
        override func otherMouseDown(with event:NSEvent) { show(event,false) }
        override func mouseUp(with event:NSEvent) { show(event,true) }
        override func rightMouseUp(with event:NSEvent) { show(event,true) }
        override func otherMouseUp(with event:NSEvent) { show(event,true) }
        override func draw(_ dirtyRect:NSRect) {
            NSColor.systemTeal.withAlphaComponent(0.16).setFill()
            NSBezierPath(roundedRect:bounds,xRadius:10,yRadius:10).fill()
            let text = NSAttributedString(string:message,attributes:[.font:NSFont.systemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.labelColor])
            text.draw(at:NSPoint(x:bounds.midX-text.size().width/2,y:bounds.midY-text.size().height/2))
        }
    }
    func makeNSView(context:Context) -> Receiver {
        let v = Receiver()
        v.setAccessibilityElement(true)
        v.setAccessibilityRole(.staticText)
        v.setAccessibilityLabel(v.message)
        return v
    }
    func updateNSView(_ view:Receiver,context:Context) {}
}
