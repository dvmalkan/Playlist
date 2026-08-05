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

    public let timestamp = Date ()

    open var name: String {
        "Base Action"
    }

    open func perform (actionContext: ActionContext) throws {}
}
