//
//  TiltMazeMission.swift
//  RagebaitClock
//
//  A wake-up mission: tilt the phone to roll a ball through a freshly
//  generated maze into the glowing goal, without dropping into one of the
//  black trap holes on the way (which sends the ball back to the start).
//
//  Designed to look like a little tabletop labyrinth: a soft bezel, a lit
//  floor, raised walls that cast shadows, a glossy ball with a motion trail,
//  recessed pits and a pulsing goal. It adapts to light and dark mode.
//
//  Uses the motion sensor (no permission prompt needed). The tilt is
//  calibrated to however you're holding the phone when the game starts, and
//  "Recenter" re-calibrates any time. Where there's no motion sensor (e.g. the
//  Simulator), dragging on the maze tilts it.
//

import CoreMotion
import SwiftUI

struct TiltMazeMission: View {
    let onComplete: () -> Void

    @State private var game = TiltMazeGame()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 14) {
            Text(headline)
                .font(.title3.weight(.bold))
                .foregroundStyle(headlineColor)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: headline)

            board

            controls
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .onAppear { game.start() }
        .onDisappear { game.stop() }
        .onChange(of: game.hasWon) { _, won in
            guard won else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(800))
                onComplete()
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: game.bumps)
        .sensoryFeedback(.error, trigger: game.falls)
        .sensoryFeedback(.success, trigger: game.hasWon)
    }

    private var headline: String {
        if game.hasWon { return "Got it!" }
        if game.justFell { return "Fell in! Back to the start." }
        return "Roll the ball into the glowing goal"
    }

    private var headlineColor: Color {
        if game.hasWon { return CrazyTheme.success }
        if game.justFell { return CrazyTheme.alarmRed }
        return CrazyTheme.text
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: 10) {
            chip(
                icon: "arrow.uturn.backward",
                text: game.falls == 1 ? "1 fall" : "\(game.falls) falls",
                tint: game.falls > 0 ? CrazyTheme.alarmRed : CrazyTheme.secondaryText
            )
            .contentTransition(.numericText())
            .animation(.snappy, value: game.falls)

            Spacer(minLength: 0)

            if game.usesMotion {
                Button {
                    game.recenter()
                } label: {
                    chip(icon: "scope", text: "Recenter", tint: CrazyTheme.text)
                }
                .buttonStyle(.plain)
            } else {
                chip(icon: "hand.draw", text: "Drag to tilt", tint: CrazyTheme.secondaryText)
            }
        }
        .frame(maxWidth: 420)
    }

    private func chip(icon: String, text: String, tint: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(CrazyTheme.card, in: Capsule())
            .overlay(Capsule().stroke(CrazyTheme.secondaryText.opacity(0.18), lineWidth: 1))
    }

    // MARK: - Board

    private var board: some View {
        let palette = MazePalette(colorScheme)
        let maze = game.maze

        // Leave half a wall's width around the maze so the outer border is
        // drawn in full, exactly as thick as the inner walls.
        let thickness = TiltMazeGame.wallThickness

        return GeometryReader { geo in
            let cell = min(
                geo.size.width / (CGFloat(maze.cols) + thickness),
                geo.size.height / (CGFloat(maze.rows) + thickness)
            )
            let inset = cell * thickness / 2
            let size = CGSize(
                width: cell * CGFloat(maze.cols) + inset * 2,
                height: cell * CGFloat(maze.rows) + inset * 2
            )

            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                // Read the game state here so every frame draws the latest.
                let scene = MazeScene(
                    segments: maze.wallSegments,
                    cols: maze.cols,
                    rows: maze.rows,
                    ball: game.ball,
                    trail: game.trail,
                    holes: game.holes,
                    goal: game.goal,
                    start: game.startPoint,
                    fall: game.fallEffect,
                    win: game.winEffect,
                    spawn: game.spawnDate,
                    now: timeline.date
                )
                Canvas { context, _ in
                    MazeRenderer.draw(scene, palette: palette, cell: cell, inset: inset, in: &context)
                }
            }
            .frame(width: size.width, height: size.height)
            // Same curve as the border wall, just its outer edge, so nothing gets cut.
            .clipShape(RoundedRectangle(cornerRadius: cell * TiltMazeGame.borderCornerRadius + inset))
            .contentShape(Rectangle())
            .gesture(dragToTilt)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio((CGFloat(maze.cols) + thickness) / (CGFloat(maze.rows) + thickness), contentMode: .fit)
        .padding(10)
        .background(
            LinearGradient(colors: [palette.bezelTop, palette.bezelBottom], startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(palette.bezelEdge, lineWidth: 1)
        )
        .shadow(color: palette.boardShadow, radius: 18, x: 0, y: 10)
        .frame(maxWidth: 420)
    }

    /// Fallback control when there's no motion sensor: drag to tilt.
    private var dragToTilt: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !game.usesMotion else { return }
                game.setDragTilt(CGVector(
                    dx: max(-1, min(1, value.translation.width / 90)),
                    dy: max(-1, min(1, value.translation.height / 90))
                ))
            }
            .onEnded { _ in
                game.setDragTilt(.zero)
            }
    }
}

