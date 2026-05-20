import Foundation
@preconcurrency import ScreenCaptureKit
import CoreGraphics
import AVFoundation

@MainActor
public class CaptureEngine: NSObject, ObservableObject, SCStreamDelegate, SCStreamOutput {
    @Published public var availableWindows: [SCWindow] = []
    @Published public var availableDisplays: [SCDisplay] = []
    @Published public var activeWindow: SCWindow?
    @Published public var activeDisplay: SCDisplay?
    @Published public var isCapturing = false
    @Published public var permissionGranted = false
    
    public var onFrameCaptured: ((CMSampleBuffer) -> Void)?
    
    private var stream: SCStream?
    private let captureQueue = DispatchQueue(label: "com.antigravity.MapFlight.captureQueue", qos: .userInteractive)
    
    public override init() {
        super.init()
        self.permissionGranted = checkPermission()
    }
    
    public func checkPermission() -> Bool {
        return CGPreflightScreenCaptureAccess()
    }
    
    public func requestPermission() {
        CGRequestScreenCaptureAccess()
        // Re-check after prompt
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.permissionGranted = self.checkPermission()
        }
    }
    
    public func refreshAvailableContent() async {
        permissionGranted = checkPermission()
        guard permissionGranted else { return }
        
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            
            // Filter and sort windows
            self.availableWindows = content.windows.filter { window in
                // Only keep visible windows with titles, owned by active apps, and not our own app
                guard let app = window.owningApplication else { return false }
                
                let appName = app.applicationName
                guard !appName.isEmpty, appName != "MapFlight" else { return false }
                
                // Exclude system UI elements
                if appName == "Dock" || appName == "Window Server" || appName == "SystemUIServer" || appName == "ControlCenter" {
                    return false
                }
                
                guard let title = window.title, !title.isEmpty else { return false }
                
                // Ensure window size is reasonable
                return window.frame.width > 100 && window.frame.height > 100
            }.sorted { 
                let appName1 = $0.owningApplication?.applicationName ?? ""
                let appName2 = $1.owningApplication?.applicationName ?? ""
                if appName1 == appName2 {
                    return ($0.title ?? "") < ($1.title ?? "")
                }
                return appName1 < appName2
            }
            
            self.availableDisplays = content.displays
        } catch {
            print("Failed to get shareable content: \(error.localizedDescription)")
        }
    }
    
    public func startCapture(window: SCWindow) {
        stopCapture()
        
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        
        // Render 2x retina size
        config.width = Int(window.frame.width) * 2
        config.height = Int(window.frame.height) * 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: 30) // 30 FPS
        config.queueDepth = 5
        config.showsCursor = true
        
        do {
            let stream = SCStream(filter: filter, configuration: config, delegate: self)
            // ScreenCaptureKit uses .screen output type for video/screen capture
            try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: captureQueue)
            
            stream.startCapture { [weak self] error in
                guard let self = self else { return }
                DispatchQueue.main.async {
                    if let error = error {
                        print("Failed to start window stream: \(error.localizedDescription)")
                    } else {
                        self.stream = stream
                        self.activeWindow = window
                        self.activeDisplay = nil
                        self.isCapturing = true
                    }
                }
            }
        } catch {
            print("Failed to initialize window SCStream: \(error.localizedDescription)")
        }
    }
    
    public func startCapture(display: SCDisplay) {
        stopCapture()
        
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        
        config.width = display.width * 2
        config.height = display.height * 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: 30) // 30 FPS
        config.queueDepth = 5
        config.showsCursor = true
        
        do {
            let stream = SCStream(filter: filter, configuration: config, delegate: self)
            // ScreenCaptureKit uses .screen output type for video/screen capture
            try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: captureQueue)
            
            stream.startCapture { [weak self] error in
                guard let self = self else { return }
                DispatchQueue.main.async {
                    if let error = error {
                        print("Failed to start display stream: \(error.localizedDescription)")
                    } else {
                        self.stream = stream
                        self.activeDisplay = display
                        self.activeWindow = nil
                        self.isCapturing = true
                    }
                }
            }
        } catch {
            print("Failed to initialize display SCStream: \(error.localizedDescription)")
        }
    }
    
    public func stopCapture() {
        guard let activeStream = stream else { return }
        
        activeStream.stopCapture { [weak self] error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let error = error {
                    print("Failed to stop stream: \(error.localizedDescription)")
                }
                self.stream = nil
                self.activeWindow = nil
                self.activeDisplay = nil
                self.isCapturing = false
            }
        }
    }
    
    // MARK: - SCStreamDelegate (nonisolated to satisfy protocol)
    public nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        print("Stream stopped with error: \(error.localizedDescription)")
        Task { @MainActor in
            self.stopCapture()
        }
    }
    
    // MARK: - SCStreamOutput (nonisolated to satisfy protocol)
    public nonisolated func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        // ScreenCaptureKit outputs screen video frames with the .screen type
        guard type == .screen else { return }
        
        Task { @MainActor in
            self.onFrameCaptured?(sampleBuffer)
        }
    }
}
