//
//  PaymentInfo.swift
//  HiRead
//
//  Created by Shuqy on 2020/11/17.
//

import Foundation
import StoreKit


struct PaymentProductInfoRequestResult {
    public let products: Array<SKProduct>
    public let invalidProductIDs: Array<String>
    public let error: Error?
}

class SSPaymentProductInfoRequest: NSObject {
    
    typealias RequestCompletion = (PaymentProductInfoRequestResult) -> Void

    private var productRequest: SKProductsRequest
    private var requestionCompletion: RequestCompletion?
    
    init(productIdentifiers: Set<String>,
         requestCompletoin: RequestCompletion?) {
        productRequest = SKProductsRequest(productIdentifiers: productIdentifiers)
        requestionCompletion = requestCompletoin
        super.init()
        productRequest.delegate = self
    }
    
    convenience init(productIdentifier: String,
                     requestCompletoin: RequestCompletion?) {
        self.init(productIdentifiers: Set<String>([productIdentifier]),
                  requestCompletoin: requestCompletoin)
    }
    
    func start() {
        productRequest.start()
    }
    
    func cancel() {
        productRequest.cancel()
    }

}

extension SSPaymentProductInfoRequest: SKProductsRequestDelegate {
    func productsRequest(_ request: SKProductsRequest, didReceive response: SKProductsResponse) {
        let products = response.products
        let invalidProductIDs = response.invalidProductIdentifiers
        requestCallBack(PaymentProductInfoRequestResult(products: products,
                                        invalidProductIDs: invalidProductIDs,
                                        error: nil))
    }
    
    func requestDidFinish(_ request: SKRequest) {

    }

    func request(_ request: SKRequest, didFailWithError error: Error) {
        requestCallBack(PaymentProductInfoRequestResult(products: [],
                                        invalidProductIDs: [],
                                        error: error))
    }
    
    func requestCallBack(_ result: PaymentProductInfoRequestResult) {
        guard let requestCompletion = requestionCompletion  else { return }
        DispatchQueue.main.async {
            requestCompletion(result)
        }
    }
}
