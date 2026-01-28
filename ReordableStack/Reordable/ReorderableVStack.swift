//
//  ReorderableVStack.swift
//  ReordableStack
//
//  Created by BingBing on 2026/1/28.
//

import SwiftUI

struct ReorderableVStack<Data, ID, Content>: View where Data: RandomAccessCollection, ID: Hashable, Content: View {
    var data: Data
    var id: KeyPath<Data.Element, ID>
    var onMove: (Int, Int) -> Void
    var spacing: CGFloat
    
    @ViewBuilder
    var content: (_ datum: Data.Element, _ isDragged: Bool) -> Content
    
    let coordinateSpaceName = "ReorderableVStack"
    
    init(_ data: Data, id: KeyPath<Data.Element, ID>, spacing: CGFloat, onMove: @escaping (Int, Int) -> Void, content: @escaping (_ datum: Data.Element, _ isDragged: Bool) -> Content) {
        self.data = data
        self.spacing = spacing
        self.onMove = onMove
        self.content = content
        self.id = id
    }
    
    var body: some View {
        VStack(spacing: spacing) {
            ReorderableStack(
                data,
                id: id,
                onMove: onMove,
                coordinateSpaceName: coordinateSpaceName,
                content: content
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .coordinateSpace(.named(coordinateSpaceName))
    }
}

extension ReorderableVStack where Data.Element: Identifiable, ID == Data.Element.ID {
    
    init(_ data: Data, spacing: CGFloat = 0, onMove: @escaping (Int, Int) -> Void, content: @escaping (_ datum: Data.Element, _ isDragged: Bool) -> Content) {
        self.init(data, id: \.id, spacing: spacing, onMove: onMove, content: content)
    }
}

extension ReorderableVStack where Data.Element: Identifiable, ID == Data.Element.ID, Data: MutableCollection {
    
    init(_ data: Binding<Data>, spacing: CGFloat = 0, content: @escaping (_ datum: Data.Element, _ isDragged: Bool) -> Content) {
        self.init(
            data.wrappedValue,
            spacing: spacing,
            onMove: { from, to in
                withAnimation {
                    data.wrappedValue.move(fromOffsets: IndexSet(integer: from), toOffset: to)
                }
            },
            content: content
        )
    }
}

extension ReorderableVStack where Data: MutableCollection {
    
    init(_ data: Binding<Data>, id: KeyPath<Data.Element, ID>, spacing: CGFloat = 0, content: @escaping (_ datum: Data.Element, _ isDragged: Bool) -> Content) {
        self.init(
            data.wrappedValue,
            id: id,
            spacing: spacing,
            onMove: { from, to in
                withAnimation {
                    data.wrappedValue.move(fromOffsets: IndexSet(integer: from), toOffset: to)
                }
            },
            content: content
        )
    }
}