// MARK: - Look

/// Every color the board uses, in a light and a dark version.
private struct MazePalette {
    let bezelTop, bezelBottom, bezelEdge, boardShadow: Color
    let floorTop, floorBottom, floorShade, floorDot: Color
    let wall, wallHighlight, wallShadow: Color
    let pit, pitEdge, pitLip, pitRing: Color
    let ballLight, ballBase, ballDark: Color
    let goal, goalDeep, goalGlow: Color
    let startRing: Color

    init(_ scheme: ColorScheme) {
        if scheme == .dark {
            bezelTop = Color(hex: 0x2E1B1B); bezelBottom = Color(hex: 0x1C1010)
            bezelEdge = .white.opacity(0.06); boardShadow = .black.opacity(0.55)
            floorTop = Color(hex: 0x251617); floorBottom = Color(hex: 0x190E0F)
            floorShade = .black.opacity(0.35); floorDot = .white.opacity(0.05)
            wall = Color(hex: 0xEAD9D4); wallHighlight = .white.opacity(0.55); wallShadow = .black.opacity(0.7)
            pit = Color(hex: 0x000000); pitEdge = Color(hex: 0x3A2424); pitLip = .white.opacity(0.32); pitRing = .white.opacity(0.08)
            ballLight = Color(hex: 0xFFB4AA); ballBase = Color(hex: 0xFF4A3F); ballDark = Color(hex: 0x9C160F)
            goal = Color(hex: 0x34C760); goalDeep = Color(hex: 0x0B3D1C); goalGlow = Color(hex: 0x34C760).opacity(0.45)
            startRing = Color(hex: 0xC7AFAB).opacity(0.28)
        } else {
            bezelTop = Color(hex: 0xEEE1DB); bezelBottom = Color(hex: 0xDCC8C1)
            bezelEdge = .white.opacity(0.7); boardShadow = .black.opacity(0.14)
            floorTop = Color(hex: 0xFFF9F6); floorBottom = Color(hex: 0xF3E6E1)
            floorShade = .black.opacity(0.07); floorDot = Color(hex: 0x3B2A28).opacity(0.07)
            wall = Color(hex: 0x3B2A28); wallHighlight = .white.opacity(0.22); wallShadow = .black.opacity(0.28)
            pit = Color(hex: 0x140909); pitEdge = Color(hex: 0x5A4340); pitLip = .white.opacity(0.9); pitRing = .black.opacity(0.08)
            ballLight = Color(hex: 0xFFA195); ballBase = Color(hex: 0xE0241B); ballDark = Color(hex: 0x8A120C)
            goal = Color(hex: 0x1E9E4A); goalDeep = Color(hex: 0x0C4A22); goalGlow = Color(hex: 0x34C760).opacity(0.38)
            startRing = Color(hex: 0x6B5555).opacity(0.3)
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A snapshot of everything one frame needs to draw.
private struct MazeScene {
    let segments: [Maze.Segment]
    let cols: Int
    let rows: Int
    let ball: CGPoint
    let trail: [CGPoint]
    let holes: [CGPoint]
    let goal: CGPoint
    let start: CGPoint
    let fall: TiltMazeGame.FallEffect?
    let win: TiltMazeGame.WinEffect?
    let spawn: Date?
    let now: Date
}

/// Draws the board, back to front: floor, start ring, goal, pits, walls,
/// trail, ball.
private enum MazeRenderer {
    static func draw(_ scene: MazeScene, palette: MazePalette, cell: CGFloat, inset: CGFloat, in context: inout GraphicsContext) {
        let width = CGFloat(scene.cols) * cell
        let height = CGFloat(scene.rows) * cell
        // The floor covers the whole canvas, including the margin around the maze.
        let fullWidth = width + inset * 2
        let fullHeight = height + inset * 2
        let floor = CGRect(x: 0, y: 0, width: fullWidth, height: fullHeight)
        func point(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * cell, y: p.y * cell) }
        func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        }
        let t = scene.now.timeIntervalSinceReferenceDate

        // Floor: a soft top-to-bottom light, a little shade under the top
        // edge, and a faint dot grid for texture.
        context.fill(
            Path(floor),
            with: .linearGradient(
                Gradient(colors: [palette.floorTop, palette.floorBottom]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: fullHeight)
            )
        )
        context.fill(
            Path(CGRect(x: 0, y: 0, width: fullWidth, height: cell * 1.2)),
            with: .linearGradient(
                Gradient(colors: [palette.floorShade, .clear]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: cell * 1.2)
            )
        )

        // Everything else is drawn in maze coordinates, shifted in by the margin.
        context.translateBy(x: inset, y: inset)
        for y in 0..<scene.rows {
            for x in 0..<scene.cols {
                let c = CGPoint(x: (CGFloat(x) + 0.5) * cell, y: (CGFloat(y) + 0.5) * cell)
                context.fill(circle(c, cell * 0.035), with: .color(palette.floorDot))
            }
        }

        // Start marker.
        context.stroke(circle(point(scene.start), cell * 0.32), with: .color(palette.startRing), lineWidth: 1.5)

        // Goal: a pulsing glow around a lit green cup.
        let goal = point(scene.goal)
        let pulse = 1 + 0.1 * CGFloat(sin(t * 3.2))
        context.fill(
            circle(goal, cell * 0.62 * pulse),
            with: .radialGradient(
                Gradient(colors: [palette.goalGlow, .clear]),
                center: goal, startRadius: cell * 0.2, endRadius: cell * 0.62 * pulse
            )
        )
        context.fill(
            circle(goal, cell * 0.3),
            with: .radialGradient(
                Gradient(colors: [palette.goalDeep, palette.goal]),
                center: CGPoint(x: goal.x, y: goal.y - cell * 0.05), startRadius: 0, endRadius: cell * 0.3
            )
        )
        context.stroke(circle(goal, cell * 0.3), with: .color(.white.opacity(0.35)), lineWidth: 1.5)

        // Trap holes: recessed pits, darker in the middle, with a lit lower lip.
        for hole in scene.holes {
            let c = point(hole)
            let r = TiltMazeGame.holeRadius * cell
            context.stroke(circle(c, r + 2.5), with: .color(palette.pitRing), lineWidth: 3)
            context.fill(
                circle(c, r),
                with: .radialGradient(
                    Gradient(colors: [palette.pit, palette.pit, palette.pitEdge]),
                    center: CGPoint(x: c.x, y: c.y - r * 0.25), startRadius: 0, endRadius: r * 1.1
                )
            )
            context.stroke(
                circle(c, r),
                with: .linearGradient(
                    Gradient(colors: [.clear, palette.pitLip]),
                    startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)
                ),
                lineWidth: 1.5
            )
        }

        // Walls: raised, rounded, casting a soft shadow, with a thin top highlight.
        // The outer border is one continuous rounded rectangle; inner walls are
        // the segments that aren't on the edge.
        var walls = Path(
            roundedRect: CGRect(x: 0, y: 0, width: width, height: height),
            cornerRadius: cell * TiltMazeGame.borderCornerRadius
        )
        let maxX = CGFloat(scene.cols)
        let maxY = CGFloat(scene.rows)
        for segment in scene.segments {
            let onLeftOrRight = segment.from.x == segment.to.x && (segment.from.x == 0 || segment.from.x == maxX)
            let onTopOrBottom = segment.from.y == segment.to.y && (segment.from.y == 0 || segment.from.y == maxY)
            if onLeftOrRight || onTopOrBottom { continue }
            walls.move(to: point(segment.from))
            walls.addLine(to: point(segment.to))
        }
        let wallWidth = cell * TiltMazeGame.wallThickness
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: palette.wallShadow, radius: cell * 0.07, x: 0, y: cell * 0.06))
            layer.stroke(walls, with: .color(palette.wall), style: StrokeStyle(lineWidth: wallWidth, lineCap: .round, lineJoin: .round))
        }
        var highlight = context
        highlight.translateBy(x: 0, y: -wallWidth * 0.22)
        highlight.stroke(
            walls,
            with: .color(palette.wallHighlight),
            style: StrokeStyle(lineWidth: wallWidth * 0.28, lineCap: .round, lineJoin: .round)
        )

        // Ball position / size, including the fall, respawn and win animations.
        var center = scene.ball
        var scale: CGFloat = 1
        var fade: CGFloat = 1
        if let fall = scene.fall {
            let p = progress(since: fall.date, over: TiltMazeGame.fallDuration, now: scene.now)
            let eased = p * p
            center = lerp(fall.from, fall.hole, eased)
            scale = 1 - 0.85 * eased
            fade = 1 - 0.6 * eased
        } else if let win = scene.win {
            let p = progress(since: win.date, over: 0.5, now: scene.now)
            let eased = 1 - (1 - p) * (1 - p)
            center = lerp(win.from, scene.goal, eased)
            scale = 1 - 0.65 * eased
        } else if let spawn = scene.spawn {
            let p = progress(since: spawn, over: 0.3, now: scene.now)
            scale = 0.4 + 0.6 * easeOutBack(p)
        }
        let ballCenter = point(center)
        let r = TiltMazeGame.visibleBallRadius * cell * scale

        // Motion trail (only while rolling normally).
        if scene.fall == nil && scene.win == nil {
            let count = scene.trail.count
            for (index, p) in scene.trail.enumerated() {
                let f = CGFloat(index + 1) / CGFloat(count + 1)
                context.fill(
                    circle(point(p), TiltMazeGame.visibleBallRadius * cell * (0.35 + 0.45 * f)),
                    with: .color(palette.ballBase.opacity(Double(0.14 * f)))
                )
            }
        }

        // Soft contact shadow.
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: cell * 0.06))
            layer.fill(
                Path(ellipseIn: CGRect(x: ballCenter.x - r * 0.95 + cell * 0.04, y: ballCenter.y - r * 0.8 + cell * 0.09,
                                       width: r * 1.9, height: r * 1.7)),
                with: .color(.black.opacity(Double(0.35 * fade)))
            )
        }

        // Glossy ball.
        var ballLayer = context
        ballLayer.opacity = Double(fade)
        ballLayer.fill(
            circle(ballCenter, r),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: palette.ballLight, location: 0),
                    .init(color: palette.ballBase, location: 0.45),
                    .init(color: palette.ballDark, location: 1),
                ]),
                center: CGPoint(x: ballCenter.x - r * 0.35, y: ballCenter.y - r * 0.4),
                startRadius: 0, endRadius: r * 1.55
            )
        )
        ballLayer.fill(
            Path(ellipseIn: CGRect(x: ballCenter.x - r * 0.55, y: ballCenter.y - r * 0.68, width: r * 0.5, height: r * 0.34)),
            with: .color(.white.opacity(0.8))
        )
        ballLayer.stroke(circle(ballCenter, r), with: .color(palette.ballDark.opacity(0.35)), lineWidth: 1)
    }

    private static func progress(since date: Date, over duration: TimeInterval, now: Date) -> CGFloat {
        CGFloat(min(1, max(0, now.timeIntervalSince(date) / duration)))
    }

    private static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    /// Overshoots slightly, then settles — a little "pop" on respawn.
    private static func easeOutBack(_ t: CGFloat) -> CGFloat {
        let c1: CGFloat = 1.70158
        let c3 = c1 + 1
        return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
    }
}

