import AppKit
import CryptoKit
import SwiftUI

// Downloads are restricted to the owner's stable releases in one private repo.
// The GitHub CLI handles its own authentication. Lumaform never reads a token.
enum Releases {
    static let project = "JakeRPeace/Lumaform"
    static let owner = 903465
    static let installed = URL(fileURLWithPath:"/Applications/Lumaform.app",isDirectory:true)
    static let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "0"
    struct Account:Decodable { let id:Int }
    struct Asset:Decodable {
        let name:String
        let id, size:Int
        let digest:String?
        let uploader:Account
    }
    struct Metadata:Decodable {
        let tag_name:String
        let author:Account
        let draft,prerelease:Bool
        let assets:[Asset]
    }
    struct Update {
        let folder:URL
        let bundle:URL
        let version:String
        func discard(){ try? FileManager.default.removeItem(at:folder) }
    }
    enum Issue:LocalizedError {
        case cli, unavailable, unexpected, invalid, install
        var errorDescription:String? {
            switch self {
            case .cli: return "Install the GitHub CLI and sign in to check for updates."
            case .unavailable: return "Couldn’t check the private GitHub release. Check your connection and GitHub CLI access."
            case .unexpected: return "The publisher or release format could not be verified."
            case .invalid: return "The downloaded update failed verification."
            case .install: return "Couldn’t update the installed app. Check write access to Applications."
            }
        }
    }
    private static func run(_ path:String,_ args:[String]) throws -> Data {
        let p=Process(), out=Pipe()
        p.executableURL=URL(fileURLWithPath:path)
        p.arguments=args
        p.currentDirectoryURL=URL(fileURLWithPath:"/")
        var env=ProcessInfo.processInfo.environment
        env["GH_PROMPT_DISABLED"]="1"
        env["GH_NO_UPDATE_NOTIFIER"]="1"
        env["GH_HOST"]="github.com"
        p.environment=env
        p.standardOutput=out
        p.standardError=FileHandle.nullDevice
        p.standardInput=FileHandle.nullDevice
        try p.run()
        let bytes=out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus==0 else {throw Issue.unavailable}
        return bytes
    }
    static func stage(current:String) throws -> Update? {
        let fm=FileManager.default
        guard let gh=["/opt/homebrew/bin/gh","/usr/local/bin/gh"].first(where:{fm.isExecutableFile(atPath:$0)}) else {throw Issue.cli}
        let metadata=try run(gh,["api","--hostname","github.com","repos/\(project)/releases/latest"])
        let release=try JSONDecoder().decode(Metadata.self,from:metadata)
        guard release.author.id==owner, !release.draft, !release.prerelease,
              release.tag_name.range(of:"^v[0-9]+[.][0-9]+[.][0-9]+$",options:.regularExpression) != nil else { throw Issue.unexpected }
        let next=String(release.tag_name.dropFirst())
        guard next.compare(current,options:.numeric) == .orderedDescending else {return nil}
        guard let file=release.assets.first(where:{$0.name=="Lumaform.zip"}),
              file.uploader.id==owner, file.size>0, file.size<64*1024*1024,
              let expected=file.digest, expected.hasPrefix("sha256:") else {throw Issue.unexpected}
        let archive=try run(gh,["api","--hostname","github.com","repos/\(project)/releases/assets/\(file.id)","-H","Accept: application/octet-stream"])
        let digest=SHA256.hash(data:archive).map {String(format:"%02x",$0)}.joined()
        guard archive.count==file.size, expected=="sha256:"+digest else {throw Issue.invalid}
        let folder=try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:installed,create:true)
        do {
            let zip=folder.appendingPathComponent("Lumaform.zip")
            try archive.write(to:zip,options:.withoutOverwriting)
            let bundle=folder.appendingPathComponent("Lumaform.app",isDirectory:true)
            _ = try run("/usr/bin/ditto",["-x","-k",zip.path,folder.path])
            guard (try bundle.resourceValues(forKeys:[.isSymbolicLinkKey])).isSymbolicLink==false,
                  let info=NSDictionary(contentsOf:bundle.appendingPathComponent("Contents/Info.plist")),
                  info["CFBundleIdentifier"] as? String == "studio.lumaform.wallpapers",
                  info["CFBundleExecutable"] as? String == "Lumaform",
                  info["CFBundleShortVersionString"] as? String == next else {throw Issue.invalid}
            _ = try run("/usr/bin/codesign",["--verify","--deep","--strict",bundle.path])
            return Update(folder:folder,bundle:bundle,version:next)
        } catch {
            try? fm.removeItem(at:folder)
            throw Issue.invalid
        }
    }
    static func install(_ update:Update, launchAtLogin:Bool) throws {
        guard Bundle.main.bundleURL.standardizedFileURL.path==installed.path,
              let info=NSDictionary(contentsOf:installed.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleShortVersionString"] as? String==version,
              update.version.compare(version,options:.numeric) == .orderedDescending else { throw Issue.install }
        // Swap on the same volume. Keep the previous app until Launch Services accepts the new one.
        func swap() -> Bool { renamex_np(update.bundle.path,installed.path,UInt32(RENAME_SWAP))==0 }
        guard swap() else {throw Issue.install}
        do {
            var args=["-n","-g",installed.path,"--args","--background","--after-update"]
            if launchAtLogin {args.append("--enable-login")}
            _ = try run("/usr/bin/open",args)
        } catch {
            _ = swap()
            throw Issue.install
        }
    }
}

