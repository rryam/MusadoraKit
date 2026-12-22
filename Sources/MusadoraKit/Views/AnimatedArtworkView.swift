#if !os(watchOS)
import MusicKit
import os.log
import SwiftUI

/// A view that displays an animated artwork with a dynamic mesh gradient background.
///
/// This view uses the current queue entry's artwork to create a visually appealing
/// animated background. It extracts dominant colors from the artwork and uses them
/// to generate a mesh gradient that animates over time.
///
/// - Important: This view is available on iOS 18, macOS 15, tvOS 18, and visionOS 2 or later. watchOS has no music player queue.
@available(iOS 18.0, macOS 15.0, tvOS 18.0, visionOS 2.0, *)
public struct AnimatedArtworkView: View {
  private static let colorCount = 16
  private static let fallbackColors: [Color] = [
    .black.opacity(0.95),
    .gray.opacity(0.85),
    .indigo.opacity(0.85),
    .black.opacity(0.95),
    .gray.opacity(0.80),
    .blue.opacity(0.75),
    .mint.opacity(0.65),
    .gray.opacity(0.85),
    .indigo.opacity(0.80),
    .cyan.opacity(0.70),
    .teal.opacity(0.70),
    .blue.opacity(0.75),
    .black.opacity(0.95),
    .gray.opacity(0.85),
    .indigo.opacity(0.85),
    .black.opacity(0.95)
  ]

  /// The music player queue to observe for current entry changes.
  @ObservedObject private var queue: MusicPlayer.Queue

  /// The dominant colors extracted from the artwork.
  @State private var dominantColors: [Color] = Self.fallbackColors

  /// The artwork to display, if provided directly.
  var artwork: MusicKit.Artwork?

  /// The width of the artwork image to fetch.
  private let width: Int

  /// The height of the artwork image to fetch.
  private let height: Int

  /// The points used to define the mesh gradient.
  ///
  /// This array contains 16 SIMD2<Float> values representing the initial positions
  /// of the mesh gradient points. These points are used to create a dynamic and
  /// visually appealing background animation.
  private let initialPoints: [SIMD2<Float>] = [
    SIMD2<Float>(0.000, 0.000),
    SIMD2<Float>(0.333, 0.000),
    SIMD2<Float>(0.667, 0.000),
    SIMD2<Float>(1.000, 0.000),
    SIMD2<Float>(0.000, 0.333),
    SIMD2<Float>(0.789, 0.234),
    SIMD2<Float>(0.456, 0.901),
    SIMD2<Float>(1.000, 0.333),
    SIMD2<Float>(0.000, 0.667),
    SIMD2<Float>(0.321, 0.567),
    SIMD2<Float>(0.765, 0.123),
    SIMD2<Float>(1.000, 0.667),
    SIMD2<Float>(0.000, 1.000),
    SIMD2<Float>(0.333, 1.000),
    SIMD2<Float>(0.667, 1.000),
    SIMD2<Float>(1.000, 1.000)
  ]

  /// The current points used to define the mesh gradient.
  ///
  /// This state property is initialized with the `initialPoints` and can be
  /// animated or modified during the view's lifecycle to create dynamic effects.
  @State private var points: [SIMD2<Float>]

  /// Initializes a new instance of `AnimatedArtworkView`.
  ///
  /// - Parameters:
  ///   - queue: The music player queue to observe for current entry changes.
  ///   - artwork: An optional artwork to display instead of the queue's current entry artwork.
  ///   - width: The width of the artwork image to fetch. Defaults to 300 points.
  ///   - height: The height of the artwork image to fetch. Defaults to 300 points.
  ///   - points: An array of SIMD2<Float> values representing the initial positions of the mesh gradient points.
  ///             Defaults to `initialPoints` if not provided.
  ///
  /// - Note: The `points` parameter allows you to customize the initial layout of the mesh gradient.
  ///         If not specified, it uses the predefined `initialPoints`.
  public init(
    queue: MusicPlayer.Queue,
    artwork: MusicKit.Artwork? = nil,
    width: Int = 300,
    height: Int = 300,
    points: [SIMD2<Float>]? = nil
  ) {
    self.queue = queue
    self.artwork = artwork
    self.width = width
    self.height = height
    self._points = State(initialValue: points ?? initialPoints)
  }

