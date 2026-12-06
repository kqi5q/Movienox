import Foundation
import SwiftUI
import AVKit


struct Movie: Identifiable, Codable, Hashable {
    let tmdbID: Int
    var id: String { "\(source)-\(isTV ? "tv" : "movie")-\(tmdbID)" }
    let title: String
    let overview: String
    let posterPath: String?
    let backdropPath: String?
    let voteAverage: Double
    let releaseDate: String
    var isTV: Bool = false
    var source: String = "tmdb"
    var officialURL: String? = nil
    var previewURL: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, title, name, overview, mediaType = "media_type"
        case posterPath = "poster_path"
        case backdropPath = "backdrop_path"
        case voteAverage = "vote_average"
        case releaseDate = "release_date"
        case firstAirDate = "first_air_date"
        case isTV, source, officialURL, previewURL
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        tmdbID = try c.decode(Int.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title)
            ?? c.decodeIfPresent(String.self, forKey: .name) ?? ""
        overview = try c.decodeIfPresent(String.self, forKey: .overview) ?? ""
        posterPath = try c.decodeIfPresent(String.self, forKey: .posterPath)
        backdropPath = try c.decodeIfPresent(String.self, forKey: .backdropPath)
        voteAverage = try c.decodeIfPresent(Double.self, forKey: .voteAverage) ?? 0
        releaseDate = try c.decodeIfPresent(String.self, forKey: .releaseDate)
            ?? c.decodeIfPresent(String.self, forKey: .firstAirDate) ?? ""
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? "tmdb"
        officialURL = try c.decodeIfPresent(String.self, forKey: .officialURL)
        previewURL = try c.decodeIfPresent(String.self, forKey: .previewURL)
        let mediaType = try c.decodeIfPresent(String.self, forKey: .mediaType)
        isTV = try c.decodeIfPresent(Bool.self, forKey: .isTV) ?? (mediaType == "tv")
    }

    init(id: Int, title: String, overview: String, image: String?, date: String, isTV: Bool, source: String, officialURL: String?, previewURL: String?, score: Double = 0) {
        tmdbID = id; self.title = title; self.overview = overview; posterPath = image; backdropPath = image; voteAverage = score; releaseDate = date; self.isTV = isTV; self.source = source; self.officialURL = officialURL; self.previewURL = previewURL
    }

    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(tmdbID, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(overview, forKey: .overview)
        try c.encode(posterPath, forKey: .posterPath)
        try c.encode(backdropPath, forKey: .backdropPath)
        try c.encode(voteAverage, forKey: .voteAverage)
        try c.encode(releaseDate, forKey: .releaseDate)
        try c.encode(isTV, forKey: .isTV)
        try c.encode(source, forKey: .source)
        try c.encodeIfPresent(officialURL, forKey: .officialURL)
        try c.encodeIfPresent(previewURL, forKey: .previewURL)
    }

    var posterURL: URL? { posterPath.flatMap { URL(string: source == "tmdb" ? "https://image.tmdb.org/t/p/w500\($0)" : $0) } }
    var backdropURL: URL? { backdropPath.flatMap { URL(string: source == "tmdb" ? "https://image.tmdb.org/t/p/w780\($0)" : $0) } }
    var year: String { String(releaseDate.prefix(4)) }
}

struct Page: Codable { let results: [Movie] }

struct Video: Codable { let key: String; let site: String; let type: String }
struct VideoPage: Codable { let results: [Video] }

struct Shelf: Identifiable {
    let id = UUID()
    let title: String
    let path: String
    var isTV = false
    var query: [String: String] = [:]

    static let all: [Shelf] = [
        Shelf(title: "أفلام مختارة", path: "movie/popular"),
        Shelf(title: "أكشن", path: "discover/movie", query: ["with_genres": "28"]),
        Shelf(title: "خيال علمي", path: "discover/movie", query: ["with_genres": "878"]),
        Shelf(title: "مسلسلات", path: "tv/popular", isTV: true),
        Shelf(title: "أنمي", path: "discover/tv", isTV: true, query: ["with_original_language": "ja", "with_genres": "16"]),
        Shelf(title: "Midnight", path: "discover/movie", query: ["midnight": "true"])
    ]
}


enum TMDB {
    // ضع مفتاحك من https://www.themoviedb.org/settings/api (مجاني)
    static var apiKey: String { UserDefaults.standard.string(forKey: "tmdb_key") ?? "" }
    static let base = "https://api.themoviedb.org/3"
    static let language = "ar-SA"

