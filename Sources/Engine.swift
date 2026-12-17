import AppKit

struct Stroke {
    var start: Double
    var last: Double
    var origins = [Int32:CGPoint]()
    var count = 0
    var peak = 0
    var cancelled = false
    var clicked = false
    var tapBlocked = false
    mutating func update(_ points: [Int32:CGPoint], _ time: Double) {
        last = time
        if points.count > 3 { cancelled = true }
        if points.count > count && (count < peak || time-start > 0.14) { tapBlocked = true }
        count = points.count
        peak = max(peak,count)
        for (id,p) in points {
            let from = origins[id] ?? p
            origins[id] = from
            if hypot(from.x-p.x, from.y-p.y) > 0.055 { tapBlocked = true }
        }
        if origins.count > peak { tapBlocked = true }
    }
    func action(_ profile: Profile, tap: Bool, now: Double, mouse: Bool = false) -> Action {
        let n = tap ? peak : count
        guard !cancelled, !clicked, (1...3).contains(n), now-last < (tap ? (mouse ? 0.45 : 0.3) : 0.65) else { return .native }
        if tap { return !tapBlocked && (0.02...(mouse ? 0.45 : 0.30)).contains(now-start) ? profile.tap[n-1] : .native }
        return profile.click[n-1]
    }
}

extension Action {
    var button: CGMouseButton? {
        switch self {
        case .native: return nil
        case .left: return .left
        case .middle: return .center
        case .right: return .right
        }
    }
    func event(_ phase: Int) -> CGEventType {
        switch self {
        case .left: return [CGEventType.leftMouseDown,.leftMouseDragged,.leftMouseUp][phase]
        case .right: return [CGEventType.rightMouseDown,.rightMouseDragged,.rightMouseUp][phase]
        default: return [CGEventType.otherMouseDown,.otherMouseDragged,.otherMouseUp][phase]
        }
    }
}

final class Engine {
    static let shared = Engine()
    var strokes = [UInt:Stroke]()
    var send: (CGEvent) -> Void = { $0.post(tap:.cghidEventTap) }
    var report: (String)->Void = { _ in }
    private var resting = [UInt:Set<Int32>]()
    var mouseKeys = Set<UInt>()
    var profiles = [UInt:Profile]()
    private var port: CFMachPort?
    private var held = [CGEventType:Action]()
    private var generation = 0
    private let marker: Int64 = 0x4D44454E
    var enabled = false
    var now: Double { ProcessInfo.processInfo.systemUptime }

