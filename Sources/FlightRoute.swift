import Foundation
import CoreLocation

public struct Waypoint: Identifiable, Hashable, Codable {
    public let id: UUID
    public var title: String
    public var coordinate: CLLocationCoordinate2D
    public var altitude: Double // camera height in meters
    public var pitch: Double    // camera pitch in degrees (0 = straight down, 90 = horizon)
    public var heading: Double  // camera heading in degrees (0 = North, 90 = East...)
    public var duration: Double // transition duration in seconds
    public var orbitSpeed: Double // rotation speed in degrees per frame
    
    public init(id: UUID = UUID(), title: String, coordinate: CLLocationCoordinate2D, altitude: Double = 500, pitch: Double = 60, heading: Double = 0, duration: Double = 8, orbitSpeed: Double = 0.05) {
        self.id = id
        self.title = title
        self.coordinate = coordinate
        self.altitude = altitude
        self.pitch = pitch
        self.heading = heading
        self.duration = duration
        self.orbitSpeed = orbitSpeed
    }
    
    // Conformance to Hashable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public static func == (lhs: Waypoint, rhs: Waypoint) -> Bool {
        return lhs.id == rhs.id
    }
}

// Struct to represent CLLocationCoordinate2D in Codable (CLLocationCoordinate2D is not Codable out of the box)
extension CLLocationCoordinate2D: @retroactive Codable {
    enum CodingKeys: String, CodingKey {
        case latitude, longitude
    }
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lat = try container.decode(Double.self, forKey: .latitude)
        let lon = try container.decode(Double.self, forKey: .longitude)
        self.init(latitude: lat, longitude: lon)
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(latitude, forKey: .latitude)
        try container.encode(longitude, forKey: .longitude)
    }
}

public struct FlightRoute: Identifiable, Hashable, Codable {
    public let id: UUID
    public var name: String
    public var waypoints: [Waypoint]
    
    public init(id: UUID = UUID(), name: String, waypoints: [Waypoint] = []) {
        self.id = id
        self.name = name
        self.waypoints = waypoints
    }
}

// Built-in cinematic flight route presets
public struct FlightPresets {
    public static let sanFrancisco = FlightRoute(
        name: "San Francisco Heights",
        waypoints: [
            Waypoint(title: "Golden Gate Bridge", coordinate: CLLocationCoordinate2D(latitude: 37.8199, longitude: -122.4783), altitude: 450, pitch: 65, heading: 220, duration: 6, orbitSpeed: 0.06),
            Waypoint(title: "Alcatraz Island", coordinate: CLLocationCoordinate2D(latitude: 37.8270, longitude: -122.4230), altitude: 380, pitch: 58, heading: 45, duration: 8, orbitSpeed: 0.05),
            Waypoint(title: "Coit Tower", coordinate: CLLocationCoordinate2D(latitude: 37.8024, longitude: -122.4058), altitude: 320, pitch: 60, heading: 180, duration: 7, orbitSpeed: 0.08),
            Waypoint(title: "Lombard Street", coordinate: CLLocationCoordinate2D(latitude: 37.8021, longitude: -122.4187), altitude: 280, pitch: 65, heading: 270, duration: 6, orbitSpeed: 0.10),
            Waypoint(title: "Twin Peaks View", coordinate: CLLocationCoordinate2D(latitude: 37.7544, longitude: -122.4477), altitude: 650, pitch: 55, heading: 80, duration: 10, orbitSpeed: 0.04)
        ]
    )
    
    public static let paris = FlightRoute(
        name: "Grand Tour of Paris",
        waypoints: [
            Waypoint(title: "Eiffel Tower", coordinate: CLLocationCoordinate2D(latitude: 48.8584, longitude: 2.2945), altitude: 400, pitch: 62, heading: 135, duration: 8, orbitSpeed: 0.05),
            Waypoint(title: "Arc de Triomphe", coordinate: CLLocationCoordinate2D(latitude: 48.8738, longitude: 2.2950), altitude: 300, pitch: 65, heading: 90, duration: 7, orbitSpeed: 0.08),
            Waypoint(title: "Louvre Museum", coordinate: CLLocationCoordinate2D(latitude: 48.8606, longitude: 2.3376), altitude: 320, pitch: 58, heading: 240, duration: 9, orbitSpeed: 0.04),
            Waypoint(title: "Notre-Dame Cathedral", coordinate: CLLocationCoordinate2D(latitude: 48.8530, longitude: 2.3499), altitude: 280, pitch: 60, heading: 45, duration: 8, orbitSpeed: 0.06),
            Waypoint(title: "Sacré-Cœur Basilica", coordinate: CLLocationCoordinate2D(latitude: 48.8867, longitude: 2.3431), altitude: 350, pitch: 63, heading: 180, duration: 9, orbitSpeed: 0.05)
        ]
    )
    
