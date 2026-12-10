// swift-tools-version: 6.0
// 한글 조합기와 콤보 계산(Core/)을 맥에서 바로 테스트하기 위한 패키지다. 앱 빌드에는 쓰지 않는다.
// 실행: swift test
import PackageDescription

let package = Package(
    name: "TypePopCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TypePopCore", targets: ["TypePopCore"]),
    ],
    targets: [
        .target(name: "TypePopCore", path: "Core"),
        .testTarget(name: "TypePopCoreTests", dependencies: ["TypePopCore"], path: "Tests/TypePopCoreTests"),
    ],
    swiftLanguageModes: [.v5]
)
