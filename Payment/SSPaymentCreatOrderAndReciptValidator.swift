//
//  SSPaymentCreatOrder.swift
//  HiRead
//
//  Created by Shuqy on 2020/12/11.
//

import Foundation
import StoreKit




class SSPaymentCreatOrderAndReciptValidator: NSObject, SKRequestDelegate {
    var completion: ((Data?) -> Void)? = nil
    private var paymentReceiptData: Data? {
        guard let receiptDataURL = Bundle.main.appStoreReceiptURL,
            let data = try? Data(contentsOf: receiptDataURL, options: .alwaysMapped) else {
            return nil
        }
        return data
    }
    func getPaymentReceiptData(isRefresh: Bool = false, completion: @escaping(Data?) -> Void) {
        self.completion = completion
        if isRefresh {
            refreshPaymentReceiptData()
        } else {
            if self.paymentReceiptData != nil {
                self.completion?(self.paymentReceiptData)
            } else {
                refreshPaymentReceiptData()
            }
        }
       
    }
    
    private func refreshPaymentReceiptData() {
        var p: [String : Any]? = nil
//        #if DEBUG
//        p = [SKReceiptPropertyIsExpired: true, SKReceiptPropertyIsRevoked: true, SKReceiptPropertyIsVolumePurchase: true]
//        #endif
        let refresh = SKReceiptRefreshRequest(receiptProperties: p)
        refresh.delegate = self
        refresh.start()
    }
    
    func requestDidFinish(_ request: SKRequest) {
        DispatchQueue.main.async {
            [weak self] in guard let self = self else { return }
            self.completion?(self.paymentReceiptData)
        }
    }
    func request(_ request: SKRequest, didFailWithError error: Error) {
        DispatchQueue.main.async {
            [weak self] in guard let self = self else { return }
            self.completion?(self.paymentReceiptData)
        }
    }
    
    var debug: SSPaymentDebug?
    func creatOrder(paymentData: SSPaymentData, success: @escaping (Any, SSPaymentData) -> Void, failure: @escaping (Swift.Error, SSPaymentData) -> Void) {
       
    }
    func startValidReceipt(paymentData: SSPaymentData, success:@escaping (Any, SSPaymentData) -> Void, failure: @escaping(Swift.Error, SSPaymentData) -> Void) {
        
    }
    
    func cancel() {
        
    }
}

