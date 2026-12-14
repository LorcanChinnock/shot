import Foundation
import Testing

final class InMemoryDefaults: UserDefaults, @unchecked Sendable {
    private let lock = NSLock()
    private var saved: [String: Any] = [:]
    private var registered: [String: Any] = [:]

    var savedValues: [String: Any] { lock.withLock { saved } }

    override func object(forKey key: String) -> Any? { lock.withLock { saved[key] ?? registered[key] } }

    override func set(_ value: Any?, forKey key: String) {
        lock.withLock { saved[key] = value.map { $0 as AnyObject } }
    }

    override func set(_ value: Bool, forKey key: String) { set(NSNumber(value: value) as Any, forKey: key) }
    override func set(_ value: Int, forKey key: String) { set(NSNumber(value: value) as Any, forKey: key) }
    override func set(_ value: Double, forKey key: String) { set(NSNumber(value: value) as Any, forKey: key) }
    override func set(_ value: Float, forKey key: String) { set(NSNumber(value: value) as Any, forKey: key) }

    override func removeObject(forKey key: String) {
        lock.withLock { saved[key] = nil }
    }

    override func register(defaults: [String: Any]) {
        lock.withLock { registered.merge(defaults.mapValues { $0 as AnyObject }) { _, new in new } }
    }

    override func string(forKey key: String) -> String? {
        object(forKey: key).flatMap { $0 as? String ?? ($0 as? NSNumber)?.stringValue }
    }

    override func data(forKey key: String) -> Data? { object(forKey: key) as? Data }
    override func array(forKey key: String) -> [Any]? { object(forKey: key) as? [Any] }
    override func stringArray(forKey key: String) -> [String]? { object(forKey: key) as? [String] }
    override func dictionary(forKey key: String) -> [String: Any]? { object(forKey: key) as? [String: Any] }
    override func integer(forKey key: String) -> Int { number(forKey: key)?.intValue ?? 0 }
    override func double(forKey key: String) -> Double { number(forKey: key)?.doubleValue ?? 0 }
    override func float(forKey key: String) -> Float { number(forKey: key)?.floatValue ?? 0 }

    override func bool(forKey key: String) -> Bool {
        if let text = object(forKey: key) as? String {
            return ["1", "yes", "true"].contains(text.lowercased())
        }
        return number(forKey: key)?.boolValue ?? false
    }

    override func synchronize() -> Bool { true }

    private func number(forKey key: String) -> NSNumber? {
        switch object(forKey: key) {
        case let number as NSNumber: number
        case let text as String: Double(text).map(NSNumber.init(value:))
        default: nil
        }
    }
}

@Test func theInMemoryStoreReadsTypesAsUserDefaultsDoes() throws {
    let store = try #require(InMemoryDefaults(suiteName: nil))
    let readByMacOS: [(text: String, bool: Bool, double: Double)] = [
        ("12", false, 12), ("1", true, 1), ("YES", true, 0), ("true", true, 0), ("0", false, 0), ("no", false, 0), ("4.5", false, 4.5),
    ]
    for expected in readByMacOS {
        store.set(expected.text, forKey: "text")
        #expect(store.bool(forKey: "text") == expected.bool, "\(expected.text)")
        #expect(store.double(forKey: "text") == expected.double, "\(expected.text)")
    }
    store.set(4.5, forKey: "number")
    #expect(store.string(forKey: "number") == "4.5")
    #expect(store.bool(forKey: "number"))
    store.set(true, forKey: "flag")
    #expect(store.string(forKey: "flag") == "1")
    #expect(store.object(forKey: "flag") as? Bool == true)
    #expect(store.object(forKey: "missing") == nil && !store.bool(forKey: "missing") && store.integer(forKey: "missing") == 0)
}

@Test func aRemovedValueFallsBackToTheRegisteredOneAndIsNotSaved() throws {
    let store = try #require(InMemoryDefaults(suiteName: nil))
    store.register(defaults: ["size": 3])
    store.set(5, forKey: "size")
    #expect(store.integer(forKey: "size") == 5)
    store.removeObject(forKey: "size")
    #expect(store.integer(forKey: "size") == 3)
    #expect(store.savedValues.isEmpty)
}
