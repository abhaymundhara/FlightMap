import SwiftUI
import MapKit

public struct LookAroundView: NSViewControllerRepresentable {
    public let scene: MKLookAroundScene
    
    public init(scene: MKLookAroundScene) {
        self.scene = scene
    }
    
    public func makeNSViewController(context: Context) -> MKLookAroundViewController {
        let vc = MKLookAroundViewController()
        vc.scene = scene
        vc.showsRoadLabels = true
        return vc
    }
    
    public func updateNSViewController(_ nsViewController: MKLookAroundViewController, context: Context) {
        if nsViewController.scene != scene {
            nsViewController.scene = scene
        }
    }
}