    func reset() {
        generation += 1
        for key in Array(strokes.keys) { strokes[key]?.cancelled = true }
    }
    func frame(_ key: UInt, _ points: [Int32:CGPoint], _ time: Double) {
        // A single resting finger may stay on the mouse during a short chord.
        if let old = strokes[key], old.count == 1, old.peak == 1,
           points.count > 1, time-old.start > 0.14, !old.clicked,
           profiles[key] != nil, profiles[key] != Settings().pad,
           strokes.count == 1, held.isEmpty, enabled {
            resting[key] = Set(old.origins.keys).intersection(points.keys)
            strokes[key] = Stroke(start:time,last:time)
        }
        let returned = points.count == 1 && resting[key] == Set(points.keys)
        guard !points.isEmpty && !returned else {
            let restingCount = resting.removeValue(forKey:key)?.count ?? 0
            defer {
                if returned {
                    var baseline = Stroke(start:time,last:time,tapBlocked:true)
                    baseline.update(points,time)
                    strokes[key] = baseline
                }
            }
            guard var s = strokes.removeValue(forKey:key), enabled, let profile = profiles[key] else { return }
            // Physical clicks use all contacts. Taps count only newly placed fingers.
            if mouseKeys.contains(key) {
                s.peak = max(0,s.peak - restingCount)
                if !s.clicked && s.peak == 1 && profile.tap[0] == .native {
                    report("Tipp mit 1 Finger · macOS")
                }
            }
            guard let button = s.action(profile,tap:true,now:time,mouse:mouseKeys.contains(key)).button else {
                if !s.clicked && s.peak > 1 && profile != Settings().pad {
                    let reason = s.cancelled ? "Scrollen oder parallele Eingabe" : s.tapBlocked ? "Bewegung oder Fingerwechsel" : (s.peak <= 3 && profile.tap[s.peak-1] == .native ? "macOS" : "Dauer \(Int((time-s.start)*1000)) ms")
                    report("Tipp mit \(s.peak) Fingern · \(reason)")
                }
                return
            }
            let ticket = generation
            DispatchQueue.main.asyncAfter(deadline:.now()+0.045) { [self] in
                guard ticket == generation, enabled, held.isEmpty, now-time < 0.2,
                      let location = CGEvent(source:nil)?.location else { return }
                let action: Action = button == .left ? .left : button == .right ? .right : .middle
                func make(_ phase:Int) -> CGEvent? {
                    let e = CGEvent(mouseEventSource:nil, mouseType:action.event(phase), mouseCursorPosition:location, mouseButton:button)
                    e?.setIntegerValueField(.eventSourceUserData,value:marker)
                    e?.setIntegerValueField(.mouseEventClickState,value:1)
                    e?.flags = CGEventSource.flagsState(.combinedSessionState)
                    return e
                }
                guard let down = make(0), let up = make(2) else { return }
                send(down)
                report("Tipp · \(action.rawValue) angefordert")
                DispatchQueue.main.asyncAfter(deadline:.now()+0.035) { [self] in
                    up.timestamp = DispatchTime.now().uptimeNanoseconds
                    send(up)
                }
            }
            return
        }
        if strokes[key] == nil {
            if !strokes.isEmpty || profiles[key] == nil || profiles[key] == Settings().pad { reset() }
            strokes[key] = Stroke(start:time,last:time,cancelled: !enabled || !held.isEmpty || !strokes.isEmpty)
        }
        strokes[key]?.update(points,time)
    }

    func start() -> Bool {
        if let port { CGEvent.tapEnable(tap:port,enable:true); return true }
        let types: [CGEventType] = [.leftMouseDown,.leftMouseUp,.leftMouseDragged,.rightMouseDown,.rightMouseUp,.rightMouseDragged,.otherMouseDown,.otherMouseUp,.scrollWheel]
        let mask = types.reduce(UInt64(0)) { $0 | (1 << $1.rawValue) }
        guard let tap = CGEvent.tapCreate(tap:.cghidEventTap,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:mask,callback:{ _,type,event,_ in
            Engine.shared.handle(type,event)
            return Unmanaged.passUnretained(event)
        },userInfo:nil) else { return false }
        port = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil,tap,0), .commonModes)
        CGEvent.tapEnable(tap:tap,enable:true)
        return true
    }

    func handle(_ type:CGEventType,_ e:CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reset()
            if let port { CGEvent.tapEnable(tap:port,enable:true) }
            return
        }
        guard e.getIntegerValueField(.eventSourceUserData) != marker else { return }
        if type == .scrollWheel || type == .otherMouseDown { reset(); return }
        // Keep the same button through drag and release, even after fingers lift.
        for source in [Action.left,.right] {
            let down = source.event(0)
            guard let phase = (0...2).first(where:{ source.event($0) == type }) else { continue }
            if phase == 0 {
                generation += 1
                held[down] = nil
                if enabled, held.isEmpty, strokes.count == 1, let (key,s) = strokes.first, let profile = profiles[key] {
                    let target = s.action(profile,tap:false,now:now)
                    report("Klick mit \(s.count) Fingern · \(target.rawValue)")
                    if target != .native && target != source { held[down] = target }
                }
                for key in Array(strokes.keys) { strokes[key]?.clicked = true }
            }
            if let target = held[down], let b = target.button {
                e.type = target.event(phase)
                e.setIntegerValueField(.mouseEventButtonNumber,value:Int64(b.rawValue))
                if phase == 2 { held[down] = nil }
            }
            return
        }
    }
}
