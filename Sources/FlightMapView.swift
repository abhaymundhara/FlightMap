import SwiftUI
import MapKit
import Combine

@MainActor
public class FlightMapViewModel: ObservableObject {
    @Published public var route: FlightRoute = FlightPresets.sanFrancisco
    @Published public var currentWaypointIndex: Int = 0
    @Published public var mapType: MKMapType = .hybridFlyover
    
    // Status states
    @Published public var isTransitioning = false
    @Published public var isOrbiting = false
    
    // Camera tuning parameters
    @Published public var orbitSpeed: Double = 0.05      // Deg per frame
    @Published public var transitionDuration: Double = 8.0 // Sec
    @Published public var altitudeOffset: Double = 0.0    // Meters
    @Published public var pitchOffset: Double = 0.0       // Deg
    
    // LookAround integration
    @Published public var isLookAroundAvailable = false
    @Published public var lookAroundScene: MKLookAroundScene? = nil
    @Published public var showLookAround = false
    
    // Route state management
    @Published public var isPlaying = true
    
    private var cancellables = Set<AnyCancellable>()
    
    public init() {
        // Automatically sync camera params from current waypoint if needed
        $currentWaypointIndex
            .sink { [weak self] index in
                self?.updateTuningForWaypoint(at: index)
                self?.isLookAroundAvailable = false
                self?.lookAroundScene = nil
            }
            .store(in: &cancellables)
    }
    
    public func updateTuningForWaypoint(at index: Int) {
        guard index >= 0 && index < route.waypoints.count else { return }
        let wp = route.waypoints[index]
        self.orbitSpeed = wp.orbitSpeed
        self.transitionDuration = wp.duration
    }
    
    public func nextWaypoint() {
        if currentWaypointIndex < route.waypoints.count - 1 {
            currentWaypointIndex += 1
        } else {
            // Loop back to start
            currentWaypointIndex = 0
        }
    }
    
    public func prevWaypoint() {
        if currentWaypointIndex > 0 {
            currentWaypointIndex -= 1
        } else {
            currentWaypointIndex = route.waypoints.count - 1
        }
    }
}

public struct FlightMapView: NSViewRepresentable {
    @ObservedObject var viewModel: FlightMapViewModel
    
    public init(viewModel: FlightMapViewModel) {
        self.viewModel = viewModel
    }
    
    public func makeNSView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsBuildings = true
        mapView.mapType = viewModel.mapType
        
        // Add path overlay
        context.coordinator.setupRouteOverlay(on: mapView)
        
        // Start camera animation timer
        context.coordinator.startTimer(for: mapView)
        
