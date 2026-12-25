// swift-tools-version: 6.1
import PackageDescription

let engine = Target.Dependency.product(name: "KanaKanjiConverterModuleWithDefaultDictionary", package: "AzooKeyKanaKanjiConverter")
let settings: [SwiftSetting] = [.interoperabilityMode(.Cxx), .swiftLanguageMode(.v5)]

let package = Package(
    name: "iikanjikey",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/azooKey/AzooKeyKanaKanjiConverter", revision: "561f6ccd96cd6173285b58bbfdb60649ae668927", traits: ["Zenzai"])
    ],
    targets: [
        .target(name: "IMECore", dependencies: [engine], swiftSettings: settings),
        .executableTarget(name: "iikanjikey", dependencies: ["IMECore"], swiftSettings: settings),
        .executableTarget(name: "fuzz", dependencies: ["IMECore"], swiftSettings: settings),
        .executableTarget(name: "selftest", dependencies: ["IMECore"], swiftSettings: settings),
    ]
)
