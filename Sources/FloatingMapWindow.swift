import AppKit
import SwiftUI
import MapKit

public class FloatingMapWindow: NSPanel {
    public init(contentRect: NSRect, backing: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .resizable, .utilityWindow, .nonactivatingPanel],
            backing: backing,
            defer: flag
        )
        
        self.isFloatingPanel = true
        self.level = .floating
        self.isMovableByWindowBackground = true
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        
        // Permit rendering on top of fullscreen apps
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }
}

@MainActor
public class FloatingMapWindowManager: ObservableObject {
    public static let shared = FloatingMapWindowManager()
    
    private var window: FloatingMapWindow?
    
    @Published public var isDetached = false
    
    public func show(viewModel: FlightMapViewModel) {
        guard window == nil else {
            window?.orderFront(nil)
            return
        }
        
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 100, y: 100, width: 800, height: 600)
        // Position at bottom-right corner by default
        let defaultRect = NSRect(
            x: screenFrame.maxX - 420,
            y: screenFrame.minY + 20,
            width: 400,
            height: 300
        )
        
        let panel = FloatingMapWindow(
            contentRect: defaultRect,
            backing: .buffered,
            defer: false
        )
        
        let contentView = DetachedMapWindowView(viewModel: viewModel) { [weak self] in
            self?.hide()
        }
        
        panel.contentView = NSHostingView(rootView: contentView)
        panel.orderFront(nil)
        self.window = panel
        self.isDetached = true
    }
    
    public func hide() {
        window?.orderOut(nil)
        window = nil
        self.isDetached = false
    }
}

struct DetachedMapWindowView: View {
    @ObservedObject var viewModel: FlightMapViewModel
    var onClose: () -> Void
    
    var body: some View {
        ZStack {
            // MapView inside floating window
            FlightMapView(viewModel: viewModel)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            
            // LookAround Panel
            if viewModel.showLookAround, let scene = viewModel.lookAroundScene {
                ZStack(alignment: .topTrailing) {
                    LookAroundView(scene: scene)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    
                    Button(action: {
                        withAnimation {
                            viewModel.showLookAround = false
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .shadow(radius: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(12)
                }
                .transition(.asymmetric(insertion: .scale.combined(with: .opacity), removal: .opacity))
            }
            
            // Header Controls Layer
            VStack {
                HStack {
                    // Waypoint tag indicator
                    let wpName = viewModel.route.waypoints.indices.contains(viewModel.currentWaypointIndex) ?
                        viewModel.route.waypoints[viewModel.currentWaypointIndex].title : "MapFlight"
                    
                    HStack(spacing: 6) {
                        Circle()
                            .fill(viewModel.isTransitioning ? Color.purple : Color.green)
                            .frame(width: 8, height: 8)
                            .opacity(0.8)
                        Text(wpName)
                            .font(.system(.subheadline, design: .rounded))
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.2), radius: 4)
                    
                    Spacer()
                    
                    // Re-dock button
                    Button(action: onClose) {
                        Image(systemName: "pip.remove")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 26, height: 26)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                            .overlay(
                                Circle().stroke(Color.white.opacity(0.15), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                
                Spacer()
            }
        }
        .frame(minWidth: 200, minHeight: 150)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.25), lineWidth: 1.5)
        )
        .shadow(radius: 8)
        .background(Color.clear)
    }
}
