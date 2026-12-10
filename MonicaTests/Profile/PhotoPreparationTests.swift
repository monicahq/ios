// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import ImageIO
@testable import Monica
import Testing
import UIKit

struct PhotoPreparationTests {
    @Test func `a picture becomes a JPEG the instance takes`() async throws {
        let png = try #require(picture(width: 300, height: 200).pngData())

        let prepared = await preparedPhoto(png)

        let jpeg = try #require(readyData(prepared))
        #expect(jpeg.count <= maximumPhotoSize)
        let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
    }

    @Test func `a large picture is made smaller`() async throws {
        let png = try #require(picture(width: 3000, height: 1500).pngData())

        let prepared = await preparedPhoto(png)

        let jpeg = try #require(readyData(prepared))
        let image = try #require(UIImage(data: jpeg)?.cgImage)
        #expect(max(image.width, image.height) == preparedPhotoSide)
    }

    @Test func `bytes that are not a picture cannot be read`() async {
        #expect(await preparedPhoto(Data("not a picture".utf8)) == .unreadable)
        #expect(await preparedPhoto(Data()) == .unreadable)
    }

    private func readyData(_ prepared: PreparedPhoto) -> Data? {
        if case let .ready(data) = prepared {
            return data
        }
        return nil
    }
}

/// A plain picture drawn in memory, at one point per pixel.
func picture(width: Int, height: Int) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
        UIColor.systemTeal.setFill()
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
}
