//
//  WorldCities.swift
//  RagebaitClock
//
//  A curated dataset of world cities and their IANA time zones. iOS's built-in
//  TimeZone.knownTimeZoneIdentifiers only lists one representative city per
//  zone (e.g. all of India is "Asia/Kolkata"), so we ship our own list to let
//  users find their actual city. Extend freely — add "name, country, tz".
//

import Foundation

struct City: Identifiable, Codable, Hashable {
    let name: String
    let country: String
    let timeZoneID: String

    /// Stable identity so the same city isn't added twice.
    var id: String { "\(name)|\(timeZoneID)" }

    var timeZone: TimeZone? { TimeZone(identifier: timeZoneID) }
}

/// Shorthand for building the table below.
private func c(_ name: String, _ country: String, _ tz: String) -> City {
    City(name: name, country: country, timeZoneID: tz)
}

enum WorldCities {
    static let all: [City] = [
        // MARK: India (Asia/Kolkata)
        c("Mumbai", "India", "Asia/Kolkata"),
        c("Delhi", "India", "Asia/Kolkata"),
        c("New Delhi", "India", "Asia/Kolkata"),
        c("Bengaluru", "India", "Asia/Kolkata"),
        c("Hyderabad", "India", "Asia/Kolkata"),
        c("Ahmedabad", "India", "Asia/Kolkata"),
        c("Chennai", "India", "Asia/Kolkata"),
        c("Kolkata", "India", "Asia/Kolkata"),
        c("Surat", "India", "Asia/Kolkata"),
        c("Pune", "India", "Asia/Kolkata"),
        c("Jaipur", "India", "Asia/Kolkata"),
        c("Lucknow", "India", "Asia/Kolkata"),
        c("Kanpur", "India", "Asia/Kolkata"),
        c("Nagpur", "India", "Asia/Kolkata"),
        c("Indore", "India", "Asia/Kolkata"),
        c("Bhopal", "India", "Asia/Kolkata"),
        c("Visakhapatnam", "India", "Asia/Kolkata"),
        c("Patna", "India", "Asia/Kolkata"),
        c("Vadodara", "India", "Asia/Kolkata"),
        c("Ludhiana", "India", "Asia/Kolkata"),
        c("Agra", "India", "Asia/Kolkata"),
        c("Nashik", "India", "Asia/Kolkata"),
        c("Rajkot", "India", "Asia/Kolkata"),
        c("Varanasi", "India", "Asia/Kolkata"),
        c("Srinagar", "India", "Asia/Kolkata"),
        c("Amritsar", "India", "Asia/Kolkata"),
        c("Coimbatore", "India", "Asia/Kolkata"),
        c("Kochi", "India", "Asia/Kolkata"),
        c("Chandigarh", "India", "Asia/Kolkata"),
        c("Guwahati", "India", "Asia/Kolkata"),
        c("Mysuru", "India", "Asia/Kolkata"),
        c("Thiruvananthapuram", "India", "Asia/Kolkata"),
        c("Gurugram", "India", "Asia/Kolkata"),
        c("Noida", "India", "Asia/Kolkata"),

        // MARK: United States
        c("New York", "United States", "America/New_York"),
        c("Boston", "United States", "America/New_York"),
        c("Washington", "United States", "America/New_York"),
        c("Philadelphia", "United States", "America/New_York"),
        c("Atlanta", "United States", "America/New_York"),
        c("Miami", "United States", "America/New_York"),
        c("Detroit", "United States", "America/Detroit"),
        c("Charlotte", "United States", "America/New_York"),
        c("Orlando", "United States", "America/New_York"),
        c("Chicago", "United States", "America/Chicago"),
        c("Houston", "United States", "America/Chicago"),
        c("Dallas", "United States", "America/Chicago"),
        c("San Antonio", "United States", "America/Chicago"),
        c("Austin", "United States", "America/Chicago"),
        c("Minneapolis", "United States", "America/Chicago"),
        c("New Orleans", "United States", "America/Chicago"),
        c("Kansas City", "United States", "America/Chicago"),
        c("Memphis", "United States", "America/Chicago"),
        c("Milwaukee", "United States", "America/Chicago"),
        c("Denver", "United States", "America/Denver"),
        c("Salt Lake City", "United States", "America/Denver"),
        c("Albuquerque", "United States", "America/Denver"),
        c("Phoenix", "United States", "America/Phoenix"),
        c("Tucson", "United States", "America/Phoenix"),
        c("Los Angeles", "United States", "America/Los_Angeles"),
        c("San Francisco", "United States", "America/Los_Angeles"),
        c("San Diego", "United States", "America/Los_Angeles"),
        c("San Jose", "United States", "America/Los_Angeles"),
        c("Seattle", "United States", "America/Los_Angeles"),
        c("Portland", "United States", "America/Los_Angeles"),
        c("Sacramento", "United States", "America/Los_Angeles"),
        c("Las Vegas", "United States", "America/Los_Angeles"),
        c("Fresno", "United States", "America/Los_Angeles"),
        c("Anchorage", "United States", "America/Anchorage"),
        c("Honolulu", "United States", "Pacific/Honolulu"),

        // MARK: Canada
        c("Toronto", "Canada", "America/Toronto"),
        c("Montreal", "Canada", "America/Toronto"),
        c("Ottawa", "Canada", "America/Toronto"),
        c("Vancouver", "Canada", "America/Vancouver"),
        c("Calgary", "Canada", "America/Edmonton"),
        c("Edmonton", "Canada", "America/Edmonton"),
        c("Winnipeg", "Canada", "America/Winnipeg"),

        // MARK: United Kingdom & Ireland
        c("London", "United Kingdom", "Europe/London"),
        c("Manchester", "United Kingdom", "Europe/London"),
        c("Birmingham", "United Kingdom", "Europe/London"),
        c("Edinburgh", "United Kingdom", "Europe/London"),
        c("Glasgow", "United Kingdom", "Europe/London"),
        c("Liverpool", "United Kingdom", "Europe/London"),
        c("Dublin", "Ireland", "Europe/Dublin"),

        // MARK: Europe
        c("Paris", "France", "Europe/Paris"),
        c("Berlin", "Germany", "Europe/Berlin"),
        c("Munich", "Germany", "Europe/Berlin"),
        c("Frankfurt", "Germany", "Europe/Berlin"),
        c("Hamburg", "Germany", "Europe/Berlin"),
        c("Madrid", "Spain", "Europe/Madrid"),
        c("Barcelona", "Spain", "Europe/Madrid"),
        c("Rome", "Italy", "Europe/Rome"),
        c("Milan", "Italy", "Europe/Rome"),
        c("Amsterdam", "Netherlands", "Europe/Amsterdam"),
        c("Brussels", "Belgium", "Europe/Brussels"),
        c("Zurich", "Switzerland", "Europe/Zurich"),
        c("Geneva", "Switzerland", "Europe/Zurich"),
        c("Vienna", "Austria", "Europe/Vienna"),
        c("Stockholm", "Sweden", "Europe/Stockholm"),
        c("Oslo", "Norway", "Europe/Oslo"),
        c("Copenhagen", "Denmark", "Europe/Copenhagen"),
        c("Helsinki", "Finland", "Europe/Helsinki"),
        c("Lisbon", "Portugal", "Europe/Lisbon"),
        c("Prague", "Czechia", "Europe/Prague"),
        c("Warsaw", "Poland", "Europe/Warsaw"),
        c("Budapest", "Hungary", "Europe/Budapest"),
        c("Athens", "Greece", "Europe/Athens"),
        c("Bucharest", "Romania", "Europe/Bucharest"),
        c("Moscow", "Russia", "Europe/Moscow"),
        c("Istanbul", "Türkiye", "Europe/Istanbul"),
        c("Kyiv", "Ukraine", "Europe/Kyiv"),

        // MARK: Middle East
        c("Dubai", "United Arab Emirates", "Asia/Dubai"),
        c("Abu Dhabi", "United Arab Emirates", "Asia/Dubai"),
        c("Doha", "Qatar", "Asia/Qatar"),
        c("Riyadh", "Saudi Arabia", "Asia/Riyadh"),
        c("Jeddah", "Saudi Arabia", "Asia/Riyadh"),
        c("Kuwait City", "Kuwait", "Asia/Kuwait"),
        c("Tehran", "Iran", "Asia/Tehran"),
        c("Baghdad", "Iraq", "Asia/Baghdad"),
        c("Tel Aviv", "Israel", "Asia/Jerusalem"),
        c("Jerusalem", "Israel", "Asia/Jerusalem"),

        // MARK: South & Southeast Asia
        c("Karachi", "Pakistan", "Asia/Karachi"),
        c("Lahore", "Pakistan", "Asia/Karachi"),
        c("Islamabad", "Pakistan", "Asia/Karachi"),
        c("Dhaka", "Bangladesh", "Asia/Dhaka"),
        c("Kathmandu", "Nepal", "Asia/Kathmandu"),
        c("Colombo", "Sri Lanka", "Asia/Colombo"),
        c("Bangkok", "Thailand", "Asia/Bangkok"),
        c("Singapore", "Singapore", "Asia/Singapore"),
        c("Kuala Lumpur", "Malaysia", "Asia/Kuala_Lumpur"),
        c("Jakarta", "Indonesia", "Asia/Jakarta"),
        c("Manila", "Philippines", "Asia/Manila"),
        c("Ho Chi Minh City", "Vietnam", "Asia/Ho_Chi_Minh"),
        c("Hanoi", "Vietnam", "Asia/Ho_Chi_Minh"),
        c("Yangon", "Myanmar", "Asia/Yangon"),

        // MARK: East Asia
        c("Hong Kong", "Hong Kong", "Asia/Hong_Kong"),
        c("Beijing", "China", "Asia/Shanghai"),
        c("Shanghai", "China", "Asia/Shanghai"),
        c("Shenzhen", "China", "Asia/Shanghai"),
        c("Guangzhou", "China", "Asia/Shanghai"),
        c("Tokyo", "Japan", "Asia/Tokyo"),
        c("Osaka", "Japan", "Asia/Tokyo"),
        c("Seoul", "South Korea", "Asia/Seoul"),
        c("Taipei", "Taiwan", "Asia/Taipei"),

        // MARK: Oceania
        c("Sydney", "Australia", "Australia/Sydney"),
        c("Melbourne", "Australia", "Australia/Melbourne"),
        c("Brisbane", "Australia", "Australia/Brisbane"),
        c("Perth", "Australia", "Australia/Perth"),
        c("Adelaide", "Australia", "Australia/Adelaide"),
        c("Auckland", "New Zealand", "Pacific/Auckland"),
        c("Wellington", "New Zealand", "Pacific/Auckland"),

        // MARK: Africa
        c("Cairo", "Egypt", "Africa/Cairo"),
        c("Lagos", "Nigeria", "Africa/Lagos"),
        c("Nairobi", "Kenya", "Africa/Nairobi"),
        c("Johannesburg", "South Africa", "Africa/Johannesburg"),
        c("Cape Town", "South Africa", "Africa/Johannesburg"),
        c("Casablanca", "Morocco", "Africa/Casablanca"),
        c("Accra", "Ghana", "Africa/Accra"),
        c("Addis Ababa", "Ethiopia", "Africa/Addis_Ababa"),
        c("Algiers", "Algeria", "Africa/Algiers"),
        c("Tunis", "Tunisia", "Africa/Tunis"),

        // MARK: Latin America
        c("Mexico City", "Mexico", "America/Mexico_City"),
        c("Guadalajara", "Mexico", "America/Mexico_City"),
        c("Monterrey", "Mexico", "America/Monterrey"),
        c("Cancún", "Mexico", "America/Cancun"),
        c("Tijuana", "Mexico", "America/Tijuana"),
        c("São Paulo", "Brazil", "America/Sao_Paulo"),
        c("Rio de Janeiro", "Brazil", "America/Sao_Paulo"),
        c("Buenos Aires", "Argentina", "America/Argentina/Buenos_Aires"),
        c("Santiago", "Chile", "America/Santiago"),
        c("Lima", "Peru", "America/Lima"),
        c("Bogotá", "Colombia", "America/Bogota"),
        c("Caracas", "Venezuela", "America/Caracas"),
        c("Quito", "Ecuador", "America/Guayaquil")
    ]
}
