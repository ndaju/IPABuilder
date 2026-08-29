import Foundation

struct BuildOutcome: Sendable {
    let succeeded: Bool
    let cancelled: Bool
    let message: String
}

enum BuildRunner {
    private static var currentProcess: Process?
    private static var isCancelling = false

    static func run(scheme: String, projectPath: String, outputFolder: String) async -> BuildOutcome {
        let home = NSHomeDirectory()
        let payloadDir = "\(outputFolder)/Payload"

        let script = """
        export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
        export HOME="\(home)"
        export DEVELOPER_DIR="$(xcode-select -p 2>/dev/null || echo /Applications/Xcode.app/Contents/Developer)"
        cd "\(projectPath)"
        xcodebuild -scheme "\(scheme)" -configuration Debug -sdk iphoneos CODE_SIGNING_ALLOWED=NO
        mkdir -p "\(payloadDir)"
        find "\(home)/Library/Developer/Xcode/DerivedData" -name "\(scheme).app" -exec cp -R {} "\(payloadDir)/" \\;
        cd "\(outputFolder)" && zip -r "\(scheme).ipa" Payload
        rm -rf "\(payloadDir)"
        """

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    _ = try runShell(script)
                    currentProcess = nil
                    continuation.resume(returning: BuildOutcome(succeeded: true, cancelled: false, message: "\(outputFolder)/\(scheme).ipa"))
                } catch {
                    let wasCancelled = isCancelling
                    isCancelling = false
                    currentProcess = nil
                    continuation.resume(returning: BuildOutcome(succeeded: false, cancelled: wasCancelled, message: error.localizedDescription))
                }
            }
        }
    }

    static func cancel() {
        isCancelling = true
        currentProcess?.terminate()
    }

    private static func runShell(_ command: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", command]
        process.environment = [
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
            "HOME": NSHomeDirectory()
        ]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        process.standardInput = FileHandle.nullDevice

        currentProcess = process
        try process.run()
        process.waitUntilExit()

        let output = String(data: outputPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        guard process.terminationStatus == 0 else {
            let error = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let detail = error.trimmingCharacters(in: .whitespacesAndNewlines)
            let message = detail.isEmpty ? output.trimmingCharacters(in: .whitespacesAndNewlines) : detail
            let reason = message.isEmpty ? "Unknown error (status \(process.terminationStatus))" : message
            throw NSError(domain: "IPABuilder", code: Int(process.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: reason])
        }
        return output.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
