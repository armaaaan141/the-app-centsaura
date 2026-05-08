//
//  ContentView.swift
//  Centsaura
//
//  Created by Armaan manjiyani on 5/7/26.
//

import SwiftUI

struct ContentView: View {
    @Binding var document: CentsauraDocument

    var body: some View {
        TextEditor(text: $document.text)
    }
}

#Preview {
    ContentView(document: .constant(CentsauraDocument()))
}
