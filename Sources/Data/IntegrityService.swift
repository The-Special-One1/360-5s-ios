import CryptoKit
import Foundation

enum IntegrityService {
    static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: 1_024 * 1_024)
            if chunk.isEmpty { return false }
            hasher.update(data: chunk)
            return true
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func verify(fileURL: URL, expectedSha256: String) -> Bool {
        guard let actual = try? sha256Hex(of: fileURL) else { return false }
        return actual.lowercased() == expectedSha256.lowercased()
    }
}
