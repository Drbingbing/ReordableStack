//
//  Untitled.swift
//  ReordableStack
//
//  Created by BingBing on 2026/1/21.
//

import SwiftUI

struct ReorderableModifier: ViewModifier {
    
    var onDrag: (DragGesture.Value) -> Void
    
    func body(content: Content) -> some View {
        let gesture = DragGesture(minimumDistance: 0)
            .onChanged { value in
                onDrag(value)
            }
            .onEnded { value in
                
            }
        
        content
            .gesture(gesture)
    }
}

extension View {
    
    func reorderable(onDrag: @escaping (DragGesture.Value) -> Void) -> some View {
        modifier(ReorderableModifier(onDrag: onDrag))
    }
}
