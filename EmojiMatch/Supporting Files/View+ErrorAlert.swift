//
//  View+ErrorAlert.swift
//  Match Emojis
//

import SwiftUI

extension View {
    /// Presents an alert whenever `message` is non-nil and clears it on dismissal.
    /// This is the standard way to surface a user-facing error in the app.
    func errorAlert<Actions: View>(
        _ title: LocalizedStringKey,
        message: Binding<String?>,
        @ViewBuilder actions: @escaping () -> Actions
    ) -> some View {
        alert(
            title,
            isPresented: Binding(
                get: { message.wrappedValue != nil },
                set: { if !$0 { message.wrappedValue = nil } }
            ),
            presenting: message.wrappedValue,
            actions: { _ in actions() },
            message: { Text($0) }
        )
    }

    /// Presents an error alert with a single OK button.
    func errorAlert(_ title: LocalizedStringKey, message: Binding<String?>) -> some View {
        errorAlert(title, message: message) {
            Button("OK", role: .cancel) {}
        }
    }
}
