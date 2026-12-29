// swift-tools-version: 5.9
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "SnowView",
    platforms: [.iOS("16.0")],
    products: [
        .iOSApplication(
            name: "SnowView",
            targets: ["AppModule"],
            bundleIdentifier: "kr.snowview.mithra.ipad",
            displayVersion: "1.7",
            bundleVersion: "18",
            appIcon: .placeholder(icon: .camera),
            accentColor: .presetColor(.blue),
            supportedDeviceFamilies: [.pad],
            supportedInterfaceOrientations: [.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight],
            additionalInfoPlistContentFilePath: "Info.plist"
        )
    ],
    targets: [.executableTarget(name: "AppModule", path: ".", exclude: ["Info.plist"])]
)
