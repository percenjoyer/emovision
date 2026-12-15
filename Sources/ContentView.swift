import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import Combine

// MARK: - Audio engine
final class EMOVISIONAudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var didFinish = false
    @Published private(set) var errorMessage: String?

    private var player: AVAudioPlayer?

    func play(url: URL) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            player?.stop()
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            player = newPlayer
            duration = newPlayer.duration
            currentTime = 0
            didFinish = false
            errorMessage = nil
            isPlaying = newPlayer.play()
        } catch {
            isPlaying = false
            errorMessage = "Не удалось воспроизвести этот файл. Попробуй MP3, M4A или WAV."
            print("EMOVISION playback error: \(error)")
        }
    }

    func togglePlayback(url: URL?) {
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else if let player = player {
            isPlaying = player.play()
        } else if let url = url {
            play(url: url)
        }
    }

    func seek(to value: Double) {
        guard let player = player, value.isFinite else { return }
        let safeValue = min(max(value, 0), player.duration)
        player.currentTime = safeValue
        currentTime = safeValue
    }

    func refreshTime() {
        guard let player = player else { return }
        currentTime = player.currentTime
        duration = player.duration
        if !player.isPlaying && isPlaying {
            isPlaying = false
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
        currentTime = 0
        duration = 0
    }

    func consumeFinishedFlag() {
        didFinish = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.isPlaying = false
            self.currentTime = self.duration
            self.didFinish = true
        }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        DispatchQueue.main.async {
            self.isPlaying = false
            self.errorMessage = "Ошибка чтения аудиофайла."
        }
    }
}

// MARK: - Main screen
struct ContentView: View {
    @StateObject private var audio = EMOVISIONAudioPlayer()
    @State private var tracks: [URL] = []
    @State private var currentIndex = 0
    @State private var showImporter = false
    @State private var showSettings = false
    @State private var selectedTab = 0
    @State private var isShuffle = false
    // 0 = off, 1 = repeat playlist, 2 = repeat current track
    @State private var repeatMode = 0
    @State private var favorites: Set<String> = []
    @State private var alertText: String?

    private let pink = Color(red: 1.0, green: 0.12, blue: 0.48)
    private let darkPink = Color(red: 0.42, green: 0.02, blue: 0.19)
    private let trackOrderKey = "emovision.trackOrder.v1"
    private let favoritesKey = "emovision.favorites.v1"
    private let supportedExtensions: Set<String> = ["mp3", "m4a", "wav", "aiff", "aif", "caf"]

    private var currentTrack: URL? {
        tracks.indices.contains(currentIndex) ? tracks[currentIndex] : nil
    }

    private var trackName: String {
        currentTrack?.deletingPathExtension().lastPathComponent ?? "will u come with me?"
    }

    private var isFavorite: Bool {
        guard let track = currentTrack else { return false }
        return favorites.contains(track.lastPathComponent)
    }

