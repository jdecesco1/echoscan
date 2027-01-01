import SwiftUI
import UIKit

@main
struct EchoScanApp: App {
    var body: some Scene {
        WindowGroup { ScanConsole() }
    }
}

private let ink = Color(red: 0.045, green: 0.075, blue: 0.085)
private let panel = Color(red: 0.075, green: 0.115, blue: 0.125)
private let mint = Color(red: 0.38, green: 0.91, blue: 0.76)
private let muted = Color(red: 0.55, green: 0.65, blue: 0.66)

struct ScanConsole: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var camera = ScanCamera()
    @State private var cameraRequested = false
    @State private var frozen = false
    @State private var frozenImage: UIImage?
    @State private var frozenPose: AnatomyPose?
    @State private var showAnatomy = true
    @State private var depth = 12
    @State private var gain = 0.55

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    scanDisplay
                        .frame(height: min(390, max(260, geometry.size.width * 0.94)))
                    cameraControls
                    adjustmentControls
                    Text("Visual simulation only. Anatomy is drawn from surface landmarks and cannot reveal the inside of a body or provide medical information.")
                        .font(.footnote)
                        .foregroundStyle(muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .background(ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onDisappear { camera.stop() }
        .onChange(of: gain) { _, value in camera.setGain(value) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { camera.stop() }
            if phase == .active && cameraRequested { camera.start() }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13).fill(mint.opacity(0.13))
                Image(systemName: "waveform.path")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(mint)
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text("EchoScan")
                    .font(.system(size: 29, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("CAMERA SIMULATOR")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(muted)
            }
            Spacer()
        }
        .padding(.top, 6)
    }

    private var scanDisplay: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if let image = frozen ? frozenImage : camera.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .scaleEffect(16.0 / Double(depth))
                    if showAnatomy, let pose = frozen ? frozenPose : camera.pose, pose.hasLandmarks {
                        AnatomyOverlay(pose: pose, zoom: 16.0 / Double(depth))
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 32, weight: .light))
                        Text(cameraRequested && camera.message == nil ? "Starting camera…" : "Start camera to scan")
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(muted)
                    .accessibilityElement(children: .combine)
                }
                VStack {
                    HStack(alignment: .top) {
                        Text(frozen ? "FROZEN" : camera.image != nil ? "CAMERA" : "CAMERA OFF")
                        Spacer()
                        Text("SIMULATION")
                    }
                    Spacer()
                    HStack {
                        Text("GAIN \(Int(gain * 100))")
                        Spacer()
                        Text("DEPTH \(depth) CM")
                    }
                }
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(mint)
                .padding(10)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                .padding(10)
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 19))
            .overlay {
                RoundedRectangle(cornerRadius: 19)
                    .strokeBorder(mint.opacity(0.25), lineWidth: 1)
            }
        }
        .accessibilityLabel("Camera view with simulated ultrasound on detected body regions")
    }

    private var cameraControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("CAMERA")
            if cameraRequested && camera.message == nil {
                Toggle("Simulated anatomy overlay", isOn: $showAnatomy)
                    .tint(mint)
                    .foregroundStyle(.white)
                if showAnatomy {
                    let pose = frozen ? frozenPose : camera.pose
                    Text(pose?.hasLandmarks == true
                         ? "Landmarks detected · illustrative overlay"
                         : "Show a hand or person for the scan effect.")
                        .font(.footnote)
                        .foregroundStyle(muted)
                }
                Button {
                    if frozen {
                        frozen = false
                        frozenImage = nil
                        frozenPose = nil
                    } else {
                        frozenImage = camera.image
                        frozenPose = camera.pose
                        frozen = true
                    }
                } label: {
                    Label(frozen ? "Resume scan" : "Freeze frame",
                          systemImage: frozen ? "play.fill" : "pause.fill")
                        .font(.system(size: 17, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(ink)
                        .background(mint, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(camera.image == nil && !frozen)
                .opacity(camera.image == nil && !frozen ? 0.5 : 1)
                Button("Stop camera") { stopCamera() }
                    .font(.subheadline)
                    .foregroundStyle(muted)
            } else {
                if let message = camera.message {
                    Text(message).font(.footnote).foregroundStyle(.orange)
                }
                Button {
                    cameraRequested = true
                    camera.start()
                } label: {
                    Label(camera.message == nil ? "Start camera" : "Retry camera", systemImage: "camera.fill")
                        .font(.system(size: 17, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(ink)
                        .background(mint, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func stopCamera() {
        cameraRequested = false
        frozen = false
        frozenImage = nil
        frozenPose = nil
        camera.stop()
    }

    private var adjustmentControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("DISPLAY SETTINGS")
            HStack {
                Text("Gain").foregroundStyle(.white)
                Slider(value: $gain, in: 0.15...1)
                    .tint(mint)
                    .accessibilityLabel("Gain")
                Text("\(Int(gain * 100))%")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(muted)
                    .frame(width: 44, alignment: .trailing)
            }
            HStack {
                Text("Depth").foregroundStyle(.white)
                Spacer()
                ForEach([8, 12, 16], id: \.self) { value in
                    Button("\(value) cm") { depth = value }
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .foregroundStyle(depth == value ? ink : muted)
                        .background(depth == value ? mint : ink, in: RoundedRectangle(cornerRadius: 9))
                        .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(panel, in: RoundedRectangle(cornerRadius: 18))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .tracking(1.5)
            .foregroundStyle(muted)
    }


}
