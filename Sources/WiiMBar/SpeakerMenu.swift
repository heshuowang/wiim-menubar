import AppKit

/// The speaker list, popped up at the pointer.
@MainActor
final class SpeakerMenu: NSObject {
    static let shared = SpeakerMenu()
    private weak var store: Store?

    func show(store: Store) {
        self.store = store
        let menu = NSMenu()
        for s in store.speakers {
            let mi = NSMenuItem(title: s.name, action: #selector(pick(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = s.id
            mi.indentationLevel = s.isFollower ? 1 : 0
            mi.state = s.id == store.selected?.id ? .on : .off
            menu.addItem(mi)
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    @objc private func pick(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { store?.select(id) }
    }
}
