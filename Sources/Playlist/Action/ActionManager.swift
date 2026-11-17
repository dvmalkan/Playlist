//
//  ActionManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

import Foundation
import MyUtilLib

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class ActionManager {

    public init () {}

    public func perform (action: Action, actionContext: ActionContext) throws {
        AppLog.info ("Perform: \(action.name)", category: "Action")
        try action.perform (actionContext: actionContext)
    }
    
    public func performAsync (action: Action, actionContext: ActionContext) async throws {
        AppLog.info ("Perform Async: \(action.name)", category: "Action")
        try await action.performAsync (actionContext: actionContext)
    }
}