// MARK: - Game engine

/// Runs the ball physics at ~60 fps. Positions are in "cell units"
/// (one maze cell = 1.0), so the game plays the same on every screen size.
@Observable
final class TiltMazeGame {
    // Difficulty. A bigger maze and more holes make it harder.
    static let cols = 7
    static let rows = 10
    static let holeCount = 6
    static let ballRadius: CGFloat = 0.28
    /// Drawn size of a trap hole.
    static let holeRadius: CGFloat = 0.22
    /// The ball falls in when its center gets this close to a hole's center.
    static let fallRadius: CGFloat = 0.19
    /// Drawn wall thickness. The ball is drawn a little smaller than its
    /// physics size so it never looks like it's sinking into a wall.
    static let wallThickness: CGFloat = 0.17
    static let visibleBallRadius: CGFloat = ballRadius - wallThickness * 0.35
    /// Corner radius of the outer border, measured to the middle of the wall.
    static let borderCornerRadius: CGFloat = 0.3
    /// How long the "falling into a hole" animation lasts.
    static let fallDuration: TimeInterval = 0.45

    struct FallEffect {
        let from: CGPoint
        let hole: CGPoint
        let date: Date
    }

    struct WinEffect {
        let from: CGPoint
        let date: Date
    }

    private(set) var maze = Maze(cols: TiltMazeGame.cols, rows: TiltMazeGame.rows)
    private(set) var ball = CGPoint(x: 0.5, y: 0.5)
    /// Recent positions, for the motion trail (oldest first).
    @ObservationIgnored private(set) var trail: [CGPoint] = []
    private(set) var fallEffect: FallEffect?
    private(set) var winEffect: WinEffect?
    private(set) var spawnDate: Date?
    private(set) var hasWon = false
    private(set) var bumps = 0
    private(set) var usesMotion = true
    /// Trap holes, in cell units.
    private(set) var holes: [CGPoint] = []
    /// How many times the ball fell in (drives the error buzz).
    private(set) var falls = 0
    /// True for a moment after falling in, to show the message.
    private(set) var justFell = false

