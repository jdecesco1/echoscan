import AVFoundation
import Combine
import CoreImage
import UIKit

final class ScanCamera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published private(set) var image: UIImage?
    @Published private(set) var pose: AnatomyPose?
    @Published private(set) var message: String?

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "EchoScan.camera")
    private let context = CIContext()
    private var configured = false
    private var lastFrameTime = CMTime.zero
    private var lastPoseTime = CMTime.zero
    private var latestPose: AnatomyPose?
    // Accessed on the main queue.
    private var wanted = false

    func start() {
        wanted = true
        message = nil
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self, self.wanted else { return }
                    if granted {
                        self.startSession()
                    } else {
                        self.message = "Camera access was denied. Enable it in Settings or use Demo."
                    }
                }
            }
        default:
            message = "Camera access is unavailable. Check Settings or use Demo."
        }
    }

    func stop() {
        wanted = false
        image = nil
        pose = nil
        message = nil
        queue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    private func startSession() {
        queue.async { [weak self] in
            guard let self else { return }
            if !self.configured {
                guard self.configure() else {
                    DispatchQueue.main.async {
                        if self.wanted {
                            self.message = "No usable camera was found. Try Demo on this device."
                        }
                    }
                    return
                }
            }
            if !self.session.isRunning {
                self.lastFrameTime = .zero
                self.lastPoseTime = .zero
                self.latestPose = nil
                self.session.startRunning()
            }
        }
    }

    private func configure() -> Bool {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: queue)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .medium
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        guard session.canAddOutput(output) else {
            session.removeInput(input)
            return false
        }
        session.addOutput(output)
        if let connection = output.connection(with: .video),
           connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        configured = true
        return true
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        if lastFrameTime != .zero && CMTimeGetSeconds(timestamp - lastFrameTime) < 0.1 { return }
        lastFrameTime = timestamp
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        if lastPoseTime == .zero || CMTimeGetSeconds(timestamp - lastPoseTime) >= 0.35 {
            latestPose = AnatomyPose.detect(in: buffer)
            lastPoseTime = timestamp
        }
        let framePose = latestPose
        let input = CIImage(cvPixelBuffer: buffer)
        let mono = input.applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: 0,
            kCIInputContrastKey: 1.7,
            kCIInputBrightnessKey: -0.08
        ])
        let edges = mono.applyingFilter("CIEdges", parameters: [kCIInputIntensityKey: 1.5])
        let combined = edges.applyingFilter("CIScreenBlendMode", parameters: [
            kCIInputBackgroundImageKey: mono
        ]).cropped(to: input.extent)
        guard let cg = context.createCGImage(combined, from: input.extent) else { return }
        let frame = UIImage(cgImage: cg)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wanted else { return }
            self.image = frame
            self.pose = framePose
        }
    }
}
