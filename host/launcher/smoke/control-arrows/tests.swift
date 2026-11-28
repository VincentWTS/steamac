import AppKit

extension ControlArrowCapture {
    static func runTests() {
        let capture = ControlArrowCapture()
        var focused = true
        var delivered: [UInt16] = []
        var releases = 0
        capture.isFocused = { focused }
        capture.deliver = { delivered.append($0.keyCode); return true }
        capture.releaseKeys = { releases += 1 }
        func key(_ code: CGKeyCode, _ down: Bool, _ flags: CGEventFlags) -> Bool {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
            event.flags = flags
            return capture.handle(down ? .keyDown : .keyUp, event) == nil
        }
        for arrow: CGKeyCode in [123,124,125,126] {
            assert(key(arrow,true,.maskControl))
            assert(key(arrow,true,.maskControl)) // repeat must remain swallowed
            assert(key(arrow,false,[])) // Ctrl can be released before arrow
        }
        assert(delivered.count == 12)
        let modifier = CGEvent(keyboardEventSource:nil,virtualKey:59,keyDown:true)!
        modifier.type = .flagsChanged
        modifier.flags = .maskControl
        assert(capture.handle(.flagsChanged,modifier) == nil)
        assert(delivered.last == 59)
        focused = false
        assert(capture.handle(.flagsChanged,modifier) != nil)
        focused = true
        assert(!key(123,true,[]))
        assert(!key(0,true,.maskControl))
        for extra: CGEventFlags in [.maskCommand,.maskShift,.maskAlternate] {
            assert(!key(123,true,[.maskControl,extra]))
        }
        focused = false
        assert(!key(124,true,.maskControl))
        focused = true
        assert(key(124,true,.maskControl))
        focused = false
        assert(!key(124,false,[]))
        assert(releases == 1)
        focused = true
        capture.menuDepth = 1
        assert(!key(124,true,.maskControl))
        capture.menuDepth = 0
        assert(key(125,true,.maskControl))
        let event = CGEvent(keyboardEventSource:nil,virtualKey:125,keyDown:false)!
        assert(capture.handle(.tapDisabledByTimeout,event) != nil)
        assert(releases == 2)
        assert(!key(125,false,[]))
        capture.deliver = { _ in false }
        assert(!key(123,true,.maskControl))
        print("PASS: arrow keys, repeat, modifier release order, focus loss, menus, tap timeout, delivery failure")
    }
}
ControlArrowCapture.runTests()
