//
//  PlaylistModel.swift
//  Pelagica
//

import Combine
import Foundation
import JellyfinAPI

@MainActor
final class PlaylistModel: ObservableObject {
    let playlist: BaseItemDto

    /// Everything in the playlist, songs included, since the server counts them in its positions.
    @Published private var allEntries: [PlaylistEntry] = []
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?
    @Published private(set) var isEditing = false
    @Published var playbackTarget: PlaybackTarget?

    private var appState: AppState?

    var entries: [PlaylistEntry] {
        allEntries.filter { $0.item.type != .audio }
    }

    init(playlist: BaseItemDto) {
        self.playlist = playlist
    }

    func bind(appState: AppState) {
        self.appState = appState
    }

    private var client: JellyfinClient? { appState?.client }
    private var userID: String? { appState?.currentUser?.id }

    func load() async {
        guard let client, let id = playlist.id else { return }
        defer { isLoading = false }
        do {
            let items = try await PlaylistActions.items(playlistID: id, client: client, userID: userID)
            allEntries = PlaylistEntry.entries(for: items)
            errorMessage = nil
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = i18n.t("couldnt_load_items")
        }
    }

    // MARK: - Playback

    private var playableEntries: [PlaylistEntry] {
        entries.filter { $0.item.type != .photo }
    }

    var canPlay: Bool { !playableEntries.isEmpty }

    func play() {
        let playable = playableEntries
        guard let next = playable.first(where: { $0.item.userData?.isPlayed != true }) ?? playable.first else { return }
        play(next)
    }

    func play(_ entry: PlaylistEntry) {
        let playable = playableEntries
        guard let index = playable.firstIndex(where: { $0.id == entry.id }) else { return }
        playbackTarget = PlaybackTarget(
            item: entry.item,
            startTicks: entry.item.userData?.playbackPositionTicks ?? 0,
            queue: playable.map(\.item),
            queueIndex: index
        )
    }

    func shuffle() {
        let queue = playableEntries.map(\.item).shuffled()
        guard let first = queue.first else { return }
        playbackTarget = PlaybackTarget(item: first, startTicks: 0, queue: queue)
    }

    // MARK: - Editing

    func canMove(_ entry: PlaylistEntry, by offset: Int) -> Bool {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return false }
        return entries.indices.contains(index + offset)
    }

    func move(_ entry: PlaylistEntry, by offset: Int) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        move(from: index, to: index + offset)
    }

    /// Indexes are positions in `entries`.
    func move(from index: Int, to newIndex: Int) {
        let visible = entries
        guard let client, let id = playlist.id, !isEditing, index != newIndex,
              visible.indices.contains(index), visible.indices.contains(newIndex),
              let entryID = visible[index].item.playlistItemID,
              let source = allEntries.firstIndex(where: { $0.id == visible[index].id }),
              let destination = allEntries.firstIndex(where: { $0.id == visible[newIndex].id })
        else { return }
        allEntries.insert(allEntries.remove(at: source), at: destination)
        edit { try await PlaylistActions.move(entryID: entryID, to: destination, in: id, client: client) }
    }

    func remove(_ entry: PlaylistEntry) {
        guard let client, let id = playlist.id, let entryID = entry.item.playlistItemID, !isEditing else { return }
        allEntries.removeAll { $0.id == entry.id }
        edit { try await PlaylistActions.remove(entryIDs: [entryID], from: id, client: client) }
    }

    /// Runs a change already applied locally, then reloads to match the server, which also undoes a rejected one.
    private func edit(_ change: @escaping () async throws -> Void) {
        isEditing = true
        Task {
            defer { isEditing = false }
            var failed = false
            do {
                try await change()
            } catch {
                failed = true
            }
            await load()
            if failed {
                errorMessage = i18n.t("item:playlist_update_failed")
            }
        }
    }
}
