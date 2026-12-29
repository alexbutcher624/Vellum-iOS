import Foundation
import LocalAuthentication
import CryptoKit

/// Handles Face ID / Touch ID authentication and salted SHA-256 passcode verification.
enum SecurityService {
    static var biometricTypeName: String {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return "Passcode"
        }
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Biometrics"
        }
    }

    static var canUseBiometrics: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    static func authenticateWithBiometrics(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }

    static func makePasscodeHash(passcode: String) -> (hash: String, salt: String) {
        let salt = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let hash = sha256(passcode + ":" + salt)
        return (hash, salt)
    }

    static func verify(passcode: String, hash: String?, salt: String?) -> Bool {
        guard let hash, let salt else { return false }
        return sha256(passcode + ":" + salt) == hash
    }

    private static func sha256(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
