import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var tracks: [URL] = []
    @State private var currentIndex = 0
    @State private var player: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var showImporter = false

    var body: some View {
        ZStack {
            Checkerboard()
            Color.black.opacity(0.45).ignoresSafeArea()

            VStack(spacing: 25) {
                Text("EMOVISION")
                    .font(.system(size: 30, weight: .black))
                    .tracking(6)
                    .foregroundColor(.white)

                Spacer()

                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.black)
                    .frame(width: 270, height: 270)
                    .overlay {
                        Image(systemName: "music.note")
                            .font(.system(size: 85))
                            .foregroundColor(.pink)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.pink, lineWidth: 3)
                    }

                Text(currentTrackName)
                    .font(.title3.bold())
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text("YOUR MUSIC. YOUR WORLD.")
                    .font(.caption)
                    .tracking(3)
                    .foregroundColor(.pink)

                HStack(spacing: 40) {
                    Button(action: previousTrack) {
                        Image(systemName: "backward.end.fill")
                    }

                    Button(action: togglePlayback) {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.black)
                            .frame(width: 75, height: 75)
                            .background(Color.pink)
                            .clipShape(Circle())
                    }

                    Button(action: nextTrack) {
                        Image(systemName: "forward.end.fill")
                    }
                }
                .font(.system(size: 25))
                .foregroundColor(.white)

                Button {
                    showImporter = true
                } label: {
                    Label("ADD YOUR MUSIC", systemImage: "plus")
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.pink.opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 15))
                }

                Text("\(tracks.count) TRACKS")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))

                Spacer()
            }
            .padding(25)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            importTracks(result)
        }
    }

    var currentTrackName: String {
        guard tracks.indices.contains(currentIndex) else {
            return "No music playing"
        }
        return tracks[currentIndex].deletingPathExtension().lastPathComponent
    }

    func importTracks(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }

        let manager = FileManager.default
        let documents = manager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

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
            playTrack()
        }
    }

    func playTrack() {
        guard tracks.indices.contains(currentIndex) else { return }

        do {
            player = try AVAudioPlayer(contentsOf: tracks[currentIndex])
            player?.prepareToPlay()
            player?.play()
            isPlaying = true
        } catch {
            isPlaying = false
            print("Playback error: \(error)")
        }
    }

    func togglePlayback() {
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else if player != nil {
            player?.play()
            isPlaying = true
        } else {
            playTrack()
        }
    }

    func nextTrack() {
        guard !tracks.isEmpty else { return }
        currentIndex = (currentIndex + 1) % tracks.count
        playTrack()
    }

    func previousTrack() {
        guard !tracks.isEmpty else { return }
        currentIndex = (currentIndex - 1 + tracks.count) % tracks.count
        playTrack()
    }
}

struct Checkerboard: View {
    var body: some View {
        Canvas { context, size in
            let tile: CGFloat = 36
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
                        ? Color.pink : Color.black

                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .ignoresSafeArea()
    }
}