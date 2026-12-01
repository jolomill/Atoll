/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * Originally from boring.notch project
 * Modified and adapted for Atoll (DynamicIsland)
 * See NOTICE for details.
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

import SwiftUI

struct TabButton: View {
    let label: String
    let icon: String
    let selected: Bool
    let onClick: () -> Void
    
    var body: some View {
        Button(action: onClick) {
            TabIcon(icon)
                .contentShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// A tab icon: an SF Symbol name, or `asset:<name>` for a template image in
/// the asset catalog (e.g. the Claude mascot), sized to sit with the symbols
/// and tinted by the surrounding foreground style.
struct TabIcon: View {
    let icon: String
    var height: CGFloat = 12

    init(_ icon: String, height: CGFloat = 12) {
        self.icon = icon
        self.height = height
    }

    var body: some View {
        if icon.hasPrefix("asset:") {
            Image(String(icon.dropFirst("asset:".count)))
                .renderingMode(.template)
                .resizable()
                .interpolation(.none)
                .aspectRatio(contentMode: .fit)
                .frame(height: height)
        } else {
            Image(systemName: icon)
        }
    }
}

#Preview {
    TabButton(label: "Home", icon: "tray.fill", selected: true) {
        print("Tapped")
    }
}
