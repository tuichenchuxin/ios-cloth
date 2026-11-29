import XCTest
@testable import ioscloth

/// 天气解析与符号映射。
///
/// 不发真实网络请求：用一段真实格式的返回做固定输入，
/// 这样测试不依赖网络、也不会因为改天气而变红。
final class WeatherTests: XCTestCase {

    private let sampleJSON = """
    {
      "latitude": 31.23,
      "longitude": 121.47,
      "timezone": "Asia/Shanghai",
      "current": { "time": "2026-11-29T22:40", "temperature_2m": 12.4, "weather_code": 3 },
      "daily": {
        "time": ["2026-11-29", "2026-11-30"],
        "temperature_2m_max": [15.2, 11.0],
        "temperature_2m_min": [8.1, 4.5],
        "weather_code": [3, 61]
      }
    }
    """.data(using: .utf8)!

    func testDecodesCurrentAndDaily() throws {
        let payload = try JSONDecoder().decode(WeatherPayload.self, from: sampleJSON)
        let snapshot = try XCTUnwrap(WeatherSnapshot.make(from: payload))

        XCTAssertEqual(snapshot.currentTemp, 12.4, accuracy: 0.01)
        XCTAssertEqual(snapshot.currentCode, 3)
        XCTAssertEqual(snapshot.today.high, 15.2, accuracy: 0.01)
        XCTAssertEqual(snapshot.today.low, 8.1, accuracy: 0.01)
        XCTAssertEqual(snapshot.tomorrow?.high, 11.0)
        XCTAssertEqual(snapshot.tomorrow?.low, 4.5)
        XCTAssertEqual(snapshot.tomorrow?.code, 61)
    }

    func testTomorrowAverageIsMidpoint() throws {
        let payload = try JSONDecoder().decode(WeatherPayload.self, from: sampleJSON)
        let snapshot = try XCTUnwrap(WeatherSnapshot.make(from: payload))

        XCTAssertEqual(snapshot.tomorrow!.average, 7.75, accuracy: 0.01)
    }

    /// 只有今天的预报也要能用（接口少给一天不能崩）
    func testSingleDayForecastHasNoTomorrow() throws {
        let json = """
        {
          "current": { "temperature_2m": 20, "weather_code": 0 },
          "daily": {
            "temperature_2m_max": [25],
            "temperature_2m_min": [15],
            "weather_code": [0]
          }
        }
        """.data(using: .utf8)!

        let payload = try JSONDecoder().decode(WeatherPayload.self, from: json)
        let snapshot = try XCTUnwrap(WeatherSnapshot.make(from: payload))
        XCTAssertNil(snapshot.tomorrow)
        XCTAssertEqual(snapshot.today.high, 25)
    }

    func testMissingDailyReturnsNil() {
        let json = """
        {
          "current": { "temperature_2m": 20, "weather_code": 0 },
          "daily": { "temperature_2m_max": [], "temperature_2m_min": [], "weather_code": [] }
        }
        """.data(using: .utf8)!

        let payload = try? JSONDecoder().decode(WeatherPayload.self, from: json)
        XCTAssertNil(payload.flatMap { WeatherSnapshot.make(from: $0) })
    }

    func testSnapshotBecomesStaleAfterHalfAnHour() {
        let payload = try! JSONDecoder().decode(WeatherPayload.self, from: sampleJSON)
        let fresh = WeatherSnapshot.make(from: payload, fetchedAt: .now)
        let old = WeatherSnapshot.make(from: payload, fetchedAt: .now.addingTimeInterval(-31 * 60))

        XCTAssertFalse(try XCTUnwrap(fresh).isStale)
        XCTAssertTrue(try XCTUnwrap(old).isStale)
    }

    // MARK: - 符号

    func testWeatherSymbolsCoverMainConditions() {
        XCTAssertEqual(WeatherSymbol.name(for: 0), "sun.max.fill")
        XCTAssertEqual(WeatherSymbol.name(for: 3), "cloud.fill")
        XCTAssertEqual(WeatherSymbol.name(for: 61), "cloud.rain.fill")
        XCTAssertEqual(WeatherSymbol.name(for: 95), "cloud.bolt.rain.fill")

        XCTAssertEqual(WeatherSymbol.text(for: 0), "晴")
        XCTAssertEqual(WeatherSymbol.text(for: 61), "雨")
        XCTAssertEqual(WeatherSymbol.text(for: 95), "雷雨")
    }

    /// 没见过的代码不能返回空字符串，否则界面会空一块
    func testUnknownCodeFallsBack() {
        XCTAssertFalse(WeatherSymbol.name(for: 1234).isEmpty)
        XCTAssertFalse(WeatherSymbol.text(for: 1234).isEmpty)
    }
}