    var body: some View {
        ZStack {
            EmoGrungeBackground()
            LinearGradient(
                colors: [.black.opacity(0.72), .black.opacity(0.48), .black.opacity(0.84)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 17) {
                    header
                    Group {
                        if selectedTab == 0 {
                            playerScreen
                        } else if selectedTab == 1 {
                            libraryScreen
                        } else {
                            favoritesScreen
                        }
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
        .sheet(isPresented: $showSettings) {
            settingsSheet
        }
        .onAppear {
            loadSavedData()
            isShuffle = UserDefaults.standard.bool(forKey: "emovision.shuffle.v1")
            repeatMode = min(max(UserDefaults.standard.integer(forKey: "emovision.repeatMode.v1"), 0), 2)
        }
        .onChange(of: isShuffle) { value in
            UserDefaults.standard.set(value, forKey: "emovision.shuffle.v1")
        }
        .onChange(of: repeatMode) { value in
            UserDefaults.standard.set(value, forKey: "emovision.repeatMode.v1")
        }
        .onReceive(Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()) { _ in
            audio.refreshTime()
        }
        .onChange(of: audio.didFinish) { finished in
            guard finished else { return }
            audio.consumeFinishedFlag()
            handleTrackFinished()
        }
        .onChange(of: audio.errorMessage) { message in
            if let message = message { alertText = message }
        }
        .alert(item: Binding(
            get: { alertText.map { AlertMessage(text: $0) } },
            set: { _ in
                alertText = nil
                audio.clearError()
            }
        )) { message in
            Alert(title: Text("EMOVISION"), message: Text(message.text), dismissButton: .default(Text("OK")))
        }
    }

    // MARK: Header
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
            Button { showImporter = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(.black)
                    .frame(width: 38, height: 38)
                    .background(pink)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1))
            }
            Button { showSettings = true } label: {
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

    // MARK: Player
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
                    Button(action: toggleFavorite) {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 23, weight: .bold))
                            .foregroundColor(pink)
                    }
                    .disabled(currentTrack == nil)
                }
                VStack(spacing: 5) {
                    Slider(
                        value: Binding(
                            get: { min(audio.currentTime, max(audio.duration, 0.01)) },
                            set: { audio.seek(to: $0) }
                        ),
                        in: 0...max(audio.duration, 0.01)
                    )
                    .tint(pink)
                    HStack {
                        Text(timeString(audio.currentTime))
                        Spacer()
                        Text(timeString(audio.duration))
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.7))
                }
            }

            HStack(spacing: 0) {
                controlButton("shuffle", active: isShuffle) { isShuffle.toggle() }
                Spacer()
                controlButton("backward.end.fill") { previousTrack() }
                Spacer()
                Button { audio.togglePlayback(url: currentTrack) } label: {
                    Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 27, weight: .black))
                        .foregroundColor(.black)
                        .offset(x: audio.isPlaying ? 0 : 2)
                        .frame(width: 67, height: 67)
                        .background(pink)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 2))
                        .shadow(color: pink.opacity(0.55), radius: 13)
                }
                Spacer()
                controlButton("forward.end.fill") { nextTrack(manual: true) }
                Spacer()
                controlButton(repeatMode == 2 ? "repeat.1" : "repeat", active: repeatMode != 0) {
                    repeatMode = (repeatMode + 1) % 3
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
                .fill(LinearGradient(
                    colors: [Color(red: 0.20, green: 0.01, blue: 0.09), .black, darkPink],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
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
                HStack { Text("VOL. 01"); Spacer(); Text("♡") }
                Spacer()
                HStack { Text("UNDERGROUND"); Spacer(); Text("EST. 2026") }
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
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(pink, lineWidth: 2.5))
        .shadow(color: pink.opacity(0.3), radius: 15)
    }

    private var playlistPreview: some View {
        VStack(spacing: 0) {
            if tracks.isEmpty {
                emptyPlaylistRow
            } else {
                ForEach(Array(tracks.prefix(3).enumerated()), id: \.offset) { index, track in
                    trackRow(track, index: index)
                    if index < min(tracks.count, 3) - 1 {
                        Rectangle().fill(pink.opacity(0.25)).frame(height: 1).padding(.leading, 42)
                    }
                }
            }
        }
        .background(Color.black.opacity(0.72))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(pink.opacity(0.65), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var emptyPlaylistRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note.list").font(.system(size: 20)).foregroundColor(pink)
            VStack(alignment: .leading, spacing: 3) {
                Text("YOUR PLAYLIST IS EMPTY")
                    .font(.system(size: 10, weight: .black, design: .monospaced)).foregroundColor(.white)
                Text("Tap + to add your songs")
                    .font(.system(size: 10)).foregroundColor(.white.opacity(0.55))
            }
            Spacer()
            Image(systemName: "plus").foregroundColor(pink)
        }
        .padding(12)
    }

    private var mascotFooter: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 3) {
                Text("DARKNESS NEVER SOUNDED SO GOOD")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .tracking(1).foregroundColor(pink)
                Text("made for the ones who feel too much ♡")
                    .font(.system(size: 9, weight: .medium)).foregroundColor(.white.opacity(0.65))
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

    // MARK: Library and favorites
    private var libraryScreen: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("YOUR LIBRARY", subtitle: "ALL YOUR EMO ANTHEMS")
            Button { showImporter = true } label: {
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
        .overlay(alignment: .top) { Rectangle().fill(pink).frame(height: 1.5) }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func navigationButton(_ symbol: String, title: String, index: Int) -> some View {
        Button { selectedTab = index } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 17, weight: .bold))
                Text(title).font(.system(size: 8, weight: .black, design: .monospaced)).tracking(1)
            }
            .foregroundColor(selectedTab == index ? pink : .white.opacity(0.55))
            .frame(maxWidth: .infinity)
        }
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 22, weight: .black, design: .rounded)).tracking(2).foregroundColor(.white)
            Text(subtitle).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(2).foregroundColor(pink)
        }
        .padding(.vertical, 10)
    }

    private func emptyMessage(_ title: String, detail: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: "headphones").font(.system(size: 34)).foregroundColor(pink)
            Text(title).font(.system(size: 12, weight: .black, design: .monospaced)).foregroundColor(.white)
            Text(detail).font(.system(size: 11)).foregroundColor(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 45)
        .background(Color.black.opacity(0.65)).clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func trackRow(_ track: URL, index: Int) -> some View {
        Button {
            currentIndex = index
            playCurrentTrack()
            selectedTab = 0
        } label: {
            HStack(spacing: 11) {
                Text(String(format: "%02d", index + 1))
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(pink).frame(width: 25)
                Image(systemName: currentIndex == index && audio.isPlaying ? "waveform" : "music.note")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(currentIndex == index ? pink : .white.opacity(0.7))
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.deletingPathExtension().lastPathComponent)
                        .font(.system(size: 11, weight: .bold)).foregroundColor(.white).lineLimit(1)
                    Text(currentIndex == index ? "NOW PLAYING" : "LOCAL AUDIO")
                        .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundColor(pink.opacity(0.8))
                }
                Spacer()
                if currentIndex == index && audio.isPlaying {
                    Image(systemName: "speaker.wave.2.fill").foregroundColor(pink)
                }
            }
            .padding(.horizontal, 11).padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func controlButton(_ symbol: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(active ? pink : .white)
                .frame(width: 34, height: 42)
        }
    }

    // MARK: Settings
    private var settingsSheet: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 20) {
                    Text("PLAYBACK SETTINGS")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .tracking(2).foregroundColor(pink)
                    Toggle(isOn: $isShuffle) {
                        Label("Shuffle", systemImage: "shuffle").foregroundColor(.white)
                    }
                    .tint(pink)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("REPEAT MODE").font(.system(size: 10, weight: .black, design: .monospaced)).foregroundColor(pink)
                        Picker("Repeat", selection: $repeatMode) {
                            Text("Off").tag(0)
                            Text("Playlist").tag(1)
                            Text("Current track").tag(2)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .tint(pink)
                    }
                    Spacer()
                    Text("EMOVISION • made with ♡")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.45))
                }
                .padding(22)
            }
            .navigationBarTitle("SETTINGS", displayMode: .inline)
            .navigationBarItems(trailing: Button("DONE") { showSettings = false }.foregroundColor(pink))
        }
        .accentColor(pink)
    }

    // MARK: Import and persistence
    private func importTracks(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            alertText = "Не удалось открыть выбранные файлы: \(error.localizedDescription)"
        case .success(let urls):
            let wasEmpty = tracks.isEmpty
            var imported: [URL] = []
            let manager = FileManager.default
            let documents = manager.urls(for: .documentDirectory, in: .userDomainMask)[0]

            for sourceURL in urls {
                let didAccess = sourceURL.startAccessingSecurityScopedResource()
                defer {
                    if didAccess { sourceURL.stopAccessingSecurityScopedResource() }
                }

                let ext = sourceURL.pathExtension.lowercased()
                guard supportedExtensions.contains(ext) else { continue }
                let safeName = UUID().uuidString + "." + ext
                let destination = documents.appendingPathComponent(safeName)
                do {
                    try manager.copyItem(at: sourceURL, to: destination)
                    imported.append(destination)
                } catch {
                    print("EMOVISION import error: \(error)")
                }
            }

            guard !imported.isEmpty else {
                alertText = "Не удалось импортировать аудио. Попробуй MP3, M4A или WAV."
                return
            }
            tracks.append(contentsOf: imported)
            saveTrackOrder()
            if wasEmpty, let first = tracks.firstIndex(of: imported[0]) {
                currentIndex = first
                playCurrentTrack()
            }
        }
    }

    private func loadSavedData() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let manager = FileManager.default
        let storedNames = UserDefaults.standard.stringArray(forKey: trackOrderKey) ?? []
        var loaded: [URL] = storedNames.map { documents.appendingPathComponent($0) }.filter {
            manager.fileExists(atPath: $0.path) && supportedExtensions.contains($0.pathExtension.lowercased())
        }

        if let diskFiles = try? manager.contentsOfDirectory(at: documents, includingPropertiesForKeys: nil) {
            let known = Set(loaded.map { $0.lastPathComponent })
            let additional = diskFiles.filter {
                supportedExtensions.contains($0.pathExtension.lowercased()) && !known.contains($0.lastPathComponent)
            }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            loaded.append(contentsOf: additional)
        }

        tracks = loaded
        saveTrackOrder()
        favorites = Set(UserDefaults.standard.stringArray(forKey: favoritesKey) ?? [])
        favorites = favorites.intersection(Set(tracks.map { $0.lastPathComponent }))
        saveFavorites()
    }

    private func saveTrackOrder() {
        UserDefaults.standard.set(tracks.map { $0.lastPathComponent }, forKey: trackOrderKey)
    }

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favorites).sorted(), forKey: favoritesKey)
    }

    // MARK: Playback actions
    private func playCurrentTrack() {
        guard let track = currentTrack else { return }
        audio.play(url: track)
    }

    private func nextTrack(manual: Bool) {
        guard !tracks.isEmpty else { return }
        if isShuffle && tracks.count > 1 {
            var candidate = currentIndex
            while candidate == currentIndex {
                candidate = Int.random(in: 0..<tracks.count)
            }
            currentIndex = candidate
        } else if currentIndex + 1 < tracks.count {
            currentIndex += 1
        } else if manual || repeatMode == 1 {
            currentIndex = 0
        } else {
            audio.stop()
            return
        }
        playCurrentTrack()
    }

    private func previousTrack() {
        guard !tracks.isEmpty else { return }
        if audio.currentTime > 3 {
            audio.seek(to: 0)
            return
        }
        if isShuffle && tracks.count > 1 {
            var candidate = currentIndex
            while candidate == currentIndex {
                candidate = Int.random(in: 0..<tracks.count)
            }
            currentIndex = candidate
        } else {
            currentIndex = (currentIndex - 1 + tracks.count) % tracks.count
        }
        playCurrentTrack()
    }

    private func handleTrackFinished() {
        if repeatMode == 2 {
            playCurrentTrack()
        } else {
            nextTrack(manual: false)
        }
    }

    private func toggleFavorite() {
        guard let track = currentTrack else { return }
        let name = track.lastPathComponent
        if favorites.contains(name) {
            favorites.remove(name)
        } else {
            favorites.insert(name)
        }
        saveFavorites()
    }

    private func timeString(_ time: Double) -> String {
        guard time.isFinite else { return "0:00" }
        let seconds = max(0, Int(time))
        return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
    }
}

