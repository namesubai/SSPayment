//
//  SSPaymentDataStorage.swift
//  HiRead
//
//  Created by Shuqy on 2020/11/16.
//

import Foundation
import KeychainAccess
import SSUtils


private let serviceKey = App.bundleIdentifier + ".payment"
class SSPaymentDataStorage: NSObject {
    //是否需要也保存到沙盒
    var isNeedSaveSanBox: Bool = true
    private(set) var userId: String!
    private var keyChain: Keychain!
    private var lock = NSLock()
    
    init(userId: String) {
        self.userId = userId
        super.init()
        keyChain = Keychain(service: serviceKey + "." + userId)
    }
    
    func savePaymentData(paymentData: SSPaymentData) -> Bool {
        lock.lock()
        defer {
            lock.unlock()
        }
        return commonSavePaymentData(paymentData: paymentData)
    }
    
    @discardableResult func deletePaymentData(of transationId: String) -> Bool {
        lock.lock()
        defer {
            lock.unlock()
        }
        return commonDeletePaymentData(of: transationId)
    }
    
    func getPaymentData(of transationId: String) -> SSPaymentData? {
        lock.lock()
        defer {
            lock.unlock()
        }
        return commonPaymentData(of: transationId)
    }
    
    func paymentDatas() -> [SSPaymentData] {
        lock.lock()
        defer {
            lock.unlock()
        }
        return commonPaymentDatas()
    }
    
    private func sanBoxPathDirectory() -> String {
        var fullPath = Paths.Documents + "/paymentDatas_\(userId ?? "")"
        return fullPath
    }
    
    private func sanBoxPath(key: String) -> URL? {
        let fm = FileManager.default
        var fullPath = sanBoxPathDirectory()

        if !fm.fileExists(atPath: fullPath) {
            try? fm.createDirectory(at: URL(fileURLWithPath: fullPath), withIntermediateDirectories: true)
        }
        fullPath += "/\(key)"
        return URL(fileURLWithPath: fullPath)
    }
    
    private func commonSavePaymentData(paymentData: SSPaymentData) -> Bool {
        guard let data = paymentData.coverData(), let transactionId = paymentData.transactionId else { return false }
        
        if let sanBoxPath = sanBoxPath(key: transactionId), isNeedSaveSanBox {
            try? data.write(to: sanBoxPath, options: .atomic)
        }
        do {
            try keyChain.set(data, key: transactionId)
            return true
        } catch  {
            return false
        }
    }
    
    private func commonDeletePaymentData(of transationId: String) -> Bool {
        
        if let sanBoxPath = sanBoxPath(key: transationId), isNeedSaveSanBox {
            let fm = FileManager.default
            try? fm.removeItem(at: sanBoxPath)
        }
        
        do {
            try keyChain.remove(transationId)
            return true
        } catch {
            return false
        }
    }
    
    private func commonPaymentData(of transationId: String) -> SSPaymentData? {
      
        if let dataCache = try? keyChain.getData(transationId) {
            if let data = SSPaymentData.coverObject(data: dataCache) {
                return data
            }
        }
        
        if let sanBoxPath = sanBoxPath(key: transationId), isNeedSaveSanBox {
            if let dataCache = try? Data(contentsOf: sanBoxPath), let data = SSPaymentData.coverObject(data: dataCache) {
                return data
            }
        }
        
        return nil
    }
    
    private func commonPaymentDatas() -> [SSPaymentData] {
        
        var array = [SSPaymentData]()
        for key in keyChain.allKeys() {
            if let dataCache = try? keyChain.getData(key) {
                if let data = SSPaymentData.coverObject(data: dataCache) {
                    array.append(data)
                }
            }
            
        }
        if array.count > 0 {
            return array
        }
        
        if isNeedSaveSanBox, array.count == 0 {
            let fm = FileManager.default
            if let paths = try? fm.subpathsOfDirectory(atPath: sanBoxPathDirectory()) {
                for path in paths {
                    if let sanBoxPath = sanBoxPath(key: path) {
                        if let dataCache = try? Data(contentsOf: sanBoxPath), let data = SSPaymentData.coverObject(data: dataCache) {
                            array.append(data)
                        }
                    }
                }
            }
            return array
        }
       
        return array
    }
    
}
