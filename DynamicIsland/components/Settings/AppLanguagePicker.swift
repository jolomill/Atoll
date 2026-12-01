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

import AppKit
import SwiftUI

/// Lets the user run Atoll in a language other than the system one.
///
/// macOS picks an app's language from the `AppleLanguages` preference, read
/// once at launch. Writing it to Atoll's own defaults domain overrides the
/// system list for Atoll only (the same thing System Settings › Language &
/// Region › Applications does), and removing it falls back to the system.
/// The change applies after a relaunch, which the picker offers.
enum AppLanguage {
    static let systemTag = "system"
    private static let defaultsKey = "AppleLanguages"

    /// Languages the app bundle has translations for, in a stable order.
    static var available: [String] {
        Bundle.main.localizations
            .filter { $0 != "Base" }
            .sorted { displayName(for: $0).localizedCaseInsensitiveCompare(displayName(for: $1)) == .orderedAscending }
    }

    /// The override stored in Atoll's own domain, or `systemTag` when none.
    static var current: String {
        let domain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
        guard let languages = domain[defaultsKey] as? [String], let first = languages.first else {
            return systemTag
        }
        return available.contains(first) ? first : systemTag
    }

    static func set(_ tag: String) {
        if tag == systemTag {
            UserDefaults.standard.removeObject(forKey: defaultsKey)
        } else {
            UserDefaults.standard.set([tag], forKey: defaultsKey)
        }
        UserDefaults.standard.synchronize()
    }

    /// The language's name in that language, e.g. "English", "繁體中文".
    static func displayName(for tag: String) -> String {
        let locale = Locale(identifier: tag)
        let name = locale.localizedString(forIdentifier: tag) ?? tag
        return name.prefix(1).capitalized(with: locale) + name.dropFirst()
    }
}

struct AppLanguagePicker: View {
    @State private var selection: String = AppLanguage.current
    @State private var launchedLanguage: String = AppLanguage.current
    @State private var showRelaunchPrompt = false

    var body: some View {
        Picker(selection: $selection) {
            Text("System default").tag(AppLanguage.systemTag)
            Divider()
            ForEach(AppLanguage.available, id: \.self) { tag in
                Text(verbatim: AppLanguage.displayName(for: tag)).tag(tag)
            }
        } label: {
            Text("Language")
        }
        .onChange(of: selection) { _, newValue in
            AppLanguage.set(newValue)
            if newValue != launchedLanguage {
                showRelaunchPrompt = true
            }
        }
        .alert("Relaunch Atoll to change the language?", isPresented: $showRelaunchPrompt) {
            Button("Relaunch now") {
                SettingsPorter.relaunch()
            }
            Button("Later", role: .cancel) {}
        } message: {
            Text("The new language is used the next time Atoll starts.")
        }
    }
}
