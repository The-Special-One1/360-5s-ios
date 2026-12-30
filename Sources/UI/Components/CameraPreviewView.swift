import AVFoundation
import SwiftUI

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    var onTapFocus: ((CGPoint) -> Void)?
    var onLongPressLock: ((CGPoint) -> Void)?

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        view.onTapFocus = onTapFocus
        view.onLongPressLock = onLongPressLock
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.onTapFocus = onTapFocus
        uiView.onLongPressLock = onLongPressLock
    }

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        var onTapFocus: ((CGPoint) -> Void)?
        var onLongPressLock: ((CGPoint) -> Void)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
            longPress.minimumPressDuration = 0.5
            addGestureRecognizer(tap)
            addGestureRecognizer(longPress)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
            let pt = videoPreviewLayer.captureDevicePointConverted(fromLayerPoint: gesture.location(in: self))
            onTapFocus?(pt)
        }

        @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began else { return }
            let pt = videoPreviewLayer.captureDevicePointConverted(fromLayerPoint: gesture.location(in: self))
            onLongPressLock?(pt)
        }
    }
}
