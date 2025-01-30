//
//  LikeOrDislike.swift
//  Playlist
//
//  Created by Deepak Malkan on 1/29/25.
//

import Foundation

// Not liking a playable doesn't mean disliking it & vice-versa.
// But liking a playable means one cannot dislike it & vice-versa.
// Essentially the combination of like & dislike is a 3-state flag. The following combinations are valid:
// (0) like = false, dislike = false, (1) like = true, dislike = false, (2) like = false, dislike = true.
// The following combination is invalid - (3) like = true and dislike = true
public enum PlayableLikeOrDislike: Int {
    case None = 0
    case Like
    case Dislike
}
