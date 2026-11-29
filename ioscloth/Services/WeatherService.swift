import CoreLocation
import Foundation
import Observation

/// 一天的天气区间
struct DailyForecast: Equatable {
    let high: Double
    let low: Double
    let code: Int

    /// 用来挑衣服的代表温度：现在用实时温度，明天用均温
    var average: Double { (high + low) / 2 }
}

/// 从 Open-Meteo 拿回来的天气快照
struct WeatherSnapshot: Equatable {
    let currentTemp: Double
    let currentCode: Int
    let today: DailyForecast
    let tomorrow: DailyForecast?
    let fetchedAt: Date

    var isStale: Bool {
        Date.now.timeIntervalSince(fetchedAt) > 30 * 60
    }
}

// MARK: - 解析

/// Open-Meteo 的原始返回
///
/// 只包含我们要用的字段，多余的字段 Decodable 会自动忽略。
struct WeatherPayload: Decodable {
    struct Current: Decodable {
        let temperature: Double
        let code: Int

        enum CodingKeys: String, CodingKey {
            case temperature = "temperature_2m"
            case code = "weather_code"
        }
    }

    struct Daily: Decodable {
        let high: [Double]
        let low: [Double]
        let code: [Int]

        enum CodingKeys: String, CodingKey {
            case high = "temperature_2m_max"
            case low = "temperature_2m_min"
            case code = "weather_code"
        }
    }

    let current: Current
    let daily: Daily
}

extension WeatherSnapshot {
    /// 把接口返回转成快照。缺数据就返回 nil，让界面退回手动输入。
    static func make(from payload: WeatherPayload, fetchedAt: Date = .now) -> WeatherSnapshot? {
        guard payload.daily.high.count >= 1,
              payload.daily.low.count >= payload.daily.high.count,
              payload.daily.code.count >= payload.daily.high.count,
              payload.daily.low.count >= 1,
              payload.daily.code.count >= 1 else { return nil }

        let today = DailyForecast(
            high: payload.daily.high[0],
            low: payload.daily.low[0],
            code: payload.daily.code[0]
        )

        let tomorrow: DailyForecast? = payload.daily.high.count > 1
            ? DailyForecast(
                high: payload.daily.high[1],
                low: payload.daily.low[1],
                code: payload.daily.code[1]
            )
            : nil

        return WeatherSnapshot(
            currentTemp: payload.current.temperature,
            currentCode: payload.current.code,
            today: today,
            tomorrow: tomorrow,
            fetchedAt: fetchedAt
        )
    }
}

// MARK: - 天气符号

enum WeatherSymbol {
    /// WMO 天气代码 → SF Symbol
    ///
    /// 只做「看起来对不对」的映射，不追求气象学严谨：
    /// 用户要的是「今天要不要带伞」，不是代码表。
    static func name(for code: Int) -> String {
        switch code {
        case 0: "sun.max.fill"
        case 1, 2: "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51...57: "cloud.drizzle.fill"
        case 61...67: "cloud.rain.fill"
        case 71...77: "snowflake"
        case 80...82: "cloud.heavyrain.fill"
        case 85, 86: "cloud.snow.fill"
        case 95...99: "cloud.bolt.rain.fill"
        default: "cloud.fill"
        }
    }

    static func text(for code: Int) -> String {
        switch code {
        case 0: "晴"
        case 1: "晴间多云"
        case 2: "多云"
        case 3: "阴"
        case 45, 48: "雾"
        case 51...57: "小雨"
        case 61...67: "雨"
        case 71...77: "雪"
        case 80...82: "阵雨"
        case 85, 86: "阵雪"
        case 95...99: "雷雨"
        default: "多云"
        }
    }
}

// MARK: - 定位

/// 取一次当前坐标就结束。
///
/// 用完立刻停更新：这个 App 只在打开「搭配」页时需要一个温度，
/// 持续定位除了耗电没有任何好处。
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    enum Failure: Error {
        case denied
        case unavailable
    }

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func currentLocation() async throws -> CLLocation {
        switch manager.authorizationStatus {
        case .denied, .restricted:
            throw Failure.denied
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            break
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finish(.failure(Failure.unavailable))
            return
        }
        finish(.success(location))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(.failure(error))
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // 用户拒绝时 requestLocation 不会回调，这里补一刀，避免一直等
        if manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
            finish(.failure(Failure.denied))
        }
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(with: result)
    }
}