    /// Where the ball starts, and returns to after falling in.
    let startPoint = CGPoint(x: 0.5, y: 0.5)

    init() {
        placeHoles()
    }

    /// Center of the bottom-right cell.
    var goal: CGPoint {
        CGPoint(x: CGFloat(maze.cols) - 0.5, y: CGFloat(maze.rows) - 0.5)
    }

    private let motion = CMMotionManager()
    @ObservationIgnored private var baseline: CMAcceleration?
    @ObservationIgnored private var velocity = CGVector.zero
    @ObservationIgnored private var dragTilt = CGVector.zero
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var lastBump = Date.distantPast

    // Feel. Tweak these to make the ball faster / slower / bouncier.
    private let acceleration: CGFloat = 30   // cells per second² at full tilt
    private let maxSpeed: CGFloat = 9         // cells per second
    private let friction: CGFloat = 1.6       // higher = stops sooner
    private let bounce: CGFloat = 0.25        // 0 = dead stop on walls, 1 = full bounce
    private let sensitivity: CGFloat = 2.2    // ~27° of tilt = full speed
    private let deadZone: CGFloat = 0.02

    func start() {
        guard loop == nil else { return }
        usesMotion = motion.isDeviceMotionAvailable
        if usesMotion {
            motion.deviceMotionUpdateInterval = 1.0 / 60.0
            motion.startDeviceMotionUpdates()
        }
        loop = Task { [weak self] in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard let self else { return }
                let now = Date()
                self.step(dt: min(now.timeIntervalSince(last), 1.0 / 30.0))
                last = now
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
        motion.stopDeviceMotionUpdates()
    }

    /// Treat however the phone is held right now as "level".
    func recenter() {
        baseline = motion.deviceMotion?.gravity
        velocity = .zero
    }

    func setDragTilt(_ tilt: CGVector) {
        dragTilt = tilt
    }

    // MARK: Physics

    private func step(dt: TimeInterval) {
        guard !hasWon, dt > 0 else { return }

        // While the fall animation plays, the ball is out of play; then it
        // pops back in at the start.
        if let fall = fallEffect {
            guard Date().timeIntervalSince(fall.date) >= Self.fallDuration else { return }
            fallEffect = nil
            ball = startPoint
            trail.removeAll()
            spawnDate = Date()
            return
        }

        let dt = CGFloat(dt)
        let tilt = currentTilt()

        velocity.dx += tilt.dx * acceleration * dt
        velocity.dy += tilt.dy * acceleration * dt
        let damping = exp(-friction * dt)
        velocity.dx *= damping
        velocity.dy *= damping
        let speed = hypot(velocity.dx, velocity.dy)
        if speed > maxSpeed {
            velocity.dx *= maxSpeed / speed
            velocity.dy *= maxSpeed / speed
        }

        // Move in small sub-steps so the ball can never skip through a wall.
        let travel = hypot(velocity.dx, velocity.dy) * dt
        let steps = max(1, Int((travel / (Self.ballRadius * 0.5)).rounded(.up)))
        let subDT = dt / CGFloat(steps)
        var position = ball
        for _ in 0..<steps {
            position.x += velocity.dx * subDT
            collideHorizontally(&position)
            position.y += velocity.dy * subDT
            collideVertically(&position)
            collideWithCorners(&position)
        }
        ball = position
        updateTrail(with: position)

        for hole in holes where hypot(position.x - hole.x, position.y - hole.y) < Self.fallRadius {
            fallIn(to: hole)
            return
        }

        if hypot(position.x - goal.x, position.y - goal.y) < 0.3 {
            hasWon = true
            velocity = .zero
            winEffect = WinEffect(from: position, date: Date())
            trail.removeAll()
        }
    }

    /// Puts holes on cells along the solution path (never the first or last
    /// two), each tucked toward a random corner of its cell. That always
    /// leaves a lane past it, so the maze stays solvable — just not easily.
    private func placeHoles() {
        let route = maze.solutionPath()
        guard route.count > 6 else { return }
        var candidates = Array(route.dropFirst(2).dropLast(2))
        candidates.shuffle()
        let picked = candidates.prefix(min(Self.holeCount, candidates.count / 2))
        holes = picked.map { cell in
            CGPoint(
                x: CGFloat(cell.x) + (Bool.random() ? 0.3 : 0.7),
                y: CGFloat(cell.y) + (Bool.random() ? 0.3 : 0.7)
            )
        }
    }

    /// Keeps a short trail behind the ball that fades when it slows down.
    private func updateTrail(with position: CGPoint) {
        let moving = hypot(velocity.dx, velocity.dy) > 1.2
        if moving, let last = trail.last, hypot(position.x - last.x, position.y - last.y) < 0.06 {
            return
        }
        if moving {
            trail.append(position)
            if trail.count > 9 { trail.removeFirst() }
        } else if !trail.isEmpty {
            trail.removeFirst()
        }
    }

    private func fallIn(to hole: CGPoint) {
        falls += 1
        fallEffect = FallEffect(from: ball, hole: hole, date: Date())
        velocity = .zero
        trail.removeAll()
        justFell = true
        let fallNumber = falls
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self, self.falls == fallNumber else { return }
            self.justFell = false
        }
    }