        return mapView
    }
    
    public func updateNSView(_ nsView: MKMapView, context: Context) {
        // Sync map type
        if nsView.mapType != viewModel.mapType {
            nsView.mapType = viewModel.mapType
        }
        
        // Re-align route overlay if route changes or waypoint count changes
        if context.coordinator.lastRouteID != viewModel.route.id ||
           context.coordinator.lastWaypointCount != viewModel.route.waypoints.count {
            context.coordinator.setupRouteOverlay(on: nsView)
        }
        
        // Detect waypoint changes and start transition
        if context.coordinator.activeWaypointIndex != viewModel.currentWaypointIndex {
            context.coordinator.triggerTransition(to: viewModel.currentWaypointIndex, in: nsView)
        }
    }
    
    public func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: self.viewModel)
    }
    
    public class Coordinator: NSObject, MKMapViewDelegate {
        var viewModel: FlightMapViewModel
        var lastRouteID: UUID?
        var lastWaypointCount: Int = 0
        var activeWaypointIndex: Int = 0
        
        private var timer: Timer?
        private var frameCount: UInt64 = 0
        
        // Camera interpolation states
        private var currentLat: Double = 37.8199
        private var currentLon: Double = -122.4783
        private var currentHeading: Double = 0.0
        private var currentPitch: Double = 60.0
        private var currentAltitude: Double = 500.0
        
        private var startLat: Double = 0.0
        private var startLon: Double = 0.0
        private var startHeading: Double = 0.0
        private var startPitch: Double = 60.0
        private var startAltitude: Double = 500.0
        
        private var targetLat: Double = 0.0
        private var targetLon: Double = 0.0
        private var targetHeading: Double = 0.0
        private var targetPitch: Double = 60.0
        private var targetAltitude: Double = 500.0
        
        private var transitionStartTime: Date?
        private var transitionDuration: TimeInterval = 6.0
        
        // Throttle LookAround checks
        private var lastLookAroundQueryCoord: CLLocationCoordinate2D?
        
        init(viewModel: FlightMapViewModel) {
            self.viewModel = viewModel
            super.init()
            
            // Set initial location coordinates matching route's first waypoint
            if let firstWp = viewModel.route.waypoints.first {
                self.currentLat = firstWp.coordinate.latitude
                self.currentLon = firstWp.coordinate.longitude
                self.currentHeading = firstWp.heading
                self.currentPitch = firstWp.pitch
                self.currentAltitude = firstWp.altitude
            }
        }
        
        deinit {
            timer?.invalidate()
        }
        
        func startTimer(for mapView: MKMapView) {
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self, weak mapView] _ in
                guard let self = self, let mapView = mapView else { return }
                self.updateCameraFrame(mapView: mapView)
            }
        }
        
        func setupRouteOverlay(on mapView: MKMapView) {
            mapView.removeOverlays(mapView.overlays)
            lastRouteID = viewModel.route.id
            lastWaypointCount = viewModel.route.waypoints.count
            activeWaypointIndex = viewModel.currentWaypointIndex
            
            let coords = viewModel.route.waypoints.map { $0.coordinate }
            if !coords.isEmpty {
                let polyline = MKPolyline(coordinates: coords, count: coords.count)
                mapView.addOverlay(polyline)
            }
            
            // Instantly snap to active waypoint
            if activeWaypointIndex < viewModel.route.waypoints.count {
                let wp = viewModel.route.waypoints[activeWaypointIndex]
                currentLat = wp.coordinate.latitude
                currentLon = wp.coordinate.longitude
                currentHeading = wp.heading
                currentPitch = wp.pitch + viewModel.pitchOffset
                currentAltitude = wp.altitude + viewModel.altitudeOffset
                
                let camera = MKMapCamera()
                camera.centerCoordinate = wp.coordinate
                camera.heading = currentHeading
                camera.pitch = currentPitch
                camera.altitude = currentAltitude
                mapView.setCamera(camera, animated: false)
                
                triggerTransition(to: activeWaypointIndex, in: mapView)
            }
        }
        
        func triggerTransition(to index: Int, in mapView: MKMapView) {
            guard index >= 0 && index < viewModel.route.waypoints.count else { return }
            activeWaypointIndex = index
            let targetWp = viewModel.route.waypoints[index]
            
            // Record start state
            startLat = currentLat
            startLon = currentLon
            startHeading = currentHeading
            startPitch = currentPitch
            startAltitude = currentAltitude
            
            // Record target state
            targetLat = targetWp.coordinate.latitude
            targetLon = targetWp.coordinate.longitude
            targetHeading = targetWp.heading
            targetPitch = targetWp.pitch
            targetAltitude = targetWp.altitude
            
            // Duration
            transitionDuration = viewModel.transitionDuration
            transitionStartTime = Date()
            
            DispatchQueue.main.async {
                self.viewModel.isTransitioning = true
                self.viewModel.isOrbiting = false
            }
        }
        
        private func updateCameraFrame(mapView: MKMapView) {
            frameCount += 1
            
            // Camera targets adjustment with live sliders offsets
            let adjustedTargetPitch = clamp(targetPitch + viewModel.pitchOffset, minVal: 10.0, maxVal: 80.0)
            let adjustedTargetAlt = max(targetAltitude + viewModel.altitudeOffset, 50.0)
            
            if viewModel.isTransitioning, let startTime = transitionStartTime {
                let elapsed = Date().timeIntervalSince(startTime)
                let pct = min(elapsed / transitionDuration, 1.0)
                
                // Ease-In-Out
                let t = easeInOutQuad(pct)
                
                // Interpolate
                currentLat = lerp(from: startLat, to: targetLat, t: t)
                currentLon = lerp(from: startLon, to: targetLon, t: t)
                currentHeading = lerpAngle(from: startHeading, to: targetHeading, t: t)
                currentPitch = lerp(from: startPitch, to: adjustedTargetPitch, t: t)
                currentAltitude = lerp(from: startAltitude, to: adjustedTargetAlt, t: t)
                
                if pct >= 1.0 {
                    // Arrived! Switch to orbit
                    transitionStartTime = nil
                    DispatchQueue.main.async {
                        self.viewModel.isTransitioning = false
                        self.viewModel.isOrbiting = true
                        
                        // Auto-advance route if playing and not last waypoint
                        if self.viewModel.isPlaying {
                            self.autoAdvanceDelayed()
                        }
                    }
                    queryLookAroundAvailability(at: CLLocationCoordinate2D(latitude: currentLat, longitude: currentLon))
                }
            } else if viewModel.isOrbiting {
                // Orbit mode: slowly increment heading
                currentHeading = (currentHeading + viewModel.orbitSpeed).truncatingRemainder(dividingBy: 360)
                currentPitch = adjustedTargetPitch
                currentAltitude = adjustedTargetAlt
                
                // Breathing hover effect: oscillate altitude slightly (e.g. ±10 meters using sine wave)
                let breathe = sin(Double(frameCount) * 0.015) * 6.0
                currentAltitude += breathe
                
                // Periodically verify LookAround if coordinates drifted, though orbits are local
                if frameCount % 360 == 0 {
                    queryLookAroundAvailability(at: CLLocationCoordinate2D(latitude: currentLat, longitude: currentLon))
                }
            } else {
                // Default Idle Static/Orbit
                currentPitch = adjustedTargetPitch
                currentAltitude = adjustedTargetAlt
            }
            
            // Build and apply camera
            let camera = MKMapCamera()
            camera.centerCoordinate = CLLocationCoordinate2D(latitude: currentLat, longitude: currentLon)
            camera.heading = currentHeading
            camera.pitch = currentPitch
            camera.altitude = currentAltitude
            
            mapView.setCamera(camera, animated: false)
        }
        
        private func autoAdvanceDelayed() {
            // Stay at waypoint for 4 seconds then fly to the next
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
                guard let self = self, self.viewModel.isPlaying, !self.viewModel.isTransitioning else { return }
                self.viewModel.nextWaypoint()
            }
        }
        
        private func queryLookAroundAvailability(at coord: CLLocationCoordinate2D) {
            // Prevent redundant queries if within 10 meters of last query
            if let last = lastLookAroundQueryCoord {
                let loc1 = CLLocation(latitude: last.latitude, longitude: last.longitude)
                let loc2 = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                if loc1.distance(from: loc2) < 20 {
                    return
                }
            }
            lastLookAroundQueryCoord = coord
            
            Task {
                let request = MKLookAroundSceneRequest(coordinate: coord)
                do {
                    let scene = try await request.scene
                    await MainActor.run {
                        self.viewModel.lookAroundScene = scene
                        self.viewModel.isLookAroundAvailable = (scene != nil)
                    }
                } catch {
                    await MainActor.run {
                        self.viewModel.lookAroundScene = nil
                        self.viewModel.isLookAroundAvailable = false
                    }
                }
            }
        }
        
        // MARK: - MKMapViewDelegate
        public func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let polyline = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: polyline)
                // Premium look: neon violet, semi-translucent, thick route path
                renderer.strokeColor = NSColor(red: 0.65, green: 0.25, blue: 0.95, alpha: 0.7)
                renderer.lineWidth = 6.0
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
        
        // Interpolation Helpers
        private func lerp(from: Double, to: Double, t: Double) -> Double {
            return from + (to - from) * t
        }
        
        private func lerpAngle(from: Double, to: Double, t: Double) -> Double {
            var diff = (to - from).truncatingRemainder(dividingBy: 360)
            if diff > 180 {
                diff -= 360
            } else if diff < -180 {
                diff += 360
            }
            return from + diff * t
        }
        
        private func easeInOutQuad(_ t: Double) -> Double {
            return t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
        }
        
        private func clamp(_ val: Double, minVal: Double, maxVal: Double) -> Double {
            return max(min(val, maxVal), minVal)
        }
    }
}
