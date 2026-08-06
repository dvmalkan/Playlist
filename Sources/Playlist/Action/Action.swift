//
//  Action.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

import Foundation

// Action is a protocol that represents the basics of what a concrete implementation of Action needs to support
@available(iOS 17.0, *)
@available(macOS 12.0, *)
public protocol Action {
    /// User-visible name
    var name: String { get }

    /// Perform the action
    func perform (actionContext: ActionContext) throws
    
    /// Perform the action asynchronously
    func performAsync (actionContext: ActionContext) async throws
}
