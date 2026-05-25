import SwiftUI

public struct HandwritingAnswerView: View {
    @Binding public var recognizedText: String
    @Binding public var drawingData: Data?
    @State private var undoToken = 0
    @State private var clearToken = 0
    @State private var isCanvasActive = true

    public init(recognizedText: Binding<String>, drawingData: Binding<Data?>) {
        self._recognizedText = recognizedText
        self._drawingData = drawingData
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            #if os(iOS) && canImport(PencilKit)
            if isCanvasActive {
                PencilCanvasView(drawingData: $drawingData, undoToken: undoToken, clearToken: clearToken)
                    .frame(minHeight: 380)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.quaternary))
            }
            #else
            RoundedRectangle(cornerRadius: 8)
                .fill(.thinMaterial)
                .overlay(Text("手書き入力はiPad/iPhone実機で有効です。"))
                .frame(minHeight: 320)
            #endif

            TextField("AIが認識した文字、または手動入力", text: $recognizedText)
                .textFieldStyle(.roundedBorder)

            HStack {
                #if os(iOS) && canImport(PencilKit)
                Button {
                    undoToken += 1
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
                #endif

                Button {
                    clearToken += 1
                    drawingData = nil
                    recognizedText = ""
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                .buttonStyle(.bordered)
            }
        }
        .onAppear {
            isCanvasActive = true
        }
        .onDisappear {
            isCanvasActive = false
        }
    }
}

#if os(iOS) && canImport(PencilKit)
import PencilKit

public struct PencilCanvasView: UIViewRepresentable {
    @Binding public var drawingData: Data?
    public var undoToken: Int
    public var clearToken: Int

    public init(drawingData: Binding<Data?>, undoToken: Int, clearToken: Int) {
        self._drawingData = drawingData
        self.undoToken = undoToken
        self.clearToken = clearToken
    }

    public func makeUIView(context: Context) -> PKCanvasView {
        let view = PKCanvasView()
        view.delegate = context.coordinator
        view.backgroundColor = .systemBackground
        view.isOpaque = true
        view.isUserInteractionEnabled = true
        view.alwaysBounceVertical = false
        view.drawingPolicy = .anyInput
        view.tool = PKInkingTool(.pen, color: .label, width: 4)
        context.coordinator.canvasView = view
        DispatchQueue.main.async {
            view.becomeFirstResponder()
            context.coordinator.configureToolPicker(for: view)
        }
        return view
    }

    public func updateUIView(_ uiView: PKCanvasView, context: Context) {
        if context.coordinator.lastClearToken != clearToken {
            context.coordinator.lastClearToken = clearToken
            uiView.drawing = PKDrawing()
            drawingData = nil
        }

        if context.coordinator.lastUndoToken != undoToken {
            context.coordinator.lastUndoToken = undoToken
            uiView.undoManager?.undo()
            drawingData = uiView.drawing.strokes.isEmpty ? nil : uiView.drawing.dataRepresentation()
        }

        uiView.becomeFirstResponder()
        context.coordinator.configureToolPicker(for: uiView)
    }

    public static func dismantleUIView(_ uiView: PKCanvasView, coordinator: Coordinator) {
        coordinator.hideToolPicker()
        uiView.resignFirstResponder()
        uiView.delegate = nil
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(drawingData: $drawingData)
    }

    public final class Coordinator: NSObject, PKCanvasViewDelegate {
        @Binding private var drawingData: Data?
        weak var canvasView: PKCanvasView?
        var toolPicker: PKToolPicker?
        var isObservingToolPicker = false
        var lastUndoToken = 0
        var lastClearToken = 0

        init(drawingData: Binding<Data?>) {
            self._drawingData = drawingData
        }

        func configureToolPicker(for canvasView: PKCanvasView) {
            if toolPicker == nil {
                toolPicker = PKToolPicker()
            }
            toolPicker?.setVisible(true, forFirstResponder: canvasView)
            if !isObservingToolPicker {
                toolPicker?.addObserver(canvasView)
                isObservingToolPicker = true
            }
            canvasView.becomeFirstResponder()
        }

        func hideToolPicker() {
            guard let canvasView else { return }
            toolPicker?.setVisible(false, forFirstResponder: canvasView)
            if isObservingToolPicker {
                toolPicker?.removeObserver(canvasView)
                isObservingToolPicker = false
            }
            canvasView.resignFirstResponder()
        }

        public func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            drawingData = canvasView.drawing.strokes.isEmpty ? nil : canvasView.drawing.dataRepresentation()
        }

        deinit {
            hideToolPicker()
        }
    }
}
#endif
