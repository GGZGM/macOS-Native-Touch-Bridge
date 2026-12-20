import AppKit
import SystemExtensions
final class Request: NSObject, OSSystemExtensionRequestDelegate {
    func request(_ request: OSSystemExtensionRequest, actionForReplacingExtension existing: OSSystemExtensionProperties, withExtension ext: OSSystemExtensionProperties) -> OSSystemExtensionRequest.ReplacementAction { .cancel }
    func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) { print("Requires approval") }
    func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) { print(result.rawValue); exit(0) }
    func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) { print(error as NSError); exit(1) }
}
let app = NSApplication.shared
let delegate = Request()
let alert = NSAlert()
alert.messageText = "CFORCE 触控测试"
alert.informativeText = "仅测试 CFORCE 触控接口。需要恢复时重新打开此应用并选择卸载。"
for title in ["取消","卸载","启用测试"] { alert.addButton(withTitle:title) }
let id = "org.example.cfpanel.test.driver"
let req: OSSystemExtensionRequest
switch alert.runModal() {
case .alertSecondButtonReturn: req = .deactivationRequest(forExtensionWithIdentifier:id, queue:.main)
case .alertThirdButtonReturn: req = .activationRequest(forExtensionWithIdentifier:id, queue:.main)
default: exit(0)
}
req.delegate = delegate
OSSystemExtensionManager.shared.submitRequest(req)
app.run()
