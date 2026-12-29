import CarPlay

final class CarSceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var car: CarController?

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController, to window: CPWindow) {
        car = CarController(interface: interfaceController, window: window)
    }

    func templateApplicationScene(_ scene: CPTemplateApplicationScene, didDisconnect interfaceController: CPInterfaceController, from window: CPWindow) {
        car?.disconnect()
        car = nil
    }
}
