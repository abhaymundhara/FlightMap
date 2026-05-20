import AppKit
import AVFoundation
import SwiftUI

public class CapturePreviewView: NSView {
    public let videoLayer = AVSampleBufferDisplayLayer()
    
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupLayer()
    }
    
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupLayer()
    }
    
    private func setupLayer() {
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0.05, alpha: 1.0).cgColor
        videoLayer.videoGravity = .resizeAspect
        layer?.addSublayer(videoLayer)
    }
    
    public override func layout() {
        super.layout()
        videoLayer.frame = bounds
    }
    
    public func enqueue(_ sampleBuffer: CMSampleBuffer) {
        if videoLayer.status == .failed {
            videoLayer.flush()
        }
        videoLayer.enqueue(sampleBuffer)
    }
    
    public func clear() {
        videoLayer.flushAndRemoveImage()
    }
}

public struct CapturePreview: NSViewRepresentable {
    @ObservedObject var engine: CaptureEngine
    
    public init(engine: CaptureEngine) {
        self.engine = engine
    }
    
    public func makeNSView(context: Context) -> CapturePreviewView {
        let view = CapturePreviewView()
        
        // Feed frames from engine to preview layer
        engine.onFrameCaptured = { [weak view] sampleBuffer in
            DispatchQueue.main.async {
                view?.enqueue(sampleBuffer)
            }
        }
        
        return view
    }
    
    public func updateNSView(_ nsView: CapturePreviewView, context: Context) {
        if !engine.isCapturing {
            nsView.clear()
        }
    }
}
