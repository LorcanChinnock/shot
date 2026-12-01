public enum DeviceChoice: Equatable, Sendable {
    case systemDefault
    case connected(id: String)
    case missing(name: String)

    public init(savedID: String, savedName: String, connectedIDs: [String]) {
        if savedID.isEmpty {
            self = .systemDefault
        } else if connectedIDs.contains(savedID) {
            self = .connected(id: savedID)
        } else {
            self = .missing(name: savedName)
        }
    }
}
