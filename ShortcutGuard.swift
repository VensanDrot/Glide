import Foundation
import Darwin

// Main-thread lifecycle. Pipe closure also restores shortcuts after an app crash.
final class ShortcutGuard {
    private var process:Process?
    private var request:FileHandle?
    private var reply:FileHandle?
    var onFailure:(()->Void)?

    func start() -> Bool {
        stop()
        let child = Process()
        child.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/GlideShortcutGuard")
        child.arguments = ["--guard"]
        let input = Pipe(), output = Pipe()
        child.standardInput = input
        child.standardOutput = output
        child.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                guard let self, self.process === finished else { return }
                self.onFailure?()
            }
        }
        do { try child.run() } catch { return false }
        process = child
        request = input.fileHandleForWriting
        reply = output.fileHandleForReading
        _ = fcntl(input.fileHandleForWriting.fileDescriptor,F_SETNOSIGPIPE,1)
        if refresh() { return true }
        stop()
        return false
    }

    func refresh() -> Bool {
        guard process?.isRunning == true, let request, let reply else { return false }
        do { try request.write(contentsOf:Data([67])) } catch { return false }
        var descriptor = pollfd(fd:reply.fileDescriptor,events:Int16(POLLIN),revents:0)
        guard poll(&descriptor,1,1200) > 0 else { return false }
        return (try? reply.read(upToCount:1)) == Data([89])
    }

    func stop() {
        let old = process
        process = nil
        try? request?.close()
        request = nil
        try? reply?.close()
        reply = nil
        old?.waitUntilExit()
    }

    deinit { stop() }
}
