// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Mechadendrite", platforms: [.macOS(.v14)],
 targets: [.executableTarget(name: "Mechadendrite", path: "Sources")])
