//
//  WorldClockView.swift
//  RagebaitClock
//
//  Shows the current time in cities the user cares about. Cities come from a
//  curated dataset (WorldCities) rather than the OS time-zone list, so users
//  can pick their actual city. The chosen cities are persisted locally and
//  each row updates once per second.
//

import SwiftUI

@Observable
final class WorldClockStore {
    /// Cities the user has added, in display order.
    private(set) var cities: [City] = []

    private let defaultsKey = "world_clock_cities"

    init() {
        load()
    }

    func add(_ city: City) {
        guard !cities.contains(city) else { return }
        cities.append(city)
        persist()
    }

    func remove(at offsets: IndexSet) {
        cities.remove(atOffsets: offsets)
        persist()
    }

    func move(from source: IndexSet, to destination: Int) {
        cities.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(cities) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }

    private func load() {
        guard
            let data = UserDefaults.standard.data(forKey: defaultsKey),
            let saved = try? JSONDecoder().decode([City].self, from: data)
        else { return }
        cities = saved
    }
}

struct WorldClockView: View {
    @Environment(AlarmStore.self) private var alarmStore
    @State private var store = WorldClockStore()
    @State private var isAddingCity = false

    var body: some View {
        NavigationStack {
            Group {
                if store.cities.isEmpty {
                    ContentUnavailableView(
                        "No Cities Yet",
                        systemImage: "globe",
                        description: Text("Tap + to add a city and track its local time.")
                    )
                } else {
                    cityList
                }
            }
            .navigationTitle("World Clock")
            .toolbar {
                if !store.cities.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingCity = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $isAddingCity) {
                CityPickerView(existing: Set(store.cities.map(\.id))) { city in
                    store.add(city)
                }
                // Get the sheet out of the way so the crazy takeover can present.
                .onChange(of: alarmStore.shouldShowCrazyMode) { _, showing in
                    if showing { isAddingCity = false }
                }
            }
        }
    }

    private var cityList: some View {
        // Refresh every second so the clocks stay current.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            List {
                ForEach(store.cities) { city in
                    CityRow(city: city, now: context.date)
                }
                .onDelete { store.remove(at: $0) }
                .onMove { store.move(from: $0, to: $1) }
            }
        }
    }
}

/// One city's row: name and day/offset caption on the left, time on the right.
private struct CityRow: View {
    let city: City
    let now: Date

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                if let timeZone = city.timeZone {
                    Text(WorldClockFormatting.relativeDayLabel(for: timeZone, at: now)
                         + ", " + WorldClockFormatting.offsetLabel(for: timeZone, at: now))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(city.name)
                    .font(.title2)
            }

            Spacer()

            if let timeZone = city.timeZone {
                Text(formattedTime(for: timeZone))
                    .font(.system(size: 40, weight: .thin, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.vertical, 4)
    }

    /// Precompute the string via `.formatted` so the time zone is applied — the
    /// `Text(_:format:)` initializer does not honour a `Date.FormatStyle`'s
    /// `timeZone`, which made every city show local time.
    private func formattedTime(for timeZone: TimeZone) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = timeZone
        return now.formatted(style)
    }
}

/// A searchable list of cities for adding a new clock.
private struct CityPickerView: View {
    let existing: Set<String>
    let onSelect: (City) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var results: [City] {
        let available = WorldCities.all
            .filter { !existing.contains($0.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        guard !searchText.isEmpty else { return available }
        return available.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.country.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List(results) { city in
                Button {
                    onSelect(city)
                    dismiss()
                } label: {
                    VStack(alignment: .leading) {
                        Text(city.name)
                            .foregroundStyle(.primary)
                        Text(city.country)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search city or country")
            .navigationTitle("Choose a City")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

enum WorldClockFormatting {
    /// "Today" / "Tomorrow" / "Yesterday" relative to the device's local day.
    static func relativeDayLabel(for timeZone: TimeZone, at date: Date) -> String {
        var localCalendar = Calendar.current
        localCalendar.timeZone = .current
        var zoneCalendar = Calendar.current
        zoneCalendar.timeZone = timeZone

        let localComponents = localCalendar.dateComponents([.year, .month, .day], from: date)
        let zoneComponents = zoneCalendar.dateComponents([.year, .month, .day], from: date)

        // Rebuild both in a single calendar so we can compare day boundaries.
        guard
            let localDay = localCalendar.date(from: localComponents),
            let zoneDay = localCalendar.date(from: zoneComponents)
        else { return "Today" }

        let dayDifference = localCalendar.dateComponents([.day], from: localDay, to: zoneDay).day ?? 0
        switch dayDifference {
        case ..<0: return "Yesterday"
        case 0: return "Today"
        default: return "Tomorrow"
        }
    }

    /// "+5:30HRS" style label describing the offset from the local time zone.
    static func offsetLabel(for timeZone: TimeZone, at date: Date) -> String {
        let difference = timeZone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)
        let sign = difference >= 0 ? "+" : "-"
        let hours = abs(difference) / 3600
        let minutes = (abs(difference) % 3600) / 60

        if minutes == 0 {
            return "\(sign)\(hours)HRS"
        }
        return String(format: "%@%d:%02dHRS", sign, hours, minutes)
    }
}

#Preview {
    WorldClockView()
        .environment(AlarmStore())
}
