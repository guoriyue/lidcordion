// lidangle: prints the live lid angle so we know the sensor works
// build + run: swiftc -O lidangle.swift -o lidangle && ./lidangle
import Foundation
import IOKit.hid

let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

// apple SPU sensor: vendor 0x05AC, usage page 0x20 (sensors), usage 0x8A (lid angle)
let match: [String: Any] = [
    kIOHIDVendorIDKey: 0x05AC,
    kIOHIDPrimaryUsagePageKey: 0x20,
    kIOHIDPrimaryUsageKey: 0x8A,
]
IOHIDManagerSetDeviceMatching(mgr, match as CFDictionary)
let openRes = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
if openRes != kIOReturnSuccess {
    print("warning: IOHIDManagerOpen returned 0x\(String(openRes, radix: 16))")
}

// feature report 1 = [reportID, angle_lo, angle_hi]
func readAngle(_ dev: IOHIDDevice) -> Int? {
    var buf = [UInt8](repeating: 0, count: 8)
    var len = CFIndex(buf.count)
    let r = IOHIDDeviceGetReport(dev, kIOHIDReportTypeFeature, 1, &buf, &len)
    guard r == kIOReturnSuccess, len >= 3 else { return nil }
    let a = Int(buf[1]) | (Int(buf[2]) << 8)
    return a > 200 ? nil : a   // anything over 200 is a bad read
}

func prop(_ dev: IOHIDDevice, _ key: String) -> String {
    if let v = IOHIDDeviceGetProperty(dev, key as CFString) { return "\(v)" }
    return "?"
}

guard let devs = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice>, !devs.isEmpty else {
    print("✗ lid sensor not found (no HID device with vendor 0x05AC / page 0x20 / usage 0x8A)")
    print("  this mac might not have one, or macOS is blocking access")
    exit(1)
}

print("found \(devs.count) matching device(s):")
for d in devs {
    print("  - \(prop(d, kIOHIDProductKey)) | product id \(prop(d, kIOHIDProductIDKey)) | test read: \(readAngle(d).map { "\($0)°" } ?? "failed")")
}

// use the first one that actually gives a sane reading
guard let dev = devs.first(where: { readAngle($0) != nil }) else {
    print("✗ found the device but couldn't read report 1 from it")
    exit(1)
}
print("\nusing \(prop(dev, kIOHIDProductKey)). move the lid around, ctrl+c to quit\n")

var lo = 999, hi = 0, reads = 0, bad = 0
var readTime = 0.0
var lastPrint = Date()
let period = 1.0 / 120.0   // ~120 Hz

while true {
    let t0 = Date()
    if let a = readAngle(dev) {
        lo = min(lo, a); hi = max(hi, a)
        reads += 1
        readTime += Date().timeIntervalSince(t0)

        // redraw ~20x a sec so the terminal doesn't choke
        if Date().timeIntervalSince(lastPrint) > 0.05 {
            let bar = String(repeating: "█", count: a / 4).padding(toLength: 35, withPad: "·", startingAt: 0)
            let ms = reads > 0 ? readTime / Double(reads) * 1000 : 0
            let line = String(format: "\r%4d°  %@  min %d max %d | avg read %.2f ms | bad %d   ",
                              a, bar, lo, hi, ms, bad)
            print(line, terminator: "")
            fflush(stdout)
            lastPrint = Date()
        }
    } else {
        bad += 1
    }
    let left = period - Date().timeIntervalSince(t0)
    if left > 0 { Thread.sleep(forTimeInterval: left) }
}
