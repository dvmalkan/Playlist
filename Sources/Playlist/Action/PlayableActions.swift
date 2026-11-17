//
//  PlayableActions.swift
//  Playlist
//
//  Created by Deepak Malkan on 9/1/26.
//

import Foundation

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PausePlayableAction: BaseAction {
    private let userInitiated: Bool

    public override var name: String { "Pause" }
    
    public init (userInitiated: Bool = true) {
        self.userInitiated = userInitiated
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        playablesManager.pause (userInitiated: userInitiated)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayPlayableAction: BaseAction {
    private let fromStart: Bool
    private let userInitiated: Bool

    public override var name: String { "Play" }
    
    public init (fromStart: Bool, userInitiated: Bool = true) {
        self.fromStart = fromStart
        self.userInitiated = userInitiated
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        try playablesManager.play (fromStart: fromStart, userInitiated: userInitiated)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayPausePlayableAction: BaseAction {
    private let userInitiated: Bool

    public override var name: String { "Play/Pause" }
    
    public init (userInitiated: Bool = true) {
        self.userInitiated = userInitiated
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        if playablesManager.isPlaying {
            playablesManager.pause (userInitiated: userInitiated)
        } else {
            try playablesManager.play (fromStart: false, userInitiated: userInitiated)
        }
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayPreviousPlayableAction: BaseAction {

    public override var name: String { "Play Previous" }
    
    public override init () { }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        playablesManager.playCurrentOrPrevious ()
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayNextPlayableAction: BaseAction {

    public override var name: String { "Play Next" }
    
    public override init () { }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        playablesManager.playNext ()
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayAtPlayableAction: BaseAction {
    private let atTime: Double

    public override var name: String { "Play At: \(atTime)" }
    
    public init (atTime: Double) {
        self.atTime = atTime
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        playablesManager.playAt (atTime: atTime)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayNextGroupPlayableAction: BaseAction {

    public override var name: String { "Play Next Group" }
    
    public override init () { }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        if !playablesManager.hasGroups () {
            throw ErrorAction.PerformError ("Cannot play next group.")
        }
        playablesManager.playNextGroup ()
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayPreviousGroupPlayableAction: BaseAction {

    public override var name: String { "Play Previous Group" }
    
    public override init () { }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        if !playablesManager.hasGroups () {
            throw ErrorAction.PerformError ("Cannot play previous group.")
        }
        playablesManager.playPreviousGroup ()
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class ToggleRepeatPlayableAction: BaseAction {

    public override var name: String { "Toggle Repeat" }
    
    public override init () { }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        playablesManager.toggleRepeat ()
    }
}

// Apply Filter Expression onto current active Playlist.
// Replaces any existing filter expression on the Playlist.
// If the filter expression is empty, it clears any existing filter expression on the Playlist.
@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class ApplyFilterExpressionPlayableAction: BaseAction {
    private let filterExpression: String

    public override var name: String { "Apply Filter Expression" }
    
    public init (filterExpression: String) {
        self.filterExpression = filterExpression
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playablesManager = actionContext.playablesManager
        playablesManager.set (filterTextField: filterExpression, propagateChange: true)

        let listPlayables = playablesManager.getListPlayables (filterExpression: playablesManager.filterTextField)
        if listPlayables.count > 0 {
            playablesManager.selectedListPlayable = listPlayables[0]
            try playablesManager.play (fromStart: true)
        }
    }
}
