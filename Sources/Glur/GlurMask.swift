//
//  GlurMask.swift
//
//
//  Created by João Gabriel Pozzobon dos Santos on 04/08/25.
//

import SwiftUI
import CoreGraphics

/// Describes where the effect is applied across a view, and how strongly.
///
/// A mask is a ramp: an intensity of `0` leaves the view untouched, while an intensity of
/// `1` applies the full radius. The default, ``linear(direction:offset:interpolation:)``,
/// is the gradient the `glur` modifier has always used, but any ramp can be supplied.
///
/// ```swift
/// // The default effect, spelled out
/// .glur(radius: 8.0, mask: .linear(direction: .down, offset: 30.0, interpolation: 40.0))
///
/// // Sharp in the middle, blurred towards the corners
/// .glur(radius: 8.0, mask: .radial(offset: 20.0, interpolation: 50.0))
///
/// // Anything SwiftUI can draw
/// .glur(radius: 8.0, mask: .view(AngularGradient(colors: [.black, .clear], center: .center)))
/// ```
///
/// Every mask is a SwiftUI gradient underneath. Built-in masks are drawn at the target
/// view's size, while custom view and image masks are stretched to fit. Only **opacity**
/// is read, so colors are ignored: `.black` to `.clear` reads the same as `.white` to
/// `.clear`.
public struct GlurMask {
    /// A point along the mask's ramp.
    public struct Stop: Hashable {
        /// How strongly the effect is applied, from `0` to `1`.
        public var intensity: CGFloat

        /// Where the stop sits along the ramp, from `0` to `1`.
        public var location: CGFloat

        public init(intensity: CGFloat, location: CGFloat) {
            self.intensity = intensity
            self.location = location
        }
    }

    internal enum Shape: Hashable {
        /// Resolved against the layout direction when the mask is drawn.
        case directional(BlurDirection, offset: CGFloat, interpolation: CGFloat)
        case linear(startPoint: UnitPoint, endPoint: UnitPoint)
        case radial(center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat)
    }

    internal struct Ramp: Hashable {
        var shape: Shape
        var stops: [Stop]
    }

    internal enum Source {
        case ramp(Ramp)
        case content(AnyView)
        case image(CGImage)
    }

    internal var source: Source

    // MARK: - Gradients

    /// A gradient that begins at `offset` on its axis and reaches the full radius
    /// `interpolation` points in `direction`.
    ///
    /// - Parameters:
    ///   - direction: The direction in which the effect is applied.
    ///   - offset: The position in points where the effect begins, measured from the
    ///   top for vertical directions and from the left edge for horizontal directions.
    ///   - interpolation: The distance in points from the offset, moving in `direction`,
    ///   to where the effect is fully applied.
    public static func linear(direction: BlurDirection = .down,
                              offset: CGFloat = 30.0,
                              interpolation: CGFloat = 40.0) -> GlurMask {
        assert(offset >= 0.0, "Offset must be greater than or equal to 0")
        assert(interpolation >= 0.0, "Interpolation must be greater than or equal to 0")

        return GlurMask(source: .ramp(Ramp(shape: .directional(direction,
                                                               offset: offset,
                                                               interpolation: interpolation),
                                           stops: [])))
    }

    /// A gradient running between two points in the view's unit space.
    public static func linear(stops: [Stop],
                              startPoint: UnitPoint = .top,
                              endPoint: UnitPoint = .bottom) -> GlurMask {
        GlurMask(source: .ramp(Ramp(shape: .linear(startPoint: startPoint, endPoint: endPoint),
                                    stops: stops)))
    }

    /// A gradient radiating from a point, leaving the center sharp and blurring outwards.
    ///
    /// - Parameters:
    ///   - center: The point the effect radiates from, in the view's unit space.
    ///   - offset: The distance in points from the center to where the effect begins.
    ///   - interpolation: The distance in points from the offset to where the effect is fully applied.
    ///   - spread: How far the gradient reaches from its center, in points.
    public static func radial(center: UnitPoint = .center,
                              offset: CGFloat = 30.0,
                              interpolation: CGFloat = 40.0,
                              spread: CGFloat = 100.0) -> GlurMask {
        assert(offset >= 0.0, "Offset must be greater than or equal to 0")
        assert(interpolation >= 0.0, "Interpolation must be greater than or equal to 0")
        assert(spread >= 0.0, "Spread must be greater than or equal to 0")

        let endRadius = max(spread, .ulpOfOne)
        return GlurMask(source: .ramp(Ramp(shape: .radial(center: center,
                                                          startRadius: 0.0,
                                                          endRadius: endRadius),
                                           stops: ramp(offset: offset,
                                                       interpolation: interpolation,
                                                       length: endRadius))))
    }

