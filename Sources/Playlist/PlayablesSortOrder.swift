//
//  PlayablesSortOrder.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/20/24.
//

import Foundation

public enum PlayableSortOrder: Int {
    case Recommended = 0
    case Shuffle
    
    public func getNext () -> PlayableSortOrder {
        switch self {
        case PlayableSortOrder.Recommended:
            return PlayableSortOrder.Shuffle
        case PlayableSortOrder.Shuffle:
            return PlayableSortOrder.Recommended
        }
    }
    
    public func getDisplayImageName () -> String {
        switch self {
        case PlayableSortOrder.Recommended:
            return "arrow.up.arrow.down.circle.fill"
        case PlayableSortOrder.Shuffle:
            return "shuffle.circle.fill"
        }
    }
}