    public static let rome = FlightRoute(
        name: "Rome Ancient Landmarks",
        waypoints: [
            Waypoint(title: "The Colosseum", coordinate: CLLocationCoordinate2D(latitude: 41.8902, longitude: 12.4922), altitude: 300, pitch: 60, heading: 320, duration: 7, orbitSpeed: 0.08),
            Waypoint(title: "Roman Forum", coordinate: CLLocationCoordinate2D(latitude: 41.8925, longitude: 12.4853), altitude: 250, pitch: 65, heading: 280, duration: 8, orbitSpeed: 0.06),
            Waypoint(title: "Trevi Fountain", coordinate: CLLocationCoordinate2D(latitude: 41.9009, longitude: 12.4833), altitude: 220, pitch: 68, heading: 190, duration: 6, orbitSpeed: 0.09),
            Waypoint(title: "The Pantheon", coordinate: CLLocationCoordinate2D(latitude: 41.8986, longitude: 12.4769), altitude: 240, pitch: 62, heading: 0, duration: 7, orbitSpeed: 0.07),
            Waypoint(title: "St. Peter's Basilica", coordinate: CLLocationCoordinate2D(latitude: 41.9022, longitude: 12.4539), altitude: 450, pitch: 58, heading: 90, duration: 10, orbitSpeed: 0.04)
        ]
    )
    
    public static let tokyo = FlightRoute(
        name: "Tokyo Neon Horizon",
        waypoints: [
            Waypoint(title: "Tokyo Tower", coordinate: CLLocationCoordinate2D(latitude: 35.6586, longitude: 139.7454), altitude: 450, pitch: 62, heading: 0, duration: 8, orbitSpeed: 0.06),
            Waypoint(title: "Shibuya Crossing", coordinate: CLLocationCoordinate2D(latitude: 35.6595, longitude: 139.7005), altitude: 300, pitch: 68, heading: 140, duration: 7, orbitSpeed: 0.10),
            Waypoint(title: "Imperial Palace", coordinate: CLLocationCoordinate2D(latitude: 35.6852, longitude: 139.7528), altitude: 500, pitch: 52, heading: 270, duration: 9, orbitSpeed: 0.04),
            Waypoint(title: "Sensō-ji Temple", coordinate: CLLocationCoordinate2D(latitude: 35.7148, longitude: 139.7967), altitude: 280, pitch: 60, heading: 180, duration: 8, orbitSpeed: 0.07),
            Waypoint(title: "Shinjuku Skyscraper Dist.", coordinate: CLLocationCoordinate2D(latitude: 35.6838, longitude: 139.7103), altitude: 600, pitch: 55, heading: 320, duration: 10, orbitSpeed: 0.05)
        ]
    )
    
    public static let all = [sanFrancisco, paris, rome, tokyo]
}

// Lightweight XML parser to load coordinates from GPX files
public class GPXParser: NSObject, XMLParserDelegate {
    private var waypoints: [Waypoint] = []
    private var currentElement = ""
    private var latStr = ""
    private var lonStr = ""
    private var titleStr = ""
    private var eleStr = ""
    
    public func parse(xmlString: String) -> [Waypoint] {
        waypoints = []
        guard let data = xmlString.data(using: .utf8) else { return [] }
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return waypoints
    }
    
    // MARK: - XMLParserDelegate
    public func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        currentElement = elementName
        if elementName == "wpt" || elementName == "trkpt" {
            latStr = attributeDict["lat"] ?? ""
            lonStr = attributeDict["lon"] ?? ""
            titleStr = ""
            eleStr = ""
        }
    }
    
    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            if currentElement == "name" {
                titleStr += trimmed
            } else if currentElement == "ele" {
                eleStr += trimmed
            }
        }
    }
    
    public func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "wpt" || elementName == "trkpt" {
            if let lat = Double(latStr), let lon = Double(lonStr) {
                let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                let elevation = Double(eleStr) ?? 0.0
                // Build a waypoint with default cinematic settings, adjusting altitude if elevation is provided
                let finalAltitude = elevation > 0 ? (elevation + 300.0) : 400.0
                let waypoint = Waypoint(
                    title: titleStr.isEmpty ? "Point \(waypoints.count + 1)" : titleStr,
                    coordinate: coord,
                    altitude: finalAltitude,
                    pitch: 62.0,
                    heading: Double(waypoints.count * 45).truncatingRemainder(dividingBy: 360.0),
                    duration: 7.0,
                    orbitSpeed: 0.06
                )
                waypoints.append(waypoint)
            }
            latStr = ""
            lonStr = ""
            titleStr = ""
            eleStr = ""
        }
        currentElement = ""
    }
}
