import Foundation
@main struct DevProjectTest {
    static func main() throws {
        let project=DevProject(folder:"/tmp/Night & Day",editor:"com.apple.finder",terminal:true,port:5173)
        let data=try JSONEncoder().encode([project])
        let result=try JSONDecoder().decode([DevProject].self,from:data)
        precondition(result.first==project && project.url?.absoluteString=="http://127.0.0.1:5173")
        let invalid=DevProject(folder:"/no-such-toolbox-folder",editor:"unknown",terminal:false,port:65536)
        precondition(invalid.url==nil)
        var rejected=false
        invalid.launch { _ in rejected=true }
        precondition(rejected)
        rejected=false
        let unknown=DevProject(folder:FileManager.default.temporaryDirectory.path,editor:"unknown",terminal:false,port:nil)
        unknown.launch { _ in rejected=true }
        precondition(rejected)
        print("PASS local projects, Unicode-safe path, port validation, missing-folder and invalid editor rejection")
    }
}
