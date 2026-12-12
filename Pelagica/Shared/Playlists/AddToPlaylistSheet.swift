//
//  AddToPlaylistSheet.swift
//  Pelagica
//

import JellyfinAPI
import SwiftUI

struct AddToPlaylistSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @StateObject private var model: AddToPlaylistModel
    @State private var isNamingPlaylist = false
    @State private var newName = ""

    init(item: BaseItemDto) {
        _model = StateObject(wrappedValue: AddToPlaylistModel(item: item))
    }

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage = model.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }

                Button {
                    newName = ""
                    isNamingPlaylist = true
                } label: {
                    Label(i18n.t("item:new_playlist"), systemImage: "plus")
                }
                .disabled(model.isUpdating)

                if model.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if model.playlists.isEmpty {
                    Text(i18n.t("music:no_playlists"))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.playlists, id: \.id) { playlist in
                        Button {
                            model.toggle(playlist)
                        } label: {
                            HStack {
                                Text(playlist.name ?? i18n.t("no_title"))
                                Spacer()
                                if model.isAdded(to: playlist) {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                        .disabled(model.isUpdating)
                    }
                }
            }
            .navigationTitle(i18n.t("item:add_to_playlist"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(i18n.t("close")) { dismiss() }
                }
            }
            #endif
            .alert(i18n.t("item:create_playlist"), isPresented: $isNamingPlaylist) {
                TextField(i18n.t("item:playlist_name"), text: $newName)
                Button(i18n.t("create")) { model.create(name: newName) }
                Button(i18n.t("cancel"), role: .cancel) {}
            }
        }
        .task {
            model.bind(appState: appState)
            await model.load()
        }
    }
}

/// Menu entry that hands `item` to the sheet presented by `addToPlaylistSheet`.
struct AddToPlaylistButton: View {
    let item: BaseItemDto
    @Binding var candidate: BaseItemDto?

    var body: some View {
        if item.canAddToPlaylist {
            Button {
                candidate = item
            } label: {
                Label(i18n.t("item:add_to_playlist"), systemImage: "text.badge.plus")
            }
        }
    }
}

extension View {
    func addToPlaylistSheet(_ item: Binding<BaseItemDto?>, onDismiss: (() -> Void)? = nil) -> some View {
        sheet(item: item, onDismiss: onDismiss) { item in
            AddToPlaylistSheet(item: item)
        }
    }
}
