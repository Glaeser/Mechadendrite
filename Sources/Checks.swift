import AppKit

func runChecks() {
    let settings = Settings()
    for n in 1...4 {
        let points = Dictionary(uniqueKeysWithValues:(1...n).map { (Int32($0),CGPoint.zero) })
        var s = Stroke(start:1,last:1)
        s.update(points,1)
        for tap in [false,true] {
            precondition(s.action(settings.pad,tap:tap,now:1.1) == .native)
            precondition(s.action(settings.mouse,tap:tap,now:1.1) == [Action.native,.right,.middle,.native][n-1])
        }
        var moved = points
        moved[1] = CGPoint(x:0.1,y:0)
        s.update(moved,1.05)
        precondition(s.action(settings.mouse,tap:true,now:1.1) == .native)
        let engine = Engine()
        engine.enabled = true
        engine.profiles = [1:settings.mouse,2:settings.pad]
        engine.frame(1,points,engine.now)
        let target = [Action.left,.right,.middle,.left][n-1]
        for phase in 0...2 {
            let t = Action.left.event(phase)
            let e = CGEvent(mouseEventSource:nil,mouseType:t,mouseCursorPosition:.zero,mouseButton:.left)!
            engine.handle(t,e)
            precondition(e.type == target.event(phase))
            if phase == 0 {
                precondition(engine.strokes[1]!.action(settings.mouse,tap:true,now:engine.now+0.07) == .native)
                engine.frame(1,[:],engine.now)
            }
        }
        engine.frame(1,points,engine.now)
        engine.frame(2,points,engine.now)
        let e = CGEvent(mouseEventSource:nil,mouseType:.leftMouseDown,mouseCursorPosition:.zero,mouseButton:.left)!
        engine.handle(.leftMouseDown,e)
        precondition(e.type == .leftMouseDown)
    }
    var slow = Stroke(start:1,last:1)
    slow.update([1:.zero,2:.zero,3:.zero],1)
    precondition(slow.action(settings.mouse,tap:true,now:1.39,mouse:true) == .middle)
    precondition(slow.action(settings.mouse,tap:true,now:1.39) == .native)
    precondition(slow.action(settings.mouse,tap:true,now:1.6,mouse:true) == .native)
    var delayed = Stroke(start:1,last:1)
    delayed.update([1:.zero],1)
    delayed.update([1:.zero,2:.zero,3:.zero],2)
    precondition(delayed.action(settings.mouse,tap:false,now:2.1) == .middle)
    precondition(delayed.action(settings.pad,tap:false,now:2.1) == .native)
    // Exercise the real deferred tap path, intercepting both events before posting.
    let probe = Engine()
    probe.enabled = true
    probe.profiles = [1:settings.mouse,2:settings.pad]
    var buttons = [CGEventType]()
    probe.send = { buttons.append($0.type) }
    for n in 2...3 {
        let points = Dictionary(uniqueKeysWithValues:(1...n).map { (Int32($0),CGPoint.zero) })
        for key: UInt in [2,1] {
            buttons.removeAll()
            probe.frame(key,points,probe.now-0.09)
            probe.frame(key,[:],probe.now)
            RunLoop.main.run(until:Date().addingTimeInterval(0.16))
            let expected: [CGEventType] = n == 3 ? [.otherMouseDown,.otherMouseUp] : [.rightMouseDown,.rightMouseUp]
            precondition(buttons == (key == 1 ? expected : []))
        }
    }
    probe.mouseKeys = [1]
    for n in 1...2 {
        buttons.removeAll()
        let t = probe.now
        probe.frame(1,[7:.zero],t-0.8)
        var points: [Int32:CGPoint] = [7:.zero,8:.zero]
        if n == 2 { points[9] = .zero }
        probe.frame(1,points,t-0.08)
        probe.frame(1,[7:.zero],t)
        probe.frame(1,[:],t+0.01)
        RunLoop.main.run(until:Date().addingTimeInterval(0.16))
        precondition(buttons == (n == 1 ? [] : [.rightMouseDown,.rightMouseUp]))
        print("Resting +",n,buttons.map { $0.rawValue })
    }
    print("Gesture checks OK")
}
