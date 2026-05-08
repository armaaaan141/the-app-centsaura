//
//  CentsauraApp.swift
//  Centsaura
//
//  Created by Armaan manjiyani on 5/7/26.
//

import SwiftUI

@main
struct CentsauraApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: CentsauraDocument()) { file in
            ContentView(document: file.$document)
        }
    }
}