    private func currentTilt() -> CGVector {
        guard usesMotion, let gravity = motion.deviceMotion?.gravity else { return dragTilt }
        if baseline == nil { baseline = gravity }
        let base = baseline ?? gravity
        // Tilting right rolls right; tilting the top away rolls up the screen.
        var x = CGFloat(gravity.x - base.x)
        var y = CGFloat(-(gravity.y - base.y))
        if abs(x) < deadZone { x = 0 }
        if abs(y) < deadZone { y = 0 }
        return CGVector(
            dx: max(-1, min(1, x * sensitivity)),
            dy: max(-1, min(1, y * sensitivity))
        )
    }

    private func collideHorizontally(_ p: inout CGPoint) {
        let r = Self.ballRadius
        let cx = min(max(Int(p.x.rounded(.down)), 0), maze.cols - 1)
        let cy = min(max(Int(p.y.rounded(.down)), 0), maze.rows - 1)
        if maze.hasWall(cx, cy, .east), p.x + r > CGFloat(cx + 1) {
            p.x = CGFloat(cx + 1) - r
            bounceX()
        }
        if maze.hasWall(cx, cy, .west), p.x - r < CGFloat(cx) {
            p.x = CGFloat(cx) + r
            bounceX()
        }
    }

    private func collideVertically(_ p: inout CGPoint) {
        let r = Self.ballRadius
        let cx = min(max(Int(p.x.rounded(.down)), 0), maze.cols - 1)
        let cy = min(max(Int(p.y.rounded(.down)), 0), maze.rows - 1)
        if maze.hasWall(cx, cy, .south), p.y + r > CGFloat(cy + 1) {
            p.y = CGFloat(cy + 1) - r
            bounceY()
        }
        if maze.hasWall(cx, cy, .north), p.y - r < CGFloat(cy) {
            p.y = CGFloat(cy) + r
            bounceY()
        }
    }

