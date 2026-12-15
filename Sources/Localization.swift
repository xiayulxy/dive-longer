import Foundation

/// The English key is also the fallback for unbundled command-line tools.
/// Skydive accessibility identifiers are protocol values and stay unchanged.
func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}
