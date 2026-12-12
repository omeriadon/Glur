//
//  Glur.swift
//
//
//  Created by João Gabriel Pozzobon dos Santos on 09/02/24.
//

import SwiftUI

extension View {
    /// A modifier that applies a gradient blur effect to the view.
    ///
    /// - Parameters:
    ///   - radius: The total radius of the blur effect when fully applied.
    ///   - offset: The position in points where the effect begins, measured from the top
    ///   for vertical directions and from the left edge for horizontal directions.
    ///   - interpolation: The distance in points from the offset, moving in `direction`,
    ///   to where the effect is fully applied.
    ///   - direction: The direction in which the effect is applied.
    ///   - noise: The amount of noise that should be applied to the view.
    ///   - drawingGroup: Whether or not to pre-render the modified view with `drawingGroup()`.
    public func glur(radius: CGFloat = 8.0,
                     offset: CGFloat = 30.0,
                     interpolation: CGFloat = 40.0,
                     direction: BlurDirection = .down,
                     noise: CGFloat = 0.1,
                     drawingGroup: Bool = true) -> some View {

        return glur(radius: radius,
                    mask: .linear(direction: direction,
                                  offset: offset,
                                  interpolation: interpolation),
                    noise: noise,
                    drawingGroup: drawingGroup)
    }

    /// A modifier that applies a blur effect to the view, shaped by a mask.
    ///
    /// - Parameters:
    ///   - radius: The total radius of the blur effect where the mask is fully applied.
    ///   - mask: Where the effect is applied across the view, and how strongly.
    ///   - noise: The amount of noise that should be applied to the view.
    ///   - drawingGroup: Whether or not to pre-render the modified view with `drawingGroup()`.
    public func glur(radius: CGFloat = 8.0,
                     mask: GlurMask,
                     noise: CGFloat = 0.1,
                     drawingGroup: Bool = true) -> some View {

        assert(noise >= 0.0, "Noise must be greater than or equal to 0")

        if #available(iOS 17.0, macOS 14.0, tvOS 17.0, visionOS 1.0, *) {
            return modifier(GlurModifier(radius: radius,
                                         mask: mask,
                                         noise: noise,
                                         drawingGroup: drawingGroup))
        } else {
            return modifier(CompatibilityModifier(radius: radius,
                                                  mask: mask,
                                                  drawingGroup: drawingGroup))
        }
    }
}
