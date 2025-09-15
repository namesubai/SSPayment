//
//  SSPaymentUtil.swift
//  HiRead
//
//  Created by Shuqy on 2020/11/17.
//

import Foundation
import StoreKit
import RxSwift

public protocol PaymentTransaction {
    var transactionDate: Date? { get }
    var transactionState: SKPaymentTransactionState { get }
    var transactionIdentifier: String? { get }
}

extension SKPaymentTransaction : PaymentTransaction {}

enum SSRestoreError: Error {
    case cancel
    case noRecord
    case timeout
    case noNetwork
    case other(erro: Error)
    
    var message: String {
        switch self {
        case .cancel:
            return Strings.hi_widget_285()
        case .noRecord:
            return Strings.hi_widget_286()
        case .timeout:
            return Strings.hi_widget_287()
        case .noNetwork:
            return Strings.hi_widget_288()
        case .other:
            return Strings.hi_widget_251()
        }
    }
}

enum PurchaseState {
    case unknow
    /// 越狱不能支付
    case jailbrokenNotSupportPayment
    /// 模拟器不支持支付
    case simulationNotSupportPayment
    /// 当前设备不支持支付
    case deviceNotSupportPayment
    /// productid 为空
    case productIndentifierIsNil
    /// 获取商品信息失败
    case queryProductFailure
    /// 取消支付
    case paymentCancelled
    /// 支付无效
    case paymentInvalid
    /// 不支持支付
    case paymentNotAllowed
    /// 商品无效
    case storeProductNotAvailable
    /// 请求超时
    case requestTimeout
    /// 购买失败
    case purchaseFailure(error: Error)
    /// 正在购买
    case purchasing
    /// 已购买
    case purchased
    /// 购买成功，已验证收据，finish
    case purchaseSuccess(result: Any)
    /// 购买成功，已验证收据失败
    case purchaseValidFailure(error: Error)
    /// 订单创建失败
    case creatOrderFailure(error: Error)
    /// 支付是没有网络
    case payNotNetwork
    var message: String {
        switch self {
            case .unknow: return Strings.hi_widget_289()
            case .jailbrokenNotSupportPayment: return "越狱手机不支持支付"
            case .simulationNotSupportPayment: return "模拟器不支持支付"
            case .deviceNotSupportPayment: return "当前设备不支持支付"
            case .productIndentifierIsNil: return "商品ID为空"
            case .queryProductFailure: return "验证商店商品失败"
            case .paymentCancelled: return "取消支付"
            case .paymentInvalid: return "支付无效"
            case .paymentNotAllowed: return "不支持支付"
            case .storeProductNotAvailable: return "商品无效"
            case .purchaseFailure(let error): return  (error as NSError).localizedDescription.count > 0 ? (error as NSError).localizedDescription : "购买失败"
            case .purchased: return "已购买该商品"
            case .purchasing: return Strings.hi_widget_271()
            case .purchaseSuccess: return Strings.hi_widget_248()
            case .requestTimeout: return "请求超时"
            case .purchaseValidFailure:  return "验证收据失败"
            case .creatOrderFailure: return "创建订单失败"
            case .payNotNetwork: return "无法连接网络"
        }
    }
    
}

struct PurchaseResult: CustomDebugStringConvertible {
    var productId: String?
    var quantity: Int?
    var transaction: PaymentTransaction?
    var originalTransaction: PaymentTransaction?
    var state: PurchaseState
    var paymentData: SSPaymentData?
    var debug: SSPaymentDebug?
    var debugDescription: String {
        return
            "productId: \(productId ?? "")\n" +
            "quantity: \(quantity ?? 0)\n" +
            "paymentData: \(String(describing: paymentData))\n"
    }
    
    var isAd: Bool = false
    /// 给视频激励广告占位用对象
    static var ad: PurchaseResult { PurchaseResult(state: .purchased, isAd: true) }
}

class HandleTransactionData {
    var transcation: SKPaymentTransaction
    var paymentData: SSPaymentData? = nil
    init (transcation: SKPaymentTransaction, paymentData: SSPaymentData? = nil) {
        self.transcation = transcation
        self.paymentData = paymentData
    }
}

extension SSPaymentUtil {
    static let purchaseCompletionNotification: NSNotification.Name = NSNotification.Name(rawValue: "payment.notification.purchaseCompletion")
}
typealias PurchaseCompletion = (PurchaseResult) -> Void
typealias ValidReciptAction = () -> Void
typealias RestoreCompletion = (SSRestoreError?) -> Void
typealias AppStroeBuyTrigger = (SKPaymentQueue, SKPayment, SKProduct) -> Void

