//
//  SettingActions.swift
//  Playlist
//
//  Created by Deepak Malkan on 9/7/26.
//
import Foundation

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class SetGroupBySettingsAction: BaseAction {
    private let groupByString: String

    public override var name: String { "Group By" }
    
    public init (groupByString: String) {
        self.groupByString = groupByString
    }
    
    public override func perform (actionContext: ActionContext) throws {
        let playlistSettings = actionContext.playlistSettings
        try playlistSettings.set (currentGroupByString: self.groupByString, propagateChange: true)
    }
}

