import Foundation
import Vision
import AppKit
// Usage: ocr <png>...  -> JSON lines {"file":..., "w":..,"h":.., "boxes":[[x,y,w,h],...]} for "@gmail.com" (pixel coords, top-left origin)
for path in CommandLine.arguments.dropFirst() {
    guard let img = NSImage(contentsOfFile: path),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
    let W = Double(cg.width), H = Double(cg.height)
    var boxes: [[Int]] = []
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    req.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([req])
    for obs in req.results ?? [] {
        guard let cand = obs.topCandidates(1).first else { continue }
        let s = cand.string
        let lower = s.lowercased()
        // tokens = maximal non-space runs; target any token that looks like an email at a "?mail.c?" domain
        var i = lower.startIndex
        while i < lower.endIndex {
            while i < lower.endIndex && lower[i] == " " { i = lower.index(after: i) }
            let ts = i
            while i < lower.endIndex && lower[i] != " " { i = lower.index(after: i) }
            let te = i
            if ts >= te { continue }
            let tok = lower[ts..<te]
            guard let m = tok.range(of: "mail.c") else { continue }
            // blur from '@' if present, else from the char before "mail" (the misread 'g'), to token end
            let lo: String.Index
            if let at = tok.firstIndex(of: "@") { lo = at }
            else { lo = m.lowerBound > ts ? lower.index(before: m.lowerBound) : m.lowerBound }
            let tokLen = Double(lower.distance(from: ts, to: te))
            if let tb = try? cand.boundingBox(for: ts..<te)?.boundingBox, tokLen > 0 {
                let cw = tb.width / tokLen
                let x0 = tb.minX + cw * (Double(lower.distance(from: ts, to: lo)) + 0.35)
                let x1 = tb.maxX
                boxes.append([Int(x0 * W), Int((1 - tb.maxY) * H), Int(ceil((x1 - x0) * W)), Int(ceil(tb.height * H))])
            }
        }
    }
    let obj: [String: Any] = ["file": path, "w": Int(W), "h": Int(H), "boxes": boxes]
    let data = try! JSONSerialization.data(withJSONObject: obj)
    print(String(data: data, encoding: .utf8)!)
}
