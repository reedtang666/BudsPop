import Carbon
import Foundation

/// 基于 macOS 原生 Carbon RegisterEventHotKey 的全局热键管理器（默认 ⌘⇧E）
/// 零辅助功能/键盘监控隐私权限，平时完全休眠不占用 CPU
@MainActor
public final class GlobalHotKeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let onTrigger: () -> Void

    private static let hotKeySignature: OSType = 0x42504F50 // 'BPOP'
    private static let hotKeyID: UInt32 = 1

    public init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
    }

    public func setEnabled(_ enabled: Bool) {
        if enabled {
            register()
        } else {
            unregister()
        }
    }

    public func register() {
        guard hotKeyRef == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let statusInstall = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, userData -> OSStatus in
                guard let userData, let eventRef else { return OSStatus(eventNotHandledErr) }
                var incomingID = EventHotKeyID()
                let err = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &incomingID
                )
                guard err == noErr,
                      incomingID.signature == GlobalHotKeyManager.hotKeySignature,
                      incomingID.id == GlobalHotKeyManager.hotKeyID
                else {
                    return OSStatus(eventNotHandledErr)
                }

                let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in
                    manager.onTrigger()
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )

        guard statusInstall == noErr else { return }

        let keyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.hotKeyID)
        // 默认快捷键：⌘⇧E (kVK_ANSI_E = 0x0E)
        let modifiers = UInt32(cmdKey | shiftKey)
        let regStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_E),
            modifiers,
            keyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if regStatus != noErr {
            unregister()
        }
    }

    public func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }
}
