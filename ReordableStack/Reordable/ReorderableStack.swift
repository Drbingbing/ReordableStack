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
    var onMove: (Int, Int) -> Void
    
    @ViewBuilder
    var content: (_ datum: Data.Element, _ isDragged: Bool) -> Content
    
    let coordinateSpaceName: String
    
    @Environment(\.hasActiveDragHandle) private var locked
    
    @State private var positions: [ID: ReorderablePosition] = [:]
    
    @State private var dragging: ID?
    @State private var dragOffset: CGFloat = 0
    private var positionOffset: CGFloat {
        guard let dragging, let initialIndex else { return .zero }
        
        let currentIndex = data.firstIndex(where: { $0[keyPath: id] == dragging })!
        let nextIndex = data.index(after: currentIndex)
        
        if currentIndex > initialIndex {
            return data[initialIndex...currentIndex].map { datum in
                positions[datum[keyPath: id]]?.span ?? 0
            }
            .reduce(0, -)
            
        } else if currentIndex < initialIndex {
            return data[nextIndex ... initialIndex].map { datum in
                positions[datum[keyPath: id]]?.span ?? 0
            }
            .reduce(0, +)
        }
        
        return .zero
    }
    
    @State private var initialIndex: Data.Index?
    @State private var initialPosition: ReorderablePosition?
    
    @State private var insertionIndex: Data.Index?
    @State private var lastChange: ID?
    @State private var pendingDrop: ID?
    @State private var zIndex: ID?
    
    init(_ data: Data, id: KeyPath<Data.Element, ID>, onMove: @escaping (Int, Int) -> Void, coordinateSpaceName: String, content: @escaping (_ datum: Data.Element, _ isDragged: Bool) -> Content) {
        self.data = data
        self.onMove = onMove
        self.coordinateSpaceName = coordinateSpaceName
        self.content = content
        self.id = id
    }
    
    var body: some View {
        ForEach(data, id: id) { datum in
            let datumId = datum[keyPath: id]
            
            let dragCoordinateGesture = DragGesture(minimumDistance: 2, coordinateSpace: .named(coordinateSpaceName))
            let scrollCoordinateGesture = DragGesture(minimumDistance: 2, coordinateSpace: .named("Scroll"))
            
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
                    guard let contentViewDrag = value.first else { return }
                    handleOnDrop(contentViewDrag, datum: datum)
                }
            
            content(datum, datumId == dragging)
                .gesture(gesture, isEnabled: !locked)
                .overlay {
                    GeometryReader { proxy in
                        Color.clear
                            .preference(
                                key: ReorderableFramePreference.self,
                                value: ReorderablePosition(proxy.frame(in: .named(coordinateSpaceName)))
                            )
                    }
                }
                .preference(key: HasDragHandlePreferenceKey.self, value: true)
                .onPreferenceChange(ReorderableFramePreference.self) { position in
                    positions[datumId] = position
                }
                .offset(y: offset(for: datumId))
                .zIndex(pendingDrop == datumId || dragging == datumId ? 10: 0)
        }
        .modifier(ExclusiveDragScope())
    }
    
    private func handleOnDrop(_ drag: DragGesture.Value, datum: Data.Element) {
       
        if let initialIndex, let insertionIndex {
            let from = data.distance(from: data.startIndex, to: initialIndex)
            let to = data.distance(from: data.startIndex, to: insertionIndex)
            onMove(from, to > from ? to + 1 : to)
        }
        
        withAnimation {
            pendingDrop = datum[keyPath: id]
            dragging = nil
            dragOffset = .zero
            lastChange = nil
            initialIndex = nil
            initialPosition = nil
            insertionIndex = nil
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.pendingDrop = nil
        }
    }
    
    private func handleOnDrag(_ contentViewDrag: DragGesture.Value, _ scrollViewDrag: DragGesture.Value, datum: Data.Element) {
        
        let datumId = datum[keyPath: id]
        let index = data.firstIndex(where: { $0[keyPath: id] == datumId })!
        if dragging == nil {
            dragging = datumId
            initialIndex = index
            initialPosition = positions[datumId]
        }
        dragOffset = contentViewDrag.translation.height
        checkIntersection(position: contentViewDrag.location.y, dragging: datum[keyPath: id], at: index)
    }
    
    private func offset(for datumId: ID) -> CGFloat {
        // 被拖的那一個
        if datumId == dragging {
            return dragOffset + positionOffset
        }
        return offset(forOther: datumId)
    }
    
    private func offset(forOther datumId: ID) -> CGFloat {
        guard let insertionIndex, let initialIndex else { return .zero }
        let height = positions[data[initialIndex][keyPath: id]]?.span ?? 0
        
        let index = data.firstIndex(where: { $0[keyPath: id] == datumId })!
        
        if initialIndex < insertionIndex {
            // down
            if index > initialIndex && index <= insertionIndex {
                return -height
            }
            
        } else if initialIndex > insertionIndex {
            // up
            if index >= insertionIndex && index < initialIndex {
                return height
            }
        }
        
        return .zero
    }
    
    private func checkIntersection(position: CGFloat, dragging: ID?, at index: Data.Index) {
        guard let dragging else { return }
        
        if let initialPosition, initialPosition.contains(position), insertionIndex != nil, lastChange != dragging {
            lastChange = dragging
            withAnimation {
                insertionIndex = initialIndex
            }
            return
        }
        
        guard let intersect = positions.first(where: { $0.value.contains(position) && $0.key != dragging }) else {
            lastChange = nil
            return
        }
        
        guard lastChange != intersect.key, notAtOtherEdge(currentIndex: index, position: position, element: intersect) else { return }
        
        lastChange = intersect.key
        withAnimation {
            insertionIndex = data.firstIndex(where: { $0[keyPath: id] == intersect.key })
        }
    }
    
    private func notAtOtherEdge(currentIndex: Data.Index, position: CGFloat, element: (key: ID, value: ReorderablePosition)) -> Bool {
        let edgeBumperSize: CGFloat = element.value.span * 0.2
        
        guard let otherIndex = data.firstIndex(where: { $0[keyPath: id] == element.key }) else { return true }
        
        if currentIndex > otherIndex {
            if position < element.value.minY + edgeBumperSize && position > element.value.minY {
                return false
            }
        } else {
            if position > element.value.maxY - edgeBumperSize && position < element.value.maxY {
                return false
            }
        }
        
        return true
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
    
    func contains(_ val: CGFloat) -> Bool {
        minY <= val && val <= maxY
    }
}

struct ReorderableViewTest: View {
    
    @State var data = (0..<10).map { Sample(id: $0) }
    
    var body: some View {
        ReorderableVStack($data, spacing: 8) { index, isDragged in
            Text("\(index.id)")
                .frame(maxWidth: .infinity, minHeight: 58)
                .padding(.horizontal, 16)
                .border(Color.blue)
                .background {
                    isDragged ? Color.brown : Color.white
                }
                .animation(.default, value: isDragged)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

struct Sample: Identifiable {
    let id: Int
}

struct OnMoveViewTest: View {
    
    @State var data = (0..<10).map { Sample(id: $0) }
    
    var body: some View {
        List {
            ForEach(data) { index in
                Text("\(index.id)")
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .padding(.horizontal, 16)
                    .border(Color.blue)
                    .background {
                        Color.white
                    }
            }
            .onMove { from, to in
                print("from", from, "to", to)
                withAnimation {
                    data.move(fromOffsets: from, toOffset: to)
                }
            }
        }
    }
}

#Preview {
    ReorderableViewTest()
}

#Preview {
    OnMoveViewTest()
}
