// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "engine-test",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/azooKey/AzooKeyKanaKanjiConverter", revision: "561f6ccd96cd6173285b58bbfdb60649ae668927", traits: ["Zenzai"])
    ],
    targets: [
        .executableTarget(
            name: "engine-test",
            dependencies: [.product(name: "KanaKanjiConverterModuleWithDefaultDictionary", package: "AzooKeyKanaKanjiConverter")],
            swiftSettings: [.interoperabilityMode(.Cxx)]
        )
    ]
)