private struct AlertMessage: Identifiable {
    let id = UUID()
    let text: String
}

// MARK: - Programmatic emo/grunge background
struct EmoGrungeBackground: View {
    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let tile: CGFloat = 29
                let columns = Int(ceil(size.width / tile))
                let rows = Int(ceil(size.height / tile))
                for row in 0..<rows {
                    for column in 0..<columns {
                        let rect = CGRect(x: CGFloat(column) * tile, y: CGFloat(row) * tile, width: tile, height: tile)
                        let pinkTile = (row + column).isMultiple(of: 2)
                        context.fill(Path(rect), with: .color(
                            pinkTile ? Color(red: 0.62, green: 0.015, blue: 0.19) : Color.black
                        ))
                    }
                }

                // Distressed scratches and paint marks, placed deterministically.
                for index in 0..<42 {
                    let x = CGFloat((index * 73 + 19) % max(Int(size.width), 1))
                    let y = CGFloat((index * 137 + 41) % max(Int(size.height), 1))
                    var scratch = Path()
                    scratch.move(to: CGPoint(x: x, y: y))
                    scratch.addLine(to: CGPoint(x: x + CGFloat((index % 5) * 3 + 8), y: y + CGFloat((index % 7) * 2 + 5)))
                    context.stroke(scratch, with: .color(.white.opacity(index.isMultiple(of: 3) ? 0.12 : 0.055)), lineWidth: 1)
                }

