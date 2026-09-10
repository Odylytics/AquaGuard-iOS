//
//  CallWidgetBundle.swift
//  CallWidget
//
//  AquaGuard's widget extension ships two Live Activities (Dynamic Island /
//  Lock Screen): the in-call one, and the flood alarm. The sample home-screen
//  widget and control that Xcode generated were removed.
//
//  Tên target vẫn là "CallWidget" vì lúc tạo chỉ có cuộc gọi; đổi tên target
//  bây giờ tốn hơn giá trị nó mang lại.
//

import SwiftUI
import WidgetKit

@main
struct CallWidgetBundle: WidgetBundle {
    var body: some Widget {
        CallWidgetLiveActivity()
        AquaGuardLiveActivity()
    }
}
