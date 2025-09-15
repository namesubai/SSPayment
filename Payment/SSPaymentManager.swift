//
//  SSPaymentManager.swift
//  HiRead
//
//  Created by Shuqy on 2020/11/16.
//

import Foundation

enum SSPaymentError: Error {
    case creatOrderFailure(error: Error?)
    case validOrder(error: Error?)
    var message: String? {
        switch self {
            case .creatOrderFailure(let error):
                return error?.localizedDescription
            case .validOrder(let error):
                return error?.localizedDescription
        }
    }
}

class SSPaymentManager: NSObject {
    static let shared = SSPaymentManager()
    private var payment: SSPaymentUtil?
    func setPayment(userId: String?)  {
        if self.payment == nil, let userId = userId, userId != "0" {
            let creatOrderAndReciptValidator = CreatOrderAndReceiptValid()
            self.payment = SSPaymentUtil(userId: userId, creatOrderAndReceipt: creatOrderAndReciptValidator)
        } else {
            if let userId = userId, userId != "0"{
                payment?.userId = userId
            }
        }
    }
    
    override init() {
        super.init()
    }
    
    
    func startPurchase(paymentData: SSPaymentData, validReciptAction: ValidReciptAction? = nil, completion: @escaping PurchaseCompletion) {
        setPayment(userId: "\(paymentData.userId ?? 0)")
        payment?.startPurchase(paymentData: paymentData, validReciptAction: validReciptAction, completion: completion)
    }
    func restartVerify(result: PurchaseResult, completion: @escaping PurchaseCompletion){
        setPayment(userId: "\(result.paymentData?.userId ?? 0)")
        payment?.reStartVerify(result: result, completion: completion)
    }
    
    
    func handleUnFinishPaymentTranscation(userid: String) {
        setPayment(userId: userid)
        payment?.handleUnFinishPaymentTranscation()
    }
 
    func restore(userid: String, completion: @escaping RestoreCompletion) {
        setPayment(userId: userid)
        payment?.restore(completion: completion)
    }
    
    func appStroeBuyTrigger(userid: String, completion: @escaping AppStroeBuyTrigger) {
        setPayment(userId: userid)
        payment?.appStoreBuyTrigger(completion: completion)
    }
    
    func finishAllTrascation() {
        setPayment(userId: "")
        payment?.finishAllTransctaion()
    }
    
    func removeObserver() {
        payment?.removeObserver()
    }
}