class SSPaymentUtil: NSObject, SKPaymentTransactionObserver {
    private var creatOrderAndReceipt: SSPaymentCreatOrderAndReciptValidator {
        didSet {
            creatOrderAndReceipt.debug = paymentDebug
        }
    }
    private var paymentInfo: SSPaymentProductInfoRequest?
    var userId: String
    private var dataStore: SSPaymentDataStorage
    private var paymentQueue = SKPaymentQueue.default()
    private var paymentDebug = SSPaymentDebug()
    private var paymentData: SSPaymentData?
    private var isValiadUnfinishCompletion: Bool = false
    private var restoreCompletion: RestoreCompletion?
    private var appStroeBuyTrigger: AppStroeBuyTrigger?
    private var handleTransctionDatas = [HandleTransactionData]()
    init(userId: String, creatOrderAndReceipt: SSPaymentCreatOrderAndReciptValidator) {
        dataStore = SSPaymentDataStorage(userId: userId)
        self.userId = userId
        self.creatOrderAndReceipt = creatOrderAndReceipt
        super.init()
        if SKPaymentQueue.canMakePayments() {
            paymentQueue.add(self)
        }

    }
    
    func handleUnFinishPaymentTranscation() {
        self.paymentDebug.debugString = ""
        self.paymentDebug.debug("开始处理没finish的订单")
        
    }
    
    func reStartVerify(result: PurchaseResult, completion: @escaping PurchaseCompletion) {
        self.paymentData = result.paymentData
        self.paymentData?.purchaseCompletion = completion

        self.paymentDebug.debug("验证失败的订单，重新发起验证")
        
        valifyPaymentOrder(paymentData: result.paymentData!, transcation: result.transaction as! SKPaymentTransaction, completion: {})
    }
    
    func startPurchase(paymentData: SSPaymentData, validReciptAction: ValidReciptAction? = nil, completion: @escaping PurchaseCompletion) {
        var paymentData = paymentData
        paymentData.purchaseCompletion = completion
        paymentData.validReciptAction = validReciptAction
        paymentData.uuId = UUID().uuidString
        self.paymentData = paymentData
        self.paymentDebug.debugString = ""
        if isSimulator() {
        paymentDebug.debug(PurchaseState.simulationNotSupportPayment.message)
        self.handlePurchaseResult(result: PurchaseResult(state: .simulationNotSupportPayment), paymentData: paymentData)
        return
        }
        
        if isJailbroken {
            paymentDebug.debug(PurchaseState.jailbrokenNotSupportPayment.message)
            self.handlePurchaseResult(result: PurchaseResult(state: .jailbrokenNotSupportPayment), paymentData: paymentData)
            return
        }
        
        if !SKPaymentQueue.canMakePayments() {
            paymentDebug.debug(PurchaseState.deviceNotSupportPayment.message)
            self.handlePurchaseResult(result: PurchaseResult(state: .deviceNotSupportPayment), paymentData: paymentData)
            return
        }
        
        if let productIdentifier = paymentData.productIdentifier {
            paymentInfo = SSPaymentProductInfoRequest(productIdentifier: productIdentifier) { [weak self] (result) in
                if result.products.count > 0 {
                    let product = result.products.first!
                    let payment = SKMutablePayment(product: product)
                    payment.applicationUsername = "\(paymentData.userId ?? 0)"
                    paymentData.price = product.price.stringValue
                    paymentData.priceCurrency = product.priceLocale.currencyCode
                    paymentData.trial = product.introductoryPrice?.paymentMode == .freeTrial
                    self?.paymentData = paymentData
                    self?.paymentQueue.add(payment)
                    self?.paymentDebug.debug("获取苹果服务器商品信息成功")
                } else if result.invalidProductIDs.count > 0 {
                    self?.paymentDebug.debug(PurchaseState.storeProductNotAvailable.message)
                    self?.handlePurchaseResult(result: PurchaseResult(state: .storeProductNotAvailable), paymentData: paymentData)
                } else {
                    self?.paymentDebug.debug(PurchaseState.queryProductFailure.message)
                    self?.handlePurchaseResult(result: PurchaseResult(state: .queryProductFailure), paymentData: paymentData)

                }
            }
            paymentInfo!.start()
            
        } else {
            paymentDebug.debug(PurchaseState.productIndentifierIsNil.message)
            self.handlePurchaseResult(result: PurchaseResult(state: .productIndentifierIsNil), paymentData: paymentData)
        }
       
    }
    
