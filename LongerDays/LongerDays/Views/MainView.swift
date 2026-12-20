import SwiftUI

struct MainView: View {
    @EnvironmentObject var locationManager: LocationManager
    @EnvironmentObject var userPreferences: UserPreferences
    @EnvironmentObject var notificationManager: NotificationManager
    @Environment(\.scenePhase) private var scenePhase

    @State private var showSettings = false
    @State private var snapshot: DaylightSnapshot?

    /// Keeps the current time and sun position moving while the app is open.
    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if let snapshot {
                    dashboard(snapshot)
                } else {
                    noLocationView
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(locationManager)
                    .environmentObject(userPreferences)
                    .environmentObject(notificationManager)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: refresh)
        .onChange(of: locationManager.location) { _, _ in refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refresh() }
        .onReceive(minuteTimer) { _ in refresh() }
    }

    private func dashboard(_ snapshot: DaylightSnapshot) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                CompactHeroView(snapshot: snapshot)
                    .padding(.top, 20)

                VelocityView(snapshot: snapshot)

                if let daylight = snapshot.daylight {
                    SunriseSunsetCard(daylight: daylight, currentTime: snapshot.date)
                }

                CountdownsView(snapshot: snapshot)

                MonthlyAveragesView(location: snapshot.location)

                Spacer(minLength: 40)
            }
            .padding(.horizontal, 20)
        }
        .environment(\.timeZone, snapshot.location.timeZone)
    }

    // MARK: - No Location View

    private var noLocationView: some View {
        VStack(spacing: 20) {
            Image(systemName: "location.slash.fill")
                .font(.system(size: 48))
                .foregroundStyle(Theme.secondaryText)

            Text("Location Required")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.primaryText)

            Text("Set your location to see daylight information")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)

            Button {
                showSettings = true
            } label: {
                Text("Set Location")
                    .font(.headline)
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 12)
                    .background(Theme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding()
    }

    // MARK: - Data

    private func refresh() {
        snapshot = locationManager.location.map { DaylightSnapshot(location: $0) }
    }
}

#Preview {
    MainView()
        .environmentObject(LocationManager())
        .environmentObject(UserPreferences())
        .environmentObject(NotificationManager())
}
