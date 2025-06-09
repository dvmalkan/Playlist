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
// None - (0) like = false, dislike = false. This represents the normal or default state,
// Like - (1) like = true, dislike = false,
// Dislike - (2) like = false, dislike = true.
// The following combination is invalid - (3) like = true and dislike = true. It is not possible to both like and dislike a playable at the same time.
public enum PlayableLikeOrDislike: Int {
    case None = 0
    case Like
    case Dislike
}