    static func fetch(_ path: String, query: [String: String] = [:], isTV: Bool = false) async throws -> [Movie] {
        if apiKey.isEmpty || query["midnight"] == "true" {
            return try await PublicCatalog.fetch(path: path, query: query, isTV: isTV)
        }
        var comps = URLComponents(string: "\(base)/\(path)")!
        var items = [
            URLQueryItem(name: "api_key", value: apiKey),
            URLQueryItem(name: "language", value: language),
        ]
        items += query.map { URLQueryItem(name: $0.key, value: $0.value) }
        comps.queryItems = items
        guard !apiKey.isEmpty else { throw URLError(.userAuthenticationRequired) }
        let (data, response) = try await URLSession.shared.data(from: comps.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        var results = try JSONDecoder().decode(Page.self, from: data).results
        if isTV { results = results.map { var m = $0; m.isTV = true; return m } }
        return results.filter { $0.posterPath != nil }
    }

    static func search(_ text: String) async throws -> [Movie] {
        async let movies = fetch("search/movie", query: ["query": text, "include_adult": "false"])
        async let tv = fetch("search/tv", query: ["query": text, "include_adult": "false"], isTV: true)
        let (filmResults, tvResults) = try await (movies, tv)
        return filmResults + tvResults
    }

    static func trailerKey(for movie: Movie) async -> String? {
        guard movie.source == "tmdb", !apiKey.isEmpty else { return nil }
        let kind = movie.isTV ? "tv" : "movie"
        var comps = URLComponents(string: "\(base)/\(kind)/\(movie.tmdbID)/videos")!
        comps.queryItems = [URLQueryItem(name: "api_key", value: apiKey)]
        guard let (data, _) = try? await URLSession.shared.data(from: comps.url!),
              let page = try? JSONDecoder().decode(VideoPage.self, from: data) else { return nil }
        return page.results.first { $0.site == "YouTube" && $0.type == "Trailer" }?.key
    }

    static func similar(to movie: Movie) async -> [Movie] {
        guard movie.source == "tmdb", !apiKey.isEmpty else { return [] }
        let kind = movie.isTV ? "tv" : "movie"
        return (try? await fetch("\(kind)/\(movie.tmdbID)/similar", isTV: movie.isTV)) ?? []
    }
}


@MainActor
final class FavoritesStore: ObservableObject {
    @Published private(set) var items: [Movie] = []
    private let key = "favorites_v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([Movie].self, from: data) {
            items = saved
        }
    }

    func contains(_ m: Movie) -> Bool { items.contains { $0.id == m.id } }

    func toggle(_ m: Movie) {
        if let i = items.firstIndex(where: { $0.id == m.id }) { items.remove(at: i) }
        else { items.insert(m, at: 0) }
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var rows: [UUID: [Movie]] = [:]
    @Published var hero: Movie?
    @Published var loading = true
    @Published var error: String?

    func load() async {
        loading = true
        error = nil
        await withTaskGroup(of: (UUID, [Movie]).self) { group in
            for shelf in Shelf.all where shelf.title != "Midnight" {
                group.addTask {
                    let r = (try? await TMDB.fetch(shelf.path, query: shelf.query, isTV: shelf.isTV)) ?? []
                    return (shelf.id, r)
                }
            }
            for await (id, movies) in group { rows[id] = movies }
        }
        hero = rows[Shelf.all[0].id]?.first(where: { $0.backdropPath != nil })
        if rows.values.allSatisfy({ $0.isEmpty }) {
            error = "تعذر تحميل المكتبة. تحقق من الإنترنت واسحب للتحديث."
        }
        loading = false
    }
}

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var text = ""
    @Published var results: [Movie] = []
    private var task: Task<Void, Never>?

    func onChange() {
        task?.cancel()
        let q = text.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { results = []; return }
        task = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            let r = (try? await TMDB.search(q)) ?? []
            if !Task.isCancelled { results = r }
        }
    }
}


// MARK: - Poster card
struct PosterCard: View {
    let movie: Movie
    var width: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: movie.posterURL) { phase in
                switch phase {
                case .success(let img): img.resizable().scaledToFill()
                default: Rectangle().fill(Color.gray.opacity(0.25))
                }
            }
            .frame(width: width, height: width * 1.5)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(alignment: .topLeading) { RatingBadge(value: movie.voteAverage).padding(6) }

            Text(movie.title)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .frame(width: width, alignment: .leading)
        }
    }
}

struct RatingBadge: View {
    let value: Double
    var body: some View {
        if value > 0 {
            Label(String(format: "%.1f", value), systemImage: "star.fill")
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(.black.opacity(0.7), in: Capsule())
                .foregroundStyle(.yellow)
        }
    }
}

