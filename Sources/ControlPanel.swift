import SwiftUI
import MapKit
import UniformTypeIdentifiers
import AppKit

struct ControlPanel: View {
    @StateObject private var mapViewModel = FlightMapViewModel()
    @ObservedObject private var windowManager = FloatingMapWindowManager.shared
    
    // Keyboard listener monitor
    @State private var keyMonitor: Any?
    
    var body: some View {
        HStack(spacing: 0) {
            // LEFT PANEL: Waypoint manager & Routes
            LeftSidebarView(viewModel: mapViewModel)
                .frame(width: 260)
                .background(VisualEffectView(material: .sidebar, blendingMode: .withinWindow))
            
            Divider()
            
            // CENTER: 3D Presentation Canvas
            CenterCanvasView(
                mapViewModel: mapViewModel,
                windowManager: windowManager
            )
            .frame(minWidth: 500, minHeight: 400)
            .background(Color(red: 0.05, green: 0.05, blue: 0.08))
            
            Divider()
            
            // RIGHT PANEL: Tuning HUD
            RightSidebarView(mapViewModel: mapViewModel, windowManager: windowManager)
                .frame(width: 280)
                .background(VisualEffectView(material: .hudWindow, blendingMode: .withinWindow))
        }
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
        .onAppear {
            // Setup presentation keyboard shortcuts monitor
            setupKeyboardMonitor()
        }
        .onDisappear {
            if let monitor = keyMonitor {
                NSEvent.removeMonitor(monitor)
                keyMonitor = nil
            }
        }
    }
    
    private func setupKeyboardMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Intercept arrow/page keys for slide coordination
            // Right Arrow: 124, Left Arrow: 123, PageDown: 121, PageUp: 116
            if event.keyCode == 124 || event.keyCode == 121 {
                mapViewModel.nextWaypoint()
                return nil // Consume keypress
            } else if event.keyCode == 123 || event.keyCode == 116 {
                mapViewModel.prevWaypoint()
                return nil // Consume keypress
            }
            return event
        }
    }
}

