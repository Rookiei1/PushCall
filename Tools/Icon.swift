import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let ctx = CGContext(data:nil, width:1024, height:1024, bitsPerComponent:8,
                    bytesPerRow:4096, space:CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
// Full-bleed opaque icon, with a circle-safe inset for small avatars.
ctx.setFillColor(red:0.78,green:1,blue:0.20,alpha:1)
ctx.fill(CGRect(x:0,y:0,width:1024,height:1024))
ctx.translateBy(x:512,y:512)
ctx.scaleBy(x:0.731,y:-0.731)
ctx.translateBy(x:-627,y:-643)
ctx.setFillColor(red:0.025,green:0.03,blue:0.033,alpha:1)
func p(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
func line(_ x:CGFloat,_ y:CGFloat) { ctx.addLine(to:p(x,y)) }
ctx.fillEllipse(in:CGRect(x:990,y:401,width:177,height:177))
ctx.move(to:p(85,885))
line(166,801)
line(865,509)
ctx.addCurve(to:p(1004,600),control1:p(940,477),control2:p(1004,536))
ctx.addQuadCurve(to:p(973,654),control:p(1005,633))
line(884,713)
line(918,837)
line(1004,850)
ctx.addQuadCurve(to:p(1036,885),control:p(1018,852))
line(880,885)
line(793,718)
ctx.addQuadCurve(to:p(799,685),control:p(786,700))
line(871,607)
line(782,665)
ctx.addQuadCurve(to:p(771,729),control:p(750,691))
line(208,840)
line(192,856)
line(223,885)
ctx.closePath()
ctx.move(to:p(565,690))
line(720,604)
line(667,659)
line(751,659)
line(596,746)
line(649,690)
ctx.closePath()
ctx.fillPath(using:.evenOdd)
let url = URL(fileURLWithPath:"App/Assets.xcassets/AppIcon.appiconset/Icon.png")
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString,1,nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))

let mark = URL(fileURLWithPath:"App/Assets.xcassets/PushMark.imageset")
try FileManager.default.createDirectory(at:mark,withIntermediateDirectories:true)
try Data(contentsOf:url).write(to:mark.appendingPathComponent("mark.png"))
try """
{"images":[{"idiom":"universal","filename":"mark.png","scale":"1x"}],"info":{"author":"xcode","version":1}}
""".write(to:mark.appendingPathComponent("Contents.json"),atomically:true,encoding:.utf8)