                // Chain-like loops along the outer edges.
                for index in 0..<8 {
                    let y = CGFloat(index) * 76 + 24
                    let leftRect = CGRect(x: 5, y: y, width: 15, height: 27)
                    let rightRect = CGRect(x: max(size.width - 20, 0), y: y + 28, width: 15, height: 27)
                    context.stroke(Path(ellipseIn: leftRect), with: .color(Color.white.opacity(0.28)), lineWidth: 2)
                    context.stroke(Path(ellipseIn: rightRect), with: .color(Color.white.opacity(0.22)), lineWidth: 2)
                }

                // Tiny crosses and star-like graffiti marks.
                for index in 0..<18 {
                    let x = CGFloat((index * 97 + 31) % max(Int(size.width), 1))
                    let y = CGFloat((index * 113 + 57) % max(Int(size.height), 1))
                    var mark = Path()
                    mark.move(to: CGPoint(x: x - 5, y: y))
                    mark.addLine(to: CGPoint(x: x + 5, y: y))
                    mark.move(to: CGPoint(x: x, y: y - 5))
                    mark.addLine(to: CGPoint(x: x, y: y + 5))
                    context.stroke(mark, with: .color(Color(red: 1, green: 0.18, blue: 0.48).opacity(0.55)), lineWidth: 1.5)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
    }
}

extension EMOVISIONAudioPlayer {
    func clearError() {
        errorMessage = nil
    }
}