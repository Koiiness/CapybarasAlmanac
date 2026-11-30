import AppKit
import CoreText
// usage: outline "PostScriptFontName" size tracking "text"  -> prints width on line 1, path d on line 2 (baseline y=0, y down)
let a = CommandLine.arguments
let font = CTFontCreateWithName(a[1] as CFString, CGFloat(Double(a[2])!), nil)
let tracking = CGFloat(Double(a[3])!)
let text = a[4]
let attr = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font, NSAttributedString.Key(kCTKernAttributeName as String): tracking])
let line = CTLineCreateWithAttributedString(attr)
var d = ""
func f(_ v: CGFloat) -> String { let r = (v * 10).rounded() / 10; return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r) }
var width: CGFloat = 0
for run in CTLineGetGlyphRuns(line) as! [CTRun] {
  let n = CTRunGetGlyphCount(run)
  var glyphs = [CGGlyph](repeating: 0, count: n); var pos = [CGPoint](repeating: .zero, count: n)
  CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs); CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
  let rf = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
  for i in 0..<n {
    guard let p = CTFontCreatePathForGlyph(rf, glyphs[i], nil) else { continue }
    let ox = pos[i].x, oy = pos[i].y
    p.applyWithBlock { el in
      let e = el.pointee; let pts = e.points
      func P(_ k: Int) -> String { f(pts[k].x + ox) + " " + f(-(pts[k].y + oy)) }
      switch e.type {
      case .moveToPoint: d += "M" + P(0)
      case .addLineToPoint: d += "L" + P(0)
      case .addQuadCurveToPoint: d += "Q" + P(0) + " " + P(1)
      case .addCurveToPoint: d += "C" + P(0) + " " + P(1) + " " + P(2)
      case .closeSubpath: d += "Z"
      @unknown default: break
      }
    }
  }
}
width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) - tracking
print(f(width)); print(d)
