import SwiftUI
import AVKit
import WebKit
import Network

@main
struct SnowViewApp: App {
    var body: some Scene {
        WindowGroup { Dashboard().preferredColorScheme(.dark) }
    }
}

final class NetworkMode: ObservableObject {
    @Published var limited = true
    private let monitor = NWPathMonitor()
    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let save = path.isExpensive || path.isConstrained || path.usesInterfaceType(.cellular)
            DispatchQueue.main.async { self?.limited = save }
        }
        monitor.start(queue: DispatchQueue(label: "SnowView.path"))
    }
    deinit { monitor.cancel() }
}

struct Dashboard: View {
    @Environment(\.scenePhase) private var phase
    @StateObject private var network = NetworkMode()
    @AppStorage("always") private var always = false
    @State private var index = 0
    @State private var page = 0
    @State private var picks = [0,1,2,3]
    @State private var focus: Int?
    private var resort: Resort { resorts[index] }
    private var pages: Int { (resort.feeds.count + 3) / 4 }
    private var saving: Bool { always || network.limited }
    private func load(_ i: Int, _ p: Int) {
        index = i
        page = p
        focus = nil
        picks = Array((4*p)..<min(4*p+4,resorts[i].feeds.count))
    }
    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "snowflake").foregroundStyle(.cyan)
            ViewThatFits {
                Text("SnowView").font(.title2.bold())
                EmptyView()
            }
            Menu {
                ForEach(0..<2, id: \.self) { region in
                    Section(region == 0 ? "국내" : "해외") {
                        ForEach(region == 0 ? (0..<7) : (7..<resorts.count), id: \.self) { i in
                            Button(resorts[i].name) { load(i,0) }
                        }
                    }
                }
            } label: {
                Label(resort.name, systemImage: "chevron.down").lineLimit(1)
            }
            Spacer(minLength: 0)
            if focus != nil {
                Button("목록") { focus = nil }
            } else if pages > 1 {
                Button("\(page+1)/\(pages) ›") { load(index,(page+1)%pages) }
            }
            Menu {
                Link("웹캠 사이트 열기", destination: URL(string: resort.site)!)
                Toggle("Wi-Fi에서도 20초 후 정지", isOn: $always)
                Text("모바일·저데이터 모드에서 20초 후 정지합니다. 일부 영상은 HTTP로 전송됩니다.")
            } label: { Image(systemName: saving ? "leaf.fill" : "ellipsis.circle") }
        }.font(.headline).padding(.horizontal).frame(minHeight: 54)
    }
    var body: some View {
        VStack(spacing: 6) {
            header
            GeometryReader { geo in
                let slots = focus.map { [$0] } ?? Array(picks.indices)
                let columns = slots.count == 1 || geo.size.width < 480 || (slots.count == 2 && geo.size.height > geo.size.width) ? 1 : 2
                let rows = (slots.count + columns - 1) / columns
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
                    ForEach(slots, id: \.self) { slot in
                        if picks.indices.contains(slot), resort.feeds.indices.contains(picks[slot]) {
                            cell(slot).frame(height: max(80,(geo.size.height+8)/CGFloat(rows)-8))
                        }
                    }
                }
            }
        }.padding([.horizontal,.bottom],8).background(Color(red:0.025,green:0.06,blue:0.11)).tint(.cyan)
    }
    @MainActor private func cell(_ slot: Int) -> some View {
        let feed = resort.feeds[picks[slot]]
        return VStack(spacing: 0) {
            HStack {
                Menu {
                    ForEach(resort.feeds.indices, id: \.self) { i in
                        Button(resort.feeds[i].0) { picks[slot] = i }
                    }
                } label: { Text(feed.0 + " ▾").lineLimit(1) }
                Spacer()
                Button { focus = focus == nil ? slot : nil } label: {
                    Image(systemName: focus == nil ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left").frame(width:44,height:44)
                }
            }.padding(.leading,12)
            if phase == .active {
                Stream(source: feed.1, limit: saving ? 20 : (index == 4 ? 30 : 0), expanded: focus != nil)
                    .id(feed.1)
            } else { Color.black }
        }.background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius:14))
    }
}

struct Stream: View {
    let source: String
    let limit: Int
    let expanded: Bool
    @State private var player: AVPlayer?
    @State private var message = ""
    @State private var retry = 0
    @State private var zoom = false
    var body: some View {
        ZStack {
            Color.black
            if !message.isEmpty {
                Button(message + " · 다시 재생") { retry += 1 }
            } else if let player = player {
                VideoPlayer(player: player).scaleEffect(expanded && zoom ? 1.6 : 1)
            } else if source.contains("m3u8") || source.contains("mdysresort") {
                ProgressView()
            } else {
                WebCamera(source: source).id(retry)
            }
            if message.isEmpty {
                VStack {
                    HStack {
                        Spacer()
                        if expanded && player != nil {
                            Button { zoom.toggle() } label: { Image(systemName: zoom ? "minus.magnifyingglass" : "plus.magnifyingglass") }
                        }
                        Button { retry += 1 } label: { Image(systemName:"arrow.clockwise") }
                    }.buttonStyle(.bordered).padding(6)
                    Spacer()
                }
            }
        }.clipped().task(id: "\(retry)-\(limit)") { await run() }
        .onDisappear { player?.pause() }
    }
    @MainActor private func run() async {
        player?.pause()
        player = nil
        message = ""
        do {
            var address = source
            if source.contains("mdysresort") {
                let (bytes,_) = try await URLSession.shared.data(from: URL(string: source)!)
                let html = String(decoding: bytes, as: UTF8.self)
                guard let range = html.range(of: #"https?://muju\.cache\.cdn\.cloudn\.co\.kr/[^"'<> \s]+"#, options: .regularExpression) else { throw URLError(.badServerResponse) }
                address = String(html[range])
            }
            try Task.checkCancellation()
            if source.contains("m3u8") || source.contains("mdysresort") {
                guard let url = URL(string: address) else { throw URLError(.badURL) }
                let video = AVPlayer(url: url)
                video.isMuted = true
                player = video
                video.play()
            }
            var elapsed = 0
            while limit == 0 || elapsed < limit {
                try await Task.sleep(nanoseconds: 1_000_000_000)
                elapsed += 1
                if player?.currentItem?.status == .failed { throw URLError(.cannotDecodeContentData) }
            }
            player?.pause()
            player = nil
            message = "\(limit)초 정지"
        } catch {
            if !Task.isCancelled { player?.pause(); player = nil; message = "연결 실패" }
        }
    }
}

struct WebCamera: UIViewRepresentable {
    let source: String
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        if source.contains("skiday.app") {
            web.load(URLRequest(url: URL(string: source)!))
        } else {
            let element = source.hasSuffix(".jpg")
                ? "<img src='\(source)'><script>setInterval(()=>document.images[0].src='\(source)?t='+Date.now(),30000)</script>"
                : "<iframe allow='autoplay; encrypted-media; fullscreen' src='https://www.youtube.com/embed/\(source)?autoplay=1&amp;mute=1&amp;playsinline=1'></iframe>"
            let html = "<meta name='viewport' content='width=device-width'><style>body{margin:0;background:black}img,iframe{border:0;width:100%;height:100%;object-fit:contain}</style>" + element
            web.loadHTMLString(html, baseURL: URL(string:"https://kr.snowview.mithra/"))
        }
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {}
    static func dismantleUIView(_ web: WKWebView, coordinator: ()) {
        web.stopLoading()
        web.loadHTMLString("", baseURL:nil)
    }
}