    /// Keeps the ball from clipping the ends of walls where they meet corners.
    private func collideWithCorners(_ p: inout CGPoint) {
        let r = Self.ballRadius
        let cx = Int(p.x.rounded(.down))
        let cy = Int(p.y.rounded(.down))
        for vx in cx...(cx + 1) {
            for vy in cy...(cy + 1) where maze.cornerHasWall(vx, vy) {
                let dx = p.x - CGFloat(vx)
                let dy = p.y - CGFloat(vy)
                let distance = hypot(dx, dy)
                guard distance < r, distance > 0.0001 else { continue }
                let nx = dx / distance
                let ny = dy / distance
                p.x = CGFloat(vx) + nx * r
                p.y = CGFloat(vy) + ny * r
                let into = velocity.dx * nx + velocity.dy * ny
                if into < 0 {
                    velocity.dx -= (1 + bounce) * into * nx
                    velocity.dy -= (1 + bounce) * into * ny
                }
            }
        }
    }

    private func bounceX() {
        if abs(velocity.dx) > 1.5 { registerBump() }
        velocity.dx = -velocity.dx * bounce
    }

    private func bounceY() {
        if abs(velocity.dy) > 1.5 { registerBump() }
        velocity.dy = -velocity.dy * bounce
    }

    /// A light haptic tap when the ball hits a wall hard (throttled).
    private func registerBump() {
        let now = Date()
        guard now.timeIntervalSince(lastBump) > 0.12 else { return }
        lastBump = now
        bumps += 1
    }
}