    func finishTranscation(transcation: SKPaymentTransaction) {
        paymentQueue.finishTransaction(transcation)
    }
    
    func creadOrderAndValidPayment(paymentData: SSPaymentData, transcation: SKPaymentTransaction, isNeedCreatOrder: Bool, completion: @escaping() -> Void) {
        var paymentData = paymentData
        paymentData.orignalTransactionId = transcation.original?.transactionIdentifier
        if isNeedCreatOrder {
            /// 创建订单
            paymentData.validReciptAction?()
            creatOrderAndReceipt.creatOrder(paymentData: paymentData, success: {
                orderResult, data in
                self.valifyPaymentOrder(paymentData: data, transcation: transcation, completion: completion)
                self.paymentDebug.debug("创建订单成功")
            }, failure: {
                error, data in
                let result = PurchaseResult(productId:
                                                transcation.payment.productIdentifier,
                                            quantity: transcation.payment.quantity,
                                            transaction: transcation,
                                            originalTransaction:
                                                transcation.original,
                                            state: .creatOrderFailure(error: error),
                                            paymentData: data)
                self.handlePurchaseResult(result: result, paymentData: data)
                self.paymentDebug.debug("创建订单失败" + error.localizedDescription)
                completion()
            })
           
        } else {
            paymentData.validReciptAction?()
            self.valifyPaymentOrder(paymentData: paymentData, transcation: transcation, completion: completion)
        }
        
        
    }
    
    func valifyPaymentOrder(paymentData: SSPaymentData, transcation: SKPaymentTransaction, completion: @escaping() -> Void) {
        creatOrderAndReceipt.startValidReceipt(paymentData: paymentData, success: {
            validResult, data in
            var paymentData = paymentData
            self.finishTranscation(transcation: transcation)
            self.paymentDebug.debug("验证成功，开始删除keychain的购买数据")
            if self.dataStore.deletePaymentData(of: paymentData.transactionId!) {
                self.paymentDebug.debug("keychain购买数据删除成功")
            }
            self.paymentDebug.debug("finish订单,交易完成")
            paymentData.orderNo = data.orderNo
            let result = PurchaseResult(productId:
                                            transcation.payment.productIdentifier,
                                        quantity: transcation.payment.quantity,
                                        transaction: transcation,
                                        originalTransaction:
                                            transcation.original,
                                        state: .purchaseSuccess(result: validResult),
                                        paymentData: data)
            
            self.handlePurchaseResult(result: result, paymentData: data)
            completion()
        }, failure: {
            error, data in
            let result = PurchaseResult(productId:
                                            transcation.payment.productIdentifier,
                                        quantity: transcation.payment.quantity,
                                        transaction: transcation,
                                        originalTransaction:
                                            transcation.original,
                                        state: .purchaseValidFailure(error: error),
                                        paymentData: data)
            self.handlePurchaseResult(result: result, paymentData: data)
            self.paymentDebug.debug("验证失败，订单信息：\(data)")
            completion()
        })
        
    }
    
