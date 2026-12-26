import Foundation
import Observation

/// Every switch in Settings (Dec 19). One shared object: the screens read it to decide what to show,
/// and the services to decide what to do, so a switch works the moment it's flipped.
///
/// The defaults suit someone who never opens Settings: Apple asks for "default settings that give
/// the best experience to the largest number of people" (E16).
@MainActor
@Observable
final class AppSettings {
    // Prefetching
    var prefetching = true { didSet { save(prefetching, as: .prefetching) } }
    var showsPrefetchBars = false { didSet { save(showsPrefetchBars, as: .showsPrefetchBars) } }
    var showsNetworkWarning = true { didSet { save(showsNetworkWarning, as: .showsNetworkWarning) } }
    var prefetchesOnMobileData = false { didSet { save(prefetchesOnMobileData, as: .prefetchesOnMobileData) } }
    // Adaptive buffer
    var adaptiveBuffer = true { didSet { save(adaptiveBuffer, as: .adaptiveBuffer) } }
    // On screen
    var showsPlaybackStats = true { didSet { save(showsPlaybackStats, as: .showsPlaybackStats) } }
    var showsQualityBadge = true { didSet { save(showsQualityBadge, as: .showsQualityBadge) } }
    var showsLibraryNumbers = true { didSet { save(showsLibraryNumbers, as: .showsLibraryNumbers) } }
    // Storage
    var cachesCovers = true { didSet { save(cachesCovers, as: .cachesCovers) } }
    // General
    var keepsScreenOn = true { didSet { save(keepsScreenOn, as: .keepsScreenOn) } }

    private enum Key: String, CaseIterable {
        case prefetching, showsPrefetchBars, showsNetworkWarning, prefetchesOnMobileData
        case adaptiveBuffer
        case showsPlaybackStats, showsQualityBadge, showsLibraryNumbers
        case cachesCovers
        case keepsScreenOn

        var defaultValue: Bool {
            switch self {
            // The bars show how prefetching works, which matters in a demo, not for listening (Dec 19).
            case .showsPrefetchBars: false
            // Data that costs money, spent on songs mostly never played.
            case .prefetchesOnMobileData: false
            default: true
            }
        }
    }

    @ObservationIgnored private let store = UserDefaults.standard

    init() {
        // Registered values are only fallbacks for switches never touched; they aren't saved. So a
        // default changed in a later version reaches everyone who never touched that switch.
        store.register(defaults: Dictionary(uniqueKeysWithValues: Key.allCases.map { ($0.rawValue, $0.defaultValue) }))
        load()
    }

    func resetAll() {
        Key.allCases.forEach { store.removeObject(forKey: $0.rawValue) }
        load()
    }

    private func load() {
        prefetching = saved(.prefetching)
        showsPrefetchBars = saved(.showsPrefetchBars)
        showsNetworkWarning = saved(.showsNetworkWarning)
        prefetchesOnMobileData = saved(.prefetchesOnMobileData)
        adaptiveBuffer = saved(.adaptiveBuffer)
        showsPlaybackStats = saved(.showsPlaybackStats)
        showsQualityBadge = saved(.showsQualityBadge)
        showsLibraryNumbers = saved(.showsLibraryNumbers)
        cachesCovers = saved(.cachesCovers)
        keepsScreenOn = saved(.keepsScreenOn)
    }

    private func saved(_ key: Key) -> Bool { store.bool(forKey: key.rawValue) }

    private func save(_ value: Bool, as key: Key) {
        // Loading sets the properties too; what's already stored isn't written again.
        guard saved(key) != value else { return }
        store.set(value, forKey: key.rawValue)
    }
}
