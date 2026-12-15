
import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

private let pink = Color(red: 1.0, green: 0.12, blue: 0.48)
private let dark = Color(red: 0.055, green: 0.035, blue: 0.06)

struct ContentView: View {
    @State private var tracks: [URL] = []
    @State private var currentIndex = 0
    @State private var player: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var showImporter = false
    @State private var selectedTab = "HOME"
    @State private var favorites: Set<String> = []
    @State private var shuffle = false
    @State private var repeatTrack = false

    private var currentTrack: URL? {
        tracks.indices.contains(currentIndex) ? tracks[currentIndex] : nil
    }

    private var trackName: String {
        currentTrack?.deletingPathExtension().lastPathComponent ?? "NO MUSIC YET"
    }

    var body: some View {
        ZStack {
            Checkerboard()
            dark.opacity(0.88).ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    if selectedTab == "HOME" {
                        homeScreen
                    } else if selectedTab == "LIBRARY" {
                        libraryScreen
                    } else {
                        favoritesScreen
                    }
                }

                bottomBar
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Image("mascot")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 105, height: 145)
                        .allowsHitTesting(false)
                }
                .padding(.trailing, 5)
                .padding(.bottom, 58)
            }
            .ignoresSafeArea(.keyboard)
        }
        .preferredColorScheme(.dark)
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            importTracks(result)
        }
        .onAppear {
            loadLibrary()
            loadFavorites()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("EMOVISION ☆")
                    .font(.system(size: 25, weight: .black))
                    .tracking(2)
                    .foregroundColor(.white)

                Text("music player ♡")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(3)
                    .foregroundColor(pink)
            }

            Spacer()

            Button(action: { showImporter = true }) {
                Image(systemName: "plus")
                    .font(.system(size: 19, weight: .black))
                    .foregroundColor(.black)
                    .frame(width: 43, height: 43)
                    .background(pink)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 18)
    }

    private var homeScreen: some View {
        VStack(spacing: 19) {
            artwork

            VStack(spacing: 5) {
                Text(trackName)
                    .font(.system(size: 21, weight: .black))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text(currentTrack == nil ? "ADD YOUR FIRST SONG" : "YOUR MUSIC. YOUR WORLD.")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(3)
                    .foregroundColor(pink)
            }

            playerControls

            HStack {
                Text("UP NEXT")
                    .font(.system(size: 15, weight: .black))
                    .tracking(2)
                    .foregroundColor(.white)

                Spacer()

                Text("\(tracks.count) TRACKS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(pink)
            }
            .padding(.top, 8)

            if tracks.isEmpty {
                Text("YOUR PLAYLIST IS EMPTY ♡")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.vertical, 24)
            } else {
                ForEach(Array(tracks.enumerated()), id: \.element) { index, url in
                    trackRow(url, index: index)
                }
            }

            Button {
                showImporter = true
            } label: {
                Label("ADD YOUR MUSIC", systemImage: "plus")
                    .font(.system(size: 13, weight: .black))
                    .tracking(2)
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(pink)
                    .cornerRadius(12)
            }
            .padding(.top, 5)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 25)
    }

    private var artwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(pink, lineWidth: 3)
                )

            VStack(spacing: 12) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 24))
                    .foregroundColor(pink)

                Image(systemName: "music.note")
                    .font(.system(size: 75, weight: .black))
                    .foregroundColor(pink)

                Text("EMOVISION")
                    .font(.system(size: 17, weight: .black))
                    .tracking(5)
                    .foregroundColor(.white)

                Text("PLAY IT LOUD ♡")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(3)
                    .foregroundColor(pink)
            }
        }
        .frame(height: 270)
        .shadow(color: pink.opacity(0.35), radius: 13)
    }

    private var playerControls: some View {
        VStack(spacing: 13) {
            if let player = player {
                VStack(spacing: 5) {
                    Slider(
                        value: Binding(
                            get: { player.currentTime },
                            set: { player.currentTime = $0 }
                        ),
                        in: 0...max(player.duration, 0.1)
                    )
                    .tint(pink)

                    HStack {
                        Text(timeString(player.currentTime))
                        Spacer()
                        Text(timeString(player.duration))
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.65))
                }
            }

            HStack(spacing: 30) {
                Button {
                    shuffle.toggle()
                } label: {
                    Image(systemName: "shuffle")
                        .foregroundColor(shuffle ? pink : .white)
                }

                Button(action: previousTrack) {
                    Image(systemName: "backward.end.fill")
                        .foregroundColor(.white)
                }

                Button(action: togglePlayback) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 27, weight: .black))
                        .foregroundColor(.black)
                        .frame(width: 68, height: 68)
                        .background(pink)
                        .clipShape(Circle())
                }

                Button(action: nextTrack) {
                    Image(systemName: "forward.end.fill")
                        .foregroundColor(.white)
                }

                Button {
                    repeatTrack.toggle()
                } label: {
                    Image(systemName: "repeat")
                        .foregroundColor(repeatTrack ? pink : .white)
                }
            }
            .font(.system(size: 20, weight: .bold))
        }
    }

    private var libraryScreen: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("MY LIBRARY ♡")

            Button {
                showImporter = true
            } label: {
                Label("IMPORT MUSIC", systemImage: "plus")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(pink)
                    .cornerRadius(12)
            }

            ForEach(Array(tracks.enumerated()), id: \.element) { index, url in
                trackRow(url, index: index)
            }
        }
        .padding(20)
    }

    private var favoritesScreen: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("FAVORITES ♡")

            let favoriteTracks = tracks.filter {
                favorites.contains($0.lastPathComponent)
            }

            if favoriteTracks.isEmpty {
                Text("NO FAVORITES YET")
                    .foregroundColor(.white.opacity(0.6))
                    .font(.system(size: 12, weight: .bold))
                    .padding(.top, 25)
            } else {
                ForEach(favoriteTracks, id: \.self) { url in
                    if let index = tracks.firstIndex(of: url) {
                        trackRow(url, index: index)
                    }
                }
            }
        }
        .padding(20)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 20, weight: .black))
            .tracking(2)
            .foregroundColor(.white)
    }

    private func trackRow(_ url: URL, index: Int) -> some View {
        HStack(spacing: 12) {
            Button {
                currentIndex = index
                playTrack()
            } label: {
                Image(systemName: currentIndex == index && isPlaying
                      ? "pause.fill" : "play.fill")
                    .foregroundColor(pink)
                    .frame(width: 30)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(url.deletingPathExtension().lastPathComponent)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text("EMOVISION PLAYLIST")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1)
                    .foregroundColor(pink)
            }

            Spacer()

            Button {
                toggleFavorite(url)
            } label: {
                Image(systemName: favorites.contains(url.lastPathComponent)
                      ? "heart.fill" : "heart")
                    .foregroundColor(pink)
            }
        }
        .padding(12)
        .background(Color.black.opacity(0.65))
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(pink.opacity(0.35), lineWidth: 1)
        )
        .cornerRadius(9)
    }

    private var bottomBar: some View {
        HStack {
            tabButton("HOME", icon: "house.fill")
            Spacer()
            tabButton("LIBRARY", icon: "music.note.list")
            Spacer()
            tabButton("FAVORITES", icon: "heart.fill")
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 13)
        .background(Color.black)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(pink)
                .frame(height: 1)
        }
    }

    private func tabButton(_ name: String, icon: String) -> some View {
        Button {
            selectedTab = name
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                Text(name)
                    .font(.system(size: 8, weight: .black))
                    .tracking(1)
            }
            .foregroundColor(selectedTab == name ? pink : .white.opacity(0.55))
        }
    }

    private func importTracks(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }

        let manager = FileManager.default
        let documents = manager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            let destination = documents.appendingPathComponent(
                UUID().uuidString + "." + url.pathExtension
            )

            do {
                try manager.copyItem(at: url, to: destination)
                tracks.append(destination)
            } catch {
                print("Import error: \(error)")
            }
        }

        saveLibrary()

        if player == nil && !tracks.isEmpty {
            currentIndex = tracks.count - urls.count
            if currentIndex < 0 { currentIndex = 0 }
            playTrack()
        }
    }

    private func loadLibrary() {
        let documents = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        do {
            tracks = try FileManager.default.contentsOfDirectory(
                at: documents,
                includingPropertiesForKeys: nil
            ).filter {
                ["mp3", "m4a", "wav", "aiff", "aac", "caf"]
                    .contains($0.pathExtension.lowercased())
            }.sorted {
                $0.lastPathComponent < $1.lastPathComponent
            }
        } catch {
            print("Library error: \(error)")
        }
    }

    private func saveLibrary() {
        // Музыка хранится в Documents, поэтому список
        // автоматически восстанавливается при запуске.
    }

    private func loadFavorites() {
        favorites = Set(
            UserDefaults.standard.stringArray(forKey: "emovisionFavorites") ?? []
        )
    }

    private func toggleFavorite(_ url: URL) {
        let name = url.lastPathComponent

        if favorites.contains(name) {
            favorites.remove(name)
        } else {
            favorites.insert(name)
        }

        UserDefaults.standard.set(
            Array(favorites),
            forKey: "emovisionFavorites"
        )
    }

    private func playTrack() {
        guard tracks.indices.contains(currentIndex) else { return }

        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)

            player?.stop()
            player = try AVAudioPlayer(contentsOf: tracks[currentIndex])
            player?.prepareToPlay()
            isPlaying = player?.play() ?? false
        } catch {
            isPlaying = false
            print("Playback error: \(error)")
        }
    }

    private func togglePlayback() {
        guard !tracks.isEmpty else {
            showImporter = true
            return
        }

        if isPlaying {
            player?.pause()
            isPlaying = false
        } else if player != nil {
            isPlaying = player?.play() ?? false
        } else {
            playTrack()
        }
    }

    private func nextTrack() {
        guard !tracks.isEmpty else { return }

        if shuffle && tracks.count > 1 {
            var next = currentIndex
            while next == currentIndex {
                next = Int.random(in: 0..<tracks.count)
            }
            currentIndex = next
        } else {
            currentIndex = (currentIndex + 1) % tracks.count
        }

        playTrack()
    }

    private func previousTrack() {
        guard !tracks.isEmpty else { return }
        currentIndex = (currentIndex - 1 + tracks.count) % tracks.count
        playTrack()
    }

    private func timeString(_ time: Double) -> String {
        let seconds = max(0, Int(time))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct Checkerboard: View {
    var body: some View {
        Canvas { context, size in
            let tile: CGFloat = 30
            let columns = Int(ceil(size.width / tile))
            let rows = Int(ceil(size.height / tile))

            for row in 0..<rows {
                for col in 0..<columns {
                    let rect = CGRect(
                        x: CGFloat(col) * tile,
                        y: CGFloat(row) * tile,
                        width: tile,
                        height: tile
                    )

                    let color = (row + col).isMultiple(of: 2)
                        ? pink : Color.black

                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .ignoresSafeArea()
    }
}
