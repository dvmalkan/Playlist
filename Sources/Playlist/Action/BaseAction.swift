//
//  BaseAction.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//
import Foundation

@available(iOS 17.0, *)
@available(macOS 12.0, *)
open class BaseAction: Action {

    open var name: String {
        "Base Action"
    }

    open func perform (actionContext: ActionContext) throws {
        throw ErrorAction.PerformError ("Perform not implemented")
    }
    
    open func performAsync (actionContext: ActionContext) async throws {
        throw ErrorAction.PerformError ("Perform Async not implemented")
    }
}
