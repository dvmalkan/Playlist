//
//  PlayableProvider.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/23/24.
//

protocol PlayableProvider {
    @available(macOS 12.0, *)
    @available(iOS 15.0, *)
    func getPlayableFor (playableName: String) -> Playable?
}
