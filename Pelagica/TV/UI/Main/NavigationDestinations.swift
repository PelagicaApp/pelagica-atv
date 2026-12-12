//
//  NavigationDestinations.swift
//  Pelagica
//

import JellyfinAPI
import SwiftUI

extension View {
    /// Destinations every tab's navigation stack can reach.
    func pelagicaDestinations() -> some View {
        self
            .navigationDestination(for: ItemDetailRoute.self) { route in
                if route.item.type == .playlist {
                    PlaylistDetailView(playlist: route.item)
                } else {
                    ItemDetailView(item: route.item)
                }
            }
            .navigationDestination(for: PersonDetailRoute.self) { route in
                PersonDetailView(route: route)
            }
            .navigationDestination(for: SeerrItemRoute.self) { route in
                SeerrItemDetailView(route: route)
            }
    }
}
