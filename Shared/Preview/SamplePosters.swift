import UIKit

/// Draws believable sample posters for previews and screenshots. All text is taken from the
/// event it belongs to, so a poster always agrees with its card.
enum SamplePosters {
    static let size = CGSize(width: 600, height: 840)

    struct Details {
        var date: Date
        var venue: String
        var town: String
        var price: String
    }

    // MARK: Styles

    /// A folk gig: dusk navy, a striped setting sun, stacked condensed type.
    static func folkNight(_ d: Details) -> Data {
        render { ctx, rect in
            fillGradient(ctx, rect, top: rgb(0x161C36), bottom: rgb(0x3B2542))
            // Setting sun with horizontal cuts.
            let sun = CGRect(x: 110, y: 330, width: 380, height: 380)
            ctx.saveGState()
            ctx.addEllipse(in: sun)
            ctx.clip()
            fillGradient(ctx, sun, top: rgb(0xF2A65A), bottom: rgb(0xD9462E))
            ctx.setFillColor(rgb(0x2A2140).cgColor)
            for i in 0..<7 {
                let y = sun.minY + 210 + CGFloat(i) * 26
                ctx.fill(CGRect(x: sun.minX, y: y, width: sun.width, height: 6 + CGFloat(i) * 2))
            }
            ctx.restoreGState()
            // Sea line.
            ctx.setFillColor(rgb(0x11162A).cgColor)
            ctx.fill(CGRect(x: 0, y: 620, width: rect.width, height: rect.height - 620))
            for i in 0..<5 {
                ctx.setFillColor(rgb(0xF2A65A, 0.5 - CGFloat(i) * 0.08).cgColor)
                ctx.fill(CGRect(x: 170 + CGFloat(i * 18), y: 640 + CGFloat(i * 18), width: 260 - CGFloat(i * 36), height: 4))
            }

            text("HARBOUR", font: condensed(118, .black), color: rgb(0xFBF3E4), in: CGRect(x: 40, y: 46, width: 520, height: 130), kern: 2)
            text("LIGHTS", font: condensed(118, .black), color: rgb(0xFBF3E4), in: CGRect(x: 40, y: 150, width: 520, height: 130), kern: 2)
            text("FOLK  NIGHT", font: expanded(30, .heavy), color: rgb(0xF2A65A), in: CGRect(x: 40, y: 278, width: 520, height: 40), kern: 6)

            let day = format(d.date, "EEEE d MMMM").uppercased()
            let doors = "DOORS \(format(d.date, "HH:mm"))"
            text(day, font: expanded(24, .bold), color: rgb(0xFBF3E4), in: CGRect(x: 40, y: 700, width: 520, height: 32), kern: 2)
            text("\(doors)   \(d.venue.uppercased()), \(d.town.uppercased())", font: expanded(16, .semibold), color: rgb(0xFBF3E4, 0.8), in: CGRect(x: 40, y: 740, width: 520, height: 24), kern: 1.5)
            text(d.price.uppercased(), font: expanded(16, .semibold), color: rgb(0xF2A65A), in: CGRect(x: 40, y: 772, width: 520, height: 24), kern: 1.5)
            frame(ctx, rect, color: rgb(0xFBF3E4, 0.35))
        }
    }

