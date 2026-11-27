import Foundation

struct KeyedPlistObjectResolver {
  let objects: [Any]

  func resolve(_ value: Any?) -> Any? {
    guard let value else { return nil }
    if let index = uidIndex(value) {
      guard objects.indices.contains(index) else { return nil }
      return objects[index]
    }
    return value
  }

  func uidIndex(_ value: Any) -> Int? {
    if value is String || value is Bool || value is NSNull {
      return nil
    }
    if value is [Any] || value is NSArray || value is [String: Any] || value is NSDictionary {
      return nil
    }

    let description = String(describing: value)
    guard description.contains("KeyedArchiverUID") else { return nil }
    guard let markerRange = description.range(of: "value = ") else { return nil }
    let digits = description[markerRange.upperBound...].prefix { $0.isNumber }
    return digits.isEmpty ? nil : Int(digits)
  }

  /// Раскрывает `NSDictionary` из `NSKeyedArchiver` (`NS.keys` / `NS.objects`) в словарь со строковыми ключами.
  func dictionaryPayload(_ value: Any?) -> [String: Any]? {
    guard let resolved = resolve(value) else { return nil }
    guard let dict = plainDictionary(resolved) else { return nil }
    guard dict["NS.keys"] != nil else { return dict }

    let keyRefs = anyArray(dict["NS.keys"]) ?? []
    let valueRefs = anyArray(dict["NS.objects"]) ?? []
    guard keyRefs.count == valueRefs.count else { return nil }

    var flat: [String: Any] = [:]
    for (keyRef, valueRef) in zip(keyRefs, valueRefs) {
      guard let key = resolve(keyRef) as? String else { continue }
      flat[key] = valueRef
    }
    return flat
  }

  func objectReferences(from value: Any?) -> [Any] {
    guard let value else { return [] }
    if let refs = value as? [Any] { return refs }
    if let refs = value as? NSArray as? [Any] { return refs }

    guard let resolved = resolve(value) else { return [] }
    if let refs = resolved as? [Any] { return refs }
    if let refs = resolved as? NSArray as? [Any] { return refs }
    if let container = resolved as? [String: Any], let refs = container["NS.objects"] {
      return objectReferences(from: refs)
    }
    return []
  }

  private func plainDictionary(_ value: Any) -> [String: Any]? {
    if let dict = value as? [String: Any] { return dict }
    return (value as? NSDictionary) as? [String: Any]
  }

  private func anyArray(_ value: Any?) -> [Any]? {
    guard let value else { return nil }
    if let array = value as? [Any] { return array }
    return (value as? NSArray) as? [Any]
  }
}