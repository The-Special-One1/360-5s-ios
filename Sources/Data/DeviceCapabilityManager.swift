import AVFoundation
import UIKit

enum DeviceCapabilityManager {
    static func detect() -> DeviceCapabilities {
        let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)

        var supports4K30 = false
        var supports4K60 = false
        var supports10BitHDR = false
        var supportsManualFocus = false
        var supportsTorch = false
        var supportsProRes = false
        var supportsAppleLog = false

        if let cam = back {
            supportsTorch = cam.hasTorch
            supportsManualFocus = cam.isFocusModeSupported(.locked)

            for format in cam.formats {
                let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
                let maxFps = format.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() ?? 0
                if dims.width >= 3840 && dims.height >= 2160 {
                    if maxFps >= 29.9 { supports4K30 = true }
                    if maxFps >= 59.9 { supports4K60 = true }
                }
                if format.supportedColorSpaces.contains(.HLG_BT2020) {
                    supports10BitHDR = true
                }
                if #available(iOS 17.0, *) {
                    if format.supportedColorSpaces.contains(.appleLog) {
                        supportsAppleLog = true
                    }
                }
            }

            if #available(iOS 15.1, *) {
                let output = AVCaptureMovieFileOutput()
                let session = AVCaptureSession()
                if let input = try? AVCaptureDeviceInput(device: cam),
                   session.canAddInput(input),
                   session.canAddOutput(output) {
                    session.addInput(input)
                    session.addOutput(output)
                    supportsProRes = output.availableVideoCodecTypes.contains(.proRes422)
                        || output.availableVideoCodecTypes.contains(.proRes422Proxy)
                }
            }
        }

        let tier: SupportTier
        if (supports10BitHDR || supportsAppleLog || supportsProRes) && supports4K30 {
            tier = .aCreator
        } else if supports4K30 {
            tier = .bPlus
        } else if back != nil || front != nil {
            tier = .cStandard
        } else {
            tier = .unknown
        }

        return DeviceCapabilities(
            modelName: UIDevice.current.model,
            osVersion: "iOS \(UIDevice.current.systemVersion)",
            hasBackCamera: back != nil,
            hasFrontCamera: front != nil,
            supports4K30: supports4K30,
            supports4K60: supports4K60,
            supportsProRes: supportsProRes,
            supportsAppleLog: supportsAppleLog,
            supports10BitHDR: supports10BitHDR,
            supportsManualFocus: supportsManualFocus,
            supportsTorch: supportsTorch,
            tier: tier
        )
    }
}
