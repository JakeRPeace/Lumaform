// Install a local build. Only an existing Lumaform bundle may be replaced.
import AppKit

let fm=FileManager.default
let id="studio.lumaform.wallpapers"
let newApp=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true).standardizedFileURL
let installed=URL(fileURLWithPath:"/Applications/Lumaform.app",isDirectory:true)
let binary=installed.appendingPathComponent("Contents/MacOS/Lumaform")
func fail(_ message:String) -> Never {
    FileHandle.standardError.write(Data((message+"\n").utf8))
    exit(1)
}
func bundleID(_ url:URL)->String? {
    NSDictionary(contentsOf:url.appendingPathComponent("Contents/Info.plist"))?["CFBundleIdentifier"] as? String
}
guard bundleID(newApp)==id, newApp.path != installed.path else {fail("Expected an independent Lumaform build.")}
let exists=fm.fileExists(atPath:installed.path)
if exists {
    guard bundleID(installed)==id,
        try installed.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink == false else {
        fail("Another app occupies the destination.")
    }
}
let folder=try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:installed,create:true)
let staged=folder.appendingPathComponent("Lumaform.app")
try fm.copyItem(at:newApp,to:staged)
defer {try? fm.removeItem(at:folder)}
let apps=NSRunningApplication.runningApplications(withBundleIdentifier:id)
guard apps.count<=1, apps.allSatisfy({$0.bundleURL?.path==installed.path}) else {
    fail("Close the other copy of Lumaform first.")
}
var login=false
if exists {
    let reader=Process(), pipe=Pipe()
    reader.executableURL=binary
    reader.arguments=["--login-status"]
    reader.standardOutput=pipe
    try reader.run()
    let state=pipe.fileHandleForReading.readDataToEndOfFile()
    reader.waitUntilExit()
    login=String(decoding:state,as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines)=="enabled"
}
var foreground=false
if let old=apps.first {
    foreground = !old.isHidden && old.activationPolicy == .regular
    guard old.terminate() else {fail("Lumaform declined to quit.")}
    for _ in 0..<150 where !old.isTerminated { RunLoop.main.run(until:Date().addingTimeInterval(0.05)) }
    guard old.isTerminated else {fail("Lumaform is still running.")}
}
if exists {
    guard renamex_np(staged.path,installed.path,UInt32(RENAME_SWAP))==0 else {fail("Could not exchange application bundles.")}
} else {
    try fm.moveItem(at:staged,to:installed)
}
let config=NSWorkspace.OpenConfiguration()
config.activates=foreground
config.arguments=["--after-update", foreground || !login ? "--show-editor" : "--background"]
if login {config.arguments.append("--enable-login")}
if CommandLine.arguments.contains("--enable-updates"){config.arguments.append("--enable-updates")}
var finished=false
NSWorkspace.shared.openApplication(at:installed,configuration:config) {app,error in
    guard let app, app.bundleURL?.path==installed.path else {
        if exists { _=renamex_np(staged.path,installed.path,UInt32(RENAME_SWAP)) }
        fail(error?.localizedDescription ?? "Could not start Lumaform.")
    }
    print("Installed and launched \(installed.path)")
    finished=true
}
while !finished {RunLoop.main.run(until:Date().addingTimeInterval(0.08))}
