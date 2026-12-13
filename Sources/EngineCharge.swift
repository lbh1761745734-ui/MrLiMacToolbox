import Foundation
import ObjectiveC

// macOS owns charge regulation. No forcing discharge or changing the adapter's input.
final class EngineCharge {
    private static let library=dlopen("/System/Library/PrivateFrameworks/PowerUI.framework/PowerUI",RTLD_LAZY | RTLD_LOCAL)
    private let client:NSObject
    private typealias ErrorSlot=AutoreleasingUnsafeMutablePointer<NSError?>
    private typealias Make = @convention(c)(AnyObject,Selector,NSString) -> Unmanaged<NSObject>?
    private typealias List = @convention(c)(AnyObject,Selector,ErrorSlot) -> Unmanaged<NSArray>?
    private typealias Getter = @convention(c)(AnyObject,Selector,ErrorSlot) -> UInt8
    private typealias Setter = @convention(c)(AnyObject,Selector,UInt8,ErrorSlot) -> Bool
    private let readChoice=NSSelectorFromString("availableChargeLimitsWithError:")
    private let readLimit=NSSelectorFromString("getMCLLimitWithError:")
    private let writeLimit=NSSelectorFromString("setMCLLimit:error:")
    init?(){
        guard #available(macOS 26.4,*), Self.library != nil,
              let cls=NSClassFromString("PowerUISmartChargeClient") as? NSObject.Type else {return nil}
        let initialize=NSSelectorFromString("initWithClientName:")
        for (selector,signature) in [(initialize,"@24@0:8@16"),(readChoice,"@24@0:8^@16"),(readLimit,"C24@0:8^@16"),(writeLimit,"B28@0:8C16^@20")] {
            guard let method=class_getInstanceMethod(cls,selector), let code=method_getTypeEncoding(method),
                  String(cString:code)==signature else {return nil}
        }
        guard let raw=class_createInstance(cls,0) as? NSObject,
              let method=raw.method(for:initialize) else {return nil}
        let allocated=Unmanaged.passRetained(raw)
        guard let initialized=unsafeBitCast(method,to:Make.self)(allocated.takeUnretainedValue(),initialize,"Li Mac Toolbox") else {return nil}
        self.client=initialized.takeRetainedValue()
    }
    var limits:[Int] {
        var error:NSError?
        guard let method=client.method(for:readChoice), let values=unsafeBitCast(method,to:List.self)(client,readChoice,&error)?.takeUnretainedValue() as? [NSNumber],error==nil else {return []}
        return Self.allowed(values.map{$0.intValue})
    }
    static func allowed(_ options:[Int]) -> [Int] {Array(Set(options).intersection([80,85,90,95,100])).sorted()}
    var current:Int? {
        guard let method=client.method(for:readLimit) else {return nil}
        var error:NSError?
        let value=unsafeBitCast(method,to:Getter.self)(client,readLimit,&error)
        return error == nil && (80...100).contains(value) ? Int(value):nil
    }
    func apply(_ limit:Int) -> Bool {
        guard limits.contains(limit), current != nil, let method=client.method(for:writeLimit) else {return false}
        var error:NSError?
        guard unsafeBitCast(method,to:Setter.self)(client,writeLimit,UInt8(limit),&error),error==nil else {return false}
        for _ in 0..<6 {
            if current == limit { return true }
            Thread.sleep(forTimeInterval:0.2)
        }
        return false
    }
}
