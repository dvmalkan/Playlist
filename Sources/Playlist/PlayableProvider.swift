//
//  PlayableProvider.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/23/24.
//

protocol PlayableProvider {
    func getPlayableFor (playableName: String) -> Playable?
}
