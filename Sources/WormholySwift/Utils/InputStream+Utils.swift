//
//  InputStream+Utils.swift
//  Wormholy-iOS
//
//  Created by Paolo Musolino on 14/12/2020.
//  Copyright © 2020 Wormholy. All rights reserved.
//

import Foundation

extension InputStream {
    func readBody(limit: Int) -> (data: Data, truncated: Bool) {
        guard limit > 0 else { return (Data(), true) }
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        open()
        defer { close() }

        while result.count < limit {
            let count = read(&buffer, maxLength: min(buffer.count, limit - result.count))
            guard count > 0 else { return (result, count < 0) }
            result.append(buffer, count: count)
        }
        return (result, read(&buffer, maxLength: 1) != 0)
    }
}