// MARK: - 天气服务

/// 拉天气。
///
/// 用 Open-Meteo 而不是 WeatherKit：后者要付费开发者账号，
/// 而这个 App 跑在免费 Personal Team 上。Open-Meteo 免费、不用 key、只发经纬度。
@MainActor
@Observable
final class WeatherService {
    enum State: Equatable {
        case idle
        case loading
        case ready
        /// 用户拒绝了定位
        case denied
        case failed(String)
    }

    private(set) var snapshot: WeatherSnapshot?
    private(set) var state: State = .idle

    private let locationProvider = LocationProvider()
    private let cacheKey = "weather.snapshot.cache"

    init() {
        loadCache()
    }

    /// UI 测试用：固定一份天气，不弹定位、不联网。
    ///
    /// 测试里如果真去请求定位，系统会弹权限框把整个界面挡住，
    /// 后续所有点击都会失败 —— 所以测试环境必须走这条固定数据。
    func applyFixture() {
        snapshot = WeatherSnapshot(
            currentTemp: 11,
            currentCode: 0,
            today: DailyForecast(high: 15, low: 3, code: 0),
            tomorrow: DailyForecast(high: 21, low: 9, code: 61),
            fetchedAt: .now
        )
        state = .ready
    }

    /// 有缓存先显示，避免每次打开都空一下
    func loadCache() {
        guard let data = UserDefaults.standard.data(forKey: cacheKey),
              let cached = try? JSONDecoder().decode(CachedSnapshot.self, from: data) else { return }
        snapshot = cached.snapshot
        state = .ready
    }

    /// 刷新。失败时保留旧数据，只把状态改掉。
    func refresh() async {
        if state == .loading { return }
        state = .loading

        do {
            let location = try await locationProvider.currentLocation()
            let fetched = try await fetch(latitude: location.coordinate.latitude,
                                          longitude: location.coordinate.longitude)
            snapshot = fetched
            state = .ready
            saveCache(fetched)
        } catch LocationProvider.Failure.denied {
            state = .denied
        } catch {
            state = .failed("取天气失败，先手动调温度")
        }
    }

    private func fetch(latitude: Double, longitude: Double) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min,weather_code"),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]

        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 10

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        let payload = try JSONDecoder().decode(WeatherPayload.self, from: data)
        guard let snapshot = WeatherSnapshot.make(from: payload) else {
            throw URLError(.cannotParseResponse)
        }
        return snapshot
    }

    private func saveCache(_ snapshot: WeatherSnapshot) {
        guard let data = try? JSONEncoder().encode(CachedSnapshot(snapshot)) else { return }
        UserDefaults.standard.set(data, forKey: cacheKey)
    }
}

// MARK: - 缓存格式

/// 缓存用的扁平结构（`DailyForecast` 是值类型，直接编码也可以，
/// 但显式写出来能保证以后改字段时旧缓存解析失败就当作没有，不会崩）
private struct CachedSnapshot: Codable {
    let currentTemp: Double
    let currentCode: Int
    let todayHigh: Double
    let todayLow: Double
    let todayCode: Int
    let tomorrowHigh: Double?
    let tomorrowLow: Double?
    let tomorrowCode: Int?
    let fetchedAt: Date

    init(_ snapshot: WeatherSnapshot) {
        currentTemp = snapshot.currentTemp
        currentCode = snapshot.currentCode
        todayHigh = snapshot.today.high
        todayLow = snapshot.today.low
        todayCode = snapshot.today.code
        tomorrowHigh = snapshot.tomorrow?.high
        tomorrowLow = snapshot.tomorrow?.low
        tomorrowCode = snapshot.tomorrow?.code
        fetchedAt = snapshot.fetchedAt
    }

    var snapshot: WeatherSnapshot {
        WeatherSnapshot(
            currentTemp: currentTemp,
            currentCode: currentCode,
            today: DailyForecast(high: todayHigh, low: todayLow, code: todayCode),
            tomorrow: tomorrowHigh.flatMap { high in
                tomorrowLow.flatMap { low in
                    tomorrowCode.map { code in DailyForecast(high: high, low: low, code: code) }
                }
            },
            fetchedAt: fetchedAt
        )
    }
}
