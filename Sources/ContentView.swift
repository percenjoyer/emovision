
import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import Combine

struct ContentView: View {
    @State private var tracks: [URL] = []
    @State private var currentIndex = 0
    @State private var player: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var showImporter = false
    @State private var selectedTab = 0
    @State private var isShuffle = false
    @State private var isRepeat = false
    @State private var favorites: Set<String> = []
    @State private var currentTime: Double = 0

    private let pink = Color(red: 1.0, green: 0.12, blue: 0.48)
    private let darkPink = Color(red: 0.42, green: 0.02, blue: 0.19)

    private var currentTrack: URL? {
        tracks.indices.contains(currentIndex) ? tracks[currentIndex] : nil
    }

    private var trackName: String {
        currentTrack?.deletingPathExtension().lastPathComponent ?? "will u come with me?"
    }

    private var duration: Double {
        player?.duration ?? 0
    }

    private var isFavorite: Bool {
        guard let track = currentTrack else { return false }
        return favorites.contains(track.lastPathComponent)
    }

    var body: some View {
        ZStack {
            CheckerboardBackground()

            LinearGradient(
                colors: [.black.opacity(0.82), .black.opacity(0.58), .black.opacity(0.9)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 17) {
                    header

                    if selectedTab == 0 {
                        playerScreen
                    } else if selectedTab == 1 {
                        libraryScreen
                    } else {
                        favoritesScreen
                    }

                    bottomNavigation
                }
                .padding(.horizontal, 19)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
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
            loadSavedTracks()
        }
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in
            guard let player = player else { return }
            currentTime = player.currentTime
            if !player.isPlaying && isPlaying {
                isPlaying = false
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text("EMOVISION")
                        .font(.system(size: 25, weight: .black, design: .rounded))
                        .tracking(2)
                    Text("☆")
                        .font(.system(size: 23, weight: .black))
                        .foregroundColor(pink)
                }
                Text("MUSIC PLAYER ♡")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(4)
                    .foregroundColor(pink)
            }

            Spacer()

            Button {
                showImporter = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(.black)
                    .frame(width: 38, height: 38)
                    .background(pink)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1))
            }

            Button {
                isShuffle.toggle()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.black.opacity(0.7))
                    .overlay(Circle().stroke(pink, lineWidth: 1.5))
                    .clipShape(Circle())
            }
        }
        .foregroundColor(.white)
        .padding(.bottom, 4)
    }

    private var playerScreen: some View {
        VStack(spacing: 15) {
            ZStack(alignment: .topLeading) {
                albumArtwork
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)

                Text("♡  EMO / 4EVER")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .tracking(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(pink)
                    .foregroundColor(.black)
                    .rotationEffect(.degrees(-5))
                    .offset(x: 9, y: 10)

                Text("★")
                    .font(.system(size: 28))
                    .foregroundColor(pink)
                    .rotationEffect(.degrees(15))
                    .offset(x: 12, y: 185)
            }
            .padding(.horizontal, 8)

            VStack(spacing: 5) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trackName)
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        Text(currentTrack == nil ? "BONES • YOUR MUSIC" : "LOCAL FILE • EMOVISION")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(2)
                            .foregroundColor(pink)
                    }

                    Spacer()

                    Button {
                        toggleFavorite()
                    } label: {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 23, weight: .bold))
                            .foregroundColor(pink)
                    }
                }

                VStack(spacing: 5) {
                    Slider(
                        value: Binding(
                            get: { min(currentTime, max(duration, 0.01)) },
                            set: { newValue in
                                currentTime = newValue
                                player?.currentTime = newValue
                            }
                        ),
                        in: 0...max(duration, 0.01)
                    )
                    .tint(pink)

                    HStack {
                        Text(timeString(currentTime))
                        Spacer()
                        Text(timeString(duration))
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.7))
                }
            }

            HStack(spacing: 0) {
                controlButton("shuffle", active: isShuffle) {
                    isShuffle.toggle()
                }

                Spacer()

                controlButton("backward.end.fill") {
                    previousTrack()
                }

                Spacer()

                Button {
                    togglePlayback()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 27, weight: .black))
                        .foregroundColor(.black)
                        .offset(x: isPlaying ? 0 : 2)
                        .frame(width: 67, height: 67)
                        .background(pink)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 2))
                        .shadow(color: pink.opacity(0.55), radius: 13)
                }

                Spacer()

                controlButton("forward.end.fill") {
                    nextTrack()
                }

                Spacer()

                controlButton("repeat", active: isRepeat) {
                    isRepeat.toggle()
                }
            }
            .padding(.horizontal, 7)

            HStack {
                Text("UP NEXT")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .tracking(3)
                    .foregroundColor(.white)

                Spacer()

                Text("\(tracks.count) TRACKS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(pink)
            }
            .padding(.top, 3)

            playlistPreview

            mascotFooter
        }
    }

    private var albumArtwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 17)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.20, green: 0.01, blue: 0.09), .black, darkPink],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(pink.opacity(0.12))
                .frame(width: 190, height: 190)
                .blur(radius: 18)

            VStack(spacing: 5) {
                Text("EMO")
                    .font(.system(size: 52, weight: .black, design: .rounded))
                    .tracking(-2)
                    .foregroundColor(.white)

                Text("VISION")
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .tracking(5)
                    .foregroundColor(pink)

                Text("★ LOST IN THE MUSIC ★")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .tracking(2)
                    .foregroundColor(.white.opacity(0.8))
            }

            VStack {
                HStack {
                    Text("VOL. 01")
                    Spacer()
                    Text("♡")
                }
                Spacer()
                HStack {
                    Text("UNDERGROUND")
                    Spacer()
                    Text("EST. 2026")
                }
            }
            .font(.system(size: 8, weight: .black, design: .monospaced))
            .tracking(1)
            .foregroundColor(pink)
            .padding(15)

            Text("✶")
                .font(.system(size: 42))
                .foregroundColor(.white.opacity(0.8))
                .offset(x: -82, y: -70)

            Text("✕")
                .font(.system(size: 30, weight: .black))
                .foregroundColor(pink)
                .offset(x: 95, y: 75)
        }
        .clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(
            RoundedRectangle(cornerRadius: 17)
                .stroke(pink, lineWidth: 2.5)
        )
        .shadow(color: pink.opacity(0.3), radius: 15)
    }

    private var playlistPreview: some View {
        VStack(spacing: 0) {
            if tracks.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 20))
                        .foregroundColor(pink)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("YOUR PLAYLIST IS EMPTY")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                        Text("Tap + to add your songs")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer()
                    Image(systemName: "plus")
                        .foregroundColor(pink)
                }
                .padding(12)
            } else {
                ForEach(Array(tracks.prefix(3).enumerated()), id: \.offset) { index, track in
                    trackRow(track, index: index)
                    if index < min(tracks.count, 3) - 1 {
                        Rectangle()
                            .fill(pink.opacity(0.25))
                            .frame(height: 1)
                            .padding(.leading, 42)
                    }
                }
            }
        }
        .background(Color.black.opacity(0.72))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(pink.opacity(0.65), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var mascotFooter: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 3) {
                Text("DARKNESS NEVER SOUNDED SO GOOD")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .tracking(1)
                    .foregroundColor(pink)
                Text("made for the ones who feel too much ♡")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
            }

            Spacer(minLength: 95)

            Image("mascot")
                .resizable()
                .scaledToFit()
                .frame(width: 112, height: 145)
                .shadow(color: pink.opacity(0.25), radius: 8)
                .accessibilityLabel("EMOVISION mascot")
        }
        .frame(maxWidth: .infinity, alignment: .bottom)
        .padding(.top, 1)
    }

    private var libraryScreen: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("YOUR LIBRARY", subtitle: "ALL YOUR EMO ANTHEMS")

            Button {
                showImporter = true
            } label: {
                Label("ADD MUSIC", systemImage: "plus")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(pink)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if tracks.isEmpty {
                emptyMessage("NO TRACKS YET", detail: "Import audio files from Files.")
            } else {
                ForEach(Array(tracks.enumerated()), id: \.offset) { index, track in
                    trackRow(track, index: index)
                }
            }

            mascotFooter
        }
    }

    private var favoritesScreen: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("FAVORITES ♡", subtitle: "YOUR MOST PLAYED FEELINGS")

            let favoriteTracks = tracks.filter { favorites.contains($0.lastPathComponent) }

            if favoriteTracks.isEmpty {
                emptyMessage("NOTHING SAVED YET", detail: "Tap the heart on a track to save it.")
            } else {
                ForEach(favoriteTracks, id: \.lastPathComponent) { track in
                    if let index = tracks.firstIndex(of: track) {
                        trackRow(track, index: index)
                    }
                }
            }

            mascotFooter
        }
    }

    private var bottomNavigation: some View {
        HStack(spacing: 0) {
            navigationButton("house.fill", title: "HOME", index: 0)
            navigationButton("music.note.list", title: "LIBRARY", index: 1)
            navigationButton("heart.fill", title: "LIKED", index: 2)
        }
        .padding(.vertical, 11)
        .background(Color.black.opacity(0.9))
        .overlay(alignment: .top) {
            Rectangle().fill(pink).frame(height: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func navigationButton(_ symbol: String, title: String, index: Int) -> some View {
        Button {
            selectedTab = index
        } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .bold))
                Text(title)
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .tracking(1)
            }
            .foregroundColor(selectedTab == index ? pink : .white.opacity(0.55))
            .frame(maxWidth: .infinity)
        }
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .tracking(2)
                .foregroundColor(.white)
            Text(subtitle)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundColor(pink)
        }
        .padding(.vertical, 10)
    }

    private func emptyMessage(_ title: String, detail: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: "headphones")
                .font(.system(size: 34))
                .foregroundColor(pink)
            Text(title)
                .font(.system(size: 12, weight: .black, design: .monospaced))
                .foregroundColor(.white)
            Text(detail)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 45)
        .background(Color.black.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func trackRow(_ track: URL, index: Int) -> some View {
        Button {
            currentIndex = index
            playTrack()
            selectedTab = 0
        } label: {
            HStack(spacing: 11) {
                Text(String(format: "%02d", index + 1))
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(pink)
                    .frame(width: 25)

                Image(systemName: currentIndex == index && isPlaying ? "waveform" : "music.note")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(currentIndex == index ? pink : .white.opacity(0.7))

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.deletingPathExtension().lastPathComponent)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(currentIndex == index ? "NOW PLAYING" : "LOCAL AUDIO")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundColor(pink.opacity(0.8))
                }

                Spacer()

                if currentIndex == index && isPlaying {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundColor(pink)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func controlButton(
        _ symbol: String,
        active: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(active ? pink : .white)
                .frame(width: 34, height: 42)
        }
    }

    private func timeString(_ time: Double) -> String {
        guard time.isFinite else { return "0:00" }
        let seconds = max(0, Int(time))
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }

    private func importTracks(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }

        let manager = FileManager.default
        let documents = manager.urls(for: .documentDirectory, in: .userDomainMask)[0]

        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access { url.stopAccessingSecurityScopedResource() }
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

        if !tracks.isEmpty && player == nil {
            currentIndex = tracks.count - urls.count
            playTrack()
        }
    }

    private func loadSavedTracks() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

        do {
            let files = try FileManager.default.contentsOfDirectory(
                at: documents,
                includingPropertiesForKeys: nil
            )
            tracks = files.filter {
                ["mp3", "m4a", "wav", "aiff", "caf"].contains($0.pathExtension.lowercased())
            }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            print("Library loading error: \(error)")
        }
    }

    private func playTrack() {
        guard tracks.indices.contains(currentIndex) else { return }

        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)

            player = try AVAudioPlayer(contentsOf: tracks[currentIndex])
            player?.prepareToPlay()
            player?.play()
            currentTime = 0
            isPlaying = true
        } catch {
            isPlaying = false
            print("Playback error: \(error)")
        }
    }

    private func togglePlayback() {
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else if let player = player {
            player.play()
            isPlaying = true
        } else {
            playTrack()
        }
    }

    private func nextTrack() {
        guard !tracks.isEmpty else { return }

        if isShuffle && tracks.count > 1 {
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
        if currentTime > 3 {
            player?.currentTime = 0
            currentTime = 0
            return
        }
        currentIndex = (currentIndex - 1 + tracks.count) % tracks.count
        playTrack()
    }

    private func toggleFavorite() {
        guard let track = currentTrack else { return }
        let name = track.lastPathComponent
        if favorites.contains(name) {
            favorites.remove(name)
        } else {
            favorites.insert(name)
        }
    }
}

struct CheckerboardBackground: View {
    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let tile: CGFloat = 29
                let columns = Int(ceil(size.width / tile))
                let rows = Int(ceil(size.height / tile))

                for row in 0..<rows {
                    for column in 0..<columns {
                        let rect = CGRect(
                            x: CGFloat(column) * tile,
                            y: CGFloat(row) * tile,
                            width: tile,
                            height: tile
                        )
                        let isPink = (row + column).isMultiple(of: 2)
                        context.fill(
                            Path(rect),
                            with: .color(isPink
                                ? Color(red: 0.75, green: 0.02, blue: 0.25).opacity(0.85)
                                : Color.black)
                        )
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
    }
}
