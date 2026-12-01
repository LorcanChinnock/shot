import ShotCore
import SwiftUI

@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    private var values: [String: Any] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        reload()
        observers.append(NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: defaults, queue: nil) { [weak self] _ in
            if Thread.isMainThread {
                MainActor.assumeIsolated { self?.reload() }
            } else {
                Task { @MainActor in self?.reload() }
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        })
    }

    func value(forKey key: String) -> Any? {
        values[key]
    }

    func set(_ value: Any, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    private func reload() {
        var fresh: [String: Any] = [:]
        for key in Preferences.defaults.keys {
            fresh[key] = defaults.object(forKey: key)
        }
        if !(fresh as NSDictionary).isEqual(to: values) {
            values = fresh
        }
    }
}

@MainActor private let registeredDefaults = Preferences.defaults

@MainActor
@propertyWrapper
struct Setting<Value> {
    private let key: String
    private let fallback: Value
    private let read: (Any?) -> Value?
    private let write: (Value) -> Any

    init(wrappedValue: Value, _ key: String) {
        self.key = key
        fallback = wrappedValue
        read = { $0 as? Value }
        write = { $0 }
    }

    init(_ key: String) {
        guard let fallback = registeredDefaults[key] as? Value else {
            preconditionFailure("\(key) has no registered default of type \(Value.self)")
        }
        self.init(wrappedValue: fallback, key)
    }

    var wrappedValue: Value {
        get { read(SettingsStore.shared.value(forKey: key)) ?? fallback }
        nonmutating set { SettingsStore.shared.set(write(newValue), forKey: key) }
    }

    var projectedValue: Binding<Value> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
    }
}

extension Setting where Value: RawRepresentable, Value.RawValue == String {
    init(_ key: String) {
        guard let fallback = (registeredDefaults[key] as? String).flatMap({ Value(rawValue: $0) }) else {
            preconditionFailure("\(key) has no registered default that is a \(Value.self)")
        }
        self.key = key
        self.fallback = fallback
        read = { ($0 as? String).flatMap { Value(rawValue: $0) } }
        write = { $0.rawValue }
    }
}