    func handlePurchaseResult(result: PurchaseResult, paymentData: SSPaymentData?) {
    
        DispatchQueue.main.async {
            [weak self] in
            guard let self = self else { return }
            var result = result
            self.paymentDebug.debug("订单信息：\(result)")
            result.debug = self.paymentDebug

            if result.paymentData == nil && paymentData != nil {
                result.paymentData = paymentData
                result.productId = paymentData?.productIdentifier
            }
            if paymentData?.isRestore == true {
                self.restoreCompletion?(nil)
                self.handleTransctionDatas.forEach { data in
                    if data.transcation.transactionState == .restored {
                        self.finishTranscation(transcation: data.transcation)
                        self.dataStore.deletePaymentData(of: data.transcation.transactionIdentifier ?? "")
                        self.handleTransctionDatas.removeAll(where: {$0.transcation.transactionIdentifier == data.transcation.transactionIdentifier})
                    }
                }
                self.addTranscationDatasTask()
                NotificationCenter.default.post(name: SSPaymentUtil.purchaseCompletionNotification, object: self, userInfo: ["result" : result])
            } else {
                NotificationCenter.default.post(name: SSPaymentUtil.purchaseCompletionNotification, object: self, userInfo: ["result" : result])
                
                switch result.state {
                    case .purchasing:
                        break
                    default:
                        if result.transaction == nil {
                            if self.paymentData?.uuId != nil, self.paymentData?.uuId == paymentData?.uuId, let purchaseCompletion = paymentData?.purchaseCompletion {
                                purchaseCompletion(result)
                                self.paymentData = nil
                            }
                        } else {
                            if var hasHandleData = self.handleTransctionDatas.first(where: {$0.transcation.transactionIdentifier == result.transaction?.transactionIdentifier}), let hasPaymentData = hasHandleData.paymentData, hasPaymentData.uuId != nil, hasPaymentData.uuId == paymentData?.uuId, hasPaymentData.uuId == self.paymentData?.uuId, let purchaseCompletion = paymentData?.purchaseCompletion {
                                purchaseCompletion(result)
                                self.paymentData = nil
                                switch result.state {
                                    case .purchaseSuccess:
                                        self.handleTransctionDatas.removeAll(where: {$0.transcation.transactionIdentifier == result.transaction?.transactionIdentifier})
                                        self.addTranscationDatasTask()
                                    default:
                                        break
                                        
                                }
                            }
                        }
                        switch result.state {
                            case .purchaseSuccess:
                                /// 找出对应的旧数据
                                var isHasRemve = false
                                self.handleTransctionDatas.filter({$0.transcation.payment.productIdentifier == result.productId && ($0.transcation.transactionDate ?? Date()) < result.transaction?.transactionDate ?? Date() }).forEach { data in
                                    self.finishTranscation(transcation: data.transcation)
                                    self.dataStore.deletePaymentData(of: data.transcation.transactionIdentifier ?? "")
                                    self.handleTransctionDatas.removeAll(where: {$0.transcation.transactionIdentifier == data.transcation.transactionIdentifier})
                                    isHasRemve = true
                                }
                                if isHasRemve {
                                    self.addTranscationDatasTask()
                                }

                            default:
                                break
                                
                        }
                       
                        
                }
            }
           
        }
        
    }
    
    func restore(completion: @escaping RestoreCompletion) {
        restoreCompletion = completion
        paymentQueue.restoreCompletedTransactions(withApplicationUsername: self.userId)
    }
    
    func appStoreBuyTrigger(completion: @escaping AppStroeBuyTrigger) {
        appStroeBuyTrigger = completion
    }
    
    func finishAllTransctaion() {
        self.handleTransctionDatas.forEach { data in
            finishTranscation(transcation: data.transcation)
            self.dataStore.deletePaymentData(of: data.transcation.transactionIdentifier ?? "")
            self.handleTransctionDatas.removeAll(where: {$0.transcation == data.transcation})
        }
    }
    
    func removeObserver() {
        SKPaymentQueue.default().remove(self)
    }
    var disposeBag = DisposeBag()
    func paymentQueue(_ queue: SKPaymentQueue, updatedTransactions transactions: [SKPaymentTransaction]) {
//        transactions.forEach { transcation in
//            self.finishTranscation(transcation: transcation)
//            self.dataStore.deletePaymentData(of: transcation.transactionIdentifier ?? "")
//        }
//        return
        
        
        /// 筛选交易记录
        let transactions = transactions.sorted(by: {$0.transactionDate ?? Date() > $1.transactionDate ?? Date()}).filter({
            transaction in
            if self.paymentData?.productIdentifier != nil {
                return transaction.payment.productIdentifier == self.paymentData?.productIdentifier
            } else {
                return true
            }
        })
       
//        transactions.forEach({
//            print($0.transactionDate)
//        })
        let handleDatas = transactions.map({HandleTransactionData(transcation: $0, paymentData: self.paymentData)})
        self.handleTransctionDatas.removeAll { handleTranscation in
            if handleDatas.contains(where: { handleTranscation.transcation.transactionIdentifier == $0.transcation.transactionIdentifier }) {
                return true
            }
            return false
        }
        self.handleTransctionDatas.insert(contentsOf: handleDatas, at: 0)
        addTranscationDatasTask()
    }
    
    func addTranscationDatasTask() {
        let handleTransactions = self.handleTransctionDatas.map({self.handleTransaction(transcation: $0.transcation)})
        disposeBag = DisposeBag()
        //        print("======\(handleTransactions.count)")
        self.creatOrderAndReceipt.cancel()
        Observable<Void>.concat(handleTransactions).subscribe(onNext: {
        }).disposed(by: disposeBag)
    }
    
