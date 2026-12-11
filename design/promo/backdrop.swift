// 녹화하는 동안 정해진 자리에 검은 판을 깐다. 반투명한 창(Terminal의 Clear Dark 같은) 뒤로 다른 앱 화면이
// 비치지 않게, 녹화할 창 바로 뒤에 둔다. 클릭은 통과시키고 포커스를 가져가지 않는다. 끌 때는 kill.
//   backdrop x,y,w,h   (왼쪽 위 원점, pt)
import AppKit

let n = CommandLine.arguments.dropFirst().first?.split(separator: ",").compactMap { Double($0) } ?? []
guard n.count == 4 else { print("사용: backdrop x,y,w,h"); exit(2) }
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let mainHeight = NSScreen.screens.first?.frame.height ?? 900
let frame = NSRect(x: n[0], y: mainHeight - n[1] - n[3], width: n[2], height: n[3])
let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
window.backgroundColor = .black
window.isOpaque = true
window.hasShadow = false
window.ignoresMouseEvents = true
window.collectionBehavior = [.canJoinAllSpaces, .stationary]
window.orderFrontRegardless()
// 창이 화면에 올라온 뒤에 알린다. 녹화 스크립트는 이 줄을 보고 나서 녹화할 앱을 앞으로 가져온다.
setvbuf(stdout, nil, _IONBF, 0)
DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { print("ready") }
signal(SIGTERM) { _ in exit(0) }
app.run()