// MARK: - Maze

/// A "perfect" maze (exactly one path between any two cells), carved with a
/// randomized depth-first search so the route is long and winding.
struct Maze {
    enum Side: UInt8 {
        case north = 1, east = 2, south = 4, west = 8
    }

    struct Segment {
        let from: CGPoint
        let to: CGPoint
    }

    let cols: Int
    let rows: Int
    /// Wall bits per cell, row by row.
    private(set) var cells: [UInt8]

    init(cols: Int, rows: Int) {
        self.cols = cols
        self.rows = rows
        var cells = Array(repeating: UInt8(15), count: cols * rows)
        var visited = Array(repeating: false, count: cols * rows)
        var stack: [(x: Int, y: Int)] = [(0, 0)]
        visited[0] = true

        while let top = stack.last {
            let x = top.x
            let y = top.y
            var options: [(x: Int, y: Int, wall: Side, opposite: Side)] = []
            if y > 0, !visited[(y - 1) * cols + x] { options.append((x, y - 1, .north, .south)) }
            if x < cols - 1, !visited[y * cols + x + 1] { options.append((x + 1, y, .east, .west)) }
            if y < rows - 1, !visited[(y + 1) * cols + x] { options.append((x, y + 1, .south, .north)) }
            if x > 0, !visited[y * cols + x - 1] { options.append((x - 1, y, .west, .east)) }

            guard let next = options.randomElement() else {
                stack.removeLast()
                continue
            }
            cells[y * cols + x] &= ~next.wall.rawValue
            cells[next.y * cols + next.x] &= ~next.opposite.rawValue
            visited[next.y * cols + next.x] = true
            stack.append((next.x, next.y))
        }
        self.cells = cells
    }

