//
//  PlaylistSupport.swift
//  Pelagica
//

import Foundation
import Get
import JellyfinAPI

extension BaseItemDto {
    /// Video items, plus the folders the server expands into their videos. Audio playlists aren't supported.
    var canAddToPlaylist: Bool {
        guard id != nil else { return false }
        switch type {
        case .movie, .episode, .series, .season, .boxSet, .video, .musicVideo: return true
        default: return false
        }
    }
}

/// A position in a playlist. The same item can appear more than once, so rows need their own identity.
struct PlaylistEntry: Identifiable {
    let id: String
    let item: BaseItemDto

    static func entries(for items: [BaseItemDto]) -> [PlaylistEntry] {
        var seen: [String: Int] = [:]
        return items.map { item in
            let base = item.playlistItemID ?? item.id ?? ""
            let occurrence = seen[base, default: 0]
            seen[base] = occurrence + 1
            return PlaylistEntry(id: "\(base)#\(occurrence)", item: item)
        }
    }
}

enum PlaylistActions {
    static func videoPlaylists(client: JellyfinClient, userID: String?) async throws -> [BaseItemDto] {
        try await client.send(Paths.getItems(parameters: .init(
            userID: userID,
            isRecursive: true,
            sortOrder: [.ascending],
            includeItemTypes: [.playlist],
            mediaTypes: [.video],
            sortBy: [.sortName]
        ))).value.items ?? []
    }

    static func items(playlistID: String, client: JellyfinClient, userID: String?) async throws -> [BaseItemDto] {
        try await client.send(Paths.getPlaylistItems(playlistID: playlistID, parameters: .init(
            userID: userID,
            fields: [.overview],
            enableUserData: true
        ))).value.items ?? []
    }

    static func create(name: String, itemID: String, client: JellyfinClient, userID: String?) async throws {
        _ = try await client.send(Paths.createPlaylist(CreatePlaylistDto(
            ids: [itemID],
            mediaType: .video,
            name: name,
            userID: userID
        )))
    }

    static func add(itemID: String, to playlistID: String, client: JellyfinClient, userID: String?) async throws {
        _ = try await client.send(Paths.addItemToPlaylist(playlistID: playlistID, parameters: .init(
            ids: [itemID],
            userID: userID
        )))
    }

    static func remove(entryIDs: [String], from playlistID: String, client: JellyfinClient) async throws {
        _ = try await client.send(Paths.removeItemFromPlaylist(playlistID: playlistID, entryIDs: entryIDs))
    }

    static func move(entryID: String, to index: Int, in playlistID: String, client: JellyfinClient) async throws {
        _ = try await client.send(Paths.moveItem(playlistID: playlistID, itemID: entryID, newIndex: index))
    }
}

extension BaseItemDto {
    /// The second line of a playlist row: show and episode number, or the release year.
    var playlistDetail: String {
        if type == .episode {
            var number: String?
            if let season = parentIndexNumber, let episode = indexNumber { number = "S\(season) E\(episode)" }
            return [seriesName, number].compactMap { $0 }.joined(separator: " · ")
        }
        if let productionYear { return String(productionYear) }
        return premiereDate.map { String(Calendar.current.component(.year, from: $0)) } ?? ""
    }
}
