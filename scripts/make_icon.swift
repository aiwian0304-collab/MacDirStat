import AppKit

let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF)/255, green: CGFloat((hex >> 8) & 0xFF)/255, blue: CGFloat(hex & 0xFF)/255, alpha: a)
}
func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x, y: y, width: w, height: h)
}
// 背景（macOS 图标留边）
let bgRect = rr(88, 88, 848, 848)
let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 186, cornerHeight: 186, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: NSColor(white: 0, alpha: 0.35).cgColor)
ctx.addPath(bgPath)
ctx.setFillColor(rgb(0x161A22).cgColor)
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(bgPath)
ctx.clip()
// 渐变
let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(0x27324A).cgColor, rgb(0x0E1117).cgColor] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 512, y: 936), end: CGPoint(x: 512, y: 88), options: [])

func block(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ hex: UInt32, _ radius: CGFloat = 16) {
    let p = CGPath(roundedRect: rr(x, y, w, h), cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(p)
    ctx.setFillColor(rgb(hex).cgColor)
    ctx.fillPath()
}

// 树图（y 从上往下计算）
func top(_ t: CGFloat, _ h: CGFloat) -> CGFloat { 936 - t - h }
let gap: CGFloat = 10
// 左侧大块
block(156, top(0, 520), 400, 520, 0xE05A47)       // 视频
block(156, top(530, 242), 240, 242, 0x4CAF7A)     // 图片
block(406, top(530, 242), 150, 242, 0xE8C547)     // 应用
// 右侧
block(566, top(0, 330), 198, 330, 0x9B6BD6)       // 压缩包
block(774, top(0, 330), 140, 330, 0x7F8CFF)       // 磁盘镜像
block(566, top(340, 214), 348, 214, 0x2FB8B0)     // 代码
block(566, top(564, 208), 170, 208, 0xF2994A)     // 音频
block(746, top(564, 100), 168, 100, 0xD98CB3)     // 字体
block(746, top(674, 98), 168, 98, 0x4A90D9)       // 文档
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
let png = rep.representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: "/tmp/icon_1024.png"))
print("icon written")