  public var body: some View {
    TimelineView(.animation) { timeline in
      MeshGradient(width: 4, height: 4, points: gradientContent(for: timeline.date), colors: dominantColors, smoothsColors: true)
    }
    .ignoresSafeArea()
    .task {
      await extractColors()
    }
    .onChange(of: queue.currentEntry) { _, _ in
      Task {
        if self.artwork == nil {
          await extractColors()
        }
      }
    }
  }

  /// Extracts the dominant colors from the artwork.
  private func extractColors() async {
    do {
      let artwork = self.artwork ?? artwork(for: queue.currentEntry?.item)
      let colors = try await extractedColors(from: artwork)

      await MainActor.run {
        self.dominantColors = colors
      }
    } catch {
      os_log("Failed to extract colors from artwork: %@", log: OSLog.default, type: .error, error.localizedDescription)
    }
  }

  private func extractedColors(from artwork: MusicKit.Artwork?) async throws -> [Color] {
    guard let artwork else {
      return Self.fallbackColors
    }

    let colors = try await artwork.fetchColors(
      width: width,
      height: height,
      numberOfColors: Self.colorCount
    )

    return normalizedColors(colors)
  }

  internal func artwork(for item: MusicPlayer.Queue.Entry.Item?) -> MusicKit.Artwork? {
    guard let item else {
      return nil
    }

    switch item {
    case .song(let song):
      return song.artwork
    case .musicVideo(let musicVideo):
      return musicVideo.artwork
    @unknown default:
      return nil
    }
  }

  internal func normalizedColors(_ colors: [Color]) -> [Color] {
    guard !colors.isEmpty else {
      return Self.fallbackColors
    }

    if colors.count >= Self.colorCount {
      return Array(colors.prefix(Self.colorCount))
    }

    var normalizedColors = colors
    let padding = Self.fallbackColors.dropFirst(colors.count)
    normalizedColors.append(contentsOf: padding)
    return normalizedColors
  }

  /// Generates the gradient content for a given date.
  ///
  /// - Parameter date: The current date used for animation.
  /// - Returns: An array of SIMD2<Float> points representing the gradient positions.
  private func gradientContent(for date: Date) -> [SIMD2<Float>] {
    let phase = CGFloat(date.timeIntervalSince1970) / 3.0

    var animatedPositions = points

    // Animate edge points
    animatedPositions[1].x = Float(0.33 + 0.1 * cos(phase * 0.7))  // Top edge
    animatedPositions[2].x = Float(0.67 - 0.1 * cos(phase * 0.8))  // Top edge
    animatedPositions[4].y = Float(0.33 + 0.1 * cos(phase * 0.9))  // Left edge
    animatedPositions[7].y = Float(0.37 - 0.1 * cos(phase * 0.6))  // Left edge
    animatedPositions[11].y = Float(0.67 - 0.1 * cos(phase * 1.2)) // Bottom edge
    animatedPositions[13].x = Float(0.33 + 0.1 * cos(phase * 1.3)) // Right edge
    animatedPositions[14].x = Float(0.67 - 0.1 * cos(phase * 1.4)) // Right edge

    // Animate inner points
    animatedPositions[5].x = Float(0.33 + 0.15 * cos(phase * 0.8))
    animatedPositions[5].y = Float(0.33 + 0.15 * cos(phase * 0.9))
    animatedPositions[6].x = Float(0.67 - 0.15 * cos(phase * 1.0))
    animatedPositions[6].y = Float(0.33 + 0.15 * cos(phase * 1.1))
    animatedPositions[9].x = Float(0.33 + 0.15 * cos(phase * 1.2))
    animatedPositions[9].y = Float(0.67 - 0.15 * cos(phase * 1.3))
    animatedPositions[10].x = Float(0.67 - 0.15 * cos(phase * 1.4))
    animatedPositions[10].y = Float(0.67 - 0.15 * cos(phase * 1.5))

    return animatedPositions
  }
}
#endif
