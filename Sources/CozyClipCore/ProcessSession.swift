import Foundation

public struct ProcessResult: Sendable {
    public var exitCode: Int32
    public var stdout: String
    public var stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

public final class ProcessSession: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false

    public init() {}

    public var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    public func cancel() {
        lock.lock()
        cancelled = true
        let running = process
        lock.unlock()
        guard let running, running.isRunning else { return }
        running.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.2) {
            if running.isRunning {
                kill(running.processIdentifier, SIGKILL)
            }
        }
    }

    public func run(
        executable: String,
        arguments: [String],
        currentDirectory: URL? = nil,
        onStdoutLine: (@Sendable (String) -> Void)? = nil,
        onStderrLine: (@Sendable (String) -> Void)? = nil
    ) throws -> ProcessResult {
        if isCancelled {
            throw CozyClipError.cancelled
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let currentDirectory {
            process.currentDirectoryURL = currentDirectory
        }

        var environment = ProcessInfo.processInfo.environment
        var extraPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        if let bundledBin = DependencyLocator.bundledBinDirectory()?.path,
           FileManager.default.fileExists(atPath: bundledBin) {
            extraPath = bundledBin + ":" + extraPath
        }
        let executableDirectory = (executable as NSString).deletingLastPathComponent
        if !executableDirectory.isEmpty {
            extraPath = executableDirectory + ":" + extraPath
        }
        if let existing = environment["PATH"], !existing.isEmpty {
            environment["PATH"] = extraPath + ":" + existing
        } else {
            environment["PATH"] = extraPath
        }
        process.environment = environment

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        process.standardInput = FileHandle.nullDevice

        let stdoutBox = LineBuffer(callback: onStdoutLine)
        let stderrBox = LineBuffer(callback: onStderrLine)

        stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
            stdoutBox.append(handle.availableData)
        }
        stderrPipe.fileHandleForReading.readabilityHandler = { handle in
            stderrBox.append(handle.availableData)
        }

        lock.lock()
        self.process = process
        lock.unlock()

        do {
            try process.run()
        } catch {
            stdoutPipe.fileHandleForReading.readabilityHandler = nil
            stderrPipe.fileHandleForReading.readabilityHandler = nil
            throw CozyClipError.processFailed("Could not start \(executable): \(error.localizedDescription)")
        }

        process.waitUntilExit()

        stdoutPipe.fileHandleForReading.readabilityHandler = nil
        stderrPipe.fileHandleForReading.readabilityHandler = nil
        stdoutBox.append(stdoutPipe.fileHandleForReading.readDataToEndOfFile())
        stderrBox.append(stderrPipe.fileHandleForReading.readDataToEndOfFile())
        stdoutBox.finish()
        stderrBox.finish()

        lock.lock()
        self.process = nil
        let wasCancelled = cancelled
        lock.unlock()

        if wasCancelled {
            throw CozyClipError.cancelled
        }

        return ProcessResult(
            exitCode: process.terminationStatus,
            stdout: stdoutBox.text,
            stderr: stderrBox.text
        )
    }
}

private final class LineBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var pending = Data()
    private var collected = Data()
    private let callback: (@Sendable (String) -> Void)?

    init(callback: (@Sendable (String) -> Void)?) {
        self.callback = callback
    }

    var text: String {
        lock.lock()
        defer { lock.unlock() }
        return String(data: collected, encoding: .utf8) ?? ""
    }

    func append(_ data: Data) {
        guard !data.isEmpty else { return }
        lock.lock()
        pending.append(data)
        collected.append(data)
        var lines: [String] = []
        while let range = pending.range(of: Data([0x0A])) {
            let lineData = pending.subdata(in: pending.startIndex..<range.lowerBound)
            pending.removeSubrange(pending.startIndex..<range.upperBound)
            if let line = String(data: lineData, encoding: .utf8) {
                lines.append(line.trimmingCharacters(in: CharacterSet(charactersIn: "\r")))
            }
        }
        lock.unlock()
        for line in lines where !line.isEmpty {
            callback?(line)
        }
    }

    func finish() {
        lock.lock()
        let leftover = pending
        pending.removeAll()
        lock.unlock()
        if !leftover.isEmpty, let line = String(data: leftover, encoding: .utf8) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                callback?(trimmed)
            }
        }
    }
}
