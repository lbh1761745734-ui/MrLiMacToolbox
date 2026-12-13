import Foundation

struct DevError: LocalizedError {
    let text:String
    init(_ text:String){ self.text=text }
    var errorDescription:String? { text }
}