    func hasWall(_ x: Int, _ y: Int, _ side: Side) -> Bool {
        guard x >= 0, y >= 0, x < cols, y < rows else { return false }
        return cells[y * cols + x] & side.rawValue != 0
    }

    /// Whether any wall touches the grid corner at (vx, vy).
    func cornerHasWall(_ vx: Int, _ vy: Int) -> Bool {
        // Wall going up from the corner.
        if hasWall(vx - 1, vy - 1, .east) || hasWall(vx, vy - 1, .west) { return true }
        // Wall going down.
        if hasWall(vx - 1, vy, .east) || hasWall(vx, vy, .west) { return true }
        // Wall going left.
        if hasWall(vx - 1, vy - 1, .south) || hasWall(vx - 1, vy, .north) { return true }
        // Wall going right.
        if hasWall(vx, vy - 1, .south) || hasWall(vx, vy, .north) { return true }
        return false
    }

    /// The cells on the one route from the top-left start to the bottom-right
    /// goal (breadth-first search).
    func solutionPath() -> [(x: Int, y: Int)] {
        let goal = cols * rows - 1
        var previous = Array(repeating: -1, count: cols * rows)
        previous[0] = 0
        var queue = [0]
        var head = 0
        let moves: [(side: Side, dx: Int, dy: Int)] = [(.north, 0, -1), (.east, 1, 0), (.south, 0, 1), (.west, -1, 0)]

        while head < queue.count {
            let index = queue[head]
            head += 1
            if index == goal { break }
            let x = index % cols
            let y = index / cols
            for move in moves where !hasWall(x, y, move.side) {
                let nx = x + move.dx
                let ny = y + move.dy
                guard nx >= 0, ny >= 0, nx < cols, ny < rows else { continue }
                let next = ny * cols + nx
                if previous[next] == -1 {
                    previous[next] = index
                    queue.append(next)
                }
            }
        }

        guard previous[goal] != -1 else { return [] }
        var path: [(x: Int, y: Int)] = []
        var current = goal
        while current != 0 {
            path.append((current % cols, current / cols))
            current = previous[current]
        }
        path.append((0, 0))
        return path.reversed()
    }

    /// Every wall as a line segment in cell units, for drawing.
    var wallSegments: [Segment] {
        var segments: [Segment] = []
        for y in 0..<rows {
            for x in 0..<cols {
                let left = CGFloat(x), right = CGFloat(x + 1)
                let top = CGFloat(y), bottom = CGFloat(y + 1)
                if hasWall(x, y, .north) {
                    segments.append(Segment(from: CGPoint(x: left, y: top), to: CGPoint(x: right, y: top)))
                }
                if hasWall(x, y, .west) {
                    segments.append(Segment(from: CGPoint(x: left, y: top), to: CGPoint(x: left, y: bottom)))
                }
                if x == cols - 1, hasWall(x, y, .east) {
                    segments.append(Segment(from: CGPoint(x: right, y: top), to: CGPoint(x: right, y: bottom)))
                }
                if y == rows - 1, hasWall(x, y, .south) {
                    segments.append(Segment(from: CGPoint(x: left, y: bottom), to: CGPoint(x: right, y: bottom)))
                }
            }
        }
        return segments
    }
}

#Preview {
    ZStack {
        CrazyTheme.background.ignoresSafeArea()
        TiltMazeMission {}
    }
    .preferredColorScheme(.dark)
}
