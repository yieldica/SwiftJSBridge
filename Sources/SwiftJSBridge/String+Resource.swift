//
//  String+Resource.swift
//  SwiftJSBridge
//
//  Created by Claude on 2026/3/19.
//

import Foundation

extension String {
    init?(fileName: String, type: String, bundle: Bundle = Bundle.main) {
        guard let path = bundle.path(forResource: fileName, ofType: type) else {
            return nil
        }
        do {
            try self.init(contentsOfFile: path)
        } catch {
            return nil
        }
    }
}
