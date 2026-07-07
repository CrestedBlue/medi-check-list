import AppKit

// 진입점: LSUIElement(.accessory) 로 Dock 없이 메뉴바 + 배경화면 위젯으로 동작.
// 최상위 코드는 실제로 메인 스레드에서 돌지만 컴파일러상 nonisolated 이므로
// AppDelegate(@MainActor) 생성을 위해 메인 액터 격리를 명시한다.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