@MainActor final class Updates: ObservableObject {
    @Published var automatic=UserDefaults.standard.bool(forKey:"automaticUpdates") {
        didSet {
            UserDefaults.standard.set(automatic,forKey:"automaticUpdates")
            if automatic { check() }
            else { pending?.discard(); pending=nil; note=nil }
        }
    }
    @Published private(set) var note:String?
    @Published private(set) var checking=false
    private var pending:Releases.Update?
    private var timer:Timer?
    weak var delegate:AppDelegate?
    var installed:Bool { Bundle.main.bundleURL.standardizedFileURL.path==Releases.installed.path }

    func start(_ app:AppDelegate) {
        delegate=app
        guard installed else {return}
        timer=Timer.scheduledTimer(withTimeInterval:6*3600,repeats:true) { [weak self] _ in
            Task { @MainActor in self?.check() }
        }
        check()
    }
    func check() {
        guard installed && automatic && !checking else {return}
        if pending != nil { installIfReady(); return }
        checking=true
        note="Checking GitHub…"
        Task {
            defer {checking=false}
            do {
                let staged=try await Task.detached(priority:.utility) {
                    try Releases.stage(current:Releases.version)
                }.value
                guard automatic else {staged?.discard();return}
                guard let staged else {note="You’re up to date.";return}
                pending=staged
                note="Version \(staged.version) will install when you close the editor."
                installIfReady()
            } catch { if automatic { note=error.localizedDescription } }
        }
    }
    func installIfReady() {
        guard automatic, let update=pending, let app=delegate,
              app.main?.isVisible != true, app.main?.isMiniaturized != true,
              app.theater==nil, !app.studio.generating, !app.studio.saving else {return}
        defer {update.discard();pending=nil}
        do {
            app.studio.persist()
            app.studio.login.refresh()
            try Releases.install(update,launchAtLogin:app.studio.login.enabled)
            NSApp.terminate(nil)
        } catch { note=error.localizedDescription }
    }
    func cleanup() { timer?.invalidate(); pending?.discard() }
}

struct UpdatePreference:View {
    @ObservedObject var updates:Updates
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            if updates.installed {
                Toggle("Install updates automatically",isOn:$updates.automatic)
                if updates.automatic {
                    Text(updates.note ?? "Check private releases with the GitHub CLI every six hours.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
            }
            HStack {
                Text("Lumaform \(Releases.version)").foregroundStyle(.secondary)
                Spacer()
                if updates.installed && updates.automatic {
                    Button("Check now"){updates.check()}.buttonStyle(.link).disabled(updates.checking)
                }
            }.font(.caption)
        }
    }
}
