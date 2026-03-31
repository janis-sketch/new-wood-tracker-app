import Foundation
import CoreLocation
import WeatherKit
import SwiftUI
import Combine

struct DayForecast {
    let date: Date
    let highTemp: Double   // °C
    let lowTemp: Double    // °C
    let symbolName: String
}

enum WeatherState {
    case idle
    case loading
    case loaded([DayForecast])
    case unavailable
}

@MainActor
class WeatherService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var state: WeatherState = .idle
    @Published var forecast: [DayForecast]? = nil

    private let locationManager = CLLocationManager()
    private var location: CLLocation?
    private var locationContinuation: CheckedContinuation<CLLocation, Error>?
    private var lastFetchDate: Date?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func fetchIfNeeded() async {
        // Throttle: only re-fetch once per hour
        if let last = lastFetchDate, Date().timeIntervalSince(last) < 3600,
           case .loaded = state { return }
        await fetchWeather()
    }

    func fetchWeather() async {
        state = .loading
        do {
            let loc = try await requestLocation()
            let service = WeatherKit.WeatherService.shared
            let weather = try await service.weather(for: loc)
            let days: [DayForecast] = weather.dailyForecast.forecast.prefix(4).map { day in
                DayForecast(
                    date: day.date,
                    highTemp: day.highTemperature.converted(to: .celsius).value,
                    lowTemp: day.lowTemperature.converted(to: .celsius).value,
                    symbolName: day.symbolName
                )
            }
            forecast = days
            state = .loaded(days)
            lastFetchDate = .now
        } catch {
            state = .unavailable
        }
    }

    // MARK: - Location

    private func requestLocation() async throws -> CLLocation {
        if let existing = location { return existing }

        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            throw WeatherServiceError.locationDenied
        default:
            break
        }

        return try await withCheckedThrowingContinuation { continuation in
            locationContinuation = continuation
            locationManager.requestLocation()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.first else { return }
        Task { @MainActor in
            self.location = loc
            self.locationContinuation?.resume(returning: loc)
            self.locationContinuation = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.locationContinuation?.resume(throwing: error)
            self.locationContinuation = nil
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            if manager.authorizationStatus == .authorizedWhenInUse ||
               manager.authorizationStatus == .authorizedAlways {
                manager.requestLocation()
            }
        }
    }
}

enum WeatherServiceError: LocalizedError {
    case locationDenied
    case unavailable

    var errorDescription: String? {
        switch self {
        case .locationDenied: return "Location access is needed for weather forecasts"
        case .unavailable: return "Weather data is unavailable"
        }
    }
}
