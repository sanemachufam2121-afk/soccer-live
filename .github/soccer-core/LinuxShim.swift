protocol ObservableObject: AnyObject {}

@propertyWrapper
struct Published<Value> {
    var wrappedValue: Value
}

struct ShimLogger {
    func info(_ message: String) {
        print(message)
    }
}

let logger = ShimLogger()
