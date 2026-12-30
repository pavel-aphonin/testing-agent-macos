// One operation per process. Never pass secrets as arguments or include them in errors.
import Foundation
import Security

let args = CommandLine.arguments
guard args.count == 3, UUID(uuidString: args[2]) != nil else { exit(2) }
let query: [String:Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "ai.markov.agent.personal",
    kSecAttrAccount as String: args[2],
    kSecAttrSynchronizable as String: false
]
switch args[1] {
case "store":
    var attributes = query
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard !data.isEmpty, data.count < 16384 else { exit(2) }
    attributes[kSecValueData as String] = data
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else { exit(1) }
case "read":
    var request = query
    request[kSecReturnData as String] = true
    var result: CFTypeRef?
    guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
          let data = result as? Data else { exit(1) }
    FileHandle.standardOutput.write(data)
case "delete":
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else { exit(1) }
default:
    exit(2)
}
