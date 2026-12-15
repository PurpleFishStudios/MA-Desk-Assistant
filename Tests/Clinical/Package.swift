// swift-tools-version: 6.0
// Staged in a temporary directory with a local link to the existing package.
import PackageDescription

let package = Package(
    name: "ReferenceChecks",
    platforms: [.macOS("26.0")],
    dependencies: [.package(path: "ICD10CM")],
    targets: [.executableTarget(name: "ReferenceChecks", dependencies: [
        .product(name: "ICD10CM", package: "ICD10CM")
    ])]
)
