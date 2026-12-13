import Foundation

public enum TreadmillError: LocalizedError, Equatable {
    case notConnected, refused, noAnswer
    public var errorDescription: String? {
        switch self {
        case .notConnected: "Das Pad ist nicht verbunden."
        case .refused: "Das Pad hat den Befehl abgelehnt."
        case .noAnswer: "Das Pad antwortet nicht."
        }
    }
}

/// Steuerbefehle einer Verbindung. Normale Befehle laufen nacheinander; Stopp überholt alles,
/// verwirft Wartendes und wird auch ohne bestätigte Steuerfreigabe geschrieben.
@MainActor public final class FTMSControl {
    private let timeout: Duration
    private let write: (Data) -> Void
    private var hasControl = false
    private var isConnected = true
    private var lastCommand: Task<Void, Error>?
    private var waiting: (id: Int, opcode: UInt8, reply: CheckedContinuation<Void, Error>)?
    private var commandID = 0
    /// Wird bei Stopp erhöht; Befehle aus einer älteren Runde verfallen.
    private var round = 0

    public init(timeout: Duration = .seconds(3), write: @escaping (Data) -> Void) {
        self.timeout = timeout
        self.write = write
    }

    public func send(_ command: Data) async throws {
        let previous = lastCommand, mine = round
        let task = Task {
            _ = await previous?.result
            guard mine == round else { throw CancellationError() }
            if !hasControl {
                try await exchange(FTMSCodec.requestControl)
                hasControl = true
            }
            guard mine == round else { throw CancellationError() }
            do { try await exchange(command) } catch {
                hasControl = false      // beim nächsten Mal neu anfordern
                throw error
            }
        }
        lastCommand = task
        try await task.value
    }

    public func stop() async throws {
        round += 1
        let mine = round
        answer(.failure(CancellationError()))
        let task = Task {
            do { try await writeStop() } catch {
                guard mine == round, isConnected else { throw error }
                hasControl = false
                try await writeStop()
            }
        }
        lastCommand = task
        try await task.value
    }

    private func writeStop() async throws {
        // Freigabe direkt davor, ohne auf ihre Antwort zu warten.
        if !hasControl, isConnected { write(FTMSCodec.requestControl) }
        try await exchange(FTMSCodec.stop)
    }

    private func exchange(_ data: Data) async throws {
        guard isConnected else { throw TreadmillError.notConnected }
        commandID += 1
        let id = commandID
        try await withCheckedThrowingContinuation { reply in
            waiting = (id, data[data.startIndex], reply)
            write(data)
            Task {
                try? await Task.sleep(for: timeout)
                if waiting?.id == id { answer(.failure(TreadmillError.noAnswer)) }
            }
        }
    }

    /// Antwort des Pads (Control Point).
    public func receive(_ data: Data) {
        guard let r = FTMSCodec.parseResponse(data), r.opcode == waiting?.opcode else { return }
        answer(r.success ? .success(()) : .failure(TreadmillError.refused))
    }

    public func disconnect() {
        isConnected = false
        answer(.failure(TreadmillError.notConnected))
    }

    private func answer(_ result: Result<Void, Error>) {
        let reply = waiting?.reply
        waiting = nil
        reply?.resume(with: result)
    }
}