// Visual Effect Glass Blur Wrapper
struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Left Sidebar: Routes & Waypoints
struct LeftSidebarView: View {
    @ObservedObject var viewModel: FlightMapViewModel
    @State private var newLocationQuery = ""
    @State private var isSearching = false
    @State private var searchError = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Image(systemName: "airplane.departure")
                    .foregroundColor(.purple)
                    .font(.title2)
                Text("MapFlight Routes")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.bold)
            }
            .padding()
            
            // Route Selector
            Menu {
                ForEach(FlightPresets.all) { route in
                    Button(action: {
                        viewModel.route = route
                        viewModel.currentWaypointIndex = 0
                    }) {
                        Text(route.name)
                    }
                }
                
                Divider()
                
                Button(action: importGPX) {
                    Label("Import GPX File...", systemImage: "square.and.arrow.down")
                }
            } label: {
                HStack {
                    Text(viewModel.route.name)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.08))
                .cornerRadius(8)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            
            // Add custom endpoint search bar
            HStack(spacing: 8) {
                ZStack(alignment: .trailing) {
                    TextField(searchError ? "Location not found" : "Add stop (e.g. London Eye)...", text: $newLocationQuery, onCommit: addCustomEndpoint)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(searchError ? Color.red.opacity(0.15) : Color.white.opacity(0.06))
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(searchError ? Color.red.opacity(0.4) : Color.white.opacity(0.1), lineWidth: 1)
                        )
                        .foregroundColor(searchError ? .red : .white)
                        .disabled(isSearching)
                    
                    if isSearching {
                        ProgressView()
                            .controlSize(.small)
                            .padding(.trailing, 8)
                    } else if !newLocationQuery.isEmpty {
                        Button(action: { newLocationQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 8)
                    }
                }
                
                Button(action: addCustomEndpoint) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(newLocationQuery.isEmpty ? .secondary : .purple)
                }
                .buttonStyle(.plain)
                .disabled(newLocationQuery.isEmpty || isSearching)
            }
            .padding(.horizontal)
            .padding(.bottom, 12)
            
            // Control playback
            HStack(spacing: 16) {
                Button(action: { viewModel.prevWaypoint() }) {
                    Image(systemName: "backward.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                
                Button(action: { viewModel.isPlaying.toggle() }) {
                    Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title2)
                        .foregroundColor(.purple)
                }
                .buttonStyle(.plain)
                
                Button(action: { viewModel.nextWaypoint() }) {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Text("\(viewModel.currentWaypointIndex + 1) / \(viewModel.route.waypoints.count)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.black.opacity(0.15))
            
            // Waypoints List
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(viewModel.route.waypoints.indices, id: \.self) { idx in
                        let wp = viewModel.route.waypoints[idx]
                        let isActive = viewModel.currentWaypointIndex == idx
                        
                        Button(action: { viewModel.currentWaypointIndex = idx }) {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(isActive ? Color.purple : Color.gray.opacity(0.5))
                                    .frame(width: 8, height: 8)
                                    .shadow(color: isActive ? .purple : .clear, radius: 4)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(wp.title)
                                        .font(.system(.subheadline, design: .rounded))
                                        .fontWeight(isActive ? .semibold : .regular)
                                        .foregroundColor(isActive ? .white : .secondary)
                                    
                                    Text(String(format: "Alt: %.0fm • Pit: %.0f°", wp.altitude, wp.pitch))
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                if isActive {
                                    if viewModel.isTransitioning {
                                        ProgressView()
                                            .controlSize(.small)
                                    } else {
                                        Image(systemName: "orbit")
                                            .font(.caption)
                                            .foregroundColor(.purple)
                                    }
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(isActive ? Color.purple.opacity(0.15) : Color.clear)
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isActive ? Color.purple.opacity(0.4) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
        }
    }
    
    private func addCustomEndpoint() {
        let query = newLocationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        
        isSearching = true
        searchError = false
        
        // 1. Try parsing coordinate input: "lat, lon" or "lat lon"
        let components = query.components(separatedBy: CharacterSet(charactersIn: ", "))
                              .filter { !$0.isEmpty }
        if components.count == 2,
           let lat = Double(components[0]),
           let lon = Double(components[1]) {
            let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            let newWp = Waypoint(
                title: "Custom Point (\(String(format: "%.4f, %.4f", lat, lon)))",
                coordinate: coord,
                altitude: 400.0,
                pitch: 62.0,
                heading: 0.0,
                duration: 8.0,
                orbitSpeed: 0.05
            )
            viewModel.route.waypoints.append(newWp)
            viewModel.currentWaypointIndex = viewModel.route.waypoints.count - 1
            newLocationQuery = ""
            isSearching = false
            return
        }
        
        // 2. Otherwise query MKLocalSearch for matching addresses/landmarks
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        let search = MKLocalSearch(request: request)
        search.start { response, error in
            DispatchQueue.main.async {
                self.isSearching = false
                if let mapItem = response?.mapItems.first {
                    let coord = mapItem.placemark.coordinate
                    let name = mapItem.name ?? query
                    let newWp = Waypoint(
                        title: name,
                        coordinate: coord,
                        altitude: 400.0,
                        pitch: 62.0,
                        heading: 0.0,
                        duration: 8.0,
                        orbitSpeed: 0.05
                    )
                    self.viewModel.route.waypoints.append(newWp)
                    self.viewModel.currentWaypointIndex = self.viewModel.route.waypoints.count - 1
                    self.newLocationQuery = ""
                } else {
                    self.searchError = true
                    // clear warning status after 2 seconds
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        self.searchError = false
                    }
                }
            }
        }
    }
    
    private func importGPX() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.xml, UTType(filenameExtension: "gpx")].compactMap { $0 }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = "Choose a travel itinerary or route GPX file to load flight paths."
        
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let content = try String(contentsOf: url, encoding: .utf8)
                let parser = GPXParser()
                let parsed = parser.parse(xmlString: content)
                if !parsed.isEmpty {
                    let newRoute = FlightRoute(name: url.deletingPathExtension().lastPathComponent, waypoints: parsed)
                    viewModel.route = newRoute
                    viewModel.currentWaypointIndex = 0
                }
            } catch {
                print("Failed to import GPX: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Center Canvas View
struct CenterCanvasView: View {
    @ObservedObject var mapViewModel: FlightMapViewModel
    @ObservedObject var windowManager: FloatingMapWindowManager
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                if !windowManager.isDetached {
                    // Full-screen 3D Map Kit flyover view
                    ZStack {
                        FlightMapView(viewModel: mapViewModel)
                            .edgesIgnoringSafeArea(.all)
                        
                        // LookAround view overlay
                        if mapViewModel.showLookAround, let scene = mapViewModel.lookAroundScene {
                            ZStack(alignment: .topTrailing) {
                                LookAroundView(scene: scene)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .frame(width: 360, height: 270)
                                    .shadow(radius: 8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.white.opacity(0.2), lineWidth: 1.5)
                                    )
                                    .padding(20)
                                
                                Button(action: {
                                    withAnimation {
                                        mapViewModel.showLookAround = false
                                    }
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(.white)
                                        .shadow(radius: 2)
                                }
                                .buttonStyle(.plain)
                                .padding(28)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .transition(.asymmetric(insertion: .scale.combined(with: .opacity), removal: .opacity))
                        }
                        
                        // Top overlay HUD (current waypoint name overlay)
                        VStack {
                            HStack {
                                let wpName = mapViewModel.route.waypoints.indices.contains(mapViewModel.currentWaypointIndex) ?
                                    mapViewModel.route.waypoints[mapViewModel.currentWaypointIndex].title : "MapFlight"
                                
                                HStack(spacing: 8) {
                                    Image(systemName: "location.fill")
                                        .foregroundColor(.purple)
                                    Text(wpName)
                                        .font(.system(.headline, design: .rounded))
                                        .fontWeight(.semibold)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial)
                                .cornerRadius(8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                )
                                
                                Spacer()
                                
                                if mapViewModel.isLookAroundAvailable && !mapViewModel.showLookAround {
                                    Button(action: {
                                        withAnimation {
                                            mapViewModel.showLookAround = true
                                        }
                                    }) {
                                        HStack(spacing: 6) {
                                            Image(systemName: "eye.fill")
                                            Text("Look Around")
                                                .fontWeight(.medium)
                                        }
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color.purple)
                                        .cornerRadius(8)
                                        .shadow(color: .purple.opacity(0.3), radius: 4)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(20)
                            
                            Spacer()
                        }
                    }
                } else {
                    // detached overlay placeholder
                    VStack(spacing: 16) {
                        Image(systemName: "pip.swap")
                            .font(.system(size: 48))
                            .foregroundColor(.purple)
                        
                        Text("3D Map Overlay Detached")
                            .font(.system(.title3, design: .rounded))
                            .fontWeight(.bold)
                        
                        Text("The map is currently floating in its system overlay panel. Drag and position it anywhere on your desktop screen.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                    .frame(width: 380, height: 280)
                    .background(.ultraThinMaterial)
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
                    .shadow(radius: 10)
                }
            }
        }
    }
}

// MARK: - Right Sidebar: Settings & HUD
struct RightSidebarView: View {
    @ObservedObject var mapViewModel: FlightMapViewModel
    @ObservedObject var windowManager: FloatingMapWindowManager
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Map Style Picker
                VStack(alignment: .leading, spacing: 8) {
                    Text("Map Rendering Style")
                        .font(.system(.caption, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                    
                    Picker("", selection: $mapViewModel.mapType) {
                        Text("Hybrid").tag(MKMapType.hybridFlyover)
                        Text("Satellite").tag(MKMapType.satelliteFlyover)
                        Text("3D Standard").tag(MKMapType.standard)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                
                Divider()
                
                // Floating Overlay Window Toggle
                VStack(alignment: .leading, spacing: 8) {
                    Text("Presentation Mode")
                        .font(.system(.caption, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                    
                    Button(action: {
                        if windowManager.isDetached {
                            windowManager.hide()
                        } else {
                            windowManager.show(viewModel: mapViewModel)
                        }
                    }) {
                        HStack {
                            Image(systemName: windowManager.isDetached ? "pip.remove" : "pip.enter")
                            Text(windowManager.isDetached ? "Dock Map Overlay" : "Detach 3D Map Overlay")
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.white)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(windowManager.isDetached ? Color.gray.opacity(0.3) : Color.purple)
                        .cornerRadius(8)
                        .shadow(color: windowManager.isDetached ? .clear : .purple.opacity(0.3), radius: 6)
                    }
                    .buttonStyle(.plain)
                    
                    Text("Detaching places the 3D map in a system-wide floating widget that remains visible over Keynote and full-screen presentations.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .padding(.top, 2)
                }
                
                Divider()
                
                // Fine-Tuning Cinematic adjustments
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Cinematic Adjustments")
                            .font(.system(.caption, design: .rounded))
                            .fontWeight(.bold)
                            .foregroundColor(.secondary)
                        Spacer()
                        Button(action: {
                            mapViewModel.altitudeOffset = 0
                            mapViewModel.pitchOffset = 0
                            mapViewModel.orbitSpeed = 0.05
                            mapViewModel.transitionDuration = 8.0
                        }) {
                            Text("Reset")
                                .font(.caption)
                                .foregroundColor(.purple)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    // Altitude offset
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Altitude Offset")
                                .font(.caption)
                            Spacer()
                            Text(String(format: "%.0fm", mapViewModel.altitudeOffset))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $mapViewModel.altitudeOffset, in: -400...800, step: 20)
                            .accentColor(.purple)
                    }
                    
                    // Pitch offset
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Pitch Offset")
                                .font(.caption)
                            Spacer()
                            Text(String(format: "%+.0f°", mapViewModel.pitchOffset))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $mapViewModel.pitchOffset, in: -35...25, step: 2)
                            .accentColor(.purple)
                    }
                    
                    // Orbit speed
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Orbit Sweep Speed")
                                .font(.caption)
                            Spacer()
                            Text(String(format: "%.2f°/f", mapViewModel.orbitSpeed))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $mapViewModel.orbitSpeed, in: 0.01...0.20, step: 0.01)
                            .accentColor(.purple)
                    }
                    
                    // Transition duration
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Swoop Transition Time")
                                .font(.caption)
                            Spacer()
                            Text(String(format: "%.1fs", mapViewModel.transitionDuration))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $mapViewModel.transitionDuration, in: 3.0...20.0, step: 0.5)
                            .accentColor(.purple)
                    }
                }
            }
            .padding()
        }
    }
}
