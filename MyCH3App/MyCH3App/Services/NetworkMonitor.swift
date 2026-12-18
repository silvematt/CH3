import Foundation
import Network
import Observation

/// What kind of network the phone is on (Dec 18). iOS tells us at once, without downloading
/// anything: NWPathMonitor reports every change, such as joining Wi-Fi, losing the connection or
/// turning on Low Data Mode.
@MainActor
@Observable
final class NetworkMonitor {
    nonisolated struct Status: Equatable, Sendable {
        var isConnected: Bool
        /// Mobile data or a personal hotspot: data that costs money (Apple's "expensive").
        var isExpensive: Bool
        /// Low Data Mode is on (Apple's "constrained").
        var isConstrained: Bool
        var isWiFi: Bool
    }

    /// nil until iOS's first report, a moment after launch.
    private(set) var status: Status?
    @ObservationIgnored private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = Self.handler { [weak self] status in
            // One fixed reference for the hop to the main thread, as in PlayerEngine.
            guard let self else { return }
            Task { @MainActor in self.status = status }
        }
        monitor.start(queue: DispatchQueue(label: "NetworkMonitor"))
    }

    /// iOS calls the handler on the monitor's own queue, not the main thread. Built outside the
    /// main actor so Swift doesn't stop the app when it does; it only copies the values across.
    private nonisolated static func handler(
        _ deliver: @escaping @Sendable (Status) -> Void
    ) -> @Sendable (NWPath) -> Void {
        { path in
            deliver(Status(
                isConnected: path.status == .satisfied,
                isExpensive: path.isExpensive,
                isConstrained: path.isConstrained,
                isWiFi: path.usesInterfaceType(.wifi)
            ))
        }
    }
}
