// SPDX-License-Identifier: GPL-3.0-or-later
// Draws Glim's icon: her two 8-bit eyes, glowing sea glass, under a notch on a dark tile. No gradient tricks
// beyond a small tone shift in the tile and the eyes' own light.
//
//   swift scripts/make-icon.swift <out-folder>
// writes icon-<size>.png for every size macOS and the website need.

import AppKit
import CoreGraphics

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-out", isDirectory: true)
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

/// The pill eye from the app, row by row: o lit, w shine.
let eye = [".oo.", "owoo", "oooo", "oooo", "oooo", "oooo", ".oo."]

func draw(_ size: Int, tile: Bool) -> CGImage {
    let s = CGFloat(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    // macOS icon grid: the tile is 824/1024 of the canvas with a 185/1024 corner.
    let inset = tile ? s * 100 / 1024 : 0
    let rect = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let radius = rect.width * 0.225
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    if tile {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.01), blur: s * 0.025, color: rgb(0x000000, 0.35))
        ctx.addPath(path); ctx.setFillColor(rgb(0x0B0F12)); ctx.fillPath()
        ctx.restoreGState()
    }
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let shade = CGGradient(colorsSpace: cs, colors: [rgb(0x172027), rgb(0x0B0F12)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(shade, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    // The notch at the top.
    let notchW = rect.width * 0.42, notchH = rect.height * 0.12
    let notch = CGPath(roundedRect: CGRect(x: rect.midX - notchW / 2, y: rect.maxY - notchH, width: notchW, height: notchH * 2),
                       cornerWidth: notchH * 0.9, cornerHeight: notchH * 0.9, transform: nil)
    ctx.addPath(notch); ctx.setFillColor(rgb(0x000000)); ctx.fillPath()
    // Her eyes, pixel by pixel, with their glow.
    let cell = (rect.width * 0.052).rounded()
    let gap = 4 * cell
    let w = 4 * cell * 2 + gap, h = 7 * cell
    let x0 = (rect.midX - w / 2).rounded(), y0 = (rect.midY - h / 2 - rect.height * 0.03).rounded()
    for pass in 0..<2 {
        if pass == 0 {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: cell * 3.2, color: rgb(0x5ED3B1, 0.85))
        }
        for e in 0..<2 {
            let ex = x0 + CGFloat(e) * (4 * cell + gap)
            for (row, line) in eye.enumerated() {
                for (col, ch) in line.enumerated() where ch != "." {
                    let r = CGRect(x: ex + CGFloat(col) * cell, y: y0 + CGFloat(6 - row) * cell, width: cell, height: cell)
                    ctx.setFillColor(ch == "w" && pass == 1 ? rgb(0xF4FFFB) : rgb(0x5ED3B1))
                    ctx.fill(r)
                }
            }
        }
        if pass == 0 { ctx.restoreGState() }
    }
    ctx.restoreGState()
    return ctx.makeImage()!
}

func save(_ image: CGImage, _ name: String) {
    let rep = NSBitmapImageRep(cgImage: image)
    try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name))
}

// The .iconset for iconutil, then the website's.
let iconset = out.appendingPathComponent("Glim.iconset", isDirectory: true)
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let rep = NSBitmapImageRep(cgImage: draw(px, tile: true))
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}
save(draw(1024, tile: true), "glim-1024.png")
save(draw(512, tile: false), "glim-square-512.png")
save(draw(180, tile: false), "apple-touch-icon.png")
save(draw(64, tile: false), "icon-64.png")
print("ok")
