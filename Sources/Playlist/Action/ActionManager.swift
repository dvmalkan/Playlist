//
//  ActionManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

import Foundation
import MyUtilLib

@available(iOS 17.0, *)
@available(macOS 12.0, *)
public final class ActionManager {

    public init () {}

    public func perform (action: Action, actionContext: ActionContext) throws {
        AppLog.info ("Performing Action: \(action.name)")
        try action.perform (actionContext: actionContext)
    }
    
    public func performAsync (action: Action, actionContext: ActionContext) async throws {
        AppLog.info ("Performing Action: \(action.name)")
        try await action.performAsync (actionContext: actionContext)
    }
}
