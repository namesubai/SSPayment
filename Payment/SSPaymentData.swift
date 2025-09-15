//
//  SSPaymentData.swift
//  HiRead
//
//  Created by Shuqy on 2020/11/16.
//

import Foundation

struct SSPaymentData: Codable, CustomStringConvertible, Hashable {
    enum CodingKeys: String, CodingKey {
        case symbol
        case itemId
        case subscribe_id
        case item_type
        case userId
        case productIdentifier
        case transactionId
        case orderNo
        case price
        case isSubscription
        case transactionDate
        case isPermanentMember
    }
    var symbol: String?
    var itemId: String? // 商品编号 比如组件编号 widget_sn   内购商品才有
    var subscribe_id: String? // 订阅产品编号
    var item_type: String? // 商品类型 1组件 2主题   内购商品才有
    var userId: Int?
    var productIdentifier: String?
    var transactionId: String?
    var orderNo: String?
    var price: String?
    var priceCurrency: String?
    var isSubscription: Bool = false
    var transactionDate: Date?
    var purchaseCompletion: PurchaseCompletion?
    var validReciptAction: ValidReciptAction?
    var uuId: String?
    /// 是否刷新收据
    var isRefreshReceipt: Bool = false
    var desc: String?
    var isRestore: Bool = false
    var orignalTransactionId: String?
    /// 是否免费试用
    var trial: Bool = false
    /// 用户点击购买
    var isUserTouchBuy: Bool  {
        uuId != nil
    }
    /// 是否永久会员购买
    var isPermanentMember: Bool = false
    var description: String {
        return "userId: \(userId ?? 0)\n" +
        "orderNo: \(orderNo ?? "null")\n" +
        "productIdentifier: \(productIdentifier ?? "null")\n" +
        "price: \(price ?? "null")\n" +
        "priceCurrency: \(priceCurrency ?? "null")\n"
        "symbol: \(symbol ?? "null")\n" +
        (transactionDate != nil ? "transactionDate:\(transactionDate!)\n" : "transactionDate :nil\n") +
        "itemId: \(itemId ?? "nil")\n" +
        "transactionId: \("\(transactionId ?? "null")\n")" +
        "isSubscription: \(isSubscription)"
    }
    func hash(into hasher: inout Hasher) {
        hasher.combine(userId)
        hasher.combine(orderNo)
        hasher.combine(productIdentifier)
        hasher.combine(transactionId)
        hasher.combine(price)
        hasher.combine(symbol)
        hasher.combine(transactionDate)

    }
    
    static func == (lhs: SSPaymentData, rhs: SSPaymentData) -> Bool {
        return lhs.hashValue == rhs.hashValue
    }
    
}


extension SSPaymentData {
    func coverData() -> Data? {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(self) {
            return data
        }
        
        return nil
    }
    
   static func coverObject(data: Data) -> SSPaymentData? {
        let decoder = JSONDecoder()
        if let obj = try? decoder.decode(SSPaymentData.self, from: data) {
            return obj
        }
        return nil
    }
}