    /// A gradient radiating from a point, with explicit stops and radii.
    ///
    /// The radii are measured in points.
    public static func radial(stops: [Stop],
                              center: UnitPoint = .center,
                              startRadius: CGFloat = 0.0,
                              endRadius: CGFloat = 100.0) -> GlurMask {
        assert(startRadius >= 0.0, "Start radius must be greater than or equal to 0")
        assert(endRadius >= 0.0, "End radius must be greater than or equal to 0")

        return GlurMask(source: .ramp(Ramp(shape: .radial(center: center,
                                                          startRadius: startRadius,
                                                          endRadius: endRadius),
                                           stops: stops)))
    }

    // MARK: - Custom

    /// A mask drawn by a SwiftUI view, most usefully a gradient.
    ///
    /// Anything SwiftUI can draw can shape the effect, which covers the gradients the
    /// built-in masks don't reach — angular, elliptical, mesh — along with shapes, text
    /// and images.
    ///
    /// ```swift
    /// .glur(radius: 8.0, mask: .view(AngularGradient(colors: [.black, .clear],
    ///                                                center: .center)))
    /// ```
    ///
    /// > Note: The built-in gradients are cached by their parameters, which a view can't
    /// be, so this one is redrawn whenever the effect updates. Prefer a built-in mask
    /// where one will do.
    public static func view<Content: View>(_ content: Content) -> GlurMask {
        GlurMask(source: .content(AnyView(content)))
    }

    /// An arbitrary bitmap, stretched to fit the view.
    ///
    /// The image's alpha drives the effect, so a fully opaque image applies the full
    /// radius everywhere.
    public static func image(_ image: CGImage) -> GlurMask {
        GlurMask(source: .image(image))
    }

    /// The two stops behind the offset/interpolation pair.
    ///
    /// When the ramp would run past the far end it is truncated rather than squeezed, so
    /// the part that is visible keeps the slope that was asked for.
    private static func ramp(offset: CGFloat,
                             interpolation: CGFloat,
                             length: CGFloat) -> [Stop] {
        let length = max(length, .ulpOfOne)
        let start = min(max(offset/length, 0.0), 1.0)
        let distance = max(interpolation/length, 0.0)
        let end = start + distance

        guard end > 1.0 else {
            // Kept apart, so a zero interpolation is a hard edge rather than undefined.
            return [Stop(intensity: 0.0, location: start),
                    Stop(intensity: 1.0, location: max(end, start + .ulpOfOne))]
        }

        let truncated = distance > 0.0 ? (1.0 - start)/distance : 1.0
        return [Stop(intensity: 0.0, location: start),
                Stop(intensity: min(truncated, 1.0), location: 1.0)]
    }
}

// MARK: - Drawing

extension GlurMask {
    /// The mask as a view. Every mask is one of these; the bitmap the shader samples is
    /// this view rendered.
    @ViewBuilder
    public func view(layoutDirection: LayoutDirection = .leftToRight) -> some View {
        switch source {
        case .content(let content):
            content
        case .image(let image):
            Image(decorative: image, scale: 1.0)
                .resizable()
        case .ramp(let ramp):
            GeometryReader { proxy in
                let resolved = ramp.resolved(with: layoutDirection, size: proxy.size)
                let stops = resolved.stops.map {
                    Gradient.Stop(color: .white.opacity($0.intensity), location: $0.location)
                }

                switch resolved.shape {
                case .radial(let center, let startRadius, let endRadius):
                    RadialGradient(stops: stops,
                                   center: center,
                                   startRadius: startRadius,
                                   endRadius: endRadius)
                case .linear(let startPoint, let endPoint):
                    LinearGradient(stops: stops, startPoint: startPoint, endPoint: endPoint)
                case .directional:
                    EmptyView()
                }
            }
        }
    }
}

