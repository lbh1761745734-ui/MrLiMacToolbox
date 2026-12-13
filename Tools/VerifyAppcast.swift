// Verify the exact two files about to be published, with the app's public key.
// No Keychain access, private key or network required.
import Foundation
import CryptoKit

func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data(("Verification failed: " + reason + "\n").utf8))
    exit(1)
}
guard CommandLine.arguments.count == 4 else {
    fail("swift Tools/VerifyAppcast.swift Info.plist appcast.xml MrLiMacToolbox.dmg")
}
let paths = CommandLine.arguments.dropFirst().map {URL(fileURLWithPath: $0)}
guard let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: paths[0]), format: nil) as? [String: Any],
      let key = info["SUPublicEDKey"] as? String, let publicBytes = Data(base64Encoded: key),
      let source = info["SUFeedURL"] as? String,
      let build = info["CFBundleVersion"] as? String,
      let version = info["CFBundleShortVersionString"] as? String,
      let minimum = info["LSMinimumSystemVersion"] as? String,
      info["SURequireSignedFeed"] as? Bool == true,
      info["SUVerifyUpdateBeforeExtraction"] as? Bool == true else {fail("Invalid signing policy")}
let signer = try Curve25519.Signing.PublicKey(rawRepresentation: publicBytes)
let update = try Data(contentsOf: paths[1])
let marker = Data("<!-- sparkle-signatures:\n".utf8)
guard let section = update.range(of: marker, options: .backwards),
      let signatureSection = String(data: update[section.upperBound...], encoding: .utf8) else {fail("Missing feed signature")}
let fields = signatureSection.components(separatedBy:"\n")
let content = update.prefix(upTo:section.lowerBound)
guard fields.count == 4, fields[0].hasPrefix("edSignature: "), fields[1] == "length: \(content.count)",
      fields[2] == "-->", fields[3].isEmpty,
      let signature = Data(base64Encoded:String(fields[0].dropFirst("edSignature: ".count))),
      signer.isValidSignature(signature, for: Data(content)) else {fail("Invalid appcast signature")}
let xml = try XMLDocument(data: Data(content), options:[.nodeLoadExternalEntitiesNever])
let items = try xml.nodes(forXPath:"/rss/channel/item")
guard items.count == 1, let item = items.first as? XMLElement else {fail("Expected exactly one update")}
func field(_ name: String) -> String? {
    item.children?.first { $0.name == "sparkle:" + name }?.stringValue
}
guard let url = URL(string:source),
      (url.scheme == "https" && url.host == "github.com" || url.scheme == "http" && url.host == "127.0.0.1"),
      source.hasSuffix("/releases/latest/download/appcast.xml") else {fail("Unexpected appcast URL")}
let expectedURL = source.replacingOccurrences(of:"/latest/download/appcast.xml", with:"/download/v\(version)/MrLiMacToolbox.dmg")
guard field("version") == build, field("shortVersionString") == version,
      field("minimumSystemVersion") == minimum, field("hardwareRequirements") == "arm64",
      let enclosure = item.elements(forName:"enclosure").first,
      enclosure.attribute(forName:"url")?.stringValue == expectedURL,
      let sigString = enclosure.attribute(forName:"sparkle:edSignature")?.stringValue,
      let sig = Data(base64Encoded:sigString) else {fail("Wrong app build, architecture, URL or signature field")}
let disk = try Data(contentsOf: paths[2], options: .mappedIfSafe)
guard enclosure.attribute(forName:"length")?.stringValue == String(disk.count),
      signer.isValidSignature(sig, for: disk) else {fail("Invalid DMG signature")}
print("Verified signed appcast and DMG for build \(build) at \(expectedURL)")