    func paymentQueueRestoreCompletedTransactionsFinished(_ queue: SKPaymentQueue) {
        if queue.transactions.count == 0 {
            self.restoreCompletion?(SSRestoreError.noRecord)
        }
    }
    func paymentQueue(_ queue: SKPaymentQueue, restoreCompletedTransactionsFailedWithError error: Error) {
        let code = (error as? NSError)?.code
        var ssError = SSRestoreError.other(erro: error)
        if code == SKError.overlayTimeout.rawValue  {
            ssError = SSRestoreError.timeout
        }
        if code == SKError.overlayCancelled.rawValue || code == SKError.paymentCancelled.rawValue {
            ssError = SSRestoreError.cancel
        }
        if code == SKError.cloudServiceNetworkConnectionFailed.rawValue  {
            ssError = SSRestoreError.noRecord
        }
        
        self.restoreCompletion?(ssError)
    }
    func paymentQueue(_ queue: SKPaymentQueue, shouldAddStorePayment payment: SKPayment, for product: SKProduct) -> Bool {
        appStroeBuyTrigger?(queue, payment, product)
        return false
    }
    
    func handleTransaction(transcation: SKPaymentTransaction) -> Observable<Void> {
        Observable.create { observer in
            
            if transcation.transactionState == .purchased || transcation.transactionState == .restored  {
                if transcation.original != nil && self.paymentData == nil {
                    // 自动续期
                    self.paymentDebug.debug( (transcation.transactionState == .restored ? "开始验证恢复的订单" : "开始验证自动续期的订单") + (transcation.transactionIdentifier ?? ""))
                    var data = SSPaymentData(userId: Int(self.userId) ?? 0,
                                             productIdentifier: transcation.payment.productIdentifier,
                                             transactionId: transcation.transactionIdentifier)
                    data.isRefreshReceipt = transcation.transactionState == .restored
                    data.isSubscription = true
                    data.transactionDate = transcation.transactionDate
                    if transcation.transactionState == .restored {
                        data.isRestore = true
                    }
                    self.creadOrderAndValidPayment(paymentData: data, transcation: transcation, isNeedCreatOrder: false, completion: {
                        observer.onNext(())
                        observer.onCompleted()
                    })
                } else {
                    
                    if var paymentData = self.paymentData, transcation.payment.productIdentifier == paymentData.productIdentifier {
//                        if transcation.original != nil {
//                            /// 订阅已经购买， 系统弹窗，点击了“好”, 续订会回调， bug: 收据里面会找不到订单
//                            self.finishTranscation(transcation: transcation)
//                            observer.onNext(())
//                            observer.onCompleted()
//                            self.paymentData = nil
//                            self.paymentDebug.debug(PurchaseState.purchased.message)
//                            self.handlePurchaseResult(result: PurchaseResult(state: .purchased), paymentData: self.paymentData)
//
//                            return Disposables.create {
//                            }
//                        }
//                        if transcation.payment.productIdentifier != paymentData.productIdentifier {
//                            observer.onNext(())
//                            observer.onCompleted()
//                            self.paymentData = nil
//                            self.paymentDebug.debug(PurchaseState.unknow.message)
//                            self.handlePurchaseResult(result: PurchaseResult(state: .unknow), paymentData: self.paymentData)
//                            return Disposables.create {
//                            }
//                        }
                        if let transactionIdentifier = transcation.transactionIdentifier {
                            paymentData.transactionId = transactionIdentifier
                        }
                        if let transactionDate = transcation.transactionDate {
                            paymentData.transactionDate = transactionDate
                        }
                        self.paymentDebug.debug("购买成功")
                        /// 保存到keychain
                        paymentData.userId = Int(self.userId) ?? 0
                        self.paymentDebug.debug("开始保存购买数据keychain")
                        if self.dataStore.savePaymentData(paymentData: paymentData) {
                            self.paymentDebug.debug("购买数据保存到keychain成功")
                        } else {
                            self.paymentDebug.debug("购买数据保存到keychain失败")
                        }
                        self.creadOrderAndValidPayment(paymentData: paymentData, transcation: transcation, isNeedCreatOrder: false, completion: {
                            observer.onNext(())
                            observer.onCompleted()
                        })
                    } else {
                        /// 不存在paymentData,从本地读取
                        if let transactionIdentifier = transcation.transactionIdentifier {
                            DispatchQueue.global().async {
                                [weak self] in
                                guard let self = self else { return }
                                let findData = self.dataStore.getPaymentData(of: transactionIdentifier)
                                DispatchQueue.main.async {
                                    if let findData = findData {
                                        self.paymentDebug.debug("开始验证本地没finish的订单" + (transcation.transactionIdentifier ?? ""))
                                        self.creadOrderAndValidPayment(paymentData: findData, transcation: transcation, isNeedCreatOrder: false, completion: {
                                            observer.onNext(())
                                            observer.onCompleted()
                                        })
                                    } else {
                                        self.paymentDebug.debug("开始验证本地不存在的订单" + (transcation.transactionIdentifier ?? ""))
                                        let data = SSPaymentData(userId: Int(self.userId) ?? 0,
                                                                 productIdentifier: transcation.payment.productIdentifier,
                                                                 transactionId: transcation.transactionIdentifier)
                                        self.creadOrderAndValidPayment(paymentData: data, transcation: transcation, isNeedCreatOrder: false, completion: {
                                            observer.onNext(())
                                            observer.onCompleted()
                                        })
                                    }
                                }
                            }
                        }
                       
                    }
                }
                
            } else if transcation.transactionState == .failed {
                let code = (transcation.error as? NSError)?.code
//                if code == 0 {
//                    /// 已经购买
//                    observer.onNext(())
//                    observer.onCompleted()
//                    self.paymentData = nil
//                    self.paymentDebug.debug(PurchaseState.purchased.message)
//                    self.handlePurchaseResult(result: PurchaseResult(state: .purchased), paymentData: self.paymentData)
//                    return Disposables.create {
//                    }
//                }
                
                if code == -1001 || code == SKError.overlayTimeout.rawValue {
                    /// 超时
                    observer.onNext(())
                    observer.onCompleted()
                    self.paymentDebug.debug(PurchaseState.requestTimeout.message)
                    self.handlePurchaseResult(result: PurchaseResult(state: .requestTimeout), paymentData: self.paymentData)
                    return Disposables.create {
                    }
                }
                
                if code == SKError.paymentCancelled.rawValue || code == SKError.overlayCancelled.rawValue {
                    /// 取消
                    self.paymentDebug.debug(PurchaseState.paymentCancelled.message)
                    self.handlePurchaseResult(result: PurchaseResult(state: .paymentCancelled), paymentData: self.paymentData)
                    observer.onNext(())
                    observer.onCompleted()
                    return Disposables.create {
                    }
                }
                
                if code == SKError.cloudServiceNetworkConnectionFailed.rawValue {
                    /// 无网
                    self.paymentDebug.debug(PurchaseState.payNotNetwork.message)
                    self.handlePurchaseResult(result: PurchaseResult(state: .payNotNetwork), paymentData: self.paymentData)
                    observer.onNext(())
                    observer.onCompleted()
                    return Disposables.create {
                    }
                }
                
                self.finishTranscation(transcation: transcation)
                self.paymentDebug.debug(PurchaseState.purchaseFailure(error: transcation.error!).message)
                self.handlePurchaseResult(result: PurchaseResult(state: .purchaseFailure(error: transcation.error!)), paymentData: self.paymentData)
                observer.onNext(())
                observer.onCompleted()
            } else if transcation.transactionState == .purchasing {
                self.paymentDebug.debug(PurchaseState.purchasing.message)
                self.handlePurchaseResult(result: PurchaseResult(state: .purchasing), paymentData: self.paymentData)
            }
            
            return Disposables.create {
            }
        }
    }
    
}

extension SSPaymentUtil {
    var isJailbroken: Bool {
        return jailbreakFileExists
            || sandboxBreached
            || evidenceOfSymbolLinking
    }

    private var evidenceOfSymbolLinking: Bool {
        var sta = stat()
        guard lstat("/Applications", &sta) == 0 else { return false }
        return (sta.st_mode & S_IFLNK == S_IFLNK)
    }

    private var sandboxBreached: Bool {
        guard (try? " ".write(
            toFile: "/private/jailbreak.txt",
            atomically: true, encoding: .utf8)) == nil else {
                return true
        }
        return false
    }

    private var jailbreakFileExists: Bool {
        let jailbreakFilePaths = [
            "/Applications/Cydia.app",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt/"
        ]
        let fileManager = FileManager.default
        return jailbreakFilePaths.contains { path in
            if fileManager.fileExists(atPath: path) {
                return true
            }
            if let file = fopen(path, "r") {
                fclose(file)
                return true
            }
            return false
        }
    }
    
    func isSimulator() -> Bool {
        var isSim = false
        #if arch(i386) || arch(x86_64)
            isSim = true
        #endif
        return isSim
    }

}
