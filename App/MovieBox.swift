import SwiftUI
import AVKit

struct Film: Identifiable, Hashable {
    var id: String { title }
    let title: String
    let category: String
    let year: String
    let detail: String
    let url: String
    let icon: String
}

let library: [Film] = [
    Film(title: "Big Buck Bunny", category: "Movies", year: "2008", detail: "Animated short by Blender Foundation • CC BY 3.0", url: "https://storage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4", icon: "hare.fill"),
    Film(title: "Sintel", category: "Movies", year: "2010", detail: "Fantasy animated short by Blender Foundation • CC BY 3.0", url: "https://storage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4", icon: "flame.fill"),
    Film(title: "Tears of Steel", category: "Midnight", year: "2012", detail: "Science-fiction short by Blender Foundation • CC BY 3.0", url: "https://storage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4", icon: "moon.stars.fill")
]

@main struct MovienoxApp: App {
    var body: some Scene { WindowGroup { HomeView().preferredColorScheme(.dark) } }
}

struct HomeView: View {
    @State private var tab = "Home"
    @State private var query = ""
    @State private var selected: Film?
    @AppStorage("movienox.favorites") private var favorites = ""
    @AppStorage("movienox.history") private var history = ""
    private let categories = ["Home", "Movies", "TV Shows", "Anime", "Midnight", "Favorites", "History"]
    private var favoriteSet: Set<String> { Set(favorites.split(separator: "|").map(String.init)) }
    private var visible: [Film] {
        library.filter { film in
            (tab == "Home" || (tab == "Favorites" ? favoriteSet.contains(film.id) : tab == "History" ? history.split(separator: "|").contains(Substring(film.id)) : film.category == tab)) && (query.isEmpty || film.title.localizedCaseInsensitiveContains(query))
        }
    }
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack { Text("M").font(.system(size: 34, weight: .black)).foregroundColor(.purple); Text("MOVIENOX").font(.title2.bold()); Spacer(); Image(systemName: "film.stack") }
                    TextField("Search / بحث", text: $query).padding(12).background(Color.white.opacity(0.08)).cornerRadius(12)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { ForEach(categories, id: \.self) { item in Button { tab = item; query = "" } label: { Text(item).font(.subheadline.bold()).padding(.horizontal, 15).padding(.vertical, 10).background(tab == item ? Color.purple : Color.white.opacity(0.08)).cornerRadius(20) }.buttonStyle(.plain) } }
                    }
                    if tab == "Home" && query.isEmpty {
                        Button { selected = library.first } label: {
                            ZStack(alignment: .bottomLeading) {
                                RoundedRectangle(cornerRadius: 20).fill(LinearGradient(colors: [.purple.opacity(0.65), .black], startPoint: .topTrailing, endPoint: .bottomLeading)).frame(height: 195)
                                VStack(alignment: .leading, spacing: 8) { Image(systemName: "film").font(.largeTitle); Text("Free cinema").font(.largeTitle.bold()); Text("Watch licensed independent films").font(.caption); Label("Play", systemImage: "play.fill").font(.headline) }.padding(20)
                            }
                        }.buttonStyle(.plain)
                    }
                    Text(tab == "Home" ? "Featured" : tab).font(.title2.bold())
                    if visible.isEmpty { Text("لا يوجد محتوى متاح حالياً في هذا القسم.").foregroundColor(.secondary).padding(.vertical, 35) }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        ForEach(visible) { film in
                            VStack(alignment: .leading, spacing: 8) {
                                Button { selected = film } label: {
                                    VStack(spacing: 12) { Image(systemName: film.icon).font(.system(size: 48)); Image(systemName: "play.circle.fill").font(.title2) }.frame(maxWidth: .infinity).frame(height: 175).background(LinearGradient(colors: [.purple.opacity(0.4), Color(white: 0.12)], startPoint: .top, endPoint: .bottom)).cornerRadius(14)
                                }.buttonStyle(.plain)
                                Text(film.title).font(.headline).lineLimit(2)
                                HStack { Text(film.year).font(.caption).foregroundColor(.secondary); Spacer(); Button { var set = favoriteSet; if set.contains(film.id) { set.remove(film.id) } else { set.insert(film.id) }; favorites = set.sorted().joined(separator: "|") } label: { Image(systemName: favoriteSet.contains(film.id) ? "heart.fill" : "heart").foregroundColor(.purple) }.buttonStyle(.plain) }
                            }
                        }
                    }
                    Text("Free licensed sample library • Blender Foundation").font(.caption).foregroundColor(.secondary)
                }.padding(18)
            }.background(Color.black.ignoresSafeArea()).navigationBarHidden(true)
        }.navigationViewStyle(StackNavigationViewStyle()).sheet(item: $selected) { film in
            WatchView(film: film).onAppear { var items = history.split(separator: "|").map(String.init); items.removeAll { $0 == film.id }; items.insert(film.id, at: 0); history = items.joined(separator: "|") }
        }
    }
}

struct WatchView: View {
    let film: Film
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var observer: Any?
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack { Text(film.title).font(.title.bold()); Spacer(); Button("Close") { dismiss() } }
            if let player = player { VideoPlayer(player: player).frame(minHeight: 230) } else { ProgressView().frame(height: 230) }
            Text(film.detail).foregroundColor(.secondary)
            Link("Blender Studio – Open Movies", destination: URL(string: "https://studio.blender.org/films/")!)
            Spacer()
        }.padding().onAppear {
            guard let url = URL(string: film.url) else { return }
            let p = AVPlayer(url: url)
            player = p
            let key = "movienox.position." + film.id
            let seconds = UserDefaults.standard.double(forKey: key)
            if seconds > 0 { p.seek(to: CMTime(seconds: seconds, preferredTimescale: 600)) }
            observer = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 5, preferredTimescale: 600), queue: .main) { time in if time.seconds.isFinite { UserDefaults.standard.set(time.seconds, forKey: key) } }
            p.play()
        }.onDisappear { if let token = observer { player?.removeTimeObserver(token) }; observer = nil; player?.pause(); player = nil }
    }
}
