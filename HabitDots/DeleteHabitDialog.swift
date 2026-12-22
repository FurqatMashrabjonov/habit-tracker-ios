import HabitData
import SwiftUI

extension View {
    /// Asks before deleting `habit`, wherever Delete is tapped.
    func deleteHabitDialog(_ habit: Binding<Tracker?>, onDelete: @escaping (Tracker) -> Void) -> some View {
        confirmationDialog("Delete habit", isPresented: Binding(get: { habit.wrappedValue != nil }, set: { if !$0 { habit.wrappedValue = nil } }),
                           titleVisibility: .visible, presenting: habit.wrappedValue) { t in
            Button("Delete", role: .destructive) { onDelete(t) }
        } message: { t in
            Text("“\(t.name)” and its whole history are removed from every phone. You can restore it from Settings › Recently deleted for 30 days.")
        }
    }
}
