#if canImport(CarPlay)
import CarPlay
import UIKit

/// CarPlay Audio scene scaffold for Janthina.
/// Wire into Info.plist (`CPTemplateApplicationSceneSessionRoleApplication`)
/// once a paid Apple Developer account with the CarPlay Audio entitlement is active.
@available(iOS 14.0, *)
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var interfaceController: CPInterfaceController?

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didConnect interfaceController: CPInterfaceController
  ) {
    self.interfaceController = interfaceController

    let forYou = CPListTemplate(title: "For You", sections: [])
    forYou.tabImage = UIImage(systemName: "sparkles")

    let podcasts = CPListTemplate(title: "Podcasts", sections: [])
    podcasts.tabImage = UIImage(systemName: "antenna.radiowaves.left.and.right")

    let audiobooks = CPListTemplate(title: "Audiobooks", sections: [])
    audiobooks.tabImage = UIImage(systemName: "book")

    let downloads = CPListTemplate(title: "Downloads", sections: [])
    downloads.tabImage = UIImage(systemName: "arrow.down.circle")

    let tabs = CPTabBarTemplate(templates: [forYou, podcasts, audiobooks, downloads])
    interfaceController.setRootTemplate(tabs, animated: false, completion: nil)
  }

  func templateApplicationScene(
    _ templateApplicationScene: CPTemplateApplicationScene,
    didDisconnectInterfaceController interfaceController: CPInterfaceController
  ) {
    self.interfaceController = nil
  }
}
#endif
