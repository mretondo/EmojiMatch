//
//  Theme+CoreDataClass.swift
//  Match Emojis
//
//  Created by Mike Retondo on 9/30/22.
//
//

import Foundation
import CoreData
import UIKit

struct ThemeItem: Hashable {
    var name: String
    var emojis: String
    var backgroundColor: UIColor
    var faceDownColor: UIColor
    var faceUpColor: UIColor

    let identifier = UUID()
    func hash(into hasher: inout Hasher) {
        hasher.combine(identifier)
    }
    static func == (lhs: ThemeItem, rhs: ThemeItem) -> Bool {
        return lhs.identifier == rhs.identifier
    }
}

extension ThemeItem {
    static func distinctCharacters(_ input: String) -> String {
        var seen = Set<String>()
        return String(input.filter { character in
            let scalars = character.unicodeScalars
            guard scalars.contains(where: {
                !$0.properties.isDefaultIgnorableCodePoint && !$0.properties.isWhitespace &&
                !CharacterSet.controlCharacters.contains($0) && !CharacterSet.nonBaseCharacters.contains($0)
            }) else { return false }
            // Ignore presentation selectors for comparison, keeping the original emoji intact.
            let key = String(String.UnicodeScalarView(scalars.filter { !$0.properties.isVariationSelector }))
            return seen.insert(key).inserted
        })
    }

    init?(from theme: Theme) {
        guard let name = theme.name, let emojis = theme.emojis else { return nil }
        let bg = theme.backgroundColor as? UIColor ?? .white
        let fd = theme.faceDownColor as? UIColor ?? .systemBlue
        let fu = theme.faceUpColor as? UIColor ?? .lightGray
        self.init(name: name, emojis: emojis,
                  backgroundColor: bg.clamped,
                  faceDownColor:   fd.clamped,
                  faceUpColor:     fu.clamped)
    }
}

extension UIColor {
    // Archived colors in the seed database can decode with components slightly
    // outside 0–1 (e.g. extended-sRGB P3 values), triggering UIKit's
    // "far outside expected range" warning. Clamping after getRed converts to
    // the device's sRGB space and keeps all values in the valid [0, 1] range.
    var clamped: UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red:   max(0, min(1, r)),
                       green: max(0, min(1, g)),
                       blue:  max(0, min(1, b)),
                       alpha: max(0, min(1, a)))
    }
}

public class Theme: NSManagedObject {
    static let defaultThemes = [
        // name, emojis, backgroundColor, faceDownColor, faceUpColor
        ThemeItem(name: "Sports", emojis: "🏀🏈⚾️🏊‍♀️🏌️‍♂️🚴‍♀️🏸🏒🏄‍♀️🎯🎳🏇🏂⛷🏋🏻‍♂️🤸‍♂️⛹️‍♂️🎾🏓⚽️🏏🛹🏹⛸🥌", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Animals", emojis: "🐶🐠🦊🐻🐨🐒🐸🐤🐰🐽🦆🦅🦋🐞🐌🐺🦖🕷🦞🐬🐫🦒🦜🐎🐄", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Faces", emojis: "😃🤣😍🤢🤪🤓😬🙄😡😎🥶🤥😇🤠🤮🙁😤😫🥳😁😮🤐😳😅🥺", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Christmas", emojis: "🎅🏻🧣🎄❄️⛄️🎁🌨☃️🤶🏻🧤", backgroundColor: #colorLiteral(red: 0.0862745098, green: 0.3568627451, blue: 0.2, alpha: 1), faceDownColor: #colorLiteral(red: 0.7450980544, green: 0.1568627506, blue: 0.07450980693, alpha: 1), faceUpColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)),
        ThemeItem(name: "Halloween", emojis: "🎃🦇😱🙀😈👻🍭🍬🍎🧛🏻‍♂️🧟‍♂️👺⚰️", backgroundColor: #colorLiteral(red: 0, green: 0, blue: 0, alpha: 1), faceDownColor: #colorLiteral(red: 1, green: 0.5781051517, blue: 0, alpha: 1), faceUpColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)),
        ThemeItem(name: "Food", emojis: "🍏🍎🍋🍉🍇🍒🥥🥑🥦🌽🥕🥯🥨🥩🍗🌭🍔🍟🍕🌮🍦🧁🍰🎂🍭🍩☕️🍺🧀🍌🌶🍅🥒🍊", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Travel", emojis: "🚗🚌🏎🚑🚒🚜🛴🚲🛵🚔🚠🚃🚂✈️🛩🛰🚀🛸🚁🛶⛵️🛳🚦🗽🗿🏰🏯🎢🏝🌋⛺️🏠🏛🕌⛩", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Flags", emojis: "🏴‍☠️🚩🏳️‍🌈🇺🇸🇨🇦🇫🇷🇨🇳🇷🇺🇮🇳🇮🇱🇯🇵🇮🇹🎌🇲🇽🇳🇵🇳🇴🇵🇦🇨🇭🇬🇧🏁🇮🇪🇲🇾🇻🇳🇧🇩", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Objects", emojis: "⌚️📱💻⌨️🖥🖨🕹🗜📀📸🎥📽🎞📞📺🧭⏰⏳📡🔦🧯🛠🧲🧨💈💊🛎🛏🛒📭📜📆📌🔍🔐🚿🧬📋📎🧷🧮🔬", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
        ThemeItem(name: "Potpourri", emojis: "🌎🍎🦕🧵🌴🌭🚀❤️🍿⭐️🥶🍉🎓🕶🤡🐝🦄🍄🌈😎🌹☔️🍪🎲🎱🥁🛵✈️🏰⛵️💾💡✏️💰🔔🥨🇺🇸📫🍒🏆👽👍🧑‍🚒👠", backgroundColor: #colorLiteral(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0), faceDownColor: #colorLiteral(red: 0.01680417731, green: 0.1983509958, blue: 1, alpha: 1), faceUpColor: #colorLiteral(red: 0.8039215803, green: 0.8039215803, blue: 0.8039215803, alpha: 1)),
    ]
}