    /// A night market: warm cream, a low saffron sun, festoon lights and a serif headline.
    static func nightMarket(_ d: Details) -> Data {
        render { ctx, rect in
            ctx.setFillColor(rgb(0xF4E8D2).cgColor)
            ctx.fill(rect)
            ctx.setFillColor(rgb(0xE9A13B).cgColor)
            ctx.fillEllipse(in: CGRect(x: 330, y: 380, width: 420, height: 420))
            // Festoon lights.
            ctx.setStrokeColor(rgb(0x23443A).cgColor)
            ctx.setLineWidth(2)
            let path = UIBezierPath()
            path.move(to: CGPoint(x: -10, y: 60))
            path.addQuadCurve(to: CGPoint(x: 300, y: 70), controlPoint: CGPoint(x: 145, y: 150))
            path.addQuadCurve(to: CGPoint(x: 610, y: 60), controlPoint: CGPoint(x: 455, y: 150))
            ctx.addPath(path.cgPath)
            ctx.strokePath()
            for i in 0..<13 {
                let t = CGFloat(i) / 12
                let x = -10 + t * 620
                let local = t < 0.5 ? t * 2 : (t - 0.5) * 2
                let y = 62 + 4 * local * (1 - local) * 42
                ctx.setFillColor((i % 2 == 0 ? rgb(0xD9462E) : rgb(0xE9A13B)).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - 9, y: y + 4, width: 18, height: 22))
            }

            text("RIVERSIDE", font: expanded(26, .heavy), color: rgb(0xD9462E), in: CGRect(x: 44, y: 190, width: 520, height: 34), kern: 8)
            text("Night", font: serif(150, .bold), color: rgb(0x23443A), in: CGRect(x: 36, y: 214, width: 540, height: 170), kern: -3)
            text("Market", font: serif(150, .bold), color: rgb(0x23443A), in: CGRect(x: 36, y: 360, width: 540, height: 170), kern: -3)
            text("Street food, makers\nand live music", font: serif(30, .regular).italic, color: rgb(0x23443A), in: CGRect(x: 44, y: 540, width: 300, height: 90))

            ctx.setFillColor(rgb(0x23443A).cgColor)
            ctx.fill(CGRect(x: 0, y: 690, width: rect.width, height: 150))
            let when = "\(format(d.date, "EEEE d MMMM").uppercased())  \(format(d.date, "HH:mm")) TILL LATE"
            text(when, font: expanded(19, .heavy), color: rgb(0xF4E8D2), in: CGRect(x: 44, y: 722, width: 520, height: 28), kern: 1.5)
            text("\(d.venue.uppercased()), \(d.town.uppercased())", font: expanded(16, .semibold), color: rgb(0xF4E8D2, 0.8), in: CGRect(x: 44, y: 758, width: 520, height: 24), kern: 1.5)
            text(d.price.uppercased(), font: expanded(16, .heavy), color: rgb(0xE9A13B), in: CGRect(x: 44, y: 790, width: 520, height: 24), kern: 1.5)
        }
    }

    /// A pottery class: blush paper, a terracotta arch and a calm Swiss style grid.
    static func potteryClass(_ d: Details) -> Data {
        render { ctx, rect in
            ctx.setFillColor(rgb(0xF1D3C4).cgColor)
            ctx.fill(rect)
            // Arch.
            let arch = UIBezierPath(roundedRect: CGRect(x: 300, y: 300, width: 260, height: 560), byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: 130, height: 130))
            ctx.setFillColor(rgb(0xB9532F).cgColor)
            ctx.addPath(arch.cgPath)
            ctx.fillPath()
            // A simple pot silhouette inside the arch.
            let pot = UIBezierPath()
            pot.move(to: CGPoint(x: 395, y: 560))
            pot.addCurve(to: CGPoint(x: 380, y: 700), controlPoint1: CGPoint(x: 340, y: 600), controlPoint2: CGPoint(x: 330, y: 680))
            pot.addLine(to: CGPoint(x: 480, y: 700))
            pot.addCurve(to: CGPoint(x: 465, y: 560), controlPoint1: CGPoint(x: 530, y: 680), controlPoint2: CGPoint(x: 520, y: 600))
            pot.close()
            ctx.setFillColor(rgb(0xF1D3C4).cgColor)
            ctx.addPath(pot.cgPath)
            ctx.fillPath()
            ctx.fill(CGRect(x: 385, y: 548, width: 90, height: 14))

            ctx.setFillColor(rgb(0x1E1A16).cgColor)
            ctx.fill(CGRect(x: 40, y: 40, width: 520, height: 3))
            text("THE KILN ROOM PRESENTS", font: expanded(15, .bold), color: rgb(0x1E1A16), in: CGRect(x: 40, y: 56, width: 520, height: 22), kern: 2)
            text("Pottery\nTaster\nEvening", font: UIFont.systemFont(ofSize: 92, weight: .semibold), color: rgb(0x1E1A16), in: CGRect(x: 36, y: 100, width: 520, height: 330), kern: -3, lineHeight: 0.92)

            let rows = [
                ("WHEN", "\(format(d.date, "EEE d MMM")), \(format(d.date, "HH:mm"))"),
                ("WHERE", "\(d.venue), \(d.town)"),
                ("PRICE", d.price)
            ]
            for (index, row) in rows.enumerated() {
                let y = 470 + CGFloat(index) * 92
                ctx.setFillColor(rgb(0x1E1A16).cgColor)
                ctx.fill(CGRect(x: 40, y: y, width: 230, height: 1.5))
                text(row.0, font: expanded(13, .bold), color: rgb(0x1E1A16, 0.6), in: CGRect(x: 40, y: y + 10, width: 230, height: 20), kern: 2)
                text(row.1, font: UIFont.systemFont(ofSize: 21, weight: .medium), color: rgb(0x1E1A16), in: CGRect(x: 40, y: y + 32, width: 240, height: 56))
            }
            text("No experience needed", font: serif(22, .regular).italic, color: rgb(0x1E1A16), in: CGRect(x: 40, y: 770, width: 260, height: 30))
        }
    }

    /// A late jazz night: near black, gold expanded type and concentric rings.
    static func jazzNight(_ d: Details) -> Data {
        render { ctx, rect in
            ctx.setFillColor(rgb(0x111214).cgColor)
            ctx.fill(rect)
            let centre = CGPoint(x: 300, y: 330)
            for i in 0..<14 {
                let r = 40 + CGFloat(i) * 22
                ctx.setStrokeColor((i % 3 == 0 ? rgb(0xD8B04A, 0.9) : rgb(0x3FA7A0, 0.35)).cgColor)
                ctx.setLineWidth(i % 3 == 0 ? 3 : 1.5)
                ctx.strokeEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2))
            }
            ctx.setFillColor(rgb(0xD8B04A).cgColor)
            ctx.fillEllipse(in: CGRect(x: centre.x - 26, y: centre.y - 26, width: 52, height: 52))
            ctx.setFillColor(rgb(0x111214).cgColor)
            ctx.fillEllipse(in: CGRect(x: centre.x - 6, y: centre.y - 6, width: 12, height: 12))

            text("LATE NIGHT", font: expanded(54, .black), color: rgb(0xD8B04A), in: CGRect(x: 30, y: 600, width: 540, height: 66), alignment: .center, kern: 4)
            text("JAZZ", font: expanded(96, .black), color: rgb(0xF4EEE4), in: CGRect(x: 30, y: 650, width: 540, height: 110), alignment: .center, kern: 18)
            let when = "\(format(d.date, "EEE d MMM").uppercased())   \(format(d.date, "HH:mm")) TILL 01:00"
            text(when, font: expanded(16, .bold), color: rgb(0xF4EEE4, 0.85), in: CGRect(x: 30, y: 770, width: 540, height: 22), alignment: .center, kern: 2)
            text("\(d.venue.uppercased()), \(d.town.uppercased())   \(d.price.uppercased())", font: expanded(14, .semibold), color: rgb(0x3FA7A0), in: CGRect(x: 30, y: 798, width: 540, height: 22), alignment: .center, kern: 2)
        }
    }

    // MARK: Drawing helpers

    private static func render(_ draw: (CGContext, CGRect) -> Void) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            draw(context.cgContext, CGRect(origin: .zero, size: size))
        }
        return image.jpegData(compressionQuality: 0.85) ?? Data()
    }

    private static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private static func fillGradient(_ ctx: CGContext, _ rect: CGRect, top: UIColor, bottom: UIColor) {
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(gradient, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
    }

    private static func frame(_ ctx: CGContext, _ rect: CGRect, color: UIColor) {
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(2)
        ctx.stroke(rect.insetBy(dx: 18, dy: 18))
    }

    private static func condensed(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight, width: .compressed)
    }

    private static func expanded(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight, width: .expanded)
    }

    private static func serif(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? base
    }

    private static func text(
        _ string: String,
        font: UIFont,
        color: UIColor,
        in rect: CGRect,
        alignment: NSTextAlignment = .left,
        kern: CGFloat = 0,
        lineHeight: CGFloat = 1
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineHeightMultiple = lineHeight
        paragraph.lineBreakMode = .byWordWrapping
        NSAttributedString(string: string, attributes: [
            .font: font,
            .foregroundColor: color,
            .kern: kern,
            .paragraphStyle: paragraph
        ]).draw(in: rect)
    }

    private static func format(_ date: Date, _ template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = template
        return formatter.string(from: date)
    }
}

private extension UIFont {
    var italic: UIFont {
        fontDescriptor.withSymbolicTraits(.traitItalic).map { UIFont(descriptor: $0, size: pointSize) } ?? self
    }
}
