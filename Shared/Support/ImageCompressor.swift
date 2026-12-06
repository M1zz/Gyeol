import SwiftUI
import ImageIO

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

enum ImageCompressor {
    /// Downscales so the longest side is at most `maxDimension`, then re-encodes as JPEG.
    static func jpeg(from data: Data, maxDimension: CGFloat = 1200, quality: CGFloat = 0.8) -> Data? {
        guard let image = PlatformImage(data: data) else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, maxDimension / longest)
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return encode(image, to: scale < 1 ? target : image.size, quality: quality)
    }

    #if canImport(UIKit)
    private static func encode(_ image: UIImage, to target: CGSize, quality: CGFloat) -> Data? {
        let resized = target == image.size ? image : (image.preparingThumbnail(of: target) ?? image)
        return resized.jpegData(compressionQuality: quality)
    }
    #else
    private static func encode(_ image: NSImage, to target: CGSize, quality: CGFloat) -> Data? {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(target.width.rounded()),
            pixelsHigh: Int(target.height.rounded()),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )
        guard let rep else { return nil }
        rep.size = target

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.current = ctx
        ctx.cgContext.interpolationQuality = .high
        ctx.cgContext.draw(cgImage, in: CGRect(origin: .zero, size: target))

        return rep.representation(using: .jpeg, properties: [.compressionFactor: quality])
    }
    #endif
}

/// 카드 사진을 풀어 둔 것. 풀기(JPEG 해독)는 메인 스레드 밖에서 한 번만 한다.
///
/// 예전에는 카드가 그려질 때마다 `UIImage(data:)` 를 새로 만들어 화면에서 풀었다.
/// 카드를 펼치거나 글을 한 글자 칠 때마다 보이는 사진을 전부 다시 풀어 메인이 멈췄다(1.0.3 멈춤).
/// 열쇠는 사진 데이터 자체라 사진을 바꾸면(이 기기든 iCloud 로 온 것이든) 저절로 새로 푼다.
enum CardPhotoCache {
    private static let cache: NSCache<NSData, PlatformImage> = {
        let cache = NSCache<NSData, PlatformImage>()
        cache.countLimit = 60
        return cache
    }()

    /// 이미 풀어 둔 사진만. 화면은 이것만 부른다.
    static func cached(_ data: Data) -> PlatformImage? {
        cache.object(forKey: data as NSData)
    }

    static func load(_ data: Data) async -> PlatformImage? {
        if let hit = cached(data) { return hit }
        let image = await Task.detached(priority: .userInitiated) { decode(data) }.value
        if let image { cache.setObject(image, forKey: data as NSData) }
        return image
    }

    /// 사진의 방향(EXIF)은 픽셀에 입힌다. 저장할 때 이미 1200px 로 줄였으니 크기는 그대로 둔다.
    private static func decode(_ data: Data) -> PlatformImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: 2400,
              ] as CFDictionary) else { return nil }
        #if canImport(UIKit)
        return UIImage(cgImage: cgImage)
        #else
        return NSImage(cgImage: cgImage, size: .zero)
        #endif
    }
}
