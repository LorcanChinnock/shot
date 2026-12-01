import Foundation

public enum MovieStampBox {
    public static let userType: [UInt8] = [0xC1, 0x39, 0xE8, 0x73, 0x5D, 0x5B, 0x40, 0x8C, 0x84, 0x68, 0xDB, 0xAD, 0x54, 0x60, 0x85, 0xF6]
    static let headerLength = 8 + 16
    static let longestOwnID: UInt64 = 256
    static let longestOwnUUIDBody = UInt64(userType.count) + longestOwnID

    public struct Box: Equatable, Sendable {
        public var offset: UInt64
        public var size: UInt64
        public var headerSize: UInt64
        public var type: String
    }

    public static func box(id: String) -> Data {
        let payload = Data(id.utf8)
        var data = Data()
        let size = UInt32(headerLength + payload.count)
        data.append(contentsOf: [UInt8(size >> 24), UInt8(size >> 16 & 0xFF), UInt8(size >> 8 & 0xFF), UInt8(size & 0xFF)])
        data.append(contentsOf: Array("uuid".utf8))
        data.append(contentsOf: userType)
        data.append(payload)
        return data
    }

    public static func box(header: Data, at offset: UInt64, fileSize: UInt64) -> Box? {
        let bytes = [UInt8](header)
        guard bytes.count >= 8 else {
            return nil
        }
        var size = bytes[0..<4].reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        var headerSize: UInt64 = 8
        let type = String(decoding: bytes[4..<8], as: UTF8.self)
        if size == 1 {
            guard bytes.count >= 16 else {
                return nil
            }
            size = bytes[8..<16].reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
            headerSize = 16
        }
        guard size >= headerSize, offset <= fileSize, size <= fileSize - offset else {
            return nil
        }
        return Box(offset: offset, size: size, headerSize: headerSize, type: type)
    }

    public static func tiles(_ boxes: [Box], fileSize: UInt64) -> Bool {
        var end: UInt64 = 0
        for box in boxes {
            guard box.offset == end else {
                return false
            }
            end = box.offset + box.size
        }
        return !boxes.isEmpty && end == fileSize
    }

    public static func id(inUUIDBody body: Data) -> String? {
        let bytes = [UInt8](body)
        guard bytes.count > 16, Array(bytes[0..<16]) == userType else {
            return nil
        }
        return String(bytes: bytes[16...], encoding: .utf8)
    }
}