// MARK: - Rendering

@available(iOS 16.0, macOS 13.0, tvOS 16.0, watchOS 9.0, visionOS 1.0, *)
extension GlurMask {
    /// Custom masks do not contain point-based geometry, so a small reusable bitmap is enough.
    private static let resolution: CGFloat = 256.0

    /// The mask as a bitmap for a target view of `size`.
    @MainActor
    public func cgImage(size: CGSize = CGSize(width: 256.0, height: 256.0),
                        layoutDirection: LayoutDirection = .leftToRight) -> CGImage? {
        if case .image(let image) = source { return image }

        if case .ramp(let ramp) = source {
            let renderSize = size.nonzero
            let resolved = ramp.resolved(with: layoutDirection, size: renderSize)
            return Self.cache.image(for: resolved, size: renderSize) {
                Self.render(self, size: renderSize, layoutDirection: layoutDirection)
            }
        }

        return Self.render(self,
                           size: CGSize(width: Self.resolution, height: Self.resolution),
                           layoutDirection: layoutDirection)
    }

    @MainActor
    internal func image(size: CGSize, layoutDirection: LayoutDirection) -> Image? {
        guard let cgImage = cgImage(size: size, layoutDirection: layoutDirection) else { return nil }
        return Image(decorative: cgImage, scale: 1.0)
    }

    @MainActor
    private static func render(_ mask: GlurMask,
                               size: CGSize,
                               layoutDirection: LayoutDirection) -> CGImage? {
        let content = mask.view(layoutDirection: layoutDirection)
            .frame(width: size.width, height: size.height)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 1.0

        guard let image = renderer.cgImage else { return nil }
        return flattened(image)
    }

    /// Redraws an image as white carrying its alpha, premultiplied, which is the shape
    /// every consumer of a mask expects: alpha and luminance holding the same value.
    private static func flattened(_ image: CGImage) -> CGImage? {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let space = CGColorSpaceCreateDeviceRGB()

        guard let white = CGColor(colorSpace: space, components: [1.0, 1.0, 1.0, 1.0]),
              let context = CGContext(data: nil,
                                      width: image.width,
                                      height: image.height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: 0,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }

        context.setFillColor(white)
        context.fill(bounds)
        context.setBlendMode(.destinationIn)
        context.draw(image, in: bounds)

        return context.makeImage()
    }

    private static let cache = Cache()

    private final class Cache {
        private struct Key: Hashable {
            var ramp: Ramp
            var width: CGFloat
            var height: CGFloat
        }

        private var storage: [Key: CGImage] = [:]
        private let lock = NSLock()

        func image(for ramp: Ramp, size: CGSize, render: () -> CGImage?) -> CGImage? {
            lock.lock()
            defer { lock.unlock() }

            let key = Key(ramp: ramp, width: size.width, height: size.height)
            if let image = storage[key] { return image }
            guard let image = render() else { return nil }

            // Should something drive a mask continuously, drop what's there rather than
            // growing forever.
            if storage.count >= 32 { storage.removeAll(keepingCapacity: true) }
            storage[key] = image

            return image
        }
    }
}

private extension CGSize {
    var nonzero: CGSize {
        CGSize(width: max(width, 1.0), height: max(height, 1.0))
    }
}

extension GlurMask.Ramp {
    /// Resolves an absolute position into the direction's gradient coordinate space.
    func resolved(with layoutDirection: LayoutDirection, size: CGSize) -> GlurMask.Ramp {
        guard case .directional(let direction, let offset, let interpolation) = shape else {
            return self
        }

        let evaluated = direction.evaluate(with: layoutDirection)
        let (startPoint, endPoint) = evaluated.unitPoints
        let length: CGFloat

        switch evaluated {
        case .down, .up:
            length = size.height
        case .right, .left:
            length = size.width
        }

        let directionalOffset: CGFloat

        switch evaluated {
        case .down, .right:
            directionalOffset = offset
        case .up, .left:
            directionalOffset = length - offset
        }

        return GlurMask.Ramp(shape: .linear(startPoint: startPoint, endPoint: endPoint),
                             stops: GlurMask.ramp(offset: directionalOffset,
                                                  interpolation: interpolation,
                                                  length: length))
    }
}
