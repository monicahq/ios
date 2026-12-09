// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A picture picked for the profile, ready to send or the reason it cannot be.
enum PreparedPhoto: Equatable, Sendable {
    /// A JPEG the instance takes.
    case ready(Data)
    /// Still over 5 MB once made smaller.
    case tooLarge
    /// Not a picture the phone can read.
    case unreadable
}

/// The largest picture the instance takes for a profile photo: `max:5120` kilobytes.
let maximumPhotoSize = 5 * 1024 * 1024

/// The longest side the picture is made to: well above the 192 pixels the instance keeps.
let preparedPhotoSide = 2048

/// Makes a picked picture something the instance takes: a JPEG, at most 2048 pixels on its longest
/// side, under 5 MB. The library mostly gives HEIC, which the instance refuses. Not isolated to the
/// main actor: decoding a large picture takes a moment. See `specs/017-settings-menu-profile/research.md`, R6.
func preparedPhoto(_ data: Data) async -> PreparedPhoto {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else {
        return .unreadable
    }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: preparedPhotoSide,
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return .unreadable }
    let output = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
        return .unreadable
    }
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { return .unreadable }
    let jpeg = output as Data
    return jpeg.count <= maximumPhotoSize ? .ready(jpeg) : .tooLarge
}
