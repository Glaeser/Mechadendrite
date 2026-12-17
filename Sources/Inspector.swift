import AppKit
import Combine

typealias Frame = @convention(c) (UnsafeRawPointer, UnsafeRawPointer?, Int32, Double, Int32) -> Void
private let receive: Frame = { device, data, count, _, _ in
    let key = UInt(bitPattern: device)
    let time = ProcessInfo.processInfo.systemUptime
    var contacts = [Int32:CGPoint]()
    // Private arm64 MTTouch layout. Copy before returning to the framework.
    if let data, (1...16).contains(count) {
        for i in 0..<Int(count) {
            let ptr = data.advanced(by:96*i)
            let id = ptr.loadUnaligned(fromByteOffset:16,as:Int32.self)
            let x = ptr.loadUnaligned(fromByteOffset:32,as:Float.self)
            let y = ptr.loadUnaligned(fromByteOffset:36,as:Float.self)
            if (0...1).contains(x), (0...1).contains(y) { contacts[id] = CGPoint(x:CGFloat(x),y:CGFloat(y)) }
        }
    }
    let points = contacts
    DispatchQueue.main.async {
        if points.count != count { Inspector.shared.diagnostic = "Sensordaten unvollständig"; Engine.shared.reset(); Engine.shared.strokes[key] = Stroke(start:time,last:time,cancelled:true); return }
        Engine.shared.frame(key,points,time)
        let model = Inspector.shared
        if model.counts[key] != Int(count) { model.counts[key] = Int(count) }
    }
}

final class Inspector: ObservableObject {
    static let shared = Inspector()
    let login = Login()
    @Published var mouse = true
    @Published var settings = Settings.load()
    @Published var counts = [UInt:Int]()
    var devices = [(key: UInt, label: String)]()
    @Published var enabled = false
    @Published var diagnostic = "Bereit"
    @Published var warning = ""
    var roles = [UInt:Bool]()
    func sync() {
        let engine = Engine.shared
        engine.report = { [weak self] value in self?.diagnostic = value }
        engine.reset()
        engine.mouseKeys = Set(roles.filter { $0.value }.keys)
        engine.profiles = roles.mapValues { $0 ? settings.mouse : settings.pad }
    }
    func toggle(_ active:Bool) {
        let engine = Engine.shared
        engine.report = { [weak self] value in self?.diagnostic = value }
        sync()
        warning = ""
        if active && (!AXIsProcessTrusted() || !engine.start()) {
            warning = "Bitte Mechadendrite unter Datenschutz & Sicherheit → Bedienungshilfen erlauben und erneut einschalten."
            return
        }
        enabled = active
        engine.enabled = active
        UserDefaults.standard.set(active,forKey:"clicks.enabled")
    }
    var status = "Keine Sensoren verfügbar"
    private var retained: CFArray?
    private init() {
        guard let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
              let create = dlsym(lib,"MTDeviceCreateList"),
              let family = dlsym(lib,"MTDeviceGetFamilyID"),
              let built = dlsym(lib,"MTDeviceIsBuiltIn"),
              let register = dlsym(lib,"MTRegisterContactFrameCallback"),
              let start = dlsym(lib,"MTDeviceStart") else { return }
        let list = unsafeBitCast(create,to:(@convention(c) ()->Unmanaged<CFArray>?).self)
        let internalDevice = unsafeBitCast(built,to:(@convention(c)(UnsafeRawPointer)->Bool).self)
        let observe = unsafeBitCast(register,to:(@convention(c)(UnsafeRawPointer,Frame)->Void).self)
        let activate = unsafeBitCast(start,to:(@convention(c)(UnsafeRawPointer,Int32)->Int32).self)
        guard let items = list()?.takeRetainedValue() else { return }
        retained = items
        for i in 0..<CFArrayGetCount(items) {
            guard let p = CFArrayGetValueAtIndex(items,i) else { continue }
            observe(p,receive)
            let result = activate(p,0)
            let getID = unsafeBitCast(family,to:(@convention(c)(UnsafeRawPointer,UnsafeMutablePointer<Int32>)->Int32).self)
            var id:Int32 = -1
            let ok = getID(p,&id) == 0
            let pad = internalDevice(p)
            let mouse = !pad && ok && id == 112
            if result == 0 && (pad || mouse) { roles[UInt(bitPattern:p)] = mouse }
            let label = pad ? "Trackpad" : mouse ? "Magic Mouse" : "Extern (nativ)"
            devices.append((UInt(bitPattern:p), "\(label) · Sensor \(i+1)" + (result == 0 ? "" : " Fehler \(result)")))
        }
        if !roles.isEmpty {
            status = "Kontakte live"
            if !CommandLine.arguments.contains("--check") && UserDefaults.standard.bool(forKey:"clicks.enabled") {
                toggle(true)
            }
        }
    }
}
