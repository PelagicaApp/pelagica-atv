//
//  AddToPlaylistModel.swift
//  Pelagica
//

import Combine
import Foundation
import JellyfinAPI

@MainActor
final class AddToPlaylistModel: ObservableObject {
    let item: BaseItemDto

    @Published private(set) var playlists: [BaseItemDto] = []
    /// Playlist ID to the entry IDs under which `item` appears in it.
    @Published private(set) var memberships: [String: [String]] = [:]
    @Published private(set) var addedFolderTo: Set<String> = []
    @Published private(set) var isLoading = true
    @Published private(set) var isUpdating = false
    @Published private(set) var errorMessage: String?

    private var appState: AppState?

    init(item: BaseItemDto) {
        self.item = item
    }

    func bind(appState: AppState) {
        self.appState = appState
    }

    private var client: JellyfinClient? { appState?.client }
    private var userID: String? { appState?.currentUser?.id }

    private var isFolder: Bool {
        switch item.type {
        case .series, .season, .boxSet: true
        default: false
        }
    }

    func isAdded(to playlist: BaseItemDto) -> Bool {
        guard let id = playlist.id else { return false }
        return memberships[id] != nil || addedFolderTo.contains(id)
    }

    func load() async {
        guard let client else { return }
        defer { isLoading = false }
        do {
            let playlists = try await PlaylistActions.videoPlaylists(client: client, userID: userID)
            memberships = try await fetchMemberships(of: playlists, client: client)
            self.playlists = playlists
            errorMessage = nil
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = i18n.t("couldnt_load_items")
        }
    }

    private func fetchMemberships(of playlists: [BaseItemDto], client: JellyfinClient) async throws -> [String: [String]] {
        guard !isFolder, let itemID = item.id else { return [:] }
        let userID = userID
        return try await withThrowingTaskGroup(of: (String, [String]).self) { group in
            for playlistID in playlists.compactMap(\.id) {
                group.addTask {
                    let items = try await PlaylistActions.items(playlistID: playlistID, client: client, userID: userID)
                    return (playlistID, items.filter { $0.id == itemID }.compactMap(\.playlistItemID))
                }
            }
            var result: [String: [String]] = [:]
            for try await (playlistID, entryIDs) in group where !entryIDs.isEmpty {
                result[playlistID] = entryIDs
            }
            return result
        }
    }

    /// Removes the item if the playlist already has it, adds it otherwise. Folders are add-only.
    func toggle(_ playlist: BaseItemDto) {
        guard let client, let itemID = item.id, let playlistID = playlist.id, !isUpdating else { return }
        if isFolder, addedFolderTo.contains(playlistID) { return }
        update {
            if let entryIDs = self.memberships[playlistID] {
                try await PlaylistActions.remove(entryIDs: entryIDs, from: playlistID, client: client)
            } else {
                try await PlaylistActions.add(itemID: itemID, to: playlistID, client: client, userID: self.userID)
                if self.isFolder { self.addedFolderTo.insert(playlistID) }
            }
        }
    }

    func create(name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let client, let itemID = item.id, !name.isEmpty, !isUpdating else { return }
        update {
            try await PlaylistActions.create(name: name, itemID: itemID, client: client, userID: self.userID)
        }
    }

    private func update(_ change: @escaping () async throws -> Void) {
        isUpdating = true
        errorMessage = nil
        Task {
            defer { isUpdating = false }
            do {
                try await change()
                await load()
            } catch {
                errorMessage = i18n.t("item:playlist_update_failed")
            }
        }
    }
}