// MARK: - Home
struct HomeView: View {
    @StateObject private var vm = HomeViewModel()
    @AppStorage("tmdb_key") private var apiKey = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                if let hero = vm.hero { HeroView(movie: hero) }

                ForEach(Shelf.all.filter { $0.title != "Midnight" }) { shelf in
                    if let movies = vm.rows[shelf.id], !movies.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(shelf.title).font(.title3.bold()).padding(.horizontal)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 12) {
                                    ForEach(movies) { m in
                                        NavigationLink(destination: DetailView(movie: m)) { PosterCard(movie: m) }
                                            .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .overlay {
            if vm.loading && vm.rows.values.allSatisfy({ $0.isEmpty }) { ProgressView().scaleEffect(1.4) }
            if let e = vm.error {
                Text(e).multilineTextAlignment(.center).padding().foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Movienox")
        .task(id: apiKey) { await vm.load() }
        .refreshable { await vm.load() }
    }
}

struct HeroView: View {
    let movie: Movie
    var body: some View {
        NavigationLink(destination: DetailView(movie: movie)) {
            ZStack(alignment: .bottomLeading) {
                AsyncImage(url: movie.backdropURL) { phase in
                    if let img = phase.image { img.resizable().scaledToFill() }
                    else { Rectangle().fill(Color.gray.opacity(0.2)) }
                }
                .frame(height: 240).clipped()

                LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)

                VStack(alignment: .leading, spacing: 4) {
                    Text(movie.title).font(.title2.bold()).foregroundStyle(.white)
                    Text(movie.overview).font(.caption).lineLimit(2).foregroundStyle(.white.opacity(0.8))
                }
                .padding()
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Search
struct SearchView: View {
    @StateObject private var vm = SearchViewModel()
    private let cols = [GridItem(.adaptive(minimum: 105), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: cols, spacing: 16) {
                ForEach(vm.results) { m in
                    NavigationLink(destination: DetailView(movie: m)) { PosterCard(movie: m, width: 105) }
                        .buttonStyle(.plain)
                }
            }
            .padding()
        }
        .overlay {
            if vm.results.isEmpty {
                Label("ابحث عن فيلم أو مسلسل", systemImage: "magnifyingglass").foregroundColor(.secondary)
            }
        }
        .navigationTitle("بحث")
        .searchable(text: $vm.text, prompt: "اسم الفيلم أو المسلسل")
        .onChange(of: vm.text) { _ in vm.onChange() }
    }
}

// MARK: - Favorites
struct FavoritesView: View {
    @EnvironmentObject var favs: FavoritesStore
    private let cols = [GridItem(.adaptive(minimum: 105), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: cols, spacing: 16) {
                ForEach(favs.items) { m in
                    NavigationLink(destination: DetailView(movie: m)) { PosterCard(movie: m, width: 105) }
                        .buttonStyle(.plain)
                }
            }
            .padding()
        }
        .overlay {
            if favs.items.isEmpty {
                Label("المفضلة فاضية", systemImage: "heart").foregroundColor(.secondary)
            }
        }
        .navigationTitle("المفضلة")
    }
}

// MARK: - Detail
struct DetailView: View {
    let movie: Movie
    @EnvironmentObject var favs: FavoritesStore
    @Environment(\.openURL) private var openURL
    @State private var trailerKey: String?
    @State private var similar: [Movie] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AsyncImage(url: movie.backdropURL ?? movie.posterURL) { phase in
                    if let img = phase.image { img.resizable().scaledToFill() }
                    else { Rectangle().fill(Color.gray.opacity(0.2)) }
                }
                .frame(height: 220).clipped()

                VStack(alignment: .leading, spacing: 12) {
                    Text(movie.title).font(.title.bold())

                    HStack(spacing: 12) {
                        if !movie.year.isEmpty { Text(movie.year) }
                        Text(movie.isTV ? "مسلسل" : "فيلم")
                        Label(String(format: "%.1f", movie.voteAverage), systemImage: "star.fill")
                            .foregroundStyle(.yellow)
                    }
                    .font(.subheadline).foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        if let key = trailerKey {
                            Button {
                                if let url = URL(string: "https://www.youtube.com/watch?v=\(key)") { openURL(url) }
                            } label: {
                                Label("التريلر", systemImage: "play.fill").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent).tint(.green)
                        }
                        Button { favs.toggle(movie) } label: {
                            Label(favs.contains(movie) ? "في المفضلة" : "أضف للمفضلة",
                                  systemImage: favs.contains(movie) ? "heart.fill" : "heart")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    if let url = URL(string: movie.officialURL ?? "https://www.themoviedb.org/\(movie.isTV ? "tv" : "movie")/\(movie.tmdbID)/watch") {
                        Link(destination: url) { Label("خيارات المشاهدة الرسمية", systemImage: "play.tv") }
                    }
                    if let address = movie.previewURL, let url = URL(string: address) { Link(destination: url) { Label("معاينة رسمية", systemImage: "play.rectangle") } }
                    if movie.source == "apple" { Text("Artwork and previews provided courtesy of iTunes").font(.caption2) }
                    Text("التطبيق يعرض المعلومات والتريلر؛ لا يوفر نسخة كاملة من هذا العنوان.").font(.caption).foregroundColor(.secondary)
                    Text(movie.overview.isEmpty ? "لا يوجد وصف متاح." : movie.overview)
                        .font(.body).foregroundStyle(.secondary)
                }
                .padding(.horizontal)

                if !similar.isEmpty {
                    Text("مشابه").font(.title3.bold()).padding(.horizontal)
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 12) {
                            ForEach(similar) { m in
                                NavigationLink(destination: DetailView(movie: m)) { PosterCard(movie: m) }.buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            async let t = TMDB.trailerKey(for: movie)
            async let s = TMDB.similar(to: movie)
            trailerKey = await t
            similar = await s
        }
    }
}


@main
struct MovienoxApp: App {
    @StateObject private var favorites = FavoritesStore()
    var body: some Scene {
        WindowGroup { RootTabs().environmentObject(favorites).preferredColorScheme(.dark).environment(\.layoutDirection, .rightToLeft) }
    }
}
struct RootTabs: View {
    var body: some View {
        TabView {
            NavigationView { HomeView() }.navigationViewStyle(.stack).tabItem { Label("الرئيسية", systemImage: "house.fill") }
            NavigationView { CatalogView() }.navigationViewStyle(.stack).tabItem { Label("الأقسام", systemImage: "film") }
            NavigationView { SearchView() }.navigationViewStyle(.stack).tabItem { Label("بحث", systemImage: "magnifyingglass") }
            NavigationView { FavoritesView() }.navigationViewStyle(.stack).tabItem { Label("المفضلة", systemImage: "heart.fill") }
            NavigationView { SettingsView() }.navigationViewStyle(.stack).tabItem { Label("المزيد", systemImage: "gearshape") }
        }.tint(.green)
    }
}
struct CatalogView: View {
    var body: some View {
        List {
            ForEach(Shelf.all) { shelf in
                if shelf.title == "Midnight" { NavigationLink("Midnight • 18+", destination: MidnightView(shelf: shelf)) }
                else { NavigationLink(shelf.title, destination: ShelfView(shelf: shelf)) }
            }
        }.navigationTitle("الأقسام")
    }
}
struct ShelfView: View {
    let shelf: Shelf
    @State private var movies: [Movie] = []
    @State private var message = "جاري التحميل..."
    var body: some View {
        ScrollView {
            if movies.isEmpty { Text(message).padding() }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))]) {
                ForEach(movies) { movie in NavigationLink(destination: DetailView(movie: movie)) { PosterCard(movie: movie, width: 110) }.buttonStyle(.plain) }
            }.padding()
        }.navigationTitle(shelf.title).task {
            do { movies = try await TMDB.fetch(shelf.path, query: shelf.query, isTV: shelf.isTV); message = "لا توجد نتائج" }
            catch { message = "تعذر التحميل. تحقق من الإنترنت ثم أعد المحاولة." }
        }
    }
}
struct SettingsView: View {
    @AppStorage("tmdb_key") private var key = ""
    @State private var draft = ""
    @State private var address = ""
    @State private var player: AVPlayer?
    @State private var error = ""
    var body: some View {
        Form {
            Section(header: Text("مكتبة TMDB")) {
                SecureField("API key v3", text: $draft).autocapitalization(.none).disableAutocorrection(true)
                Button("حفظ المفتاح") { key = draft.trimmingCharacters(in: .whitespacesAndNewlines) }
                Text(key.isEmpty ? "المكتبة المجانية تعمل دون مفتاح" : "تم حفظ مفتاح على الجهاز")
                Link("الحصول على مفتاح TMDB", destination: URL(string: "https://www.themoviedb.org/settings/api")!)
                Text("This product uses the TMDB API but is not endorsed or certified by TMDB.").font(.caption)
            }
            Section(header: Text("مشغل فيديو — مصدر مصرح به")) {
                TextField("HTTPS MP4 / HLS", text: $address).keyboardType(.URL).autocapitalization(.none).disableAutocorrection(true)
                Button("تشغيل") {
                    guard let url = URL(string: address), url.scheme == "https", url.host != nil else { error = "أدخل رابط HTTPS صالحاً"; return }
                    player?.pause(); player = AVPlayer(url: url); player?.play(); error = ""
                }
                if !error.isEmpty { Text(error) }
                if let player = player { VideoPlayer(player: player).frame(height: 230) }
            }
        }.navigationTitle("الإعدادات").onAppear { draft = key }.onDisappear { player?.pause() }
    }
}

struct MidnightView: View {
    let shelf: Shelf
    @State private var allowed = false
    var body: some View {
        if allowed { ShelfView(shelf: shelf) }
        else {
            VStack(spacing: 20) {
                Image(systemName: "moon.stars.fill").font(.system(size: 50)).foregroundColor(.green)
                Text("Midnight • 18+").font(.largeTitle.bold())
                Text("قسم للأفلام السينمائية ذات التصنيف العمري المرتفع. لا يتضمن مصادر إباحية أو بثاً غير مرخص.").multilineTextAlignment(.center)
                Button("عمري 18 عاماً أو أكثر") { allowed = true }.buttonStyle(.borderedProminent)
            }.padding().navigationTitle("Midnight")
        }
    }
}

enum PublicCatalog {
    struct ApplePage: Decodable { let results: [AppleItem] }
    struct AppleItem: Decodable {
        let trackId: Int?; let collectionId: Int?; let trackName: String?; let collectionName: String?
        let longDescription: String?; let shortDescription: String?; let artworkUrl100: String?
        let releaseDate: String?; let trackViewUrl: String?; let collectionViewUrl: String?
        let previewUrl: String?; let contentAdvisoryRating: String?
    }
    struct AnimePage: Decodable { let data: [AnimeItem] }
    struct AnimeItem: Decodable {
        struct Images: Decodable { struct JPG: Decodable { let large_image_url: String?; let image_url: String? }; let jpg: JPG }
        let mal_id: Int; let title: String; let synopsis: String?; let images: Images; let year: Int?; let score: Double?; let url: String; let rating: String?
    }
    static func request<T: Decodable>(_ address: String, _ items: [URLQueryItem], as type: T.Type) async throws -> T {
        var c = URLComponents(string: address)!; c.queryItems = items
        let (data, response) = try await URLSession.shared.data(from: c.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(type, from: data)
    }
    static func fetch(path: String, query: [String:String], isTV: Bool) async throws -> [Movie] {
        if query["with_original_language"] == "ja" {
            let page = try await request("https://api.jikan.moe/v4/top/anime", [.init(name: "sfw", value: "true"), .init(name: "limit", value: "25")], as: AnimePage.self)
            return page.data.filter { $0.rating?.hasPrefix("Rx") != true && $0.rating?.hasPrefix("R+") != true }.map { a in
                Movie(id: a.mal_id, title: a.title, overview: a.synopsis ?? "", image: a.images.jpg.large_image_url ?? a.images.jpg.image_url, date: a.year.map { String($0) } ?? "", isTV: true, source: "jikan", officialURL: a.url, previewURL: nil, score: a.score ?? 0)
            }
        }
        let midnight = query["midnight"] == "true"
        let term = query["query"] ?? (midnight ? "thriller" : (isTV ? "drama" : (query["with_genres"] == "28" ? "action" : query["with_genres"] == "878" ? "science fiction" : "adventure")))
        let page = try await request("https://itunes.apple.com/search", [.init(name: "term", value: term), .init(name: "country", value: "US"), .init(name: "media", value: isTV ? "tvShow" : "movie"), .init(name: "entity", value: isTV ? "tvSeason" : "movie"), .init(name: "limit", value: "50"), .init(name: "explicit", value: midnight ? "Yes" : "No")], as: ApplePage.self)
        var seen = Set<Int>()
        return page.results.compactMap { a in
            let rating = a.contentAdvisoryRating ?? ""
            if midnight && !["R", "NC-17", "18+"].contains(rating) { return nil }
            if !midnight && ["NC-17", "18+"].contains(rating) { return nil }
            guard let id = a.trackId ?? a.collectionId, seen.insert(id).inserted, let title = a.trackName ?? a.collectionName, let image = a.artworkUrl100 else { return nil }
            return Movie(id: id, title: title, overview: a.longDescription ?? a.shortDescription ?? "", image: image, date: a.releaseDate ?? "", isTV: isTV, source: "apple", officialURL: a.trackViewUrl ?? a.collectionViewUrl, previewURL: a.previewUrl)
        }
    }
}
