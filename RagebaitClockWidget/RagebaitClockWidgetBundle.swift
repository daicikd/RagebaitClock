//
//  RagebaitClockWidgetBundle.swift
//  RagebaitClockWidget
//
//  Created by Daivik Domadiya on 9/20/26.
//

import WidgetKit
import SwiftUI

@main
struct RagebaitClockWidgetBundle: WidgetBundle {
    var body: some Widget {
        // Only the alarm Live Activity — the sample home-screen widget and
        // control aren't part of this app.
        RagebaitClockWidgetLiveActivity()
    }
}
