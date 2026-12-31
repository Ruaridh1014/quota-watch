import CoreGraphics
import Foundation

struct Position: Codable {
  var x, top: Double?
  var locked = false
  // A saved point from 2.6 refers to the previous 390-point window.
  var savedWidth: Double?
  var deeper: Bool?
  // Added in 3.0 for dual-provider AI quota reset tracking.
  var activeProvider: Provider?
  var seenCodexID: String?
  var seenGeminiID: String?
  var unreadCodex: Bool?
  var unreadGemini: Bool?
  var showDesktopWindow: Bool?
  mutating func adoptCompactWidth(on area: CGRect, width: Int = Span.width) {
    if let left = x, !locked {
      let old = savedWidth ?? 390
      if area.maxX - (left + old) <= 64 && left + old <= area.maxX + 1 {
        x = left + old - CGFloat(width)
      }
    }
    savedWidth = Double(width)
  }
  func frame(in area: CGRect, height: Int, width: Int = Span.width) -> CGRect {
    let w = CGFloat(width)
    let right = max(area.minX, area.maxX - w)
    let bottom = min(area.maxY, area.minY + CGFloat(height))
    let left = min(right, max(area.minX, x ?? right - 24))
    let upper = max(bottom, min(area.maxY, top ?? area.maxY - 22))
    return CGRect(
      x: left.rounded(), y: upper.rounded() - CGFloat(height), width: w,
      height: CGFloat(height))
  }
}

struct Storage {
  let root: URL
  init(_ path: URL? = nil) {
    root =
      path
      ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("CodexResetCalendar", isDirectory: true)
  }
  func read<T: Decodable>(_ name: String) -> T? {
    let url = root.appendingPathComponent(name)
    guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4_000_000,
      let data = try? Data(contentsOf: url)
    else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
  }
  func load() -> Cache {
    guard var state: Cache = read("state.json") else { return Cache() }
    if let feed = state.feed {
      guard !feed.events.isEmpty, feed.events.count <= 1000, state.success != nil,
        feed.events.allSatisfy({ event in
          [event.start, event.end, event.published].compactMap { $0 }.allSatisfy {
            (-62_135_625_600...253_402_300_800).contains($0.timeIntervalSince1970)
          }
        })
      else { return Cache() }
      state.feed?.sort()
    } else if state.error == nil {
      return Cache()
    }
    if let f = state.forecast {
      let validDates = [f.start, f.end, f.published].compactMap { $0 }.allSatisfy {
        (-62_135_625_600...253_402_300_800).contains($0.timeIntervalSince1970)
      }
      if !validDates { state.forecast = nil }
    }
    return state
  }
  func loadGemini() -> GeminiCache {
    guard var state: GeminiCache = read("gemini.json") else { return GeminiCache() }
    if let feed = state.feed {
      guard !feed.events.isEmpty, feed.events.count <= 500, state.success != nil,
        feed.events.allSatisfy({ event in
          (-62_135_625_600...253_402_300_800).contains(event.published.timeIntervalSince1970)
        })
      else { return GeminiCache() }
      state.feed?.events.sort { $0.published > $1.published }
    } else if state.error == nil {
      return GeminiCache()
    }
    if let b = state.backupLatest,
      !(-62_135_625_600...253_402_300_800).contains(b.published.timeIntervalSince1970)
    {
      state.backupLatest = nil
    }
    return state
  }
  @discardableResult func save<T: Encodable>(_ value: T, _ name: String) -> Bool {
    do {
      try FileManager.default.createDirectory(
        at: root, withIntermediateDirectories: true,
        attributes: [.posixPermissions: 0o700])
      try JSONEncoder().encode(value).write(to: root.appendingPathComponent(name), options: .atomic)
      return true
    } catch { return false }
  }
}

