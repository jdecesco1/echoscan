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
    @State private var useCamera = false
    @State private var frozen = false
    @State private var frozenDate = Date()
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
                    sourceControls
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
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { camera.stop() }
            if phase == .active && useCamera { camera.start() }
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
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: frozen)) { timeline in
            let time = (frozen ? frozenDate : timeline.date).timeIntervalSinceReferenceDate
            GeometryReader { geo in
                ZStack {
                    Color.black
                    ZStack {
                        if useCamera, let image = frozen ? frozenImage : camera.image {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .clipped()
                                .saturation(0)
                                .brightness((gain - 0.55) * 0.45)
                                .scaleEffect(16.0 / Double(depth))
                        } else {
                            PhantomArt(time: time, gain: gain)
                                .scaleEffect(16.0 / Double(depth))
                        }
                        if useCamera && showAnatomy,
                           let pose = frozen ? frozenPose : camera.pose, pose.hasLandmarks {
                            AnatomyOverlay(pose: pose, zoom: 16.0 / Double(depth))
                        }
                        ScanOverlay(phase: time.truncatingRemainder(dividingBy: 3) / 3)
                    }
                    .clipShape(ScanSector())
                    ScanOverlay(phase: time.truncatingRemainder(dividingBy: 3) / 3, guidesOnly: true)
                        .allowsHitTesting(false)
                    VStack {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("B MODE")
                                Text(useCamera && (frozen ? frozenImage != nil : camera.image != nil) ? "CAMERA FX" : "DEMO FX")
                            }
                            Spacer()
                            Text(frozen ? "FROZEN" : "SIMULATION")
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(.black.opacity(0.7), in: Capsule())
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
                    .padding(14)
                }
                .clipShape(RoundedRectangle(cornerRadius: 19))
                .overlay {
                    RoundedRectangle(cornerRadius: 19)
                        .strokeBorder(mint.opacity(0.25), lineWidth: 1)
                }
            }
        }
        .accessibilityLabel("Simulated ultrasound display")
    }

    private var sourceControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("SCAN SOURCE")
            HStack(spacing: 10) {
                sourceButton("Demo", selected: !useCamera) {
                    useCamera = false
                    frozen = false
                    camera.stop()
                }
                sourceButton("Camera", selected: useCamera) {
                    useCamera = true
                    frozen = false
                    camera.start()
                }
            }
            if useCamera {
                Toggle("Simulated anatomy overlay", isOn: $showAnatomy)
                    .tint(mint)
                    .foregroundStyle(.white)
                if showAnatomy {
                    let pose = frozen ? frozenPose : camera.pose
                    Text(pose?.hasLandmarks == true
                         ? "Landmarks detected · illustrative overlay"
                         : "Show a hand or upper body to place the overlay.")
                        .font(.footnote)
                        .foregroundStyle(muted)
                }
            }
            if useCamera, let message = camera.message {
                Text(message).font(.footnote).foregroundStyle(.orange)
            }
            Button {
                if frozen {
                    frozen = false
                    frozenImage = nil
                    frozenPose = nil
                } else {
                    frozenDate = Date()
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
            .disabled(useCamera && camera.image == nil && !frozen)
            .opacity(useCamera && camera.image == nil && !frozen ? 0.5 : 1)
        }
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

    private func sourceButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .foregroundStyle(selected ? mint : muted)
                .background(panel, in: RoundedRectangle(cornerRadius: 11))
                .overlay {
                    RoundedRectangle(cornerRadius: 11)
                        .strokeBorder(selected ? mint.opacity(0.7) : .clear, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// The fan is purely illustrative and has no physical calibration.
struct ScanSector: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: w * 0.43, y: h * 0.18))
        path.addQuadCurve(to: CGPoint(x: w * 0.57, y: h * 0.18),
                          control: CGPoint(x: w * 0.5, y: h * 0.20))
        path.addLine(to: CGPoint(x: w * 0.91, y: h * 0.77))
        path.addQuadCurve(to: CGPoint(x: w * 0.09, y: h * 0.77),
                          control: CGPoint(x: w * 0.5, y: h * 1.08))
        path.closeSubpath()
        return path
    }
}

struct ScanOverlay: View {
    var phase: Double
    var guidesOnly = false

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            if guidesOnly {
                for index in 1...8 {
                    let y = h * (0.22 + Double(index) * 0.077)
                    var tick = Path()
                    tick.move(to: CGPoint(x: w * 0.94, y: y))
                    tick.addLine(to: CGPoint(x: w * (index.isMultiple(of: 2) ? 0.92 : 0.93), y: y))
                    context.stroke(tick, with: .color(mint.opacity(0.6)), lineWidth: 1)
                }
            } else {
                let y = h * (0.19 + phase * 0.72)
                var sweep = Path()
                sweep.move(to: CGPoint(x: 0, y: y))
                sweep.addLine(to: CGPoint(x: w, y: y))
                context.stroke(sweep, with: .color(mint.opacity(0.23)), lineWidth: 1)
            }
        }
        .accessibilityHidden(true)
    }
}

struct PhantomArt: View {
    var time: Double
    var gain: Double

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            // Deterministic speckle and irregular contours form an abstract phantom.
            let seed = Int(time.truncatingRemainder(dividingBy: 1000) * 12)
            var speckles = Array(repeating: Path(), count: 5)
            for i in 0..<6500 {
                let x = randomUnit(i * 3 + seed * 17)
                let y = randomUnit(i * 3 + 1 + seed * 23)
                let brightness = randomUnit(i * 3 + 2 + seed * 11)
                let side = 0.6 + brightness * 1.5
                let dot = CGRect(x: x * w, y: y * h, width: side, height: side)
                let bucket = min(4, Int(brightness * 5))
                speckles[bucket].addEllipse(in: dot)
            }
            for index in 0..<5 {
                let opacity = Double(index + 1) / 5 * gain * 0.75
                context.fill(speckles[index], with: .color(.white.opacity(opacity)))
            }
            let forms: [(Double, Double, Double, Double, Double)] = [
                (0.50, 0.56, 0.23, 0.22, -0.3),
                (0.43, 0.49, 0.12, 0.13, 0.7),
                (0.58, 0.62, 0.13, 0.10, -0.5),
                (0.38, 0.67, 0.10, 0.08, 0.3)
            ]
            for (cx, cy, rx, ry, tilt) in forms {
                for ring in 0..<8 {
                    let scale = 0.64 + Double(ring) * 0.055
                    var contour = Path()
                    for point in 0...100 {
                        let angle = Double(point) / 100 * .pi * 2
                        let ripple = 1 + 0.045 * sin(angle * 7 + Double(ring)) + 0.025 * cos(angle * 13)
                        let x = rx * scale * cos(angle) * ripple
                        let y = ry * scale * sin(angle) * ripple
                        let p = CGPoint(x: (cx + x * cos(tilt) - y * sin(tilt)) * w,
                                        y: (cy + x * sin(tilt) + y * cos(tilt)) * h)
                        if point == 0 { contour.move(to: p) } else { contour.addLine(to: p) }
                    }
                    contour.closeSubpath()
                    context.stroke(contour, with: .color(.white.opacity(gain * 0.20)),
                                   lineWidth: ring.isMultiple(of: 3) ? 1.7 : 0.8)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func randomUnit(_ seed: Int) -> Double {
        let value = sin(Double(seed) * 12.9898 + 78.233) * 43758.5453
        return value - floor(value)
    }
}
