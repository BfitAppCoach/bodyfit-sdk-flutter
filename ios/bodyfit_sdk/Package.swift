// swift-tools-version: 5.9
// The iOS side of the bodyfit_sdk plugin. It calls the Bodyfit SDK for iOS.

import Foundation
import PackageDescription

// The Bodyfit SDK for iOS, at the exact version this plugin was built and tested with.
// While developing the SDK, set BODYFIT_SDK_IOS_PATH to a local package that provides the Bodyfit
// library, and the plugin uses that package instead.
let bodyfitPackage: Package.Dependency
let bodyfitPackageIdentity: String
if let localPath = Context.environment["BODYFIT_SDK_IOS_PATH"], !localPath.isEmpty {
    bodyfitPackage = .package(path: localPath)
    bodyfitPackageIdentity = URL(fileURLWithPath: localPath).standardizedFileURL.lastPathComponent
} else {
    bodyfitPackage = .package(url: "https://github.com/BfitAppCoach/bodyfit-sdk-ios", exact: "1.4.1")
    bodyfitPackageIdentity = "bodyfit-sdk-ios"
}

let package = Package(
    name: "bodyfit_sdk",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "bodyfit-sdk", targets: ["bodyfit_sdk"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        bodyfitPackage,
    ],
    targets: [
        .target(
            name: "bodyfit_sdk",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "Bodyfit", package: bodyfitPackageIdentity),
            ]
        )
    ]
)
