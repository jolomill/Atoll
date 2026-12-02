/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import Foundation

/// Rewrites gray foreground colors in a terminal's output to one chosen
/// "secondary text" color.
///
/// Programs like Claude Code draw hints, descriptions and inactive items in
/// fixed 256-color grays (e.g. `ESC[38;5;246m`), which can be hard to read
/// against a dark background. This swaps those grays -- and ANSI bright
/// black -- for a 24-bit color in the SGR sequences, leaving every other
/// color and all other escape sequences untouched.
///
/// Output arrives in arbitrary chunks, so an escape sequence cut off at the
/// end of one chunk is held back and finished with the next.
struct TerminalGrayRemapper {
    /// Replacement color; `nil` passes the output through unchanged.
    var replacement: (red: UInt8, green: UInt8, blue: UInt8)?

    private var pending: [UInt8] = []

    /// Longest incomplete sequence held back before giving up and passing it on.
    private static let maxPending = 128

    init(replacement: (red: UInt8, green: UInt8, blue: UInt8)? = nil) {
        self.replacement = replacement
    }

    /// 256-color indices treated as gray text: the gray ramp up to #bcbcbc,
    /// the grays in the color cube, and bright black. Near-black and
    /// near-white entries are left alone (they are backgrounds or already
    /// readable).
    static func isGrayText(_ index: Int) -> Bool {
        switch index {
        case 8, 59, 102, 145: return true
        case 236...250: return true
        default: return false
        }
    }

    mutating func process(_ input: ArraySlice<UInt8>) -> [UInt8] {
        guard let color = replacement else {
            if pending.isEmpty { return Array(input) }
            defer { pending.removeAll() }
            return pending + input
        }

        let data = pending + input
        pending.removeAll(keepingCapacity: true)
        var output: [UInt8] = []
        output.reserveCapacity(data.count + 16)

        var i = 0
        let n = data.count
        while i < n {
            let byte = data[i]
            guard byte == 0x1B else {
                output.append(byte)
                i += 1
                continue
            }
            // ESC at the very end: wait for the next chunk.
            guard i + 1 < n else {
                pending = Array(data[i..<n])
                break
            }
            guard data[i + 1] == 0x5B else { // not CSI
                output.append(byte)
                i += 1
                continue
            }
            // CSI: parameter bytes 0x30-0x3F, intermediates 0x20-0x2F, final 0x40-0x7E.
            var j = i + 2
            while j < n, (0x20...0x3F).contains(data[j]) { j += 1 }
            guard j < n else {
                if n - i <= Self.maxPending {
                    pending = Array(data[i..<n])
                } else {
                    output.append(contentsOf: data[i..<n])
                }
                break
            }
            let final = data[j]
            let params = data[(i + 2)..<j]
            if final == 0x6D, // 'm'
               params.allSatisfy({ (0x30...0x39).contains($0) || $0 == 0x3B || $0 == 0x3A }),
               let rewritten = Self.rewriteSGR(String(decoding: params, as: UTF8.self), color: color) {
                output.append(contentsOf: [0x1B, 0x5B])
                output.append(contentsOf: Array(rewritten.utf8))
                output.append(0x6D)
            } else {
                output.append(contentsOf: data[i...j])
            }
            i = j + 1
        }
        return output
    }

    /// The SGR parameter string with gray foregrounds replaced, or `nil` when
    /// nothing in it changes.
    static func rewriteSGR(_ params: String, color: (red: UInt8, green: UInt8, blue: UInt8)) -> String? {
        let truecolor = "38;2;\(color.red);\(color.green);\(color.blue)"
        let tokens = params.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
        var result: [String] = []
        var changed = false
        var k = 0
        while k < tokens.count {
            let token = tokens[k]
            switch token {
            case "38", "48", "58":
                // Extended color: 5;n (256-color) or 2;r;g;b (truecolor). Only
                // a 256-color gray foreground is replaced.
                if k + 2 < tokens.count, tokens[k + 1] == "5" {
                    if token == "38", let index = Int(tokens[k + 2]), isGrayText(index) {
                        result.append(truecolor)
                        changed = true
                    } else {
                        result.append(contentsOf: tokens[k...(k + 2)])
                    }
                    k += 3
                } else if k + 4 < tokens.count, tokens[k + 1] == "2" {
                    result.append(contentsOf: tokens[k...(k + 4)])
                    k += 5
                } else {
                    result.append(token)
                    k += 1
                }
            case "90": // bright black foreground
                result.append(truecolor)
                changed = true
                k += 1
            default:
                // Colon form of a 256-color foreground, e.g. 38:5:246.
                if token.hasPrefix("38:5:"), let index = Int(token.dropFirst(5)), isGrayText(index) {
                    result.append(truecolor)
                    changed = true
                } else {
                    result.append(token)
                }
                k += 1
            }
        }
        return changed ? result.joined(separator: ";") : nil
    }
}
