//
//  SSPaymentDebug.swift
//  HiRead
//
//  Created by Shuqy on 2020/11/17.
//

import Foundation

class SSPaymentDebug {
    var debugString = ""
    func debug(_ string: String) {
        debugString += "-->"
        debugString += string
        print("[支付打印]:\(string)")
    }
    
}

