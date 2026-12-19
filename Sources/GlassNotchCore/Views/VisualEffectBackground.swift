import AppKit
import SwiftUI

/// Native AppKit behind-window blur that clips cleanly inside arbitrary SwiftUI shapes (including concave NotchShape).
public struct VisualEffectBackground: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode
    public var appearanceName: NSAppearance.Name?

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        appearanceName: NSAppearance.Name? = .darkAqua
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.appearanceName = appearanceName
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        if let appearanceName {
            view.appearance = NSAppearance(named: appearanceName)
        }
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        if let appearanceName {
            nsView.appearance = NSAppearance(named: appearanceName)
        }
    }
}