/// A disposable, serial-delegate session. Reject redirection, client identity requests and HTTP auth.
final class PublicRequest: NSObject, URLSessionDataDelegate, @unchecked Sendable {
  static let endpoint = URL(string: "https://whenreset.cn/zh/")!
  static let forecastEndpoint = URL(string: "https://codex-reset.com/api/forecast")!
  static let geminiEndpoint = URL(string: "https://www.geminireset.net/")!
  static let antigravityBackupEndpoint = URL(string: "https://geminireset.app/api/v1/latest")!
  static let maxBytes = 2_000_000
  private let targetURL: URL
  private let expectedMime: String
  private var bytes = Data()
  private var tag: String?
  private var same = false
  private var valid = false
  private let callback: (Result<(Data, String?), RequestError>) -> Void
  enum RequestError: Error {
    case same
    case failed(String)
  }
  init(endpoint: URL = PublicRequest.endpoint, _ callback: @escaping (Reply) -> Void) {
    self.targetURL = endpoint
    self.expectedMime = "text/html"
    self.callback = { result in
      switch result {
      case .success(let (data, etag)):
        if let feed = Feed.parse(data) {
          callback(.page(feed, etag))
        } else {
          callback(.failed("公告格式变化"))
        }
      case .failure(.same): callback(.same)
      case .failure(.failed(let reason)): callback(.failed(reason))
      }
    }
  }
  init(forecast callback: @escaping ((ok: Bool, notice: Notice?)?) -> Void) {
    self.targetURL = Self.forecastEndpoint
    self.expectedMime = "application/json"
    self.callback = { result in
      switch result {
      case .success(let (data, _)):
        let parsed = CodexForecast.parse(data)
        callback(parsed.ok ? parsed : nil)
      case .failure:
        callback(nil)
      }
    }
  }
  init(gemini callback: @escaping (GeminiReply) -> Void) {
    self.targetURL = Self.geminiEndpoint
    self.expectedMime = "text/html"
    self.callback = { result in
      switch result {
      case .success(let (data, etag)):
        if let feed = GeminiFeed.parse(data) {
          callback(.page(feed, etag))
        } else {
          callback(.failed("Antigravity 格式变化"))
        }
      case .failure(.same): callback(.same)
      case .failure(.failed(let reason)): callback(.failed(reason))
      }
    }
  }
  init(antigravityBackup callback: @escaping ((ok: Bool, notice: GeminiNotice?)?) -> Void) {
    self.targetURL = Self.antigravityBackupEndpoint
    self.expectedMime = "application/json"
    self.callback = { result in
      switch result {
      case .success(let (data, _)):
        let parsed = AntigravityBackup.parse(data)
        callback(parsed.ok ? parsed : nil)
      case .failure:
        callback(nil)
      }
    }
  }
  static func safe(_ value: String?) -> String? {
    guard let value, value.utf8.count < 256 else { return nil }
    return Array(value.utf8).withUnsafeBufferPointer {
      rc_valid_tag($0.baseAddress, $0.count) == 1 ? value : nil
    }
  }
  static func config() -> URLSessionConfiguration {
    let config = URLSessionConfiguration.ephemeral
    config.httpShouldSetCookies = false
    config.httpCookieAcceptPolicy = .never
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.urlCache = nil
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.timeoutIntervalForRequest = 10
    config.timeoutIntervalForResource = 18
    config.waitsForConnectivity = false
    return config
  }
  static func request(_ previous: String?, endpoint: URL = PublicRequest.endpoint) -> URLRequest {
    var req = URLRequest(url: endpoint)
    req.httpShouldHandleCookies = false
    req.setValue("quota-watch/3.0 (+https://github.com/Ruaridh1014/quota-watch)", forHTTPHeaderField: "User-Agent")
    req.setValue(safe(previous), forHTTPHeaderField: "If-None-Match")
    return req
  }
  func start(_ previous: String?) {
    let session = URLSession(configuration: Self.config(), delegate: self, delegateQueue: nil)
    session.dataTask(with: Self.request(previous, endpoint: targetURL)).resume()
    session.finishTasksAndInvalidate()
  }
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
  func urlSession(
    _ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    completionHandler(
      challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
        ? .performDefaultHandling : .cancelAuthenticationChallenge, nil)
  }
  func urlSession(
    _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    urlSession(session, didReceive: challenge, completionHandler: completionHandler)
  }
  func urlSession(
    _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
  ) {
    guard let http = response as? HTTPURLResponse, http.url == targetURL else {
      completionHandler(.cancel)
      return
    }
    same =
      http.statusCode == 304
      && dataTask.originalRequest?.value(forHTTPHeaderField: "If-None-Match") != nil
    valid =
      http.statusCode == 200 && http.mimeType == expectedMime
      && http.expectedContentLength <= Self.maxBytes
    tag = Self.safe(http.value(forHTTPHeaderField: "ETag"))
    completionHandler(same || valid ? .allow : .cancel)
  }
  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    guard bytes.count + data.count <= Self.maxBytes else {
      valid = false
      dataTask.cancel()
      return
    }
    bytes.append(data)
  }
  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    if error != nil {
      callback(.failure(.failed("连接失败")))
    } else if same {
      callback(.failure(.same))
    } else if !valid {
      callback(.failure(.failed("连接失败")))
    } else {
      callback(.success((bytes, tag)))
    }
  }
}
