import Carbon
import Foundation

/// 基于 macOS 原生 Carbon RegisterEventHotKey 的全局热键管理器：
/// - ⌘⇧E：呼出/收起弹窗
/// - ⌘⇧N：一键切换降噪 ↔ 通透（环境声）
/// 零辅助功能/键盘监控隐私权限，平时完全休眠不占用 CPU
@MainActor
public final class GlobalHotKeyManager {
    private var popupHotKeyRef: EventHotKeyRef?
    private var ancHotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let onTriggerPopup: () -> Void
    private let onTriggerToggleANC: () -> Void

    private static let hotKeySignature: OSType = 0x42504F50 // 'BPOP'
    private static let popupHotKeyID: UInt32 = 1
    private static let ancHotKeyID: UInt32 = 2

    public init(
        onTrigger: @escaping () -> Void,
        onToggleANC: @escaping () -> Void = {}
    ) {
        self.onTriggerPopup = onTrigger
        self.onTriggerToggleANC = onToggleANC
    }

    public func setEnabled(_ enabled: Bool) {
        if enabled {
            register()
        } else {
            unregister()
        }
    }

    public func register() {
        guard popupHotKeyRef == nil && ancHotKeyRef == nil else { return }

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
                      incomingID.signature == GlobalHotKeyManager.hotKeySignature
                else {
                    return OSStatus(eventNotHandledErr)
                }

                let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                switch incomingID.id {
                case GlobalHotKeyManager.popupHotKeyID:
                    Task { @MainActor in manager.onTriggerPopup() }
                    return noErr
                case GlobalHotKeyManager.ancHotKeyID:
                    Task { @MainActor in manager.onTriggerToggleANC() }
                    return noErr
                default:
                    return OSStatus(eventNotHandledErr)
                }
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )

        guard statusInstall == noErr else { return }

        let modifiers = UInt32(cmdKey | shiftKey)

        let popupKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.popupHotKeyID)
        _ = RegisterEventHotKey(
            UInt32(kVK_ANSI_E),
            modifiers,
            popupKeyID,
            GetApplicationEventTarget(),
            0,
            &popupHotKeyRef
        )

        let ancKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.ancHotKeyID)
        _ = RegisterEventHotKey(
            UInt32(kVK_ANSI_N),
            modifiers,
            ancKeyID,
            GetApplicationEventTarget(),
            0,
            &ancHotKeyRef
        )

        if popupHotKeyRef == nil && ancHotKeyRef == nil {
            unregister()
        }
    }

    public func unregister() {
        if let ref = popupHotKeyRef {
            UnregisterEventHotKey(ref)
            popupHotKeyRef = nil
        }
        if let ref = ancHotKeyRef {
            UnregisterEventHotKey(ref)
            ancHotKeyRef = nil
        }
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }
}
