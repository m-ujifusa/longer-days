import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var locationManager: LocationManager
    @EnvironmentObject var userPreferences: UserPreferences
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.dismiss) var dismiss

    @State private var showLocationPicker = false

    var body: some View {
        NavigationStack {
            Form {
                // Location Section
                Section {
                    locationRow
                } header: {
                    Text("Location")
                } footer: {
                    Text("Your location is used to calculate accurate sunrise and sunset times.")
                }

                // Notification Time Section
                Section {
                    Toggle("Notify at sunrise", isOn: $userPreferences.notifyAtSunrise)

                    if !userPreferences.notifyAtSunrise {
                        DatePicker(
                            "Notification time",
                            selection: $userPreferences.customNotificationTime,
                            displayedComponents: .hourAndMinute
                        )
                    }

                    if let nextNotification = notificationManager.formattedNextNotification {
                        HStack {
                            Text("Next notification")
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(nextNotification)
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Text("Notification Time")
                }

                // Notification Content Section
                Section {
                    Toggle("Show daily change", isOn: $userPreferences.showDailyChange)
                    Toggle("Show change since solstice", isOn: $userPreferences.showChangeSinceSolstice)
                } header: {
                    Text("Notification Content")
                } footer: {
                    Text("At least one option must be enabled.")
                }

                // Summer Mode Section
                Section {
                    Toggle("Pause after summer solstice", isOn: $userPreferences.pauseAfterSummerSolstice)
                } header: {
                    Text("Summer Mode")
                } footer: {
                    Text("Notifications pause after the summer solstice, while days are getting shorter, and resume automatically at the winter solstice.")
                }

                // Preview Section
                if let location = locationManager.location {
                    Section {
                        Text(notificationManager.previewMessage(settings: userPreferences.notificationSettings, location: location))
                            .font(.callout)
                            .foregroundColor(.secondary)
                    } header: {
                        Text("Notification Preview")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showLocationPicker) {
                LocationPickerView()
                    .environmentObject(locationManager)
            }
        }
    }

    // MARK: - Views

    private var locationRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                if let location = locationManager.location {
                    Text(location.displayName)
                        .font(.body)

                    Text(location.formattedCoordinates)
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("No location set")
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if locationManager.isLoading {
                ProgressView()
            } else {
                Button(locationManager.hasLocation ? "Change" : "Set Location") {
                    showLocationPicker = true
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(LocationManager())
        .environmentObject(UserPreferences())
        .environmentObject(NotificationManager())
}
