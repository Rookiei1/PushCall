import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let ctx = CGContext(data:nil, width:1024, height:1024, bitsPerComponent:8,
                    bytesPerRow:4096, space:CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(red:0.047,green:0.055,blue:0.063,alpha:1)
ctx.fill(CGRect(x:0,y:0,width:1024,height:1024))
ctx.setLineWidth(110)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.setStrokeColor(red:0.78,green:1,blue:0.20,alpha:1)
ctx.move(to:CGPoint(x:238,y:525))
ctx.addLine(to:CGPoint(x:512,y:786))
ctx.addLine(to:CGPoint(x:786,y:525))
ctx.strokePath()
ctx.setStrokeColor(red:1,green:1,blue:1,alpha:1)
ctx.move(to:CGPoint(x:238,y:241))
ctx.addLine(to:CGPoint(x:512,y:502))
ctx.addLine(to:CGPoint(x:786,y:241))
ctx.strokePath()
let url = URL(fileURLWithPath:"App/Assets.xcassets/AppIcon.appiconset/Icon.png")
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString,1,nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))
