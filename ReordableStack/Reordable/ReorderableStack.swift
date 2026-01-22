//
//  ReorderableStack.swift
//  ReorderableStack
//
//  Created by BingBing on 2026/1/21.
//

import SwiftUI

struct ReorderableStack<Data, ID, Content>: View where Data: RandomAccessCollection, ID: Hashable, Content: View {
    
    var data: Data
    var id: KeyPath<Data.Element, ID>
    
    @ViewBuilder
    var content: (Data.Element) -> Content
    
    let coordinateSpaceName = "reorderable-drag-space-name"
    
    @Environment(\.hasActiveDragHandle) private var locked
    
    @State private var positions: [ID: ReorderablePosition] = [:]
    
    @State private var dragging: ID?
    @State private var dragOffset: CGFloat = 0
    private var positionOffset: CGFloat {
        guard let dragging, let initialIndex else { return .zero }
        
        let currentIndex = data.firstIndex(where: { $0[keyPath: id] == dragging })!
        let nextIndex = data.index(after: currentIndex)
        
        if currentIndex > initialIndex {
            print("b")
            return data[initialIndex...currentIndex].map { datum in
                positions[datum[keyPath: id]]?.span ?? 0
            }
            .reduce(0, -)
            
        } else if currentIndex < initialIndex {
            print("a")
            return data[nextIndex ... initialIndex].map { datum in
                positions[datum[keyPath: id]]?.span ?? 0
            }
            .reduce(0, +)
        }
        
        return .zero
    }
    
    @State private var initialIndex: Data.Index?
    @State private var scrollViewDragLocation: CGFloat? = nil
    
    init(data: Data, id: KeyPath<Data.Element, ID>, content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
        self.id = id
    }
    
    var body: some View {
        ForEach(data, id: id) { datum in
            let datumId = datum[keyPath: id]
            
            let dragCoordinateGesture = DragGesture(minimumDistance: 0, coordinateSpace: .named(coordinateSpaceName))
            let scrollCoordinateGesture = DragGesture(minimumDistance: 0, coordinateSpace: .named("Scroll"))
            
            /// two gesture to get
            let gesture = SimultaneousGesture(dragCoordinateGesture, scrollCoordinateGesture)
                .onChanged { value in
                    guard let contentViewDrag = value.first,
                          let scrollViewDrag = value.second else {
                        return
                    }
                    handleOnDrag(contentViewDrag, scrollViewDrag, datum: datum)
                }
                .onEnded { value in
                    dragging = nil
                    dragOffset = .zero
                    scrollViewDragLocation = nil
                }
            
            content(datum)
                .gesture(gesture, isEnabled: !locked)
                .preference(key: HasDragHandlePreferenceKey.self, value: true)
                .background {
                    GeometryReader { proxy in
                        Color.clear
                            .preference(
                                key: ReorderableFramePreference.self,
                                value: ReorderablePosition(proxy.frame(in: .named(coordinateSpaceName)))
                            )
                    }
                }
                .onPreferenceChange(ReorderableFramePreference.self) { position in
                    positions[datumId] = position
                }
                .offset(y: offset(for: datumId))
        }
        .modifier(ExclusiveDragScope())
        .coordinateSpace(name: coordinateSpaceName)
    }
    
    private func handleOnDrag(_ contentViewDrag: DragGesture.Value, _ scrollViewDrag: DragGesture.Value, datum: Data.Element) {
        
        let datumId = datum[keyPath: id]
        let currentIndex = data.firstIndex(where: { $0[keyPath: id] == datumId })!
        
        if dragging == nil {
            dragging = datumId
            initialIndex = currentIndex
        }
        
        dragOffset = contentViewDrag.translation.height
    }
    
    private func offset(for id: ID) -> CGFloat {
        guard id == dragging else { return .zero }
        let offset = dragOffset + positionOffset
        return offset
    }
}

extension ReorderableStack where Data.Element: Identifiable, ID == Data.Element.ID {
    
    init(data: Data, content: @escaping (Data.Element) -> Content) {
        self.init(data: data, id: \.id, content: content)
    }
}

private struct ExclusiveDragScope: ViewModifier {
    @State private var alreadyHasDragHandle = false

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(HasDragHandlePreferenceKey.self) {
                alreadyHasDragHandle = $0
            }
            .environment(\.hasActiveDragHandle, alreadyHasDragHandle)
    }
}

private struct HasDragHandlePreferenceKey: PreferenceKey {
    static var defaultValue: Bool = false
    
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

private struct HasActiveDragHandleKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

private extension EnvironmentValues {
    var hasActiveDragHandle: Bool {
        get { self[HasActiveDragHandleKey.self] }
        set { self[HasActiveDragHandleKey.self] = newValue }
    }
}

private struct ReorderableFramePreference: PreferenceKey {
    static let defaultValue: ReorderablePosition = ReorderablePosition(.zero)
    
    static func reduce(value: inout ReorderablePosition, nextValue: () -> ReorderablePosition) {
        value = nextValue()
    }
}

private struct ReorderablePosition: Equatable {
    var minY: CGFloat
    var maxY: CGFloat
    
    init(_ frame: CGRect) {
        minY = frame.minY
        maxY = frame.maxY
    }
    
    var span: CGFloat { maxY - minY }
}

#Preview {
    LazyVStack {
        ReorderableStack(data: 0..<10, id: \.self) { index in
            Text("\(index)")
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 16)
                .border(Color.blue)
        }
    }
    .frame(maxHeight: .infinity, alignment: .top)
}
